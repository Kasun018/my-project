import { resolveLinkTarget } from '../lib/app-router.js';
import { playAlertSound } from '../lib/audio.js';
import {
  applyTheme,
  getCompanionCache,
  getHistory,
  getMissedQueue,
  getReminders,
  getSettings,
  getTemplates,
  saveSettings,
  saveTemplates
} from '../lib/storage.js';
import {
  compressImageFile,
  fetchRichThumbnail,
  getFaviconUrl,
  getImmediateThumbnail,
  shouldShowThumbnail
} from '../lib/thumbnails.js';
import {
  escapeHtml,
  formatDateTimeInput,
  formatRelativeTime,
  formatRepeat,
  formatTimeShort,
  generateId,
  isInQuietHours,
  isToday,
  parseQuickAdd
} from '../lib/utils.js';

let state = {
  reminders: [],
  templates: [],
  history: [],
  missed: [],
  settings: null,
  companion: null,
  activeTab: 'upcoming',
  search: '',
  expandedChecklists: new Set(),
  editorChecklist: [],
  editorThumbData: ''
};

const $ = (id) => document.getElementById(id);

function showToast(msg, ms = 2200) {
  const el = $('toast');
  el.textContent = msg;
  el.classList.remove('hidden');
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => el.classList.add('hidden'), ms);
}

async function sendBg(message) {
  return chrome.runtime.sendMessage(message);
}

async function getActiveTabInfo() {
  try {
    const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
    if (tab && /^https?:/i.test(tab.url || '')) {
      return { url: tab.url, title: tab.title || '' };
    }
  } catch {
    // ignore
  }
  return null;
}

async function loadAll() {
  const [settings, reminders, templates, history, missed, companion] = await Promise.all([
    getSettings(),
    getReminders(),
    getTemplates(),
    getHistory(),
    getMissedQueue(),
    getCompanionCache()
  ]);
  state.settings = settings;
  state.reminders = reminders;
  state.templates = templates;
  state.history = history;
  state.missed = missed;
  state.companion = companion;

  applyTheme(settings.theme);
  updateHeaderState();
  populateCategories();
  render();
}

function updateHeaderState() {
  const thumbBtn = $('thumbToggleBtn');
  thumbBtn.classList.toggle('active', Boolean(state.settings.showThumbnails));
  thumbBtn.title = state.settings.showThumbnails ? 'Thumbnails: Shown (click to hide)' : 'Thumbnails: Hidden (click to show)';

  const dndActive = isInQuietHours(new Date(), state.settings.dnd);
  const compConnected = Boolean(state.companion?.connected);
  const parts = [];
  if (dndActive) parts.push('Quiet Hours on');
  if (compConnected) {
    const count = Object.values(state.companion.installedApps || {}).filter(Boolean).length;
    parts.push(`App Helper: ${count} apps`);
  } else if (state.settings.preferNativeApps) {
    const manual = Object.values(state.settings.installedApps || {}).filter(Boolean).length;
    if (manual > 0) parts.push(`${manual} app${manual === 1 ? '' : 's'} enabled`);
  }
  $('statusLine').textContent = parts.length ? parts.join(' • ') : 'Auto-open & play ready';

  const banner = $('missedBanner');
  if (state.missed.length > 0) {
    banner.classList.remove('hidden');
    $('missedText').textContent = `${state.missed.length} missed reminder${state.missed.length === 1 ? '' : 's'} waiting`;
  } else {
    banner.classList.add('hidden');
  }
}

function populateCategories() {
  const sel = $('editCategory');
  const cats = state.settings?.categories || ['Personal', 'Work', 'Music', 'Health', 'Study', 'Bills'];
  sel.innerHTML = cats.map((c) => `<option value="${escapeHtml(c)}">${escapeHtml(c)}</option>`).join('');
}

function renderThumbHtml(r) {
  if (!shouldShowThumbnail(r, state.settings)) return '';
  const target = resolveLinkTarget(r.url);
  const immediate = getImmediateThumbnail(r);
  const badgeIcon =
    target.platform === 'spotify'
      ? '♪'
      : target.platform === 'youtube' || target.platform === 'youtube_music'
        ? '▶'
        : target.isMedia
          ? '▶'
          : '';

  if (immediate) {
    return `
      <div class="card-thumb">
        <img src="${escapeHtml(immediate)}" alt="" loading="lazy" data-fallback-letter="${escapeHtml((r.title || 'R')[0].toUpperCase())}" />
        ${badgeIcon ? `<span class="thumb-badge">${badgeIcon}</span>` : ''}
      </div>
    `;
  }

  if (r.url) {
    const fav = getFaviconUrl(r.url, 64);
    return `
      <div class="card-thumb">
        <img class="favicon" src="${escapeHtml(fav)}" alt="" loading="lazy" data-fallback-letter="${escapeHtml((r.title || 'L')[0].toUpperCase())}" />
        ${badgeIcon ? `<span class="thumb-badge">${badgeIcon}</span>` : ''}
      </div>
    `;
  }

  return '';
}

function getActionBadge(r) {
  const target = resolveLinkTarget(r.url);
  if (!target.browserUrl) {
    return `<span class="badge">Notify only</span>`;
  }
  const hasApp = Boolean(
    target.appId &&
      ((state.companion?.connected && state.companion.installedApps?.[target.appId]) ||
        (!state.companion?.connected && state.settings?.installedApps?.[target.appId]))
  );
  const useApp = r.appMode === 'app' || (r.appMode !== 'browser' && state.settings?.preferNativeApps && hasApp);
  const cls =
    target.platform === 'spotify'
      ? 'badge badge-spotify'
      : target.platform === 'youtube' || target.platform === 'youtube_music'
        ? 'badge badge-youtube'
        : 'badge badge-accent';

  if (r.actionMode === 'notify_only') {
    return `<span class="badge">Notify · ${escapeHtml(target.appName || target.domain)}</span>`;
  }
  if (useApp && target.appName) {
    return `<span class="${cls}">↗ ${escapeHtml(target.appName)} app</span>`;
  }
  if (target.supportsAutoPlay) {
    return `<span class="${cls}">▶ Play · ${escapeHtml(target.appName || target.domain)}</span>`;
  }
  return `<span class="badge badge-accent">↗ ${escapeHtml(target.domain)}</span>`;
}

function renderReminderCard(r) {
  const now = Date.now();
  const overdue = r.status === 'ringing' || (r.status === 'active' && r.triggerAt < now);
  const rel = formatRelativeTime(r.triggerAt, now);
  const clock = formatTimeShort(r.triggerAt);
  const repLabel = formatRepeat(r.repeat, r.repeatInterval);
  const thumbHtml = renderThumbHtml(r);
  const checkTotal = r.checklist?.length || 0;
  const checkDone = (r.checklist || []).filter((c) => c.done).length;
  const checkPct = checkTotal ? Math.round((checkDone / checkTotal) * 100) : 0;
  const expanded = state.expandedChecklists.has(r.id);

  const checklistHtml = checkTotal
    ? `
      <div class="check-progress">
        <div class="check-bar-row" data-toggle-check="${escapeHtml(r.id)}">
          <span>${expanded ? '▾' : '▸'} ${checkDone}/${checkTotal} steps</span>
          <div class="progress-track"><div class="progress-fill" style="width:${checkPct}%"></div></div>
        </div>
        ${
          expanded
            ? `<div class="inline-checklist">
                ${r.checklist
                  .map(
                    (c) => `
                  <label class="check-item ${c.done ? 'done' : ''}">
                    <input type="checkbox" data-check-rid="${escapeHtml(r.id)}" data-check-id="${escapeHtml(c.id)}" ${c.done ? 'checked' : ''} />
                    <span>${escapeHtml(c.text)}</span>
                  </label>`
                  )
                  .join('')}
              </div>`
            : ''
        }
      </div>
    `
    : '';

  return `
    <article class="card ${overdue ? 'overdue' : ''}" data-id="${escapeHtml(r.id)}">
      <div class="card-main">
        ${thumbHtml}
        <div class="card-body">
          <div class="card-top">
            <h3 class="card-title">${escapeHtml(r.title)}</h3>
            <span class="priority-dot ${escapeHtml(r.priority)}" title="Priority: ${escapeHtml(r.priority)}"></span>
          </div>
          <div class="card-meta">
            <span class="time-pill ${overdue ? 'overdue' : ''}">${escapeHtml(rel)} · ${escapeHtml(clock)}</span>
            ${getActionBadge(r)}
            ${repLabel ? `<span class="badge">↻ ${escapeHtml(repLabel)}</span>` : ''}
            ${r.nagMode ? `<span class="badge badge-high">Nag</span>` : ''}
            ${r.streak > 1 ? `<span class="badge badge-low">🔥 ${r.streak}</span>` : ''}
          </div>
          ${r.notes ? `<p class="card-notes">${escapeHtml(r.notes)}</p>` : ''}
          ${checklistHtml}
        </div>
      </div>
      <div class="card-actions">
        <div class="action-group">
          ${
            r.url
              ? `<button class="act-btn primary" data-act="open" data-id="${escapeHtml(r.id)}" title="Open & play now">▶ Play</button>`
              : ''
          }
          <button class="act-btn success" data-act="done" data-id="${escapeHtml(r.id)}" title="Mark complete">✓ Done</button>
          <button class="act-btn" data-act="snooze" data-id="${escapeHtml(r.id)}" title="Snooze 10 minutes">+10m</button>
        </div>
        <div class="action-group">
          <button class="act-btn" data-act="test" data-id="${escapeHtml(r.id)}" title="Test alarm now">Test</button>
          <button class="act-btn" data-act="edit" data-id="${escapeHtml(r.id)}" title="Edit">Edit</button>
          <button class="act-btn danger" data-act="delete" data-id="${escapeHtml(r.id)}" title="Delete">✕</button>
        </div>
      </div>
    </article>
  `;
}

function render() {
  const container = $('listContainer');
  const q = state.search.trim().toLowerCase();
  $('searchWrap').classList.toggle('hidden', state.activeTab === 'history' || state.activeTab === 'templates');

  if (state.activeTab === 'templates') {
    if (!state.templates.length) {
      container.innerHTML = `<div class="empty-state"><h3>No templates yet</h3><p>Create a reminder and click "Save Template" to reuse it anytime.</p></div>`;
      return;
    }
    container.innerHTML = state.templates
      .map(
        (t) => `
        <article class="card">
          <div class="card-top">
            <h3 class="card-title">${escapeHtml(t.title)}</h3>
            <span class="badge">${escapeHtml(t.category || 'Personal')}</span>
          </div>
          ${t.notes ? `<p class="card-notes">${escapeHtml(t.notes)}</p>` : ''}
          <div class="card-actions">
            <span class="muted-small">${t.checklist?.length || 0} steps${t.repeat && t.repeat !== 'none' ? ` · ${escapeHtml(formatRepeat(t.repeat, t.repeatInterval))}` : ''}</span>
            <div class="action-group">
              <button class="act-btn primary" data-tpl-use="${escapeHtml(t.id)}">Use Template</button>
              <button class="act-btn danger" data-tpl-del="${escapeHtml(t.id)}">✕</button>
            </div>
          </div>
        </article>`
      )
      .join('');
    return;
  }

  if (state.activeTab === 'history') {
    if (!state.history.length) {
      container.innerHTML = `<div class="empty-state"><h3>No history yet</h3><p>Completed reminders and auto-opened sessions will appear here.</p></div>`;
      return;
    }
    const labelMap = {
      completed: 'Completed',
      opened_browser: 'Opened in browser',
      opened_app: 'Opened in app',
      missed: 'Missed'
    };
    container.innerHTML = state.history
      .map(
        (h) => `
        <div class="history-row">
          <div>
            <div class="history-title">${escapeHtml(h.title)}</div>
            <div class="history-sub">${escapeHtml(labelMap[h.action] || h.action)} · ${escapeHtml(formatRelativeTime(h.timestamp))}</div>
          </div>
          <span class="badge">${escapeHtml(h.category || 'General')}</span>
        </div>`
      )
      .join('');
    return;
  }

  const now = Date.now();
  let items = state.reminders.filter((r) => r.status !== 'done');
  if (state.activeTab === 'today') {
    items = items.filter((r) => r.status === 'ringing' || r.triggerAt <= now || isToday(r.triggerAt, now));
  }
  if (q) {
    items = items.filter((r) =>
      `${r.title} ${r.notes} ${r.category} ${r.url}`.toLowerCase().includes(q)
    );
  }
  items.sort((a, b) => a.triggerAt - b.triggerAt);

  if (!items.length) {
    container.innerHTML = `
      <div class="empty-state">
        <h3>${state.activeTab === 'today' ? 'Nothing left for today' : 'No active reminders'}</h3>
        <p>Add a reminder with optional YouTube/Spotify autoplay, notes, or checklist steps.</p>
        <button id="emptyNewBtn" class="btn btn-primary btn-sm" type="button">+ Create Reminder</button>
      </div>`;
    const eb = $('emptyNewBtn');
    if (eb) eb.addEventListener('click', () => openEditor());
    return;
  }

  container.innerHTML = items.map(renderReminderCard).join('');

  // Graceful image fallback (never show broken icon)
  container.querySelectorAll('img[data-fallback-letter]').forEach((img) => {
    img.addEventListener('error', () => {
      const letter = img.getAttribute('data-fallback-letter') || 'R';
      const span = document.createElement('span');
      span.className = 'monogram';
      span.textContent = letter;
      img.replaceWith(span);
    });
  });
}

/* -------------------------------------------------------------------------- */
/* Editor Modal Logic                                                         */
/* -------------------------------------------------------------------------- */

function updateDetectedAppPill(urlVal) {
  const pill = $('detectedAppPill');
  const target = resolveLinkTarget(urlVal);
  if (!target.browserUrl) {
    pill.classList.add('hidden');
    return;
  }
  pill.classList.remove('hidden', 'spotify', 'youtube');
  if (target.platform === 'spotify') {
    pill.classList.add('spotify');
    const inst = state.companion?.connected
      ? Boolean(state.companion.installedApps?.spotify)
      : Boolean(state.settings?.installedApps?.spotify);
    pill.textContent = inst
      ? 'Spotify detected — will open & play in Spotify app (browser fallback)'
      : 'Spotify detected — will auto-open & play in Spotify Web (enable app in Settings if installed)';
  } else if (target.platform === 'youtube' || target.platform === 'youtube_music') {
    pill.classList.add('youtube');
    pill.textContent = `${target.appName} detected — auto-play enabled with thumbnail`;
  } else if (target.appName) {
    pill.textContent = `${target.appName} link detected — opens native app only if installed`;
  } else if (target.supportsAutoPlay) {
    pill.textContent = `Media link detected (${target.domain}) — auto-play enabled`;
  } else {
    pill.textContent = `Website link (${target.domain}) — opens in browser tab`;
  }
}

function updateThumbPreview() {
  const box = $('thumbPreviewBox');
  const img = $('thumbPreviewImg');
  const mock = {
    url: $('editUrl').value.trim(),
    thumbnailUrl: $('editThumbUrl').value.trim(),
    thumbnailData: state.editorThumbData
  };
  const src = getImmediateThumbnail(mock);
  if (src) {
    img.src = src;
    box.classList.remove('hidden');
  } else {
    box.classList.add('hidden');
  }
}

function renderEditorChecklist() {
  const list = $('checklistEditorList');
  $('checklistCountLabel').textContent = `${state.editorChecklist.length} item${state.editorChecklist.length === 1 ? '' : 's'}`;
  list.innerHTML = state.editorChecklist
    .map(
      (item, idx) => `
      <div class="checklist-editor-item">
        <input type="checkbox" data-ed-chk="${idx}" ${item.done ? 'checked' : ''} />
        <span>${escapeHtml(item.text)}</span>
        <button type="button" class="act-btn danger" data-ed-rm="${idx}">✕</button>
      </div>`
    )
    .join('');
}

function toggleRepeatInterval() {
  const rep = $('editRepeat').value;
  $('intervalField').classList.toggle('hidden', rep === 'none' || rep === 'weekdays');
}

function openEditor(reminder = null, prefill = {}) {
  const isEdit = Boolean(reminder?.id);
  $('editorTitle').textContent = isEdit ? 'Edit Reminder' : 'New Reminder';
  $('editId').value = reminder?.id || '';
  $('editTitle').value = reminder?.title ?? prefill.title ?? '';
  $('editWhen').value = formatDateTimeInput(reminder?.triggerAt ?? prefill.triggerAt ?? Date.now() + 30 * 60000);
  $('editPriority').value = reminder?.priority ?? prefill.priority ?? 'medium';
  $('editUrl').value = reminder?.url ?? prefill.url ?? '';
  $('editActionMode').value = reminder?.actionMode ?? prefill.actionMode ?? state.settings.defaultAction ?? 'auto_open_play';
  $('editAppMode').value = reminder?.appMode ?? prefill.appMode ?? 'auto';
  $('editThumbMode').value = reminder?.thumbnailMode ?? 'auto';
  $('editThumbUrl').value = reminder?.thumbnailUrl ?? '';
  state.editorThumbData = reminder?.thumbnailData || '';
  $('editRepeat').value = reminder?.repeat ?? prefill.repeat ?? 'none';
  $('editInterval').value = reminder?.repeatInterval ?? prefill.repeatInterval ?? 1;
  $('editCategory').value = reminder?.category ?? prefill.category ?? (state.settings.categories?.[0] || 'Personal');
  $('editPreMin').value = String(reminder?.preReminderMinutes ?? state.settings.preReminderMinutes ?? 0);
  $('editSound').value = reminder?.sound ?? 'default';
  $('editNag').checked = Boolean(reminder?.nagMode);
  $('editNagInterval').value = reminder?.nagIntervalMinutes ?? 5;
  $('editNagInterval').classList.toggle('hidden', !$('editNag').checked);
  $('editNotes').value = reminder?.notes ?? prefill.notes ?? '';
  state.editorChecklist = (reminder?.checklist ?? prefill.checklist ?? []).map((c) => ({ ...c }));

  toggleRepeatInterval();
  renderEditorChecklist();
  updateDetectedAppPill($('editUrl').value);
  updateThumbPreview();

  $('editorModal').classList.remove('hidden');
  setTimeout(() => $('editTitle').focus(), 40);
}

function closeEditor() {
  $('editorModal').classList.add('hidden');
}

/* -------------------------------------------------------------------------- */
/* Event Wiring                                                               */
/* -------------------------------------------------------------------------- */

$('thumbToggleBtn').addEventListener('click', async () => {
  const next = !state.settings.showThumbnails;
  state.settings = await saveSettings({ showThumbnails: next });
  updateHeaderState();
  render();
  showToast(next ? 'Thumbnails shown' : 'Thumbnails hidden');
});

$('themeToggleBtn').addEventListener('click', async () => {
  const currentAttr = document.documentElement.getAttribute('data-theme');
  const next = currentAttr === 'dark' ? 'light' : 'dark';
  state.settings = await saveSettings({ theme: next });
  applyTheme(next);
});

$('settingsBtn').addEventListener('click', () => {
  chrome.runtime.openOptionsPage();
});

$('newReminderBtn').addEventListener('click', () => openEditor());
$('closeEditorBtn').addEventListener('click', closeEditor);
$('cancelEditorBtn').addEventListener('click', closeEditor);

$('reviewMissedBtn').addEventListener('click', () => {
  chrome.tabs.create({ url: chrome.runtime.getURL('alarm/alarm.html?mode=catchup') });
});

// Quick-add natural language preview
$('quickAddInput').addEventListener('input', (e) => {
  const val = e.target.value.trim();
  const prev = $('quickPreview');
  if (!val) {
    prev.classList.add('hidden');
    return;
  }
  const parsed = parseQuickAdd(val);
  if (!parsed) {
    prev.classList.add('hidden');
    return;
  }
  const target = resolveLinkTarget(parsed.url);
  const parts = [
    `${parsed.title}`,
    `${formatRelativeTime(parsed.triggerAt)} (${formatTimeShort(parsed.triggerAt)})`
  ];
  if (parsed.repeat !== 'none') parts.push(formatRepeat(parsed.repeat, parsed.repeatInterval));
  if (target.appName) parts.push(target.appName);
  else if (target.domain) parts.push(target.domain);
  prev.textContent = `Will create: ${parts.join(' · ')}`;
  prev.classList.remove('hidden');
});

$('quickAddForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const input = $('quickAddInput');
  const parsed = parseQuickAdd(input.value);
  if (!parsed) return;

  let thumbUrl = '';
  if (parsed.url) {
    const immediate = getImmediateThumbnail({ url: parsed.url });
    if (!immediate) {
      thumbUrl = await fetchRichThumbnail(parsed.url);
    }
  }

  await sendBg({
    type: 'UPSERT_REMINDER',
    reminder: {
      id: generateId(),
      ...parsed,
      actionMode: parsed.url ? state.settings.defaultAction : 'notify_only',
      appMode: 'auto',
      thumbnailUrl: thumbUrl,
      category: parsed.url && resolveLinkTarget(parsed.url).isMedia ? 'Music' : 'Personal'
    }
  });

  input.value = '';
  $('quickPreview').classList.add('hidden');
  state.reminders = await getReminders();
  render();
  showToast('Reminder scheduled');
});

// Quick countdown chips
document.querySelectorAll('[data-preset]').forEach((btn) => {
  btn.addEventListener('click', () => {
    const preset = btn.getAttribute('data-preset');
    const mins = parseInt(preset, 10) || 15;
    openEditor(null, {
      title: preset === '25m' ? 'Focus session' : `${mins}-minute timer`,
      triggerAt: Date.now() + mins * 60000,
      category: preset === '25m' ? 'Work' : 'Personal'
    });
  });
});

$('useCurrentTabBtn').addEventListener('click', async () => {
  const tab = await getActiveTabInfo();
  if (!tab) {
    showToast('No web page open in current tab');
    return;
  }
  openEditor(null, {
    title: tab.title.slice(0, 80) || 'Open tab',
    url: tab.url,
    actionMode: 'auto_open_play',
    triggerAt: Date.now() + 30 * 60000
  });
});

$('fillCurrentTabBtn').addEventListener('click', async () => {
  const tab = await getActiveTabInfo();
  if (!tab) {
    showToast('No web page in active tab');
    return;
  }
  $('editUrl').value = tab.url;
  if (!$('editTitle').value.trim()) $('editTitle').value = tab.title.slice(0, 80);
  updateDetectedAppPill(tab.url);
  updateThumbPreview();
  if (!getImmediateThumbnail({ url: tab.url })) {
    const rich = await fetchRichThumbnail(tab.url);
    if (rich) {
      $('editThumbUrl').value = rich;
      updateThumbPreview();
    }
  }
});

// Tabs & Search
document.querySelectorAll('.tab').forEach((tab) => {
  tab.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach((t) => t.classList.remove('active'));
    tab.classList.add('active');
    state.activeTab = tab.getAttribute('data-tab');
    render();
  });
});

$('searchInput').addEventListener('input', (e) => {
  state.search = e.target.value;
  render();
});

// List actions delegation
$('listContainer').addEventListener('click', async (e) => {
  const toggleCheck = e.target.closest('[data-toggle-check]');
  if (toggleCheck) {
    const rid = toggleCheck.getAttribute('data-toggle-check');
    if (state.expandedChecklists.has(rid)) state.expandedChecklists.delete(rid);
    else state.expandedChecklists.add(rid);
    render();
    return;
  }

  const useTpl = e.target.closest('[data-tpl-use]');
  if (useTpl) {
    const tpl = state.templates.find((t) => t.id === useTpl.getAttribute('data-tpl-use'));
    if (tpl) openEditor(null, { ...tpl, triggerAt: Date.now() + 30 * 60000 });
    return;
  }

  const delTpl = e.target.closest('[data-tpl-del]');
  if (delTpl) {
    const tid = delTpl.getAttribute('data-tpl-del');
    state.templates = state.templates.filter((t) => t.id !== tid);
    await saveTemplates(state.templates);
    render();
    showToast('Template removed');
    return;
  }

  const btn = e.target.closest('[data-act]');
  if (!btn) return;
  const act = btn.getAttribute('data-act');
  const id = btn.getAttribute('data-id');
  const r = state.reminders.find((x) => x.id === id);
  if (!r) return;

  if (act === 'open') {
    const res = await sendBg({ type: 'LAUNCH_NOW', id });
    if (res?.mode === 'native_companion') showToast(`Playing in ${res.appName} app`);
    else showToast('Opening in browser…');
  } else if (act === 'done') {
    await sendBg({ type: 'COMPLETE_REMINDER', id });
    state.reminders = await getReminders();
    state.history = await getHistory();
    state.missed = await getMissedQueue();
    updateHeaderState();
    render();
    showToast('Marked done');
  } else if (act === 'snooze') {
    await sendBg({ type: 'SNOOZE_REMINDER', id, preset: '10' });
    state.reminders = await getReminders();
    state.missed = await getMissedQueue();
    updateHeaderState();
    render();
    showToast('Snoozed 10 min');
  } else if (act === 'test') {
    await sendBg({ type: 'TEST_TRIGGER', id });
    showToast('Triggered test reminder');
  } else if (act === 'edit') {
    openEditor(r);
  } else if (act === 'delete') {
    await sendBg({ type: 'DELETE_REMINDER', id });
    state.reminders = await getReminders();
    state.missed = await getMissedQueue();
    updateHeaderState();
    render();
    showToast('Reminder deleted');
  }
});

// Inline checklist checkbox toggle
$('listContainer').addEventListener('change', async (e) => {
  const cb = e.target.closest('[data-check-rid]');
  if (!cb) return;
  const rid = cb.getAttribute('data-check-rid');
  const cid = cb.getAttribute('data-check-id');
  const r = state.reminders.find((x) => x.id === rid);
  if (!r) return;
  const nextList = (r.checklist || []).map((c) => (c.id === cid ? { ...c, done: cb.checked } : c));
  await sendBg({ type: 'UPSERT_REMINDER', reminder: { ...r, checklist: nextList } });
  state.reminders = await getReminders();
  render();
});

// Editor bindings
document.querySelectorAll('[data-offset]').forEach((btn) => {
  btn.addEventListener('click', () => {
    const val = btn.getAttribute('data-offset');
    let ms;
    if (val === 'tomorrow9') {
      const d = new Date();
      d.setDate(d.getDate() + 1);
      d.setHours(9, 0, 0, 0);
      ms = d.getTime();
    } else {
      ms = Date.now() + Number(val) * 60000;
    }
    $('editWhen').value = formatDateTimeInput(ms);
  });
});

let urlFetchTimer;
$('editUrl').addEventListener('input', (e) => {
  const val = e.target.value;
  updateDetectedAppPill(val);
  updateThumbPreview();
  clearTimeout(urlFetchTimer);
  urlFetchTimer = setTimeout(async () => {
    if (!$('editThumbUrl').value.trim() && !state.editorThumbData && !getImmediateThumbnail({ url: val })) {
      const rich = await fetchRichThumbnail(val);
      if (rich && $('editUrl').value === val) {
        $('editThumbUrl').value = rich;
        updateThumbPreview();
      }
    }
  }, 500);
});

$('editThumbUrl').addEventListener('input', updateThumbPreview);
$('editThumbFile').addEventListener('change', async (e) => {
  const file = e.target.files?.[0];
  if (!file) return;
  try {
    state.editorThumbData = await compressImageFile(file);
    updateThumbPreview();
    showToast('Custom image attached');
  } catch (err) {
    showToast(err.message || 'Image upload failed');
  }
  e.target.value = '';
});

$('clearThumbBtn').addEventListener('click', () => {
  state.editorThumbData = '';
  $('editThumbUrl').value = '';
  updateThumbPreview();
});

$('editRepeat').addEventListener('change', toggleRepeatInterval);
$('editNag').addEventListener('change', () => {
  $('editNagInterval').classList.toggle('hidden', !$('editNag').checked);
});
$('previewSoundBtn').addEventListener('click', () => {
  const s = $('editSound').value;
  playAlertSound(s === 'default' ? state.settings.defaultSound : s);
});

// Checklist builder inside editor
function addEditorChecklistItem() {
  const input = $('newCheckItemInput');
  const text = input.value.trim();
  if (!text) return;
  state.editorChecklist.push({ id: generateId(), text, done: false });
  input.value = '';
  renderEditorChecklist();
}

$('addCheckItemBtn').addEventListener('click', addEditorChecklistItem);
$('newCheckItemInput').addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    e.preventDefault();
    addEditorChecklistItem();
  }
});

$('checklistEditorList').addEventListener('click', (e) => {
  const rm = e.target.closest('[data-ed-rm]');
  if (rm) {
    state.editorChecklist.splice(Number(rm.getAttribute('data-ed-rm')), 1);
    renderEditorChecklist();
  }
});
$('checklistEditorList').addEventListener('change', (e) => {
  const chk = e.target.closest('[data-ed-chk]');
  if (chk) {
    state.editorChecklist[Number(chk.getAttribute('data-ed-chk'))].done = chk.checked;
  }
});

$('saveAsTemplateBtn').addEventListener('click', async () => {
  const title = $('editTitle').value.trim();
  if (!title) {
    showToast('Enter a title first');
    return;
  }
  state.templates.unshift({
    id: generateId(),
    title,
    url: $('editUrl').value.trim(),
    category: $('editCategory').value,
    priority: $('editPriority').value,
    actionMode: $('editActionMode').value,
    appMode: $('editAppMode').value,
    repeat: $('editRepeat').value,
    repeatInterval: Number($('editInterval').value) || 1,
    notes: $('editNotes').value.trim(),
    checklist: state.editorChecklist.map((c) => ({ ...c, done: false }))
  });
  await saveTemplates(state.templates);
  showToast('Saved as template');
});

$('editorForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const id = $('editId').value || generateId();
  const existing = state.reminders.find((r) => r.id === id);
  const whenMs = new Date($('editWhen').value).getTime();
  if (!Number.isFinite(whenMs)) {
    showToast('Pick a valid date & time');
    return;
  }

  let thumbUrl = $('editThumbUrl').value.trim();
  const urlVal = $('editUrl').value.trim();
  if (!thumbUrl && !state.editorThumbData && urlVal && !getImmediateThumbnail({ url: urlVal })) {
    thumbUrl = await fetchRichThumbnail(urlVal);
  }

  const reminder = {
    ...(existing || {}),
    id,
    title: $('editTitle').value.trim(),
    triggerAt: whenMs,
    priority: $('editPriority').value,
    url: urlVal,
    actionMode: $('editActionMode').value,
    appMode: $('editAppMode').value,
    thumbnailMode: $('editThumbMode').value,
    thumbnailUrl: thumbUrl,
    thumbnailData: state.editorThumbData,
    repeat: $('editRepeat').value,
    repeatInterval: Math.max(1, Number($('editInterval').value) || 1),
    category: $('editCategory').value,
    preReminderMinutes: Number($('editPreMin').value) || 0,
    sound: $('editSound').value,
    nagMode: $('editNag').checked,
    nagIntervalMinutes: Math.max(1, Number($('editNagInterval').value) || 5),
    notes: $('editNotes').value.trim(),
    checklist: state.editorChecklist,
    status: 'active'
  };

  await sendBg({ type: 'UPSERT_REMINDER', reminder });
  state.reminders = await getReminders();
  closeEditor();
  render();
  showToast(existing ? 'Reminder updated' : 'Reminder created');
});

loadAll();
