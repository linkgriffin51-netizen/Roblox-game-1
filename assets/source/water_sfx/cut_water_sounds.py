import subprocess, numpy as np, wave, os, sys
SR=44100
def load(n):
    raw=subprocess.run(['ffmpeg','-loglevel','error','-i',n,'-ac','1','-ar',str(SR),'-f','s16le','-'],capture_output=True).stdout
    return np.frombuffer(raw,np.int16).astype(np.float32)/32768
def events(x, thresh=0.25, gap=0.3, maxlen=0.7, tail=0.06):
    w=int(SR*0.01); env=np.sqrt(np.convolve(x**2,np.ones(w)/w,'same'))
    peak=env.max(); out=[]; i=0
    while i<len(x):
        if env[i]>peak*thresh:
            s=max(0,i-int(0.02*SR)); pk=env[i:i+int(0.3*SR)].max()
            e=i
            while e<min(len(x),s+int(maxlen*SR)) and env[e]>pk*tail: e+=1
            out.append((s,min(e+int(0.05*SR),len(x))))
            i=e+int(gap*SR)
        else: i+=1
    return out
def save(x,name,peak_db):
    x=x/ max(abs(x).max(),1e-6) * 10**(peak_db/20)
    fade=int(0.04*SR); x[-fade:]*=np.linspace(1,0,fade)
    p='/tmp/'+name+'.wav'
    w=wave.open(p,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x*32767).astype(np.int16).tobytes()); w.close()
    dst=os.path.join(sys.argv[1],name+'.ogg')
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',p,'-c:a','libvorbis','-q:a','5',dst]); os.remove(p)
    print(name, round(len(x)/SR,2),'s')
# light wading steps: first event(s) of each short clip
k=1
for n in ['wade_raw','wadeA','wadeB','wadeD']:
    x=load(n+'.mp3')
    for s,e in events(x,0.3,0.3,0.55,0.02)[:2 if n=='wadeB' else 1]:
        save(x[s:e].copy(),'water_wade_%d'%k,-9); k+=1
# small splashes
k=1
for n in ['small_raw','medA','medB','medC']:
    x=load(n+'.mp3')
    ev=events(x,0.4,0.3,1.0,0.02)
    s,e=ev[0]
    save(x[s:e].copy(),'water_splash_small_%d'%k,-6 if n!='small_raw' else -5); k+=1
x=load('big_raw.mp3'); save(x[:int(1.8*SR)].copy(),'water_splash_big',-1)
x=load('out_raw.mp3'); save(x[:int(1.7*SR)].copy(),'water_exit',-8)
