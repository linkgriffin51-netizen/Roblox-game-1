# Makes godot/assets/sfx/run_water.ogg (the sound while he runs) from the ElevenLabs take
# run_water_raw.mp3 ("airy fountain trickle"): a 5 s slice from the middle, its end
# crossfaded into its start so it loops without a click, normalised to a -6 dB peak
# (the game plays it much quieter, see WHOOSH_DB in player.gd).
# Run from this folder: python3 make_run_sound.py
import subprocess, numpy as np, wave
SR = 44100
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "run_water_raw.mp3", "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True).stdout
x = np.frombuffer(raw, dtype=np.float32).copy()[int(8 * SR):int(13 * SR)]
f = int(0.4 * SR)
body = x[:len(x) - f].copy()
body[:f] = body[:f] * np.linspace(0, 1, f) + x[len(x) - f:] * np.linspace(1, 0, f)
body *= 0.5 / np.abs(body).max()
w = wave.open("run_water.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((np.stack([body, body], 1) * 32767).astype(np.int16).tobytes()); w.close()
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", "run_water.wav", "-c:a", "libvorbis", "-q:a", "4", "../../../godot/assets/sfx/run_water.ogg"], check=True)
