import { durationLabel, leaveTypeLabel as displayLeaveType, type DayPart, type LeaveType } from './types.ts';

export { leaveTypeLabel } from './types.ts';

export function buildHrLeaveMessage(employee: string, branch: string, type: LeaveType, start: string, end: string, part: DayPart = 'full') {
  return `Presently: ${employee} (${branch}) applied for ${displayLeaveType(type).toLowerCase()}, ${part === 'full' ? `${start} to ${end}` : `${start} · ${durationLabel(part)}`}. Please review the request.`;
}

export function buildStaffDecisionMessage(type: LeaveType, start: string, end: string, decision: 'approved' | 'rejected', part: DayPart = 'full') {
  return `Presently: Your ${displayLeaveType(type).toLowerCase()} request for ${part === 'full' ? `${start} to ${end}` : `${start} · ${durationLabel(part)}`} was ${decision}. Contact your manager if you need more information.`;
}
