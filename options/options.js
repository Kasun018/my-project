import { SUPPORTED_APPS } from '../lib/app-router.js';
import { playAlertSound } from '../lib/audio.js';
import {
  applyTheme,
  exportAllData,
  getCompanionCache,
  getSettings,
  getStats,
  importAllData,
  saveSettings
} from '../lib/storage.js';
import { escapeHtml } from '../lib/utils.js';

const $ = (id) => document.getElementById(id);
let currentSettings = null;
let companion = null;

function flashSaved() {
  const b = $('saveBadge');
  b.classList.remove('hidden');
  clearTimeout(flashSaved._t);
  flashSaved._t = setTimeout(() => b.classList.add('hidden'), 1500);
}

async function updatePatch(patch) {
  currentSettings = await saveSettings(patch);
  if (patch.theme) applyTheme(patch.theme);
  flashSaved();
}

function renderCompanionBanner() {
  const card = $('companionCard');
  const title = $('companionTitle');
  const desc = $('companionDesc');
  const badge = $('companionBadge');

  if (companion?.connected) {
    const count = Object.values(companion.installedApps || {}).filter(Boolean).length;
    card.classList.add('connected');
    title.textContent = `OS App Helper Connected (${companion.platform || 'Desktop'})`;
    desc.textContent = `Automatically detected ${count} installed app${count === 1 ? '' : 's'}. PulseRemind will only open native apps verified on your computer.`;
    badge.className = 'badge badge-low';
    badge.textContent = 'Connected';
  } else {
    card.classList.remove('connected');
    title.textContent = 'Optional OS App Helper: Not connected';
    desc.innerHTML = 'Without the helper, PulseRemind uses the checkboxes below plus a smart fallback timer. Install the optional helper from <code>companion/</code> for real OS app detection &amp; Spotify/VLC play triggering.';
    badge.className = 'badge';
    badge.textContent = 'Manual mode';
  }
}

function renderAppsGrid() {
  const grid = $('appsGrid');
  const detectedMap = companion?.connected ? companion.installedApps || {} : null;

  grid.innerHTML = SUPPORTED_APPS.map((app) => {
    const isDetected = detectedMap ? Boolean(detectedMap[app.id]) : null;
    const checked = isDetected !== null ? isDetected : Boolean(currentSettings.installedApps?.[app.id]);
    const badgeHtml =
      isDetected === true
        ? '<span class="badge badge-low">Detected</span>'
        : isDetected === false
          ? '<span class="badge">Not found</span>'
          : '';
    return `
      <div class="app-card">
        <div>
          <div class="app-name">${escapeHtml(app.name)} ${badgeHtml}</div>
          <div class="app-desc">${escapeHtml(app.description)}</div>
        </div>
        <label class="switch" title="${isDetected !== null ? 'Auto-detected by OS App Helper' : 'Mark installed on this device'}">
          <input type="checkbox" data-app-id="${escapeHtml(app.id)}" ${checked ? 'checked' : ''} ${isDetected !== null ? 'disabled' : ''} />
          <span class="switch-track"></span>
        </label>
      </div>`;
  }).join('');

  grid.querySelectorAll('[data-app-id]').forEach((cb) => {
    cb.addEventListener('change', () => {
      const id = cb.getAttribute('data-app-id');
      updatePatch({ installedApps: { [id]: cb.checked } });
    });
  });
}

async function init() {
  const [settings, stats, cachedComp] = await Promise.all([
    getSettings(),
    getStats(),
    getCompanionCache()
  ]);
  currentSettings = settings;
  companion = cachedComp;

  applyTheme(settings.theme);

  $('statCompleted').textContent = stats.totalCompleted || 0;
  $('statOpened').textContent = stats.totalAutoOpened || 0;
  $('statNative').textContent = stats.totalNativeLaunched || 0;

  $('showThumbnails').checked = settings.showThumbnails !== false;
  $('theme').value = settings.theme;
  $('preferNativeApps').checked = Boolean(settings.preferNativeApps);
  $('useCompanion').checked = settings.useCompanion !== false;
  $('defaultAction').value = settings.defaultAction;
  $('missedCatchUpMode').checked = settings.missedCatchUpMode !== false;
  $('defaultSound').value = settings.defaultSound;
  $('soundEnabled').checked = settings.soundEnabled !== false;
  $('preReminderMinutes').value = String(settings.preReminderMinutes || 0);
  $('dndEnabled').checked = Boolean(settings.dnd?.enabled);
  $('dndStart').value = settings.dnd?.start || '22:00';
  $('dndEnd').value = settings.dnd?.end || '07:00';
  $('dndAllowHigh').checked = settings.dnd?.allowHighPriority !== false;

  renderCompanionBanner();
  renderAppsGrid();
}

// Bind controls
$('showThumbnails').addEventListener('change', (e) => updatePatch({ showThumbnails: e.target.checked }));
$('theme').addEventListener('change', (e) => updatePatch({ theme: e.target.value }));
$('preferNativeApps').addEventListener('change', (e) => updatePatch({ preferNativeApps: e.target.checked }));
$('useCompanion').addEventListener('change', (e) => updatePatch({ useCompanion: e.target.checked }));
$('defaultAction').addEventListener('change', (e) => updatePatch({ defaultAction: e.target.value }));
$('missedCatchUpMode').addEventListener('change', (e) => updatePatch({ missedCatchUpMode: e.target.checked }));
$('defaultSound').addEventListener('change', (e) => updatePatch({ defaultSound: e.target.value }));
$('soundEnabled').addEventListener('change', (e) => updatePatch({ soundEnabled: e.target.checked }));
$('preReminderMinutes').addEventListener('change', (e) => updatePatch({ preReminderMinutes: Number(e.target.value) || 0 }));
$('dndEnabled').addEventListener('change', (e) => updatePatch({ dnd: { enabled: e.target.checked } }));
$('dndStart').addEventListener('change', (e) => updatePatch({ dnd: { start: e.target.value } }));
$('dndEnd').addEventListener('change', (e) => updatePatch({ dnd: { end: e.target.value } }));
$('dndAllowHigh').addEventListener('change', (e) => updatePatch({ dnd: { allowHighPriority: e.target.checked } }));

$('testSoundBtn').addEventListener('click', () => {
  playAlertSound($('defaultSound').value);
});

$('scanCompanionBtn').addEventListener('click', async () => {
  const btn = $('scanCompanionBtn');
  btn.textContent = 'Checking…';
  btn.disabled = true;
  try {
    const res = await chrome.runtime.sendMessage({ type: 'CHECK_COMPANION', force: true });
    companion = res?.status || null;
    renderCompanionBanner();
    renderAppsGrid();
  } finally {
    btn.textContent = 'Check App Helper';
    btn.disabled = false;
  }
});

$('exportBtn').addEventListener('click', async () => {
  const data = await exportAllData();
  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `pulseremind-backup-${new Date().toISOString().slice(0, 10)}.json`;
  a.click();
  URL.revokeObjectURL(url);
});

$('importFile').addEventListener('change', async (e) => {
  const file = e.target.files?.[0];
  if (!file) return;
  try {
    const text = await file.text();
    const json = JSON.parse(text);
    await importAllData(json);
    await chrome.runtime.sendMessage({ type: 'SYNC_ALARMS' });
    await init();
    flashSaved();
    alert('Backup imported successfully!');
  } catch (err) {
    alert(`Import failed: ${err.message}`);
  }
  e.target.value = '';
});

init();
