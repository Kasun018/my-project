/**
 * PulseRemind Background Service Worker (Manifest V3)
 * Handles scheduling via chrome.alarms, missed catch-up, quiet hours,
 * native companion detection (optional), browser tab auto-open + autoplay,
 * persistent nag mode, streaks, and desktop notifications.
 */
import { resolveLinkTarget, shouldUseNativeApp } from './lib/app-router.js';
import {
  addHistoryEntry,
  bumpStat,
  consumeTabAutoplay,
  deleteReminder,
  getCompanionCache,
  getMissedQueue,
  getReminderById,
  getReminders,
  getSettings,
  markTabForAutoplay,
  setCompanionCache,
  setMissedQueue,
  upsertReminder
} from './lib/storage.js';
import {
  advanceToFuture,
  computeSnoozeTime,
  isInQuietHours,
  isToday
} from './lib/utils.js';

const COMPANION_HOST = 'com.pulseremind.host';
const ALARM_PREFIX = 'pr:main:';
const PRE_PREFIX = 'pr:pre:';
const NAG_PREFIX = 'pr:nag:';
const CATCHUP_ALARM = 'pr:catchup';

/* -------------------------------------------------------------------------- */
/* Optional Native Messaging Companion (Real OS Installed App Detection)      */
/* -------------------------------------------------------------------------- */

function sendCompanionMessage(payload, timeoutMs = 2800) {
  return new Promise((resolve) => {
    if (!chrome.runtime?.sendNativeMessage) {
      resolve({ connected: false, error: 'Native messaging unavailable' });
      return;
    }
    let settled = false;
    const timer = setTimeout(() => {
      if (!settled) {
        settled = true;
        resolve({ connected: false, error: 'Companion timed out' });
      }
    }, timeoutMs);

    try {
      chrome.runtime.sendNativeMessage(COMPANION_HOST, payload, (response) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        if (chrome.runtime.lastError) {
          resolve({ connected: false, error: chrome.runtime.lastError.message });
          return;
        }
        resolve({ connected: true, ...(response || {}) });
      });
    } catch (err) {
      if (!settled) {
        settled = true;
        clearTimeout(timer);
        resolve({ connected: false, error: String(err?.message || err) });
      }
    }
  });
}

async function refreshCompanionStatus(force = false) {
  const settings = await getSettings();
  if (!settings.useCompanion) {
    return { connected: false, installedApps: null, disabled: true };
  }
  const cache = await getCompanionCache();
  if (!force && cache && Date.now() - cache.checkedAt < 5 * 60 * 1000) {
    return cache;
  }
  const res = await sendCompanionMessage({ action: 'detect_apps' });
  const result = res.connected
    ? {
        connected: true,
        platform: res.platform || '',
        version: res.version || '1.0.0',
        installedApps: res.installedApps || {},
        error: null
      }
    : {
        connected: false,
        platform: '',
        version: '',
        installedApps: null,
        error: res.error || 'Not installed'
      };
  await setCompanionCache(result);
  return result;
}

/* -------------------------------------------------------------------------- */
/* Alarm Scheduling & Badge Sync                                              */
/* -------------------------------------------------------------------------- */

export async function clearReminderAlarms(id) {
  await Promise.all([
    chrome.alarms.clear(ALARM_PREFIX + id),
    chrome.alarms.clear(PRE_PREFIX + id),
    chrome.alarms.clear(NAG_PREFIX + id)
  ]);
}

export async function scheduleReminder(reminder) {
  await clearReminderAlarms(reminder.id);
  if (!reminder || reminder.status === 'done' || reminder.status === 'paused') return;

  const now = Date.now();
  const when = Math.max(now + 1000, Number(reminder.triggerAt));

  if (reminder.status === 'active') {
    await chrome.alarms.create(ALARM_PREFIX + reminder.id, { when });
    const preMin = Number(reminder.preReminderMinutes) || 0;
    if (preMin > 0) {
      const preWhen = reminder.triggerAt - preMin * 60000;
      if (preWhen > now + 2000) {
        await chrome.alarms.create(PRE_PREFIX + reminder.id, { when: preWhen });
      }
    }
  } else if (reminder.status === 'ringing' && reminder.nagMode) {
    const nagMs = Math.max(1, Number(reminder.nagIntervalMinutes) || 5) * 60000;
    await chrome.alarms.create(NAG_PREFIX + reminder.id, { when: now + nagMs });
  }
}

export async function syncAllAlarms() {
  const reminders = await getReminders();
  const existing = await chrome.alarms.getAll();
  const validIds = new Set(reminders.map((r) => r.id));

  for (const a of existing) {
    if (a.name.startsWith(ALARM_PREFIX) || a.name.startsWith(PRE_PREFIX) || a.name.startsWith(NAG_PREFIX)) {
      const id = a.name.split(':').slice(2).join(':');
      if (!validIds.has(id)) {
        await chrome.alarms.clear(a.name);
      }
    }
  }

  for (const r of reminders) {
    if (r.status === 'active' || r.status === 'ringing') {
      await scheduleReminder(r);
    }
  }

  await updateBadge();
}

async function updateBadge() {
  const [reminders, missed] = await Promise.all([getReminders(), getMissedQueue()]);
  const now = Date.now();
  const dueOrToday = reminders.filter(
    (r) => r.status === 'active' && (r.triggerAt <= now || isToday(r.triggerAt, now))
  ).length;
  const ringing = reminders.filter((r) => r.status === 'ringing').length;
  const total = Math.max(dueOrToday + ringing, missed.length);

  if (total > 0) {
    await chrome.action.setBadgeText({ text: String(total > 99 ? '99+' : total) });
    await chrome.action.setBadgeBackgroundColor({
      color: ringing > 0 || missed.length > 0 ? '#D93F2E' : '#0E8FB0'
    });
  } else {
    await chrome.action.setBadgeText({ text: '' });
  }
}

/* -------------------------------------------------------------------------- */
/* Launching Browser Tabs (with Auto-Play) & Native Apps                      */
/* -------------------------------------------------------------------------- */

async function openInBrowserAndPlay(reminder, target, options = {}) {
  const url = options.forcePlay !== false && target.supportsAutoPlay ? target.autoplayUrl : target.browserUrl;
  if (!url) return { ok: false, mode: 'none' };

  const tab = await chrome.tabs.create({ url, active: true });
  if (tab.windowId) {
    chrome.windows.update(tab.windowId, { focused: true }).catch(() => {});
  }

  if (options.autoPlay !== false && target.supportsAutoPlay && tab.id) {
    await markTabForAutoplay(tab.id, {
      reminderId: reminder?.id || null,
      platform: target.platform,
      url
    });
    // Also try early injection when tab finishes loading (handled by tabs.onUpdated below)
  }

  await bumpStat('totalAutoOpened');
  if (reminder) {
    await addHistoryEntry({
      reminderId: reminder.id,
      title: reminder.title,
      url: target.browserUrl,
      category: reminder.category,
      action: 'opened_browser'
    });
  }
  return { ok: true, mode: 'browser', tabId: tab.id };
}

async function openAlarmPage(params) {
  const qs = new URLSearchParams(params).toString();
  const url = chrome.runtime.getURL(`alarm/alarm.html?${qs}`);
  const tab = await chrome.tabs.create({ url, active: true });
  if (tab.windowId) {
    chrome.windows.update(tab.windowId, { focused: true }).catch(() => {});
  }
  return tab;
}

async function launchReminderTarget(reminder, overrides = {}) {
  const target = resolveLinkTarget(reminder.url);
  if (!target.browserUrl) {
    return { ok: false, mode: 'no_url' };
  }

  const settings = await getSettings();
  const forceBrowser = Boolean(overrides.forceBrowser);

  if (!forceBrowser) {
    const companion = settings.useCompanion ? await refreshCompanionStatus(false) : { connected: false };
    const detectedMap = companion?.connected ? companion.installedApps : null;
    const tryNative = shouldUseNativeApp(target, reminder, settings, detectedMap);

    if (tryNative) {
      // 1. Best path: optional OS Companion Host verifies app is installed & triggers playback
      if (companion?.connected) {
        const launchRes = await sendCompanionMessage({
          action: 'open_app',
          appId: target.appId,
          nativeUri: target.nativeUri,
          browserUrl: target.browserUrl,
          autoPlay: Boolean(target.supportsAutoPlay)
        }, 4500);

        if (launchRes.connected && launchRes.launched) {
          await bumpStat('totalNativeLaunched');
          await addHistoryEntry({
            reminderId: reminder.id,
            title: reminder.title,
            url: target.browserUrl,
            category: reminder.category,
            action: 'opened_app'
          });
          return { ok: true, mode: 'native_companion', appName: target.appName };
        }
        // Companion says app NOT installed or failed -> smoothly fall back to browser + autoplay!
      } else {
        // 2. No companion installed, but user marked this app as installed in Settings.
        // Open our smart launcher page which fires the native URI and falls back to browser autoplay if unhandled.
        await openAlarmPage({ id: reminder.id, mode: 'launch_app' });
        return { ok: true, mode: 'native_prompt_fallback', appName: target.appName };
      }
    }
  }

  // Default: open directly in browser & auto-play if media
  return openInBrowserAndPlay(reminder, target, { autoPlay: true });
}

/* -------------------------------------------------------------------------- */
/* Notification & Trigger Handling                                            */
/* -------------------------------------------------------------------------- */

async function showReminderNotification(reminder, isPre = false, isNag = false) {
  const target = resolveLinkTarget(reminder.url);
  const titlePrefix = isPre ? 'Upcoming: ' : isNag ? 'Reminder (still pending): ' : '';
  const bodyLines = [];
  if (isPre) {
    bodyLines.push(`Starts in ${reminder.preReminderMinutes} min`);
  }
  if (reminder.notes) {
    bodyLines.push(reminder.notes.slice(0, 110));
  }
  if (target.appName) {
    bodyLines.push(`Target: ${target.appName}`);
  } else if (target.domain) {
    bodyLines.push(`Link: ${target.domain}`);
  }
  if (reminder.checklist?.length) {
    const doneCount = reminder.checklist.filter((c) => c.done).length;
    bodyLines.push(`Checklist: ${doneCount}/${reminder.checklist.length} done`);
  }

  const buttons = target.browserUrl
    ? [{ title: target.supportsAutoPlay ? 'Open & Play' : 'Open Link' }, { title: 'Snooze 10m' }]
    : [{ title: 'Mark Done' }, { title: 'Snooze 10m' }];

  const notifId = `${isPre ? 'pre' : 'main'}:${reminder.id}:${Date.now()}`;
  try {
    await chrome.notifications.create(notifId, {
      type: 'basic',
      iconUrl: chrome.runtime.getURL('icons/icon128.png'),
      title: `${titlePrefix}${reminder.title}`,
      message: bodyLines.join(' • ') || 'Time for your scheduled reminder.',
      priority: reminder.priority === 'high' ? 2 : 1,
      requireInteraction: !isPre && (reminder.nagMode || reminder.priority === 'high'),
      buttons
    });
  } catch {
    // Fallback if notification permissions denied
  }
}

async function handleMainTrigger(reminder, isNag = false) {
  const settings = await getSettings();
  const inDnd = isInQuietHours(new Date(), settings.dnd);
  const suppressedByDnd = inDnd && !(settings.dnd.allowHighPriority && reminder.priority === 'high');

  const updated = await upsertReminder({
    ...reminder,
    status: reminder.nagMode ? 'ringing' : reminder.status,
    lastTriggeredAt: Date.now()
  });

  if (suppressedByDnd) {
    const missed = await getMissedQueue();
    await setMissedQueue([...missed, updated.id]);
    await showReminderNotification(updated, false, isNag);
    await updateBadge();
    return;
  }

  await showReminderNotification(updated, false, isNag);

  const hasUrl = Boolean(resolveLinkTarget(updated.url).browserUrl);
  const actionMode = updated.actionMode || settings.defaultAction || 'auto_open_play';

  if (isNag) {
    // Repeat alert without spamming duplicate browser tabs
    if (updated.nagMode) {
      await scheduleReminder(updated);
    }
    await openAlarmPage({ id: updated.id, mode: 'ring' });
    return;
  }

  if (actionMode === 'auto_open_play' && hasUrl) {
    const launchResult = await launchReminderTarget(updated);
    // Advance recurring reminder immediately unless Nag Mode is holding it open
    if (!updated.nagMode) {
      await finalizeOccurrence(updated, false);
    } else {
      await scheduleReminder(updated);
    }
    // If reminder also has notes/checklist, open compact alarm sheet too
    if ((updated.notes || updated.checklist?.length) && launchResult.mode === 'native_companion') {
      await openAlarmPage({ id: updated.id, mode: 'ring' });
    }
  } else if (actionMode === 'ask' || (!hasUrl && updated.nagMode)) {
    await openAlarmPage({ id: updated.id, mode: 'ask' });
    if (updated.nagMode) await scheduleReminder(updated);
  } else {
    // notify_only (or no URL without nag)
    if (!updated.nagMode) {
      await finalizeOccurrence(updated, false);
    } else {
      await scheduleReminder(updated);
    }
  }

  await updateBadge();
}

async function finalizeOccurrence(reminder, markCompletedByUser = true) {
  await clearReminderAlarms(reminder.id);
  const missed = (await getMissedQueue()).filter((id) => id !== reminder.id);
  await setMissedQueue(missed);

  const isRecurring = reminder.repeat && reminder.repeat !== 'none';
  const nextStreak = markCompletedByUser ? (reminder.streak || 0) + 1 : reminder.streak || 0;
  const nextCompleted = markCompletedByUser ? (reminder.completedCount || 0) + 1 : reminder.completedCount || 0;

  if (markCompletedByUser) {
    await bumpStat('totalCompleted');
    await addHistoryEntry({
      reminderId: reminder.id,
      title: reminder.title,
      url: reminder.url,
      category: reminder.category,
      action: 'completed'
    });
  }

  if (isRecurring) {
    const nextAt = advanceToFuture(
      Math.max(reminder.triggerAt, Date.now() - 1000),
      reminder.repeat,
      reminder.repeatInterval,
      Date.now()
    );
    const resetChecklist = (reminder.checklist || []).map((c) => ({ ...c, done: false }));
    const nextRec = await upsertReminder({
      ...reminder,
      triggerAt: nextAt || Date.now() + 86400000,
      checklist: resetChecklist,
      status: 'active',
      streak: nextStreak,
      completedCount: nextCompleted
    });
    await scheduleReminder(nextRec);
    await updateBadge();
    return nextRec;
  }

  const doneRec = await upsertReminder({
    ...reminder,
    status: 'done',
    streak: nextStreak,
    completedCount: nextCompleted
  });
  await updateBadge();
  return doneRec;
}

async function snoozeReminder(id, preset = '10') {
  const reminder = await getReminderById(id);
  if (!reminder) return null;
  const snoozeAt = computeSnoozeTime(preset);
  const next = await upsertReminder({
    ...reminder,
    triggerAt: snoozeAt,
    status: 'active'
  });
  await clearReminderAlarms(id);
  const missed = (await getMissedQueue()).filter((m) => m !== id);
  await setMissedQueue(missed);
  await scheduleReminder(next);
  await updateBadge();
  return next;
}

/* -------------------------------------------------------------------------- */
/* Missed Catch-Up on Browser Wake / Startup                                  */
/* -------------------------------------------------------------------------- */

async function checkMissedReminders() {
  const [reminders, settings] = await Promise.all([getReminders(), getSettings()]);
  const now = Date.now();
  const overdue = reminders.filter((r) => r.status === 'active' && r.triggerAt < now - 90 * 1000);

  if (overdue.length === 0) return;

  if (settings.missedCatchUpMode && overdue.length > 0) {
    const existingMissed = await getMissedQueue();
    await setMissedQueue([...existingMissed, ...overdue.map((r) => r.id)]);
    await updateBadge();
    // Single grouped catch-up page instead of opening 10 tabs at once!
    await openAlarmPage({ mode: 'catchup' });
  } else {
    for (const r of overdue.slice(0, 3)) {
      await handleMainTrigger(r, false);
    }
  }
}

/* -------------------------------------------------------------------------- */
/* Event Listeners                                                            */
/* -------------------------------------------------------------------------- */

chrome.runtime.onInstalled.addListener(async (details) => {
  await syncAllAlarms();
  if (details.reason === 'install') {
    await refreshCompanionStatus(true);
  }
});

chrome.runtime.onStartup.addListener(async () => {
  await syncAllAlarms();
  await chrome.alarms.create(CATCHUP_ALARM, { when: Date.now() + 2500 });
});

chrome.alarms.onAlarm.addListener(async (alarm) => {
  if (alarm.name === CATCHUP_ALARM) {
    await checkMissedReminders();
    return;
  }

  if (alarm.name.startsWith(PRE_PREFIX)) {
    const id = alarm.name.slice(PRE_PREFIX.length);
    const reminder = await getReminderById(id);
    if (reminder && reminder.status === 'active') {
      await showReminderNotification(reminder, true, false);
    }
    return;
  }

  if (alarm.name.startsWith(NAG_PREFIX)) {
    const id = alarm.name.slice(NAG_PREFIX.length);
    const reminder = await getReminderById(id);
    if (reminder && reminder.status === 'ringing' && reminder.nagMode) {
      await handleMainTrigger(reminder, true);
    }
    return;
  }

  if (alarm.name.startsWith(ALARM_PREFIX)) {
    const id = alarm.name.slice(ALARM_PREFIX.length);
    const reminder = await getReminderById(id);
    if (reminder && reminder.status === 'active') {
      await handleMainTrigger(reminder, false);
    }
  }
});

// Inject one-shot autoplay script ONLY on tabs queued by PulseRemind
chrome.tabs.onUpdated.addListener(async (tabId, changeInfo, tab) => {
  if (changeInfo.status !== 'complete') return;
  if (!tab?.url || !/^https?:/i.test(tab.url)) return;

  const queued = await consumeTabAutoplay(tabId);
  if (!queued) return;

  try {
    await chrome.scripting.executeScript({
      target: { tabId },
      files: ['content/autoplay.js']
    });
  } catch {
    // Some restricted pages (chrome://, Web Store) cannot be scripted
  }
});

chrome.notifications.onClicked.addListener(async (notifId) => {
  const parts = notifId.split(':');
  const id = parts[1];
  if (!id) return;
  const reminder = await getReminderById(id);
  chrome.notifications.clear(notifId);
  if (!reminder) return;
  if (reminder.url) {
    await launchReminderTarget(reminder);
  } else {
    await openAlarmPage({ id: reminder.id, mode: 'ring' });
  }
});

chrome.notifications.onButtonClicked.addListener(async (notifId, btnIdx) => {
  const parts = notifId.split(':');
  const id = parts[1];
  if (!id) return;
  chrome.notifications.clear(notifId);
  const reminder = await getReminderById(id);
  if (!reminder) return;

  if (btnIdx === 0) {
    if (reminder.url) {
      await launchReminderTarget(reminder);
      if (reminder.status === 'ringing') await finalizeOccurrence(reminder, true);
    } else {
      await finalizeOccurrence(reminder, true);
    }
  } else if (btnIdx === 1) {
    await snoozeReminder(id, '10');
  }
});

// Message bridge for popup, alarm, and options UI
chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  (async () => {
    switch (message?.type) {
      case 'UPSERT_REMINDER': {
        const saved = await upsertReminder(message.reminder);
        await scheduleReminder(saved);
        await updateBadge();
        sendResponse({ ok: true, reminder: saved });
        break;
      }
      case 'DELETE_REMINDER': {
        await clearReminderAlarms(message.id);
        await deleteReminder(message.id);
        const missed = (await getMissedQueue()).filter((m) => m !== message.id);
        await setMissedQueue(missed);
        await updateBadge();
        sendResponse({ ok: true });
        break;
      }
      case 'COMPLETE_REMINDER': {
        const r = await getReminderById(message.id);
        const result = r ? await finalizeOccurrence(r, true) : null;
        sendResponse({ ok: true, reminder: result });
        break;
      }
      case 'SNOOZE_REMINDER': {
        const result = await snoozeReminder(message.id, message.preset || '10');
        sendResponse({ ok: true, reminder: result });
        break;
      }
      case 'LAUNCH_NOW': {
        const r = message.reminder || (await getReminderById(message.id));
        if (!r) {
          sendResponse({ ok: false, error: 'Reminder not found' });
          break;
        }
        const res = await launchReminderTarget(r, { forceBrowser: Boolean(message.forceBrowser) });
        sendResponse(res);
        break;
      }
      case 'OPEN_BROWSER_DIRECT': {
        const target = resolveLinkTarget(message.url);
        const r = message.id ? await getReminderById(message.id) : null;
        const res = await openInBrowserAndPlay(r, target, { autoPlay: true });
        sendResponse(res);
        break;
      }
      case 'TEST_TRIGGER': {
        const r = await getReminderById(message.id);
        if (!r) {
          sendResponse({ ok: false });
          break;
        }
        await handleMainTrigger(r, false);
        sendResponse({ ok: true });
        break;
      }
      case 'SYNC_ALARMS': {
        await syncAllAlarms();
        sendResponse({ ok: true });
        break;
      }
      case 'CHECK_COMPANION': {
        const status = await refreshCompanionStatus(Boolean(message.force));
        sendResponse({ ok: true, status });
        break;
      }
      case 'DISMISS_MISSED': {
        const missed = await getMissedQueue();
        if (message.id) {
          await setMissedQueue(missed.filter((m) => m !== message.id));
        } else {
          await setMissedQueue([]);
        }
        await updateBadge();
        sendResponse({ ok: true });
        break;
      }
      default:
        sendResponse({ ok: false, error: 'Unknown message type' });
    }
  })().catch((err) => {
    sendResponse({ ok: false, error: String(err?.message || err) });
  });
  return true; // Keep message channel open for async response
});
