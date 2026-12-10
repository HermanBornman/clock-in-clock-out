import { DAY_PARTS, durationLabel, type DayPart } from '@/lib/leave/types';

export function DurationSelect({ value, onChange }: { value: DayPart; onChange: (part: DayPart) => void }) {
  return <label>Leave duration
    <select name="dayPart" value={value} onChange={(event) => onChange(event.target.value as DayPart)}>
      {DAY_PARTS.map((part) => <option key={part} value={part}>{durationLabel(part)}</option>)}
    </select>
  </label>;
}
