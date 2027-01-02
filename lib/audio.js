/**
 * PulseRemind Web Audio Synthesizer
 * Generates clean alert tones locally with zero external audio assets.
 */

export const SOUND_OPTIONS = [
  { id: 'chime', label: 'Soft Chime' },
  { id: 'bell', label: 'Clear Bell' },
  { id: 'pulse', label: 'Active Pulse' },
  { id: 'urgent', label: 'Urgent Alert' },
  { id: 'none', label: 'Silent' }
];

function playTone(ctx, freq, startOffset, duration, volume = 0.18, type = 'sine') {
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, ctx.currentTime + startOffset);

  gain.gain.setValueAtTime(0.0001, ctx.currentTime + startOffset);
  gain.gain.exponentialRampToValueAtTime(volume, ctx.currentTime + startOffset + 0.02);
  gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + startOffset + duration);

  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(ctx.currentTime + startOffset);
  osc.stop(ctx.currentTime + startOffset + duration + 0.02);
}

export function playAlertSound(soundId = 'chime', volumeScale = 1) {
  if (!soundId || soundId === 'none') return;
  const AudioCtx = window.AudioContext || window.webkitAudioContext;
  if (!AudioCtx) return;

  try {
    const ctx = new AudioCtx();
    const v = Math.max(0.05, Math.min(1, volumeScale)) * 0.2;

    switch (soundId) {
      case 'bell':
        playTone(ctx, 880, 0, 0.45, v, 'sine');
        playTone(ctx, 1320, 0.01, 0.3, v * 0.45, 'triangle');
        playTone(ctx, 880, 0.52, 0.5, v * 0.85, 'sine');
        break;
      case 'pulse':
        playTone(ctx, 523.25, 0, 0.18, v, 'triangle');
        playTone(ctx, 659.25, 0.18, 0.18, v, 'triangle');
        playTone(ctx, 783.99, 0.36, 0.35, v, 'triangle');
        break;
      case 'urgent':
        for (let i = 0; i < 3; i++) {
          playTone(ctx, 987.77, i * 0.22, 0.12, v * 1.1, 'square');
        }
        break;
      case 'chime':
      default:
        playTone(ctx, 587.33, 0, 0.42, v, 'sine');
        playTone(ctx, 880, 0.14, 0.55, v * 0.85, 'sine');
        break;
    }

    setTimeout(() => {
      ctx.close().catch(() => {});
    }, 1800);
  } catch {
    // Ignore autoplay-locked AudioContext errors gracefully
  }
}
