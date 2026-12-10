import { z } from 'zod';
import { authorizeReportRequest } from '@/lib/reports/authorization';
import { validateAttendanceAdjustmentWindow } from '@/lib/attendance/adjustment';

const shiftSchema = z.object({
  staffId: z.uuid(),
  workDate: z.iso.date(),
  clockIn: z.iso.datetime({ offset: true }),
  clockOut: z.iso.datetime({ offset: true }),
  note: z.string().trim().min(3).max(500),
});

export async function POST(request: Request) {
  const auth = await authorizeReportRequest(request);
  if (!auth.authorization) return auth.response!;
  const { role, admin, organizationId, userId } = auth.authorization;
  if (role !== 'admin') return Response.json({ error: 'Administrator access required.' }, { status: 403 });
  const parsed = shiftSchema.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return Response.json({ error: 'Enter the employee, date, actual times and work location or note.' }, { status: 400 });
  const shift = parsed.data;
  const invalid = validateAttendanceAdjustmentWindow(shift.workDate, shift.clockIn, shift.clockOut);
  if (invalid) return Response.json({ error: invalid }, { status: 400 });
  const { data, error } = await admin.rpc('record_offsite_shift', {
    p_organization_id: organizationId, p_staff_id: shift.staffId, p_work_date: shift.workDate,
    p_clock_in: shift.clockIn, p_clock_out: shift.clockOut, p_note: shift.note, p_admin_id: userId,
  }).single();
  if (error) return Response.json({ error: error.message }, { status: 400 });
  return Response.json({ attendance: data }, { status: 201 });
}
