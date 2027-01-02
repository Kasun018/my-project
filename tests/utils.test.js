import test from 'node:test';
import assert from 'node:assert/strict';
import {
  advanceToFuture,
  computeSnoozeTime,
  escapeHtml,
  formatRepeat,
  getNextRecurrence,
  isInQuietHours,
  parseQuickAdd
} from '../lib/utils.js';
import { getImmediateThumbnail, shouldShowThumbnail } from '../lib/thumbnails.js';

test('parseQuickAdd extracts URL, delay, priority, and recurrence', () => {
  const now = new Date('2027-01-02T09:00:00Z').getTime();

  const p1 = parseQuickAdd('Play focus mix in 15 min !high https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC', now);
  assert.equal(p1.title, 'Play focus mix');
  assert.equal(p1.priority, 'high');
  assert.equal(p1.url, 'https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC');
  assert.equal(p1.triggerAt, now + 15 * 60000);

  const p2 = parseQuickAdd('Stretch every 2 hours', now);
  assert.equal(p2.title, 'Stretch');
  assert.equal(p2.repeat, 'hourly');
  assert.equal(p2.repeatInterval, 2);

  const p3 = parseQuickAdd('Pay rent tomorrow at 9:30am', now);
  assert.equal(p3.title, 'Pay rent');
  assert.ok(p3.triggerAt > now);
});

test('getNextRecurrence and advanceToFuture handle daily, weekdays, monthly, and intervals', () => {
  const friday = new Date(2027, 0, 1, 9, 0, 0).getTime(); // Jan 1, 2027 is Friday
  const nextWeekday = new Date(getNextRecurrence(friday, 'weekdays'));
  assert.equal(nextWeekday.getDay(), 1); // Monday Jan 4

  const jan31 = new Date(2027, 0, 31, 10, 0, 0).getTime();
  const nextMonth = new Date(getNextRecurrence(jan31, 'monthly', 1));
  assert.equal(nextMonth.getMonth(), 1); // Feb
  assert.equal(nextMonth.getDate(), 28); // Clamped to Feb 28

  const old = Date.now() - 5 * 3600000;
  const future = advanceToFuture(old, 'hourly', 2, Date.now());
  assert.ok(future > Date.now());
});

test('isInQuietHours handles both daytime and overnight windows', () => {
  const dndNight = { enabled: true, start: '22:00', end: '07:00' };
  assert.equal(isInQuietHours(new Date(2027, 0, 2, 23, 30), dndNight), true);
  assert.equal(isInQuietHours(new Date(2027, 0, 2, 6, 15), dndNight), true);
  assert.equal(isInQuietHours(new Date(2027, 0, 2, 14, 0), dndNight), false);

  const dndDay = { enabled: true, start: '13:00', end: '15:00' };
  assert.equal(isInQuietHours(new Date(2027, 0, 2, 13, 45), dndDay), true);
  assert.equal(isInQuietHours(new Date(2027, 0, 2, 16, 0), dndDay), false);
});

test('thumbnail helpers obey global and per-reminder visibility toggle', () => {
  const r = { url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', thumbnailMode: 'auto' };
  assert.equal(getImmediateThumbnail(r), 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg');
  assert.equal(shouldShowThumbnail(r, { showThumbnails: true }), true);
  assert.equal(shouldShowThumbnail(r, { showThumbnails: false }), false);
  assert.equal(shouldShowThumbnail({ ...r, thumbnailMode: 'show' }, { showThumbnails: false }), true);
  assert.equal(shouldShowThumbnail({ ...r, thumbnailMode: 'hide' }, { showThumbnails: true }), false);
});

test('formatRepeat, computeSnoozeTime, and escapeHtml', () => {
  assert.equal(formatRepeat('hourly', 3), 'Every 3 hrs');
  assert.equal(formatRepeat('weekdays'), 'Weekdays');
  const now = new Date(2027, 0, 2, 10, 0, 0).getTime();
  assert.equal(computeSnoozeTime('15m', now), now + 15 * 60000);
  assert.equal(escapeHtml('<script>"&\'</script>'), '&lt;script&gt;&quot;&amp;&#39;&lt;/script&gt;');
});
