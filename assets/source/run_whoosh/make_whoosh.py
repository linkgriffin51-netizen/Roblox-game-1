# Makes sfx/run_whoosh.ogg from the ElevenLabs take: the end is crossfaded into the start
# so it loops without a click, and the level is brought down so it stays quiet.
import subprocess, numpy as np, wave, sys
SR=44100
raw=subprocess.run(["ffmpeg","-v","error","-i","whoosh_raw.mp3","-f","f32le","-ac","1","-ar",str(SR),"-"],capture_output=True).stdout
x=np.frombuffer(raw,dtype=np.float32).copy()
f=int(0.3*SR)
body=x[:len(x)-f].copy()
tail=x[len(x)-f:]
body[:f]=body[:f]*np.linspace(0,1,f)+tail*np.linspace(1,0,f)
body*=0.5/ max(1e-6,np.abs(body).max())   # peak at -6 dBFS; the game plays it quieter still
st=np.stack([body,body],1)
w=wave.open("whoosh_loop.wav","wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
w.writeframes((st*32767).astype(np.int16).tobytes()); w.close()
