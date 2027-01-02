/**
 * PulseRemind App Router & Media Detector
 * Maps URLs to native desktop/mobile app deep-link URIs, identifies playable
 * media platforms, and normalizes browser autoplay URLs.
 */

export const SUPPORTED_APPS = [
  {
    id: 'spotify',
    name: 'Spotify',
    description: 'Music, podcasts & playlists',
    defaultInstalled: false,
    supportsAutoPlay: true,
    scheme: 'spotify:',
    example: 'https://open.spotify.com/track/...'
  },
  {
    id: 'youtube',
    name: 'YouTube',
    description: 'Videos, streams, shorts & music',
    defaultInstalled: false,
    supportsAutoPlay: true,
    scheme: 'vnd.youtube:',
    example: 'https://www.youtube.com/watch?v=...'
  },
  {
    id: 'apple_music',
    name: 'Apple Music',
    description: 'Songs, albums & radio',
    defaultInstalled: false,
    supportsAutoPlay: true,
    scheme: 'music://',
    example: 'https://music.apple.com/...'
  },
  {
    id: 'vlc',
    name: 'VLC Media Player',
    description: 'Direct audio & video streams/files',
    defaultInstalled: false,
    supportsAutoPlay: true,
    scheme: 'vlc://',
    example: 'https://example.com/audio.mp3'
  },
  {
    id: 'zoom',
    name: 'Zoom',
    description: 'Meetings & webinars',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'zoommtg://',
    example: 'https://zoom.us/j/123456789'
  },
  {
    id: 'teams',
    name: 'Microsoft Teams',
    description: 'Calls, meetings & channels',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'msteams://',
    example: 'https://teams.microsoft.com/l/meetup-join/...'
  },
  {
    id: 'discord',
    name: 'Discord',
    description: 'Servers, voice & direct messages',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'discord://',
    example: 'https://discord.com/channels/...'
  },
  {
    id: 'slack',
    name: 'Slack',
    description: 'Workspaces & huddles',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'slack://',
    example: 'https://app.slack.com/...'
  },
  {
    id: 'telegram',
    name: 'Telegram',
    description: 'Chats, channels & calls',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'tg://',
    example: 'https://t.me/...'
  },
  {
    id: 'whatsapp',
    name: 'WhatsApp',
    description: 'Messages & calls',
    defaultInstalled: false,
    supportsAutoPlay: false,
    scheme: 'whatsapp://',
    example: 'https://wa.me/...'
  }
];

const MEDIA_EXT_RE = /\.(mp3|m4a|wav|ogg|flac|aac|opus|mp4|webm|mov|m3u8)(\?|#|$)/i;

/**
 * Safely parse a URL, prepending https:// when omitted.
 */
export function normalizeUrl(raw) {
  if (!raw || typeof raw !== 'string') return '';
  const trimmed = raw.trim();
  if (!trimmed) return '';
  // Allow known native URIs directly (e.g., spotify:track:...)
  if (/^(spotify|vnd\.youtube|music|zoommtg|msteams|discord|slack|tg|whatsapp):/i.test(trimmed)) {
    return trimmed;
  }
  const withScheme = /^https?:\/\//i.test(trimmed) ? trimmed : `https://${trimmed}`;
  try {
    const parsed = new URL(withScheme);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') return '';
    return parsed.href;
  } catch {
    return '';
  }
}

/**
 * Extract YouTube video ID from watch, youtu.be, shorts, embed, or music.youtube URLs.
 */
export function extractYouTubeId(urlStr) {
  if (!urlStr) return null;
  try {
    const u = new URL(urlStr);
    const host = u.hostname.replace(/^www\.|^m\./i, '').toLowerCase();
    if (host === 'youtu.be') {
      const id = u.pathname.slice(1).split('/')[0];
      return /^[a-zA-Z0-9_-]{11}$/.test(id) ? id : null;
    }
    if (host === 'youtube.com' || host === 'music.youtube.com' || host === 'youtube-nocookie.com') {
      const v = u.searchParams.get('v');
      if (v && /^[a-zA-Z0-9_-]{11}$/.test(v)) return v;
      const parts = u.pathname.split('/').filter(Boolean);
      if ((parts[0] === 'shorts' || parts[0] === 'embed' || parts[0] === 'live') && parts[1]) {
        return /^[a-zA-Z0-9_-]{11}$/.test(parts[1]) ? parts[1] : null;
      }
    }
  } catch {
    return null;
  }
  return null;
}

/**
 * Extract Spotify entity { type, id } from open.spotify.com or spotify: URI.
 */
export function extractSpotifyInfo(urlStr) {
  if (!urlStr) return null;
  const nativeMatch = urlStr.match(/^spotify:(track|album|playlist|artist|episode|show):([a-zA-Z0-9]+)(?::play)?/i);
  if (nativeMatch) {
    return { type: nativeMatch[1].toLowerCase(), id: nativeMatch[2] };
  }
  try {
    const u = new URL(urlStr);
    if (!/(^|\.)spotify\.com$/i.test(u.hostname)) return null;
    const parts = u.pathname.split('/').filter(Boolean);
    // Strip optional intl-xx locale prefix
    const start = parts[0] && /^intl-[a-z]{2}/i.test(parts[0]) ? 1 : 0;
    const type = (parts[start] || '').toLowerCase();
    const id = parts[start + 1];
    if (['track', 'album', 'playlist', 'artist', 'episode', 'show'].includes(type) && id) {
      return { type, id };
    }
  } catch {
    return null;
  }
  return null;
}

/**
 * Extract Vimeo video ID if applicable.
 */
export function extractVimeoId(urlStr) {
  if (!urlStr) return null;
  try {
    const u = new URL(urlStr);
    if (!/(^|\.)vimeo\.com$/i.test(u.hostname)) return null;
    const match = u.pathname.match(/\/(?:video\/)?(\d+)/);
    return match ? match[1] : null;
  } catch {
    return null;
  }
}

/**
 * Analyze a URL and return routing metadata:
 * {
 *   appId, appName, platform, isMedia, supportsAutoPlay,
 *   browserUrl, autoplayUrl, nativeUri, hasNativeAppCandidate,
 *   mediaId, mediaType, domain
 * }
 */
export function resolveLinkTarget(rawUrl) {
  const normalized = normalizeUrl(rawUrl);
  if (!normalized) {
    return {
      appId: null,
      appName: null,
      platform: 'none',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: '',
      autoplayUrl: '',
      nativeUri: null,
      hasNativeAppCandidate: false,
      mediaId: null,
      mediaType: null,
      domain: ''
    };
  }

  // Handle direct spotify: URIs
  if (/^spotify:/i.test(normalized)) {
    const sp = extractSpotifyInfo(normalized);
    const webUrl = sp
      ? `https://open.spotify.com/${sp.type}/${sp.id}`
      : 'https://open.spotify.com/';
    return {
      appId: 'spotify',
      appName: 'Spotify',
      platform: 'spotify',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: webUrl,
      autoplayUrl: webUrl,
      nativeUri: normalized,
      hasNativeAppCandidate: true,
      mediaId: sp?.id || null,
      mediaType: sp?.type || null,
      domain: 'open.spotify.com'
    };
  }

  let parsed;
  try {
    parsed = new URL(normalized);
  } catch {
    return {
      appId: null,
      appName: null,
      platform: 'web',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri: null,
      hasNativeAppCandidate: false,
      mediaId: null,
      mediaType: null,
      domain: ''
    };
  }

  const host = parsed.hostname.replace(/^www\./i, '').toLowerCase();

  // Spotify
  const spotify = extractSpotifyInfo(normalized);
  if (host === 'open.spotify.com' || spotify) {
    return {
      appId: 'spotify',
      appName: 'Spotify',
      platform: 'spotify',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri: spotify ? `spotify:${spotify.type}:${spotify.id}` : 'spotify:',
      hasNativeAppCandidate: true,
      mediaId: spotify?.id || null,
      mediaType: spotify?.type || null,
      domain: 'open.spotify.com'
    };
  }

  // YouTube / YouTube Music
  if (
    host === 'youtube.com' ||
    host === 'm.youtube.com' ||
    host === 'music.youtube.com' ||
    host === 'youtu.be' ||
    host === 'youtube-nocookie.com'
  ) {
    const ytId = extractYouTubeId(normalized);
    const isMusic = host === 'music.youtube.com';
    const autoplayParsed = new URL(normalized);
    autoplayParsed.searchParams.set('autoplay', '1');
    const nativeUri = ytId
      ? `vnd.youtube://${ytId}`
      : isMusic
        ? `vnd.youtube.music://`
        : `vnd.youtube://${host}${parsed.pathname}${parsed.search}`;
    return {
      appId: 'youtube',
      appName: isMusic ? 'YouTube Music' : 'YouTube',
      platform: isMusic ? 'youtube_music' : 'youtube',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: autoplayParsed.href,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: ytId,
      mediaType: isMusic ? 'music' : 'video',
      domain: host
    };
  }

  // Vimeo
  const vimeoId = extractVimeoId(normalized);
  if (vimeoId || host.endsWith('vimeo.com')) {
    const autoplayParsed = new URL(normalized);
    autoplayParsed.searchParams.set('autoplay', '1');
    return {
      appId: null,
      appName: null,
      platform: 'vimeo',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: autoplayParsed.href,
      nativeUri: null,
      hasNativeAppCandidate: false,
      mediaId: vimeoId,
      mediaType: 'video',
      domain: host
    };
  }

  // SoundCloud
  if (host === 'soundcloud.com' || host.endsWith('.soundcloud.com')) {
    return {
      appId: null,
      appName: null,
      platform: 'soundcloud',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri: null,
      hasNativeAppCandidate: false,
      mediaId: null,
      mediaType: 'audio',
      domain: host
    };
  }

  // Apple Music
  if (host === 'music.apple.com') {
    const nativeUri = normalized.replace(/^https?:\/\//i, 'music://');
    return {
      appId: 'apple_music',
      appName: 'Apple Music',
      platform: 'apple_music',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: 'audio',
      domain: host
    };
  }

  // Twitch
  if (host === 'twitch.tv' || host.endsWith('.twitch.tv')) {
    return {
      appId: null,
      appName: null,
      platform: 'twitch',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri: null,
      hasNativeAppCandidate: false,
      mediaId: null,
      mediaType: 'stream',
      domain: host
    };
  }

  // Zoom
  if (host.endsWith('zoom.us')) {
    const meetingMatch = parsed.pathname.match(/\/j\/(\d+)/);
    const pwd = parsed.searchParams.get('pwd');
    const nativeUri = meetingMatch
      ? `zoommtg://${host}/join?action=join&confno=${meetingMatch[1]}${pwd ? `&pwd=${encodeURIComponent(pwd)}` : ''}`
      : null;
    return {
      appId: 'zoom',
      appName: 'Zoom',
      platform: 'zoom',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: Boolean(nativeUri),
      mediaId: meetingMatch?.[1] || null,
      mediaType: 'meeting',
      domain: host
    };
  }

  // Microsoft Teams
  if (host === 'teams.microsoft.com' || host === 'teams.live.com') {
    const nativeUri = normalized.replace(/^https?:\/\//i, 'msteams://');
    return {
      appId: 'teams',
      appName: 'Microsoft Teams',
      platform: 'teams',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: 'meeting',
      domain: host
    };
  }

  // Discord
  if (host === 'discord.com' || host === 'discordapp.com') {
    const nativeUri = normalized.replace(/^https?:\/\/(?:www\.)?discord(?:app)?\.com/i, 'discord://-');
    return {
      appId: 'discord',
      appName: 'Discord',
      platform: 'discord',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: null,
      domain: host
    };
  }

  // Slack
  if (host === 'app.slack.com' || host.endsWith('.slack.com')) {
    const nativeUri = 'slack://open';
    return {
      appId: 'slack',
      appName: 'Slack',
      platform: 'slack',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: null,
      domain: host
    };
  }

  // Telegram
  if (host === 't.me' || host === 'telegram.me') {
    const domain = parsed.pathname.split('/').filter(Boolean)[0];
    const nativeUri = domain ? `tg://resolve?domain=${encodeURIComponent(domain)}` : 'tg://';
    return {
      appId: 'telegram',
      appName: 'Telegram',
      platform: 'telegram',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: null,
      domain: host
    };
  }

  // WhatsApp
  if (host === 'wa.me' || host === 'api.whatsapp.com') {
    const phone = parsed.pathname.replace(/\//g, '') || parsed.searchParams.get('phone') || '';
    const text = parsed.searchParams.get('text') || '';
    const qs = new URLSearchParams();
    if (phone) qs.set('phone', phone);
    if (text) qs.set('text', text);
    const nativeUri = qs.toString() ? `whatsapp://send?${qs.toString()}` : 'whatsapp://';
    return {
      appId: 'whatsapp',
      appName: 'WhatsApp',
      platform: 'whatsapp',
      isMedia: false,
      supportsAutoPlay: false,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: null,
      domain: host
    };
  }

  // Direct audio / video file URL
  if (MEDIA_EXT_RE.test(parsed.pathname)) {
    const isVideo = /\.(mp4|webm|mov|m3u8)(\?|#|$)/i.test(parsed.pathname);
    return {
      appId: 'vlc',
      appName: 'VLC Media Player',
      platform: 'direct_media',
      isMedia: true,
      supportsAutoPlay: true,
      browserUrl: normalized,
      autoplayUrl: normalized,
      nativeUri: `vlc://${normalized}`,
      hasNativeAppCandidate: true,
      mediaId: null,
      mediaType: isVideo ? 'video' : 'audio',
      domain: host
    };
  }

  return {
    appId: null,
    appName: null,
    platform: 'web',
    isMedia: false,
    supportsAutoPlay: false,
    browserUrl: normalized,
    autoplayUrl: normalized,
    nativeUri: null,
    hasNativeAppCandidate: false,
    mediaId: null,
    mediaType: null,
    domain: host
  };
}

/**
 * Decide whether to attempt opening in a native app based on:
 * - reminder.appMode ('auto' | 'app' | 'browser')
 * - settings.preferNativeApps (boolean)
 * - settings.installedApps (map of appId -> boolean)
 * - optional companionDetectedApps (map of appId -> boolean)
 */
export function shouldUseNativeApp(target, reminder, settings, companionDetectedApps = null) {
  if (!target || !target.hasNativeAppCandidate || !target.appId || !target.nativeUri) {
    return false;
  }
  const mode = reminder?.appMode || 'auto';
  if (mode === 'browser') return false;

  const hasCompanionInfo = companionDetectedApps && typeof companionDetectedApps === 'object';
  const companionSaysInstalled = hasCompanionInfo ? Boolean(companionDetectedApps[target.appId]) : null;

  if (mode === 'app') {
    // User explicitly asked for app on this reminder: still respect companion false if connected!
    if (companionSaysInstalled === false) return false;
    return true;
  }

  // mode === 'auto': only open native app when preferNativeApps is on AND app is known installed
  if (!settings?.preferNativeApps) return false;
  if (companionSaysInstalled !== null) return companionSaysInstalled;
  return Boolean(settings?.installedApps?.[target.appId]);
}
