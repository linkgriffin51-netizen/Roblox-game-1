# Makes godot/assets/music/main_area_night.ogg from the ElevenLabs take NightMusicRaw.mp3
# (an instrumental night version of the hub song, 74 BPM like the day song).
# The end is crossfaded (equal power) into the start for FADE seconds, so when the player
# loops back to the start there is no seam, click or silence. Run from this folder.
import subprocess, numpy as np, wave
SR = 44100
FADE = 4.0
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "NightMusicRaw.mp3", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True).stdout
x = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
x *= 10 ** (-2.0 / 20)                       # (the take peaks above 0 dBFS: leave some room)
f = int(FADE * SR)
body = x[:len(x) - f].copy()
t = np.linspace(0, 1, f)[:, None]
body[:f] = x[:f] * np.sin(t * np.pi / 2) + x[len(x) - f:] * np.cos(t * np.pi / 2)
w = wave.open("night_loop.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((np.clip(body, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", "night_loop.wav", "-c:a", "libvorbis", "-q:a", "5", "../../../godot/assets/music/main_area_night.ogg"], check=True)
print("loop length %.1f s" % (len(body) / SR))
