"""Cut the touch-button clicks out of the ElevenLabs takes (text-to-sound v2, prompt:
"A single satisfying soft rounded UI button click, gentle glossy plastic bubble pop-tap,
warm and muted, very short, clean, no reverb, no music"; 4 takes, click_A-D.mp3).
Each take holds a few separate taps; we keep one soft, round one per button:
  button_jump.ogg     <- click_D, the tap at 0.42 s (deep and soft, ~360 Hz centre)
  button_interact.ogg <- click_A, the tap at 0.37 s (a touch brighter, ~1.4 kHz centre)
Run from the repo root: python3 assets/source/button_sfx/make_button_sfx.py"""
import subprocess, numpy as np, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "godot", "assets", "sfx")
RATE = 44100
CUTS = {"button_jump": ("click_D.mp3", 0.39, 0.60), "button_interact": ("click_A.mp3", 0.345, 0.56)}

for name, (src, a, b) in CUTS.items():
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", os.path.join(HERE, src), "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)[int(a * RATE):int(b * RATE)].copy()
    env = np.abs(x)
    start = max(0, int(np.argmax(env > env.max() * 0.05)) - int(0.002 * RATE))
    x = x[start:]
    fade_in = int(0.002 * RATE)
    x[:fade_in] *= np.linspace(0, 1, fade_in)
    fade_out = int(0.06 * RATE)
    x[-fade_out:] *= np.linspace(1, 0, fade_out) ** 2
    x *= 10 ** (-3 / 20) / np.abs(x).max()            # peak at -3 dB
    subprocess.run(["ffmpeg", "-v", "quiet", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, name + ".ogg")],
                   input=x.astype(np.float32).tobytes(), check=True)
    print(name, f"{len(x) / RATE * 1000:.0f} ms")
