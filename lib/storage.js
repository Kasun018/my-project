/**
 * PulseRemind Storage Layer
 * Manages reminders, history, settings, templates, missed catch-up queue,
 * and pending autoplay tab intents in chrome.storage.local.
 */
import { generateId } from './utils.js';

export const DEFAULT_SETTINGS = {
  theme: 'system',          // 'system' | 'light' | 'dark'
  showThumbnails: true,     // Global thumbnail toggle
  defaultAction: 'auto_open_play', // 'auto_open_play' | 'ask' | 'notify_only'
  preferNativeApps: true,   // Use native app ONLY if installed (companion detected or checked below)
  useCompanion: true,       // Try optional native messaging host when available
  installedApps: {
    spotify: false,
    youtube: false,
    apple_music: false,
    vlc: false,
    zoom: false,
    teams: false,
    discord: false,
    slack: false,
    telegram: false,
    whatsapp: false
  },
  defaultSound: 'chime',
  soundEnabled: true,
  preReminderMinutes: 0,    // 0, 5, 10, 15
  dnd: {
    enabled: false,
    start: '22:00',
    end: '07:00',
    allowHighPriority: true
  },
  autoPlayDelaySeconds: 3,  // Countdown before ask-mode / app-fallback opens
  missedCatchUpMode: true,  // Group overdue reminders on wake instead of spamming tabs
  categories: ['Personal', 'Work', 'Music', 'Health', 'Study', 'Bills']
};

export const DEFAULT_TEMPLATES = [
  {
    id: 'tpl_focus_music',
    title: 'Focus Music Session',
    category: 'Music',
    priority: 'medium',
    actionMode: 'auto_open_play',
    appMode: 'auto',
    repeat: 'weekdays',
    repeatInterval: 1,
    notes: 'Put on headphones and start a 25-minute deep work block.',
    checklist: [
      { id: 'c1', text: 'Close distracting tabs', done: false },
      { id: 'c2', text: 'Silence phone', done: false }
    ],
    url: ''
  },
  {
    id: 'tpl_hydrate',
    title: 'Drink Water & Stretch',
    category: 'Health',
    priority: 'low',
    actionMode: 'notify_only',
    appMode: 'browser',
    repeat: 'hourly',
    repeatInterval: 2,
    notes: 'Stand up for 60 seconds, relax shoulders, drink a glass of water.',
    checklist: [
      { id: 'c1', text: 'Drink 1 glass of water', done: false },
      { id: 'c2', text: 'Stretch neck & back', done: false }
    ],
    url: ''
  },
  {
    id: 'tpl_morning',
    title: 'Morning Briefing',
    category: 'Work',
    priority: 'high',
    actionMode: 'ask',
    appMode: 'auto',
    repeat: 'weekdays',
    repeatInterval: 1,
    notes: 'Review today’s top 3 priorities before checking chat.',
    checklist: [
      { id: 'c1', text: 'Check calendar', done: false },
      { id: 'c2', text: 'Pick top 3 tasks', done: false }
    ],
    url: ''
  }
];

const KEYS = {
  reminders: 'pr_reminders',
  history: 'pr_history',
  settings: 'pr_settings',
  templates: 'pr_templates',
  missed: 'pr_missed_queue',
  autoplay: 'pr_autoplay_tabs',
  companionCache: 'pr_companion_cache',
  stats: 'pr_stats'
};

function mergeSettings(stored) {
  return {
    ...DEFAULT_SETTINGS,
    ...(stored || {}),
    installedApps: {
      ...DEFAULT_SETTINGS.installedApps,
      ...(stored?.installedApps || {})
    },
    dnd: {
      ...DEFAULT_SETTINGS.dnd,
      ...(stored?.dnd || {})
    }
  };
}

export async function getSettings() {
  const res = await chrome.storage.local.get(KEYS.settings);
  return mergeSettings(res[KEYS.settings]);
}

export async function saveSettings(patch) {
  const current = await getSettings();
  const next = mergeSettings({
    ...current,
    ...patch,
    installedApps: { ...current.installedApps, ...(patch.installedApps || {}) },
    dnd: { ...current.dnd, ...(patch.dnd || {}) }
  });
  await chrome.storage.local.set({ [KEYS.settings]: next });
  return next;
}

export async function getReminders() {
  const res = await chrome.storage.local.get(KEYS.reminders);
  return Array.isArray(res[KEYS.reminders]) ? res[KEYS.reminders] : [];
}

export async function saveReminders(list) {
  await chrome.storage.local.set({ [KEYS.reminders]: list });
  return list;
}

export async function getReminderById(id) {
  const list = await getReminders();
  return list.find((r) => r.id === id) || null;
}

export async function upsertReminder(reminder) {
  const list = await getReminders();
  const idx = list.findIndex((r) => r.id === reminder.id);
  const record = {
    id: reminder.id || generateId(),
    title: (reminder.title || 'Reminder').trim(),
    notes: (reminder.notes || '').trim(),
    url: (reminder.url || '').trim(),
    triggerAt: Number(reminder.triggerAt) || Date.now() + 30 * 60000,
    repeat: reminder.repeat || 'none',
    repeatInterval: Math.max(1, Number(reminder.repeatInterval) || 1),
    preReminderMinutes: Math.max(0, Number(reminder.preReminderMinutes) || 0),
    actionMode: reminder.actionMode || 'auto_open_play', // 'auto_open_play' | 'ask' | 'notify_only'
    appMode: reminder.appMode || 'auto',                 // 'auto' | 'app' | 'browser'
    thumbnailMode: reminder.thumbnailMode || 'auto',     // 'auto' | 'show' | 'hide'
    thumbnailUrl: reminder.thumbnailUrl || '',
    thumbnailData: reminder.thumbnailData || '',
    priority: reminder.priority || 'medium',
    category: reminder.category || 'Personal',
    sound: reminder.sound || 'default',
    nagMode: Boolean(reminder.nagMode),
    nagIntervalMinutes: Math.max(1, Number(reminder.nagIntervalMinutes) || 5),
    checklist: Array.isArray(reminder.checklist) ? reminder.checklist : [],
    status: reminder.status || 'active',                 // 'active' | 'paused' | 'ringing' | 'done'
    streak: Number(reminder.streak) || 0,
    completedCount: Number(reminder.completedCount) || 0,
    createdAt: reminder.createdAt || Date.now(),
    updatedAt: Date.now(),
    lastTriggeredAt: reminder.lastTriggeredAt || null
  };

  if (idx >= 0) {
    list[idx] = record;
  } else {
    list.push(record);
  }
  await saveReminders(list);
  return record;
}

export async function deleteReminder(id) {
  const list = await getReminders();
  const next = list.filter((r) => r.id !== id);
  await saveReminders(next);
  return next;
}

export async function getHistory() {
  const res = await chrome.storage.local.get(KEYS.history);
  return Array.isArray(res[KEYS.history]) ? res[KEYS.history] : [];
}

export async function addHistoryEntry(entry) {
  const list = await getHistory();
  list.unshift({
    id: generateId(),
    reminderId: entry.reminderId || null,
    title: entry.title || 'Reminder',
    url: entry.url || '',
    category: entry.category || 'Personal',
    action: entry.action || 'completed', // 'completed' | 'opened_browser' | 'opened_app' | 'missed'
    timestamp: Date.now()
  });
  await chrome.storage.local.set({ [KEYS.history]: list.slice(0, 200) });
}

export async function getTemplates() {
  const res = await chrome.storage.local.get(KEYS.templates);
  if (!Array.isArray(res[KEYS.templates])) {
    await chrome.storage.local.set({ [KEYS.templates]: DEFAULT_TEMPLATES });
    return DEFAULT_TEMPLATES;
  }
  return res[KEYS.templates];
}

export async function saveTemplates(list) {
  await chrome.storage.local.set({ [KEYS.templates]: list });
  return list;
}

export async function getMissedQueue() {
  const res = await chrome.storage.local.get(KEYS.missed);
  return Array.isArray(res[KEYS.missed]) ? res[KEYS.missed] : [];
}

export async function setMissedQueue(ids) {
  await chrome.storage.local.set({ [KEYS.missed]: [...new Set(ids)] });
}

export async function getCompanionCache() {
  const res = await chrome.storage.local.get(KEYS.companionCache);
  return res[KEYS.companionCache] || null;
}

export async function setCompanionCache(data) {
  await chrome.storage.local.set({
    [KEYS.companionCache]: {
      ...data,
      checkedAt: Date.now()
    }
  });
}

export async function markTabForAutoplay(tabId, meta) {
  const res = await chrome.storage.local.get(KEYS.autoplay);
  const map = res[KEYS.autoplay] || {};
  map[String(tabId)] = { ...meta, createdAt: Date.now() };
  await chrome.storage.local.set({ [KEYS.autoplay]: map });
}

export async function consumeTabAutoplay(tabId) {
  const res = await chrome.storage.local.get(KEYS.autoplay);
  const map = res[KEYS.autoplay] || {};
  const key = String(tabId);
  const item = map[key] || null;
  if (item) {
    delete map[key];
    await chrome.storage.local.set({ [KEYS.autoplay]: map });
  }
  return item;
}

export async function getStats() {
  const res = await chrome.storage.local.get(KEYS.stats);
  return res[KEYS.stats] || { totalCompleted: 0, totalAutoOpened: 0, totalNativeLaunched: 0 };
}

export async function bumpStat(field) {
  const stats = await getStats();
  stats[field] = (stats[field] || 0) + 1;
  await chrome.storage.local.set({ [KEYS.stats]: stats });
  return stats;
}

export async function exportAllData() {
  const [reminders, history, settings, templates, stats] = await Promise.all([
    getReminders(),
    getHistory(),
    getSettings(),
    getTemplates(),
    getStats()
  ]);
  return {
    app: 'PulseRemind',
    version: '1.0.0',
    exportedAt: new Date().toISOString(),
    reminders,
    history,
    settings,
    templates,
    stats
  };
}

export async function importAllData(payload) {
  if (!payload || payload.app !== 'PulseRemind') {
    throw new Error('Invalid PulseRemind backup file.');
  }
  const updates = {};
  if (Array.isArray(payload.reminders)) updates[KEYS.reminders] = payload.reminders;
  if (Array.isArray(payload.history)) updates[KEYS.history] = payload.history;
  if (payload.settings) updates[KEYS.settings] = mergeSettings(payload.settings);
  if (Array.isArray(payload.templates)) updates[KEYS.templates] = payload.templates;
  if (payload.stats) updates[KEYS.stats] = payload.stats;
  await chrome.storage.local.set(updates);
}

/**
 * Apply saved theme preference ('system' | 'light' | 'dark') to documentElement.
 */
export function applyTheme(theme) {
  const root = document.documentElement;
  if (theme === 'dark') {
    root.setAttribute('data-theme', 'dark');
  } else if (theme === 'light') {
    root.setAttribute('data-theme', 'light');
  } else {
    const prefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
    root.setAttribute('data-theme', prefersDark ? 'dark' : 'light');
  }
}
