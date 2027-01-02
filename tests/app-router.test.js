import test from 'node:test';
import assert from 'node:assert/strict';
import {
  extractSpotifyInfo,
  extractVimeoId,
  extractYouTubeId,
  normalizeUrl,
  resolveLinkTarget,
  shouldUseNativeApp
} from '../lib/app-router.js';

test('normalizeUrl prepends https and rejects invalid schemes', () => {
  assert.equal(normalizeUrl('youtube.com/watch?v=dQw4w9WgXcQ'), 'https://youtube.com/watch?v=dQw4w9WgXcQ');
  assert.equal(normalizeUrl('spotify:track:4uLU6hMCjMI75M1A2tKUQC'), 'spotify:track:4uLU6hMCjMI75M1A2tKUQC');
  assert.equal(normalizeUrl('javascript:alert(1)'), '');
  assert.equal(normalizeUrl(''), '');
});

test('extractYouTubeId parses watch, youtu.be, shorts, embed, and music links', () => {
  assert.equal(extractYouTubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
  assert.equal(extractYouTubeId('https://youtu.be/dQw4w9WgXcQ?t=42'), 'dQw4w9WgXcQ');
  assert.equal(extractYouTubeId('https://www.youtube.com/shorts/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
  assert.equal(extractYouTubeId('https://music.youtube.com/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
  assert.equal(extractYouTubeId('https://example.com/page'), null);
});

test('extractSpotifyInfo handles web URLs, intl prefixes, and spotify URIs', () => {
  assert.deepEqual(
    extractSpotifyInfo('https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC?si=123'),
    { type: 'track', id: '4uLU6hMCjMI75M1A2tKUQC' }
  );
  assert.deepEqual(
    extractSpotifyInfo('https://open.spotify.com/intl-en/playlist/37i9dQZF1DXcBWIGoYBM5M'),
    { type: 'playlist', id: '37i9dQZF1DXcBWIGoYBM5M' }
  );
  assert.deepEqual(
    extractSpotifyInfo('spotify:album:1DFixLWuPkv3KT3TnV35m3'),
    { type: 'album', id: '1DFixLWuPkv3KT3TnV35m3' }
  );
});

test('resolveLinkTarget detects YouTube autoplay, Spotify native URI, Zoom, and regular web pages', () => {
  const yt = resolveLinkTarget('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  assert.equal(yt.appId, 'youtube');
  assert.equal(yt.supportsAutoPlay, true);
  assert.ok(yt.autoplayUrl.includes('autoplay=1'));
  assert.equal(yt.nativeUri, 'vnd.youtube://dQw4w9WgXcQ');

  const sp = resolveLinkTarget('https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC');
  assert.equal(sp.appId, 'spotify');
  assert.equal(sp.nativeUri, 'spotify:track:4uLU6hMCjMI75M1A2tKUQC');
  assert.equal(sp.supportsAutoPlay, true);

  const zoom = resolveLinkTarget('https://zoom.us/j/123456789?pwd=abc');
  assert.equal(zoom.appId, 'zoom');
  assert.equal(zoom.nativeUri, 'zoommtg://zoom.us/join?action=join&confno=123456789&pwd=abc');
  assert.equal(zoom.supportsAutoPlay, false);

  const mp3 = resolveLinkTarget('https://example.com/alarm.mp3');
  assert.equal(mp3.appId, 'vlc');
  assert.equal(mp3.supportsAutoPlay, true);

  const web = resolveLinkTarget('https://github.com/Kasun018/my-project');
  assert.equal(web.appId, null);
  assert.equal(web.hasNativeAppCandidate, false);
  assert.equal(web.supportsAutoPlay, false);
});

test('extractVimeoId returns numeric id', () => {
  assert.equal(extractVimeoId('https://vimeo.com/76979871'), '76979871');
  assert.equal(extractVimeoId('https://player.vimeo.com/video/76979871'), '76979871');
});

test('shouldUseNativeApp ONLY launches native app when installed', () => {
  const sp = resolveLinkTarget('https://open.spotify.com/track/4uLU6hMCjMI75M1A2tKUQC');
  const settings = {
    preferNativeApps: true,
    installedApps: { spotify: false }
  };

  // Not installed manually -> browser
  assert.equal(shouldUseNativeApp(sp, { appMode: 'auto' }, settings, null), false);

  // Installed manually -> native app
  assert.equal(
    shouldUseNativeApp(sp, { appMode: 'auto' }, { ...settings, installedApps: { spotify: true } }, null),
    true
  );

  // Companion says NOT installed -> overrides manual & explicit 'app' mode to avoid broken prompt
  assert.equal(shouldUseNativeApp(sp, { appMode: 'app' }, { ...settings, installedApps: { spotify: true } }, { spotify: false }), false);

  // Companion says installed -> uses native app
  assert.equal(shouldUseNativeApp(sp, { appMode: 'auto' }, settings, { spotify: true }), true);

  // User explicitly chooses browser -> always browser even if installed
  assert.equal(shouldUseNativeApp(sp, { appMode: 'browser' }, settings, { spotify: true }), false);
});
