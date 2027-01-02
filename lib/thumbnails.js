/**
 * PulseRemind Thumbnail Resolver & Image Compressor
 * Supports instant YouTube thumbnails, Spotify/Vimeo oEmbed cover art,
 * favicons, custom image URLs, and compressed local uploads.
 */
import { extractYouTubeId, resolveLinkTarget } from './app-router.js';

/**
 * Returns the immediate (synchronous) thumbnail URL candidate for a reminder/URL.
 */
export function getImmediateThumbnail(reminder) {
  if (!reminder) return '';
  if (reminder.thumbnailData) return reminder.thumbnailData;
  if (reminder.thumbnailUrl) return reminder.thumbnailUrl;
  if (!reminder.url) return '';

  const ytId = extractYouTubeId(reminder.url);
  if (ytId) {
    return `https://i.ytimg.com/vi/${ytId}/hqdefault.jpg`;
  }

  return '';
}

/**
 * Returns a clean small favicon URL for any website URL.
 */
export function getFaviconUrl(urlStr, size = 64) {
  const target = resolveLinkTarget(urlStr);
  if (!target.domain) return '';
  return `https://www.google.com/s2/favicons?domain=${encodeURIComponent(target.domain)}&sz=${size}`;
}

/**
 * Attempts to fetch rich thumbnail artwork for Spotify or Vimeo via public oEmbed.
 * Falls back cleanly to '' if offline or blocked.
 */
export async function fetchRichThumbnail(urlStr, timeoutMs = 4500) {
  const target = resolveLinkTarget(urlStr);
  if (!target.browserUrl) return '';

  if (target.platform === 'youtube' || target.platform === 'youtube_music') {
    const ytId = target.mediaId;
    return ytId ? `https://i.ytimg.com/vi/${ytId}/hqdefault.jpg` : '';
  }

  let oembedEndpoint = '';
  if (target.platform === 'spotify') {
    oembedEndpoint = `https://open.spotify.com/oembed?url=${encodeURIComponent(target.browserUrl)}`;
  } else if (target.platform === 'vimeo') {
    oembedEndpoint = `https://vimeo.com/api/oembed.json?url=${encodeURIComponent(target.browserUrl)}`;
  }

  if (!oembedEndpoint || typeof fetch !== 'function') return '';

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(oembedEndpoint, { signal: controller.signal });
    if (!res.ok) return '';
    const data = await res.json();
    return data?.thumbnail_url || '';
  } catch {
    return '';
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Decide whether a thumbnail should be displayed for a given reminder.
 * Respects global setting AND per-reminder override ('auto' | 'show' | 'hide').
 */
export function shouldShowThumbnail(reminder, settings) {
  const globalShow = settings?.showThumbnails !== false;
  const mode = reminder?.thumbnailMode || 'auto';
  if (mode === 'hide') return false;
  if (mode === 'show') return Boolean(getImmediateThumbnail(reminder) || reminder?.url);
  // auto
  return globalShow && Boolean(getImmediateThumbnail(reminder) || reminder?.url);
}

/**
 * Compresses a user-selected image File into a small JPEG data URL (max 480px wide)
 * so it fits comfortably in chrome.storage.local.
 */
export function compressImageFile(file, maxWidth = 480, quality = 0.78) {
  return new Promise((resolve, reject) => {
    if (!file || !file.type.startsWith('image/')) {
      reject(new Error('Please select a valid image file.'));
      return;
    }
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('Could not read image file.'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('Could not decode image file.'));
      img.onload = () => {
        const scale = Math.min(1, maxWidth / Math.max(1, img.width));
        const width = Math.max(1, Math.round(img.width * scale));
        const height = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        ctx.drawImage(img, 0, 0, width, height);
        resolve(canvas.toDataURL('image/jpeg', quality));
      };
      img.src = reader.result;
    };
    reader.readAsDataURL(file);
  });
}
