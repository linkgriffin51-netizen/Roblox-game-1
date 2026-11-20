# Makes godot/assets/sfx/racket_swing.ogg: the ElevenLabs take racket_swing_raw.mp3 (option C,
# 'a sporty whoosh of a tennis racket slicing sideways') cut down to just the swing.
# Run from this folder after copying the take to c_raw.mp3 (python3 cut_racket_sound.py, then
# ffmpeg -i c.wav -c:a libvorbis -q:a 5 ../../../godot/assets/sfx/racket_swing.ogg).
# Cuts the first whoosh out of an ElevenLabs sound-effect take: finds where the sound starts,
# keeps up to MAXLEN seconds, fades the ends, and levels it to a -6 dB peak.
import subprocess, numpy as np, wave, sys
SR = 44100
MAXLEN = 0.8
def run(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", name + "_raw.mp3", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
    mono = np.abs(x).mean(axis=1)
    win = int(0.02 * SR)
    env = np.convolve(mono, np.ones(win) / win, mode="same")
    peak = env.max()
    start = int(np.argmax(env > peak * 0.12))
    start = max(0, start - int(0.03 * SR))
    seg = x[start:start + int(MAXLEN * SR)]
    # end where the sound has died away (below 6% of the peak) inside that window
    e = env[start:start + len(seg)]
    live = np.where(e > peak * 0.06)[0]
    if len(live):
        seg = seg[:live[-1] + int(0.05 * SR)]
    f_in, f_out = int(0.01 * SR), int(0.12 * SR)
    seg[:f_in] *= np.linspace(0, 1, f_in)[:, None]
    seg[-f_out:] *= np.linspace(1, 0, min(f_out, len(seg)))[:, None][-min(f_out, len(seg)):]
    seg *= 0.5 / np.abs(seg).max()
    w = wave.open(name + ".wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((np.clip(seg, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()
    print(name, "starts at %.2f s in the take, kept %.2f s" % (start / SR, len(seg) / SR))
for n in ("a", "b", "c"):
    run(n)
