/**
 * Timezone utilities for creation-timezone scheduling policy.
 *
 * Canonical IANA timezone identifiers (e.g. "Africa/Nairobi") are persisted on
 * schedule templates and occurrences. These helpers convert between UTC
 * instants and the schedule's local calendar day without relying on the API
 * server's local timezone.
 */

/**
 * Returns the UTC offset in minutes for an IANA timezone at a given instant,
 * using Intl.DateTimeFormat (no external dependencies).
 * Positive values mean local time is ahead of UTC.
 */
export function getTimezoneOffsetMinutes(timezone: string, at: Date): number {
  const dtf = new Intl.DateTimeFormat('en-US', {
    timeZone: timezone,
    hour12: false,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
  const parts = dtf.formatToParts(at);
  const get = (type: string): number => {
    const part = parts.find((p) => p.type === type);
    return part ? parseInt(part.value, 10) : 0;
  };

  let hour = get('hour');
  if (hour === 24) hour = 0; // midnight can be represented as 24
  const asUtc = Date.UTC(
    get('year'),
    get('month') - 1,
    get('day'),
    hour,
    get('minute'),
    get('second'),
  );
  // Compare against the actual instant (second precision).
  return (asUtc - Math.floor(at.getTime() / 1000) * 1000) / 60000;
}

/**
 * Formats an instant as the local calendar day "YYYY-MM-DD" in the given
 * timezone. Throws for invalid timezones rather than silently falling back.
 */
export function localDayKey(timezone: string, at: Date): string {
  if (!isValidTimezone(timezone)) {
    throw new Error(`Invalid IANA timezone: ${timezone}`);
  }
  const offsetMinutes = getTimezoneOffsetMinutes(timezone, at);
  const local = new Date(at.getTime() + offsetMinutes * 60000);
  const y = local.getUTCFullYear();
  const m = String(local.getUTCMonth() + 1).padStart(2, '0');
  const d = String(local.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

/**
 * Converts a local wall-clock time ("HH:mm") on a local calendar day in the
 * given timezone to the corresponding UTC instant.
 *
 * Uses a two-pass offset resolution to handle DST transitions: compute an
 * initial guess from the noon offset, then refine with the offset at the
 * guessed instant.
 */
export function localTimeToUtc(
  timezone: string,
  day: string, // "YYYY-MM-DD"
  hhmm: string, // "HH:mm"
): Date {
  if (!isValidTimezone(timezone)) {
    throw new Error(`Invalid IANA timezone: ${timezone}`);
  }
  const [hourStr, minuteStr] = hhmm.split(':');
  const hour = parseInt(hourStr, 10);
  const minute = parseInt(minuteStr, 10);
  if (
    !Number.isInteger(hour) ||
    !Number.isInteger(minute) ||
    hour < 0 ||
    hour > 23 ||
    minute < 0 ||
    minute > 59
  ) {
    throw new Error(`Invalid local time: ${hhmm}`);
  }
  const [y, m, d] = day.split('-').map((v) => parseInt(v, 10));
  if (!Number.isInteger(y) || !Number.isInteger(m) || !Number.isInteger(d)) {
    throw new Error(`Invalid local day: ${day}`);
  }
  const targetLocalMs = Date.UTC(y, m - 1, d, hour, minute, 0);

  // First guess: offset at local noon on that day.
  const noonUtcGuess = Date.UTC(y, m - 1, d, 12, 0, 0);
  const noonOffset = getTimezoneOffsetMinutes(timezone, new Date(noonUtcGuess));
  let utcMs = targetLocalMs - noonOffset * 60000;

  // Refine: offset at guessed instant (important for DST transition days).
  const offsetAtGuess = getTimezoneOffsetMinutes(timezone, new Date(utcMs));
  if (offsetAtGuess !== noonOffset) {
    utcMs = targetLocalMs - offsetAtGuess * 60000;
  }

  return new Date(utcMs);
}

/**
 * Validates that a string is a structurally plausible IANA timezone identifier.
 * Uses Intl.DateTimeFormat's internal zone database; throws for unknown zones.
 */
export function isValidTimezone(timezone: string): boolean {
  if (!timezone || typeof timezone !== 'string') return false;
  if (!/^[A-Za-z0-9_+\-/]+$/.test(timezone)) return false;
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: timezone });
    return true;
  } catch {
    return false;
  }
}
