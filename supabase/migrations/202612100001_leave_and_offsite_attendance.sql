alter table public.leave_requests
  add column day_part text not null default 'full' check (day_part in ('full','morning','afternoon')),
  add constraint leave_half_day_single_date check (day_part = 'full' or start_date = end_date),
  drop constraint leave_requests_status_check,
  add constraint leave_requests_status_check check (status in ('pending','approved','rejected','cancelled')),
  add column cancelled_by uuid references auth.users(id) on delete set null,
  add column cancelled_at timestamptz;

-- Serialize competing bookings for an employee, including admin edits and older clients.
create function public.check_leave_booking_overlap() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status in ('pending','approved') then
    perform 1 from public.staff where id = new.staff_id for update;
    if exists (select 1 from public.leave_requests other
        where other.staff_id = new.staff_id and other.id <> new.id
          and other.status in ('pending','approved')
          and other.start_date <= new.end_date and other.end_date >= new.start_date) then
      raise exception 'This employee already has leave booked during these dates.' using errcode = '23P01';
    end if;
  end if;
  return new;
end;
$$;
create trigger leave_booking_overlap before insert or update of staff_id, start_date, end_date, status
  on public.leave_requests for each row execute function public.check_leave_booking_overlap();

-- Keep the original signature available to older clock stations.
create function public.staff_submit_leave_with_duration(
  p_staff_id uuid, p_pin text, p_leave_type text, p_start_date date,
  p_end_date date, p_reason text, p_day_part text
) returns table (success boolean, message text, request_id uuid)
language plpgsql set search_path = '' as $$
declare
  result record;
begin
  if p_pin is null or p_day_part is null or p_day_part not in ('full','morning','afternoon')
     or (p_day_part <> 'full' and p_start_date <> p_end_date) then
    return query select false, 'Choose one date for a half day.', null::uuid;
    return;
  end if;
  perform 1 from public.staff where id = p_staff_id for update;
  select * into result from public.staff_submit_leave(p_staff_id, p_pin, p_leave_type, p_start_date, p_end_date, p_reason);
  if result.success then
    update public.leave_requests set day_part = p_day_part where id = result.request_id;
  end if;
  return query select result.success, result.message, result.request_id;
end;
$$;
revoke all on function public.staff_submit_leave_with_duration(uuid,text,text,date,date,text,text) from public, anon, authenticated;
grant execute on function public.staff_submit_leave_with_duration(uuid,text,text,date,date,text,text) to service_role;

alter table public.attendance add column off_site boolean not null default false;

create function public.record_offsite_shift(
  p_organization_id uuid, p_staff_id uuid, p_work_date date, p_clock_in timestamptz,
  p_clock_out timestamptz, p_note text, p_admin_id uuid
) returns public.attendance language plpgsql set search_path = '' as $$
declare
  employee public.staff%rowtype;
  shift public.attendance%rowtype;
begin
  select * into employee from public.staff where id = p_staff_id and organization_id = p_organization_id for update;
  if not found then raise exception 'Employee not found.'; end if;
  if p_clock_in is null or p_clock_out is null or p_work_date is null
     or (p_clock_in at time zone 'Africa/Johannesburg')::date <> p_work_date
     or p_clock_in >= p_clock_out or p_clock_out > now() or p_clock_out - p_clock_in > interval '24 hours' then
    raise exception 'Enter a completed shift of up to 24 hours on the selected date.';
  end if;
  if exists (select 1 from public.attendance where staff_id = p_staff_id
      and ((clock_in is null and work_date = p_work_date)
           or (clock_in < p_clock_out and (clock_out is null or clock_out > p_clock_in)))) then
    raise exception 'This time overlaps an existing shift. Check the attendance register.';
  end if;
  if exists (select 1 from public.leave_requests where staff_id = p_staff_id and status = 'approved'
      and day_part = 'full' and p_work_date between start_date and end_date) then
    raise exception 'This employee has approved full-day leave. Update or cancel that booking first.';
  end if;
  insert into public.attendance (organization_id, staff_id, store_id, work_date, clock_in, clock_out,
      status, record_source, adjustment_reason, adjusted_by, adjusted_at, off_site)
    values (p_organization_id, employee.id, employee.store_id, p_work_date, p_clock_in, p_clock_out,
      'Complete', 'administrator_adjustment', trim(p_note), p_admin_id, now(), true)
    returning * into shift;
  insert into public.attendance_adjustment_audit
    (organization_id, store_id, attendance_id, adjusted_by, original_values, adjusted_values, reason)
    values (p_organization_id, employee.store_id, shift.id, p_admin_id, '{}'::jsonb,
      jsonb_build_object('work_date', p_work_date, 'clock_in', p_clock_in, 'clock_out', p_clock_out, 'off_site', true), trim(p_note));
  return shift;
end;
$$;
revoke all on function public.record_offsite_shift(uuid,uuid,date,timestamptz,timestamptz,text,uuid) from public, anon, authenticated;
grant execute on function public.record_offsite_shift(uuid,uuid,date,timestamptz,timestamptz,text,uuid) to service_role;
notify pgrst, 'reload schema';
