/** Local timezone offset in minutes (e.g. 480 for UTC+8), read from the process timezone. */
export const captureUtcOffset = (): number => -new Date().getTimezoneOffset();

const pad2 = (n: number): string => String(n).padStart(2, '0');

/** Formats an epoch second as ISO 8601 with the given offset, e.g. 2026-12-02T10:54:21+08:00. */
export const formatTimestamp = (epochSec: number, utcOffsetMin: number): string => {
  // Shift to local time by adding offset, then read UTC accessors
  const d = new Date((epochSec + utcOffsetMin * 60) * 1000);
  const date = `${d.getUTCFullYear()}-${pad2(d.getUTCMonth() + 1)}-${pad2(d.getUTCDate())}`;
  const time = `${pad2(d.getUTCHours())}:${pad2(d.getUTCMinutes())}:${pad2(d.getUTCSeconds())}`;

  const sign = utcOffsetMin >= 0 ? '+' : '-';
  const abs = Math.abs(utcOffsetMin);
  const offset = `${sign}${pad2(Math.floor(abs / 60))}:${pad2(abs % 60)}`;

  return `${date}T${time}${offset}`;
};
