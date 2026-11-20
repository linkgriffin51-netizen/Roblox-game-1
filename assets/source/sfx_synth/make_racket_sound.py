"""Synthesises sfx/racket_swing.ogg: a soft airy "whoosh" for the tennis racket swing
(noise through a band-pass filter that sweeps up and back down, with a quick swell).
No samples, no credits: pure maths. Run: python3 make_racket_sound.py (writes the ogg into godot/assets/sfx/)."""
import numpy as np, subprocess, wave, os
SR = 44100
DUR = 0.42
n = int(SR * DUR)
rng = np.random.RandomState(4)
noise = rng.randn(n).astype(np.float64)
t = np.arange(n) / SR
# centre frequency sweeps up fast then eases down (like the racket speeding up and passing)
fc = 500 + 2600 * np.sin(np.clip(t / DUR, 0, 1) * np.pi) ** 0.8
q = 1.6
out = np.zeros(n)
x1 = x2 = y1 = y2 = 0.0
for i in range(n):
    w0 = 2 * np.pi * fc[i] / SR
    alpha = np.sin(w0) / (2 * q)
    b0, b1, b2 = alpha, 0.0, -alpha
    a0, a1, a2 = 1 + alpha, -2 * np.cos(w0), 1 - alpha
    y = (b0 / a0) * noise[i] + (b1 / a0) * x1 + (b2 / a0) * x2 - (a1 / a0) * y1 - (a2 / a0) * y2
    x2, x1 = x1, noise[i]
    y2, y1 = y1, y
    out[i] = y
env = np.sin(np.clip(t / DUR, 0, 1) * np.pi) ** 1.6
env *= np.exp(-t * 2.0)
out *= env
out *= 0.7 / np.abs(out).max()
st = np.stack([out, out], 1)
here = os.path.dirname(os.path.abspath(__file__))
wav = os.path.join(here, "racket_swing.wav")
w = wave.open(wav, "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((st * 32767).astype(np.int16).tobytes()); w.close()
dest = os.path.join(here, "../../../godot/assets/sfx/racket_swing.ogg")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", dest], check=True)
os.remove(wav)
print("wrote", dest)
