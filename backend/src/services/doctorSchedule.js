/*
 * A doctor's hours are free text, such as "Mon–Fri, 10:00 AM – 2:00 PM". This
 * reads that text into days and times so that booking can respect them.
 *
 * It accepts only what it can be sure of. Anything else, such as several time
 * ranges, "10-2", or "9:00-5:00" with no AM or PM, returns null and leaves that
 * doctor's bookings unrestricted: a wrong guess would block real appointments.
 */

// Booking slots are half an hour long, and the last one ends at closing time.
// The patient app builds its slots with the same rule.
const SLOT_MINUTES = 30;

const ALL_DAYS = [1, 2, 3, 4, 5, 6, 7]; // Monday is 1, as in ISO 8601 and Dart
const DAY_ORDER = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"];
const DAY_NAME = /^(mon(day)?|tue(s(day)?)?|wed(nesday)?|thu(r(s(day)?)?)?|fri(day)?|sat(urday)?|sun(day)?)$/;
const EVERY_DAY = /^(daily|every ?day|all days|all week)$/;

const CLOCK = String.raw`\d{1,2}(?::\d{2})?\s*(?:[ap]\.?m\.?)?`;
const HOURS = new RegExp(String.raw`^(.*?)\b(${CLOCK})\s*(?:-|to)\s*(${CLOCK})$`);

// The earliest a clinic plausibly opens. "4:00-7:00" with no AM or PM is far more
// likely to mean the evening than 4 in the morning, so it is treated as unclear.
const EARLIEST_24_HOUR_START = 6 * 60;

function parseClock(text) {
  const match = /^(\d{1,2})(?::(\d{2}))?\s*(?:([ap])\.?m\.?)?$/.exec(text.trim().toLowerCase());
  if (!match) return null;

  const hour = Number(match[1]);
  const minute = match[2] ? Number(match[2]) : 0;
  const period = match[3] || null;
  if (minute > 59) return null;
  if (period ? hour < 1 || hour > 12 : hour > 23) return null;

  return { hour, minute, period, hourOnly: !match[2] };
}

const in12Hour = (clock, period) => (clock.hour % 12 + (period === "p" ? 12 : 0)) * 60 + clock.minute;
const in24Hour = (clock) => clock.hour * 60 + clock.minute;

function parseHours(startText, endText) {
  const start = parseClock(startText);
  const end = parseClock(endText);
  if (!start || !end) return null;

  let startMinutes;
  let endMinutes;
  if (start.period && end.period) {
    startMinutes = in12Hour(start, start.period);
    endMinutes = in12Hour(end, end.period);
  } else if (end.period) {
    // "1:00 - 5:00 PM": the start shares the PM unless that puts it after the end
    // ("10:00 - 2:00 PM")
    if (start.hour > 12) return null;
    endMinutes = in12Hour(end, end.period);
    startMinutes = in12Hour(start, end.period);
    if (startMinutes >= endMinutes) {
      startMinutes = in12Hour(start, end.period === "p" ? "a" : "p");
    }
  } else if (start.period || start.hourOnly || end.hourOnly) {
    return null;
  } else {
    startMinutes = in24Hour(start);
    endMinutes = in24Hour(end);
    if (startMinutes < EARLIEST_24_HOUR_START) return null;
  }

  if (endMinutes - startMinutes < SLOT_MINUTES) return null;
  return { startMinutes, endMinutes };
}

function dayNumber(name) {
  return DAY_NAME.test(name) ? DAY_ORDER.indexOf(name.slice(0, 3)) + 1 : null;
}

function parseDays(text) {
  const cleaned = text.replace(/^[\s,:]+|[\s,:]+$/g, "");
  if (!cleaned || EVERY_DAY.test(cleaned)) return ALL_DAYS;

  const days = new Set();
  const tokens = cleaned
    .replace(/\s*(?:-|\bto\b)\s*/g, "-")
    .split(/[\s,&/]+|\band\b/)
    .filter(Boolean);

  for (const token of tokens) {
    const parts = token.split("-");
    if (parts.length > 2) return null;

    const first = dayNumber(parts[0]);
    const last = parts.length === 2 ? dayNumber(parts[1]) : first;
    if (!first || !last) return null;

    // Walks round the week, so "Sat-Mon" means Saturday, Sunday and Monday
    for (let day = first; ; day = (day % 7) + 1) {
      days.add(day);
      if (day === last) break;
    }
  }
  return days.size ? [...days].sort((a, b) => a - b) : null;
}

/**
 * Reads free-text hours. Returns { weekdays, startMinutes, endMinutes }, where
 * weekdays run from 1 (Monday) to 7 and times count minutes from midnight, or
 * null if the text cannot be read with confidence.
 */
function parseAvailability(text) {
  if (typeof text !== "string") return null;

  const normalised = text.toLowerCase().replace(/[–—]/g, "-").trim();
  const match = HOURS.exec(normalised);
  if (!match) return null;

  const weekdays = parseDays(match[1]);
  const hours = parseHours(match[2], match[3]);
  return weekdays && hours ? { weekdays, ...hours } : null;
}

/** Minutes from midnight for a booked time, "04:30 PM" or "16:30"; otherwise null. */
function timeToMinutes(time) {
  const clock = parseClock(String(time));
  if (!clock) return null;
  if (clock.period) return in12Hour(clock, clock.period);
  return clock.hourOnly ? null : in24Hour(clock);
}

/** Whether a booking on this date (stored at midday UTC) and time fits the schedule. */
function fitsSchedule(schedule, date, time) {
  const minutes = timeToMinutes(time);
  return (
    minutes !== null &&
    schedule.weekdays.includes(date.getUTCDay() || 7) &&
    minutes >= schedule.startMinutes &&
    minutes + SLOT_MINUTES <= schedule.endMinutes
  );
}

module.exports = { parseAvailability, fitsSchedule };
