"""Synthesises the buddy's bubble sounds (stand-ins until ElevenLabs versions are made):
  bubble_type.ogg  - one tiny bubble per typed letter (a quick upward 'blip')
  bubble_open.ogg  - the speech bubble popping open (a rising bloop plus a few sparkly bubbles)
  bubble_close.ogg - the bubble shrinking away (a falling bloop ending in a soft pop)
A real bubble rings at one pitch that rises quickly as it frees itself, and dies away fast;
these follow that. Run: python3 make_bubble_sounds.py <out_dir>
"""
import numpy as np, subprocess, sys, os

SR = 44100
out = sys.argv[1]


def bubble(f0, f1, length, decay, amp=1.0, glide=0.04):
    t = np.arange(int(length * SR)) / SR
    freq = f0 + (f1 - f0) * (1 - np.exp(-t / glide))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    env = np.exp(-t / decay) * np.minimum(t / 0.002, 1.0)
    tone = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.06 * np.sin(3 * phase)
    return amp * tone * env


def soft_noise(length, attack, decay, amp, cutoff):
    n = np.random.default_rng(3).standard_normal(int(length * SR))
    # one-pole low-pass
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(n)
    for i in range(1, len(n)):
        y[i] = (1 - a) * n[i] + a * y[i - 1]
    t = np.arange(len(n)) / SR
    env = np.minimum(t / attack, 1.0) * np.exp(-np.maximum(t - attack, 0) / decay)
    return amp * y / (np.abs(y).max() + 1e-9) * env


def mix(length, parts):
    buf = np.zeros(int(length * SR))
    for start, sig in parts:
        i = int(start * SR)
        buf[i:i + len(sig)] += sig[:max(0, len(buf) - i)]
    return buf


def save(name, sig, peak_db=-3.0):
    sig = sig / (np.abs(sig).max() + 1e-9) * 10 ** (peak_db / 20)
    fade = int(0.01 * SR)
    sig[-fade:] *= np.linspace(1, 0, fade)
    raw = np.repeat(sig[:, None].astype(np.float32), 2, axis=1)
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', '6', os.path.join(out, name)], input=raw.tobytes(), check=True)


os.makedirs(out, exist_ok=True)
# A single letter: a small, high, quick bubble.
save('bubble_type.ogg', bubble(950, 1650, 0.11, 0.028), peak_db=-4.0)
# Opening: a rising bloop, a breath of air, then three sparkly little bubbles.
save('bubble_open.ogg', mix(0.6, [
    (0.0, bubble(260, 820, 0.35, 0.09, glide=0.07)),
    (0.0, soft_noise(0.3, 0.06, 0.08, 0.25, 2500)),
    (0.09, bubble(1500, 2300, 0.12, 0.03, 0.45)),
    (0.15, bubble(1900, 2800, 0.12, 0.028, 0.35)),
    (0.22, bubble(1300, 2000, 0.14, 0.035, 0.3)),
]))
# Closing: a falling bloop that ends in a soft pop.
save('bubble_close.ogg', mix(0.45, [
    (0.0, bubble(900, 330, 0.3, 0.08, glide=0.09)),
    (0.2, soft_noise(0.08, 0.002, 0.018, 0.5, 4000)),
    (0.21, bubble(700, 1100, 0.08, 0.02, 0.4)),
]))
print('made bubble sounds in', out)
