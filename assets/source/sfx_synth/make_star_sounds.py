"""Synthesises the star coin sound (star_collect.ogg): a bright glassy 'ting' with a tiny
bubble rising into it, like a glass bead landing. Each star that reaches you plays it,
a little higher each time, so a handful of stars makes a sparkly rising run.
Run: python3 make_star_sounds.py <out_dir>
"""
import numpy as np, subprocess, sys, os

SR = 44100
out = sys.argv[1]
t = np.arange(int(0.42 * SR)) / SR


def partial(freq, decay, amp):
    return amp * np.sin(2 * np.pi * freq * t) * np.exp(-t / decay)


ting = partial(2093, 0.16, 1.0) + partial(3136, 0.09, 0.45) + partial(4186, 0.05, 0.25) + partial(6272, 0.03, 0.12)
# a tiny upward bubble at the very start
blip_len = int(0.05 * SR)
bt = t[:blip_len]
freq = 900 + 900 * (1 - np.exp(-bt / 0.015))
blip = np.zeros_like(t)
blip[:blip_len] = 0.35 * np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-bt / 0.015)
sig = (ting + blip) * np.minimum(t / 0.0015, 1.0)
sig = sig / np.abs(sig).max() * 10 ** (-4 / 20)
sig[-int(0.02 * SR):] *= np.linspace(1, 0, int(0.02 * SR))
raw = np.repeat(sig[:, None].astype(np.float32), 2, axis=1)
os.makedirs(out, exist_ok=True)
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                '-c:a', 'libvorbis', '-q:a', '6', os.path.join(out, 'star_collect.ogg')], input=raw.tobytes(), check=True)
print('made star_collect.ogg')
