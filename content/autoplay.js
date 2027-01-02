/**
 * PulseRemind One-Shot Media Auto-Play Content Script
 * Injected ONLY into tabs explicitly opened by a PulseRemind reminder.
 * Never runs on normal browsing tabs.
 */
(() => {
  if (window.__pulseRemindAutoplayActive) return;
  window.__pulseRemindAutoplayActive = true;

  const host = window.location.hostname.replace(/^www\./i, '').toLowerCase();
  const MAX_WAIT_MS = 15000;
  const startedAt = Date.now();
  let handled = false;
  let toastEl = null;

  function showActionPill(label, onClick) {
    if (toastEl) {
      toastEl.remove();
      toastEl = null;
    }
    const pill = document.createElement('button');
    pill.type = 'button';
    pill.textContent = label;
    pill.setAttribute('aria-label', label);
    Object.assign(pill.style, {
      position: 'fixed',
      bottom: '24px',
      right: '24px',
      zIndex: '2147483647',
      display: 'inline-flex',
      alignItems: 'center',
      gap: '8px',
      padding: '11px 18px',
      borderRadius: '999px',
      border: '1px solid rgba(255,255,255,0.2)',
      background: 'rgba(11, 98, 128, 0.96)',
      color: '#ffffff',
      fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
      fontSize: '13.5px',
      fontWeight: '600',
      boxShadow: '0 10px 28px rgba(0,0,0,0.32)',
      cursor: 'pointer',
      backdropFilter: 'blur(8px)',
      transition: 'transform 150ms ease, opacity 180ms ease'
    });
    pill.addEventListener('mouseenter', () => {
      pill.style.transform = 'scale(1.03)';
    });
    pill.addEventListener('mouseleave', () => {
      pill.style.transform = 'scale(1)';
    });
    pill.addEventListener('click', () => {
      try {
        onClick();
      } finally {
        pill.remove();
        toastEl = null;
      }
    });
    (document.body || document.documentElement).appendChild(pill);
    toastEl = pill;

    // Auto-dismiss after 20 seconds so it never clutters the page
    setTimeout(() => {
      if (toastEl === pill) {
        pill.style.opacity = '0';
        setTimeout(() => pill.remove(), 220);
        toastEl = null;
      }
    }, 20000);
  }

  function tryPlayMediaElement(media, fallbackPlayBtnSelector = null) {
    if (!media) return false;
    // Already playing and unmuted -> success!
    if (!media.paused && !media.ended && media.readyState >= 2) {
      if (media.muted) {
        showActionPill('PulseRemind: Tap to unmute', () => {
          media.muted = false;
          media.volume = Math.max(media.volume, 0.8);
          media.play().catch(() => {});
        });
      }
      return true;
    }

    const playPromise = media.play();
    if (playPromise && typeof playPromise.then === 'function') {
      playPromise
        .then(() => {
          if (media.muted) {
            showActionPill('PulseRemind: Tap to unmute', () => {
              media.muted = false;
              media.volume = Math.max(media.volume, 0.8);
            });
          }
        })
        .catch(() => {
          // Try muted autoplay so the video/audio starts immediately
          media.muted = true;
          media
            .play()
            .then(() => {
              showActionPill('PulseRemind: Tap to unmute', () => {
                media.muted = false;
                media.volume = Math.max(media.volume, 0.8);
                media.play().catch(() => {});
              });
            })
            .catch(() => {
              if (fallbackPlayBtnSelector) {
                const btn = document.querySelector(fallbackPlayBtnSelector);
                if (btn) btn.click();
              }
              showActionPill('PulseRemind: Tap to play', () => {
                media.muted = false;
                media.play().catch(() => {
                  const btn = fallbackPlayBtnSelector ? document.querySelector(fallbackPlayBtnSelector) : null;
                  if (btn) btn.click();
                });
              });
            });
        });
    }
    return true;
  }

  function attemptPlatformPlay() {
    if (handled) return true;

    // 1. YouTube & YouTube Music
    if (host.includes('youtube.com') || host.includes('youtu.be')) {
      const video = document.querySelector('video');
      if (video) {
        handled = true;
        // Skip YouTube Music "Play" button if video already active, else click if needed
        const playBtn = document.querySelector('.ytp-play-button');
        const btnTitle = (playBtn?.getAttribute('aria-label') || playBtn?.getAttribute('title') || '').toLowerCase();
        if (video.paused && playBtn && btnTitle.includes('play')) {
          playBtn.click();
        }
        setTimeout(() => {
          if (video.paused) {
            tryPlayMediaElement(video, '.ytp-play-button');
          } else if (video.muted) {
            showActionPill('PulseRemind: Tap to unmute', () => {
              video.muted = false;
              video.play().catch(() => {});
            });
          }
        }, 350);
        return true;
      }
      return false;
    }

    // 2. Spotify Web Player
    if (host.includes('spotify.com')) {
      const candidates = [
        '[data-testid="action-bar-row"] [data-testid="play-button"]',
        '[data-testid="play-button"]',
        'button[aria-label^="Play "]',
        'button[aria-label="Play"]'
      ];
      for (const sel of candidates) {
        const btn = document.querySelector(sel);
        if (btn && !btn.disabled) {
          const label = (btn.getAttribute('aria-label') || '').toLowerCase();
          // Don't click if it's currently showing "Pause"
          if (label.includes('pause')) {
            handled = true;
            return true;
          }
          handled = true;
          btn.click();
          // Confirm playback started; if browser blocked audio, surface tap-to-play pill
          setTimeout(() => {
            const nowLabel = (btn.getAttribute('aria-label') || '').toLowerCase();
            if (nowLabel && nowLabel.includes('play') && !nowLabel.includes('pause')) {
              showActionPill('PulseRemind: Tap to play Spotify', () => btn.click());
            }
          }, 900);
          return true;
        }
      }
      return false;
    }

    // 3. SoundCloud
    if (host.includes('soundcloud.com')) {
      const btn = document.querySelector('.listenEngagement__play .sc-button-play, .playControl');
      if (btn) {
        handled = true;
        const isPlaying = btn.classList.contains('playing') || (btn.getAttribute('title') || '').toLowerCase() === 'pause';
        if (!isPlaying) {
          btn.click();
        }
        return true;
      }
      return false;
    }

    // 4. Vimeo
    if (host.includes('vimeo.com')) {
      const video = document.querySelector('video');
      if (video) {
        handled = true;
        tryPlayMediaElement(video, 'button[aria-label="Play"], .play');
        return true;
      }
      return false;
    }

    // 5. Twitch
    if (host.includes('twitch.tv')) {
      const video = document.querySelector('video');
      if (video) {
        handled = true;
        tryPlayMediaElement(video, 'button[data-a-target="player-play-pause-button"]');
        return true;
      }
      return false;
    }

    // 6. Direct media files (<video> or <audio>) or generic HTML5 media
    const media = document.querySelector('video, audio');
    if (media) {
      handled = true;
      tryPlayMediaElement(media);
      return true;
    }

    return false;
  }

  // Try immediately, then poll cleanly with MutationObserver + interval until MAX_WAIT_MS
  if (attemptPlatformPlay()) return;

  const observer = new MutationObserver(() => {
    if (attemptPlatformPlay() || Date.now() - startedAt > MAX_WAIT_MS) {
      observer.disconnect();
      clearInterval(timer);
    }
  });

  observer.observe(document.documentElement, { childList: true, subtree: true });

  const timer = setInterval(() => {
    if (attemptPlatformPlay() || Date.now() - startedAt > MAX_WAIT_MS) {
      clearInterval(timer);
      observer.disconnect();
    }
  }, 450);
})();
