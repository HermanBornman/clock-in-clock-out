export const LEAVE_TYPES = ['annual', 'sick', 'family_responsibility'] as const;

export type LeaveType = (typeof LEAVE_TYPES)[number];

export function leaveTypeLabel(type: LeaveType) {
  if (type === 'annual') return 'Annual leave';
  if (type === 'sick') return 'Sick leave';
  return 'Family responsibility leave';
}

export const DAY_PARTS = ['full', 'morning', 'afternoon'] as const;
export type DayPart = (typeof DAY_PARTS)[number];

export function durationLabel(part: DayPart = 'full') {
  if (part === 'morning') return 'Half day (morning)';
  if (part === 'afternoon') return 'Half day (afternoon)';
  return 'Full day';
}
