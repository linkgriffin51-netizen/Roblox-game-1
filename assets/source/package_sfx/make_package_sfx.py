"""Cuts the ElevenLabs takes for the package mechanics into short game sounds.
Run from the folder holding the raw takes: python make_package_sfx.py <out_dir>"""
import subprocess, numpy as np, wave, os, sys
SR = 44100
out_dir = sys.argv[1]
def load(n):
    raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', n + '.mp3', '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'], capture_output=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768
def seg(x, a, b):
    return x[int(a * SR):int(b * SR)].copy()
def trim(x, thresh=0.01):
    w = int(0.01 * SR)
    env = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same'))
    idx = np.nonzero(env > thresh * env.max() / 0.3)[0] if env.max() > 0 else []
    if len(idx) == 0:
        return x
    return x[max(0, idx[0] - int(0.01 * SR)):min(len(x), idx[-1] + int(0.05 * SR))]
def fade(x, fin=0.005, fout=0.08):
    a, b = int(fin * SR), int(fout * SR)
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b)
    return x
def save(name, x, peak_db=-3.0):
    x = fade(x)
    x = x / max(abs(x).max(), 1e-6) * 10 ** (peak_db / 20)
    tmp = f'/tmp/{name}.wav'
    w = wave.open(tmp, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x * 32767).astype(np.int16).tobytes()); w.close()
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '5', os.path.join(out_dir, name + '.ogg')])
    os.remove(tmp)
    print(name, round(len(x) / SR, 2), 's')
def mix(*parts):
    n = max(int(at * SR) + len(p) for at, p in parts)
    out = np.zeros(n, np.float32)
    for at, p in parts:
        i = int(at * SR); out[i:i + len(p)] += p
    return out

take = load('package_take')            # a pop at the start, a sparkly whoosh later on
whoosh = seg(take, 1.5, 2.7) * np.linspace(0.6, 1.0, int(1.2 * SR)).astype(np.float32)
save('package_take', mix((0.0, whoosh * 0.8), (0.55, seg(take, 0.0, 0.25))))
put = load('package_put')              # a soft thud, then a little chime a second later
save('package_put', mix((0.0, seg(put, 0.0, 0.3)), (0.12, seg(put, 1.05, 1.6) * 0.9)), -5.0)
save('package_drop', trim(load('package_drop')), -2.0)
save('package_break', trim(load('package_break')), -2.0)
save('skill_start', trim(seg(load('skill_start'), 0.0, 1.2)), -6.0)
save('skill_success', trim(seg(load('skill_success'), 1.35, 2.4)), -4.0)
save('skill_fail', trim(load('skill_fail')), -5.0)
save('deliver', trim(load('deliver')), -3.0)
save('route_complete', trim(load('route_complete')), -2.0)
save('out_of_packages', trim(load('out_of_packages')), -3.0)
