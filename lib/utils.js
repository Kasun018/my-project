/**
 * PulseRemind Utilities
 * Natural-language quick-add parsing, recurrence scheduling, quiet hours (DND),
 * formatting helpers, and safe ID generation.
 */

export function generateId() {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return `pr_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 9)}`;
}

/**
 * Check if a timestamp falls inside Quiet Hours (DND).
 * dnd: { enabled: boolean, start: "22:00", end: "07:00" }
 */
export function isInQuietHours(dateInput, dnd) {
  if (!dnd || !dnd.enabled || !dnd.start || !dnd.end) return false;
  const d = dateInput instanceof Date ? dateInput : new Date(dateInput);
  const [sh, sm] = dnd.start.split(':').map(Number);
  const [eh, em] = dnd.end.split(':').map(Number);
  if ([sh, sm, eh, em].some((n) => Number.isNaN(n))) return false;

  const current = d.getHours() * 60 + d.getMinutes();
  const start = sh * 60 + sm;
  const end = eh * 60 + em;

  if (start === end) return false;
  // Overnight window (e.g. 22:00 -> 07:00)
  if (start > end) {
    return current >= start || current < end;
  }
  return current >= start && current < end;
}

/**
 * Compute the next trigger timestamp (ms) after the given occurrence.
 * Returns null for non-recurring ('none') reminders.
 */
export function getNextRecurrence(fromMs, repeat, repeatInterval = 1) {
  if (!repeat || repeat === 'none') return null;
  const interval = Math.max(1, Math.floor(Number(repeatInterval) || 1));
  const d = new Date(fromMs);

  switch (repeat) {
    case 'minutes':
      return fromMs + interval * 60 * 1000;
    case 'hourly':
      return fromMs + interval * 60 * 60 * 1000;
    case 'daily':
      d.setDate(d.getDate() + interval);
      return d.getTime();
    case 'weekdays': {
      do {
        d.setDate(d.getDate() + 1);
      } while (d.getDay() === 0 || d.getDay() === 6);
      return d.getTime();
    }
    case 'weekly':
      d.setDate(d.getDate() + 7 * interval);
      return d.getTime();
    case 'monthly': {
      const targetDay = d.getDate();
      d.setDate(1);
      d.setMonth(d.getMonth() + interval);
      const maxDay = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
      d.setDate(Math.min(targetDay, maxDay));
      return d.getTime();
    }
    default:
      return null;
  }
}

/**
 * Advance a recurring reminder timestamp until it is in the future relative to `nowMs`.
 */
export function advanceToFuture(fromMs, repeat, repeatInterval, nowMs = Date.now()) {
  let next = getNextRecurrence(fromMs, repeat, repeatInterval);
  let safety = 0;
  while (next !== null && next <= nowMs && safety < 5000) {
    next = getNextRecurrence(next, repeat, repeatInterval);
    safety += 1;
  }
  return next;
}

/**
 * Human-readable repeat label.
 */
export function formatRepeat(repeat, repeatInterval = 1) {
  const n = Math.max(1, Math.floor(Number(repeatInterval) || 1));
  switch (repeat) {
    case 'minutes':
      return n === 1 ? 'Every minute' : `Every ${n} min`;
    case 'hourly':
      return n === 1 ? 'Every hour' : `Every ${n} hrs`;
    case 'daily':
      return n === 1 ? 'Daily' : `Every ${n} days`;
    case 'weekdays':
      return 'Weekdays';
    case 'weekly':
      return n === 1 ? 'Weekly' : `Every ${n} wks`;
    case 'monthly':
      return n === 1 ? 'Monthly' : `Every ${n} mos`;
    default:
      return '';
  }
}

/**
 * Relative & absolute time formatter.
 */
export function formatRelativeTime(targetMs, nowMs = Date.now()) {
  const diff = targetMs - nowMs;
  const abs = Math.abs(diff);
  const mins = Math.round(abs / 60000);
  const hours = Math.round(abs / 3600000);
  const days = Math.round(abs / 86400000);

  if (abs < 45000) {
    return diff >= 0 ? 'in <1 min' : 'just now';
  }
  if (mins < 60) {
    return diff >= 0 ? `in ${mins}m` : `${mins}m ago`;
  }
  if (hours < 24) {
    return diff >= 0 ? `in ${hours}h` : `${hours}h ago`;
  }
  if (days === 1) {
    return diff >= 0 ? 'tomorrow' : 'yesterday';
  }
  if (days < 7) {
    return diff >= 0 ? `in ${days}d` : `${days}d ago`;
  }
  return new Date(targetMs).toLocaleDateString(undefined, { month: 'short', day: 'numeric' });
}

export function formatTimeShort(targetMs) {
  return new Date(targetMs).toLocaleTimeString(undefined, {
    hour: 'numeric',
    minute: '2-digit'
  });
}

export function formatDateTimeInput(ms) {
  const d = new Date(ms);
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

export function isToday(ms, nowMs = Date.now()) {
  const a = new Date(ms);
  const b = new Date(nowMs);
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

/**
 * Natural language quick-add parser.
 * Understands phrases like:
 * - "Play lo-fi beats in 20 min https://open.spotify.com/..."
 * - "Standup tomorrow at 9:30am"
 * - "Stretch every 2 hours"
 * - "Review report at 14:30"
 * - "Morning walk daily 7am"
 */
export function parseQuickAdd(input, nowMs = Date.now()) {
  const raw = (input || '').trim();
  if (!raw) return null;

  let text = raw;
  let url = '';
  let repeat = 'none';
  let repeatInterval = 1;
  let triggerAt = null;
  let priority = 'medium';

  // Extract URL if present
  const urlMatch = text.match(/(https?:\/\/\S+|spotify:[a-z]+:[a-zA-Z0-9]+)/i);
  if (urlMatch) {
    url = urlMatch[1];
    text = text.replace(urlMatch[0], ' ').trim();
  }

  // Extract priority shorthand (!high, !urgent, !low)
  if (/\s!(high|urgent)\b|^!(high|urgent)\s/i.test(text)) {
    priority = 'high';
    text = text.replace(/!(high|urgent)\b/gi, '').trim();
  } else if (/\s!low\b|^!low\s/i.test(text)) {
    priority = 'low';
    text = text.replace(/!low\b/gi, '').trim();
  }

  const now = new Date(nowMs);

  // Recurrence detection
  const everyMinMatch = text.match(/\bevery\s+(\d+)\s*(?:min|mins|minute|minutes)\b/i);
  const everyHrMatch = text.match(/\bevery\s+(\d+)\s*(?:hr|hrs|hour|hours)\b/i);
  const everyDayMatch = text.match(/\bevery\s+(\d+)\s*(?:day|days)\b/i);

  if (everyMinMatch) {
    repeat = 'minutes';
    repeatInterval = Number(everyMinMatch[1]);
    triggerAt = nowMs + repeatInterval * 60000;
    text = text.replace(everyMinMatch[0], '').trim();
  } else if (everyHrMatch) {
    repeat = 'hourly';
    repeatInterval = Number(everyHrMatch[1]);
    triggerAt = nowMs + repeatInterval * 3600000;
    text = text.replace(everyHrMatch[0], '').trim();
  } else if (everyDayMatch) {
    repeat = 'daily';
    repeatInterval = Number(everyDayMatch[1]);
    text = text.replace(everyDayMatch[0], '').trim();
  } else if (/\bweekdays?\b/i.test(text)) {
    repeat = 'weekdays';
    text = text.replace(/\bweekdays?\b/gi, '').trim();
  } else if (/\bevery\s+day\b|\bdaily\b/i.test(text)) {
    repeat = 'daily';
    text = text.replace(/\bevery\s+day\b|\bdaily\b/gi, '').trim();
  } else if (/\bevery\s+week\b|\bweekly\b/i.test(text)) {
    repeat = 'weekly';
    text = text.replace(/\bevery\s+week\b|\bweekly\b/gi, '').trim();
  } else if (/\bevery\s+month\b|\bmonthly\b/i.test(text)) {
    repeat = 'monthly';
    text = text.replace(/\bevery\s+month\b|\bmonthly\b/gi, '').trim();
  } else if (/\bevery\s+hour\b|\bhourly\b/i.test(text)) {
    repeat = 'hourly';
    triggerAt = nowMs + 3600000;
    text = text.replace(/\bevery\s+hour\b|\bhourly\b/gi, '').trim();
  }

  // Relative delay: "in 15 min", "in 2 hours", "in 30s"
  const relMatch = text.match(/\bin\s+(\d+)\s*(s|sec|secs|second|seconds|m|min|mins|minute|minutes|h|hr|hrs|hour|hours|d|day|days)\b/i);
  if (relMatch) {
    const val = Number(relMatch[1]);
    const unit = relMatch[2].toLowerCase();
    if (unit.startsWith('s')) triggerAt = nowMs + val * 1000;
    else if (unit.startsWith('m')) triggerAt = nowMs + val * 60000;
    else if (unit.startsWith('h')) triggerAt = nowMs + val * 3600000;
    else if (unit.startsWith('d')) triggerAt = nowMs + val * 86400000;
    text = text.replace(relMatch[0], '').trim();
  }

  // Day keyword
  let baseDate = new Date(nowMs);
  let hasExplicitDay = false;
  if (/\btomorrow\b/i.test(text)) {
    baseDate.setDate(baseDate.getDate() + 1);
    hasExplicitDay = true;
    text = text.replace(/\btomorrow\b/gi, '').trim();
  } else if (/\btoday\b/i.test(text)) {
    hasExplicitDay = true;
    text = text.replace(/\btoday\b/gi, '').trim();
  } else if (/\btonight\b/i.test(text)) {
    baseDate.setHours(20, 0, 0, 0);
    hasExplicitDay = true;
    triggerAt = baseDate.getTime();
    text = text.replace(/\btonight\b/gi, '').trim();
  }

  // Time keyword: "at 9:30pm", "at 14:30", "9am", "7:15 am"
  const timeMatch = text.match(/\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b/i);
  if (timeMatch) {
    const hadAt = /^at\s+/i.test(timeMatch[0]);
    const hadColon = Boolean(timeMatch[2]);
    const hadMeridiem = Boolean(timeMatch[3]);
    if (hadAt || hadColon || hadMeridiem) {
      let hour = Number(timeMatch[1]);
      const minute = Number(timeMatch[2] || 0);
      const meridiem = (timeMatch[3] || '').toLowerCase();
      if (meridiem === 'pm' && hour < 12) hour += 12;
      if (meridiem === 'am' && hour === 12) hour = 0;

      if (hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59) {
        baseDate.setHours(hour, minute, 0, 0);
        if (!hasExplicitDay && baseDate.getTime() <= nowMs) {
          baseDate.setDate(baseDate.getDate() + 1);
        }
        triggerAt = baseDate.getTime();
        text = text.replace(timeMatch[0], '').trim();
      }
    }
  } else if (hasExplicitDay && !triggerAt) {
    baseDate.setHours(9, 0, 0, 0);
    triggerAt = baseDate.getTime();
  }

  // Default: 30 minutes from now
  if (!triggerAt) {
    triggerAt = nowMs + 30 * 60000;
  }

  // Cleanup dangling prepositions/spaces
  const title = text.replace(/\s+(?:at|on|in|for)$/i, '').replace(/\s{2,}/g, ' ').trim() || (url ? 'Scheduled link' : 'Reminder');

  return {
    title,
    url,
    triggerAt,
    repeat,
    repeatInterval,
    priority
  };
}

/**
 * Compute snooze timestamp in ms.
 */
export function computeSnoozeTime(preset, nowMs = Date.now()) {
  switch (preset) {
    case '5m':
      return nowMs + 5 * 60000;
    case '15m':
      return nowMs + 15 * 60000;
    case '30m':
      return nowMs + 30 * 60000;
    case '1h':
      return nowMs + 60 * 60000;
    case 'tomorrow9': {
      const d = new Date(nowMs);
      d.setDate(d.getDate() + 1);
      d.setHours(9, 0, 0, 0);
      return d.getTime();
    }
    default: {
      const mins = Number(preset);
      return Number.isFinite(mins) && mins > 0 ? nowMs + mins * 60000 : nowMs + 10 * 60000;
    }
  }
}

/**
 * Escape HTML to prevent XSS when rendering user content.
 */
export function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}
