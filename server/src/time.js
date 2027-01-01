// 모든 일정은 한국 시간 기준이다. (서머타임 없음, UTC+9 고정)
const KST = 9 * 3600_000;
export const dateOf = (ts) => new Date(ts + KST).toISOString().slice(0, 10);
export const timeOf = (ts) => new Date(ts + KST).toISOString().slice(11, 16);
export const addDays = (date, n) => new Date(Date.parse(date + 'T00:00:00Z') + n * 86400_000).toISOString().slice(0, 10);
export const weekday = (date) => new Date(date + 'T00:00:00Z').getUTCDay(); // 0=일요일
export const isDate = (s) => typeof s === 'string' && /^\d{4}-\d\d-\d\d$/.test(s)
  && !Number.isNaN(Date.parse(s + 'T00:00:00Z')) && addDays(s, 0) === s;
export const isTime = (s) => typeof s === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(s);

export function occursOn(s, date) {
  if (date < s.valid_from || (s.valid_to && date > s.valid_to)) return false;
  if (s.repeat === 'daily') return true;
  if (s.repeat === 'weekly') return s.days.split(',').includes(String(weekday(date)));
  return s.date === date;
}
