import { resolveLinkTarget } from '../lib/app-router.js';
import { playAlertSound } from '../lib/audio.js';
import {
  applyTheme,
  getMissedQueue,
  getReminderById,
  getReminders,
  getSettings
} from '../lib/storage.js';
import { getImmediateThumbnail, shouldShowThumbnail } from '../lib/thumbnails.js';
import { escapeHtml, formatRelativeTime, formatTimeShort } from '../lib/utils.js';

const params = new URLSearchParams(window.location.search);
const mode = params.get('mode') || 'ring';
const reminderId = params.get('id');

const content = document.getElementById('content');
const modeBadge = document.getElementById('modeBadge');

async function sendBg(msg) {
  return chrome.runtime.sendMessage(msg);
}

function renderHeroThumb(r, settings) {
  if (!shouldShowThumbnail(r, settings)) return '';
  const src = getImmediateThumbnail(r);
  if (!src) return '';
  return `<div class="hero-thumb"><img src="${escapeHtml(src)}" alt="" id="heroImg" /></div>`;
}

async function renderCatchUp(settings) {
  modeBadge.textContent = 'Missed Catch-Up';
  modeBadge.className = 'badge badge-high';

  const [missedIds, reminders] = await Promise.all([getMissedQueue(), getReminders()]);
  const missedSet = new Set(missedIds);
  const items = reminders
    .filter((r) => missedSet.has(r.id) || (r.status === 'active' && r.triggerAt < Date.now() - 60000))
    .sort((a, b) => a.triggerAt - b.triggerAt);

  if (!items.length) {
    content.innerHTML = `
      <h1>All caught up</h1>
      <p style="color:var(--text-secondary)">No missed reminders waiting right now.</p>
      <div class="primary-actions">
        <button class="btn btn-primary" id="closeTabBtn" type="button">Close</button>
      </div>`;
    document.getElementById('closeTabBtn').addEventListener('click', () => window.close());
    return;
  }

  content.innerHTML = `
    <h1>${items.length} missed reminder${items.length === 1 ? '' : 's'}</h1>
    <p style="margin:0 0 8px;color:var(--text-secondary)">Grouped here so reopening your browser doesn’t flood you with tabs.</p>
    <div class="catchup-list">
      ${items
        .map((r) => {
          const target = resolveLinkTarget(r.url);
          return `
            <div class="catchup-item" data-id="${escapeHtml(r.id)}">
              <div class="catchup-top">
                <div>
                  <div class="catchup-title">${escapeHtml(r.title)}</div>
                  <div style="font-size:12px;color:var(--text-muted)">${escapeHtml(formatRelativeTime(r.triggerAt))} · ${escapeHtml(formatTimeShort(r.triggerAt))}${target.appName ? ` · ${escapeHtml(target.appName)}` : ''}</div>
                </div>
                <span class="badge">${escapeHtml(r.category || 'Personal')}</span>
              </div>
              <div class="catchup-actions">
                ${r.url ? `<button class="btn btn-primary btn-sm" data-cu="open" data-id="${escapeHtml(r.id)}">▶ Open &amp; Play</button>` : ''}
                <button class="btn btn-secondary btn-sm" data-cu="snooze15" data-id="${escapeHtml(r.id)}">Snooze 15m</button>
                <button class="btn btn-secondary btn-sm" data-cu="done" data-id="${escapeHtml(r.id)}">Mark Done</button>
              </div>
            </div>`;
        })
        .join('')}
    </div>
    <div class="primary-actions">
      <button class="btn btn-secondary" id="dismissAllBtn" type="button">Dismiss All</button>
    </div>
  `;

  content.addEventListener('click', async (e) => {
    const btn = e.target.closest('[data-cu]');
    if (!btn) return;
    const id = btn.getAttribute('data-id');
    const act = btn.getAttribute('data-cu');
    if (act === 'open') {
      await sendBg({ type: 'LAUNCH_NOW', id });
      await sendBg({ type: 'DISMISS_MISSED', id });
    } else if (act === 'snooze15') {
      await sendBg({ type: 'SNOOZE_REMINDER', id, preset: '15' });
    } else if (act === 'done') {
      await sendBg({ type: 'COMPLETE_REMINDER', id });
    }
    renderCatchUp(settings);
  });

  document.getElementById('dismissAllBtn').addEventListener('click', async () => {
    await sendBg({ type: 'DISMISS_MISSED' });
    window.close();
  });
}

async function renderSingleReminder(r, settings) {
  const target = resolveLinkTarget(r.url);
  const soundId = r.sound === 'default' ? settings.defaultSound : r.sound;
  if (settings.soundEnabled && mode !== 'launch_app') {
    playAlertSound(soundId);
  }

  modeBadge.textContent =
    mode === 'launch_app'
      ? `Launching ${target.appName || 'App'}`
      : mode === 'ask'
        ? 'Action Ready'
        : r.nagMode
          ? 'Persistent Reminder'
          : 'Reminder';

  const checkHtml = r.checklist?.length
    ? `
      <div class="checklist-box">
        <h3>Checklist</h3>
        ${r.checklist
          .map(
            (c) => `
          <label class="check-row ${c.done ? 'done' : ''}">
            <input type="checkbox" data-cid="${escapeHtml(c.id)}" ${c.done ? 'checked' : ''} />
            <span>${escapeHtml(c.text)}</span>
          </label>`
          )
          .join('')}
      </div>`
    : '';

  content.innerHTML = `
    ${renderHeroThumb(r, settings)}
    <h1>${escapeHtml(r.title)}</h1>
    <div class="meta-line">
      <span>${escapeHtml(formatTimeShort(r.triggerAt))}</span>
      <span class="badge">${escapeHtml(r.category || 'Personal')}</span>
      ${target.appName ? `<span class="badge badge-accent">${escapeHtml(target.appName)}</span>` : ''}
      ${r.streak > 1 ? `<span class="badge badge-low">🔥 ${r.streak} streak</span>` : ''}
    </div>
    ${mode === 'launch_app' && target.nativeUri ? `<div id="launchStatus" class="status-banner"><span>Trying to open ${escapeHtml(target.appName)} app… Falling back to browser shortly if not installed.</span><button id="cancelFallbackBtn" class="btn btn-secondary btn-sm" type="button">Stay</button></div>` : ''}
    ${r.notes ? `<div class="notes-box">${escapeHtml(r.notes)}</div>` : ''}
    ${checkHtml}
    <div class="primary-actions">
      ${
        target.browserUrl
          ? `<button id="openBrowserBtn" class="btn btn-primary" type="button">▶ ${target.supportsAutoPlay ? 'Play in Browser' : 'Open in Browser'}</button>`
          : ''
      }
      ${
        target.nativeUri
          ? `<button id="openAppBtn" class="btn btn-secondary" type="button">↗ Open ${escapeHtml(target.appName)} App</button>`
          : ''
      }
      <button id="markDoneBtn" class="btn btn-secondary" type="button">✓ Mark Done</button>
    </div>
    <div class="snooze-row">
      <span class="snooze-label">Snooze:</span>
      <button class="btn btn-secondary btn-sm" data-snz="5">5m</button>
      <button class="btn btn-secondary btn-sm" data-snz="15">15m</button>
      <button class="btn btn-secondary btn-sm" data-snz="60">1h</button>
      <button class="btn btn-secondary btn-sm" data-snz="tomorrow9">Tomorrow 9am</button>
    </div>
  `;

  const heroImg = document.getElementById('heroImg');
  if (heroImg) {
    heroImg.addEventListener('error', () => heroImg.parentElement.remove());
  }

  // Checklist interaction
  content.querySelectorAll('[data-cid]').forEach((cb) => {
    cb.addEventListener('change', async () => {
      const cid = cb.getAttribute('data-cid');
      cb.closest('.check-row').classList.toggle('done', cb.checked);
      r.checklist = (r.checklist || []).map((c) => (c.id === cid ? { ...c, done: cb.checked } : c));
      await sendBg({ type: 'UPSERT_REMINDER', reminder: r });
    });
  });

  const openBrowserBtn = document.getElementById('openBrowserBtn');
  if (openBrowserBtn) {
    openBrowserBtn.addEventListener('click', async () => {
      await sendBg({ type: 'OPEN_BROWSER_DIRECT', id: r.id, url: target.browserUrl });
      await sendBg({ type: 'COMPLETE_REMINDER', id: r.id });
    });
  }

  const openAppBtn = document.getElementById('openAppBtn');
  if (openAppBtn) {
    openAppBtn.addEventListener('click', () => {
      window.location.href = target.nativeUri;
    });
  }

  document.getElementById('markDoneBtn').addEventListener('click', async () => {
    await sendBg({ type: 'COMPLETE_REMINDER', id: r.id });
    window.close();
  });

  content.querySelectorAll('[data-snz]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      await sendBg({ type: 'SNOOZE_REMINDER', id: r.id, preset: btn.getAttribute('data-snz') });
      window.close();
    });
  });

  // Smart native app launch with blur/visibility fallback to browser autoplay
  if (mode === 'launch_app' && target.nativeUri) {
    let appOpened = false;
    let cancelled = false;
    const statusEl = document.getElementById('launchStatus');
    const cancelBtn = document.getElementById('cancelFallbackBtn');

    if (cancelBtn) {
      cancelBtn.addEventListener('click', () => {
        cancelled = true;
        if (statusEl) statusEl.textContent = 'Automatic fallback paused. Choose an option below.';
      });
    }

    const markOpened = () => {
      appOpened = true;
      if (statusEl) {
        statusEl.textContent = `Opened in ${target.appName}. You can close this tab or check off steps below.`;
      }
    };

    window.addEventListener('blur', markOpened, { once: true });
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) markOpened();
    });

    // Fire protocol URI via hidden iframe so we don't replace this fallback tab
    setTimeout(() => {
      if (cancelled) return;
      const iframe = document.createElement('iframe');
      iframe.style.display = 'none';
      iframe.src = target.nativeUri;
      document.body.appendChild(iframe);
      setTimeout(() => iframe.remove(), 1200);
    }, 200);

    // If browser didn't lose focus within 2.1s, app is likely missing -> auto-open & play in browser!
    setTimeout(async () => {
      if (appOpened || cancelled) return;
      if (statusEl) {
        statusEl.textContent = `${target.appName} app did not respond — opening & playing in browser instead…`;
      }
      await sendBg({ type: 'OPEN_BROWSER_DIRECT', id: r.id, url: target.browserUrl });
    }, 2100);
  }
}

async function init() {
  const settings = await getSettings();
  applyTheme(settings.theme);

  if (mode === 'catchup' || !reminderId) {
    await renderCatchUp(settings);
    return;
  }
  const r = await getReminderById(reminderId);
  if (!r) {
    content.innerHTML = `<h1>Reminder removed</h1><p style="color:var(--text-secondary)">This reminder was already completed or deleted.</p>`;
    return;
  }
  await renderSingleReminder(r, settings);
}

init();
