import numpy as np, json, os, glob
from PIL import Image
from collections import deque
alpha=np.load('alpha.npy'); C=np.load('C.npy')
a=np.asarray(Image.open('art.png').convert('RGB')).astype(np.float32)
H,W=alpha.shape
def smooth(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0,1); return t*t*(3-2*t)
rows=np.arange(H)[:,None]
# clouds near the hills sit in haze, so they need a stronger cut-off
alpha=np.where(rows>=340,smooth(0.08,0.30,alpha),smooth(0.04,0.16,alpha))
# every separate cloud (touching ones stay together) becomes one sprite
def box_blur(x,r):
    k=2*r+1
    c=np.cumsum(np.pad(x,((r+1,r),(0,0)),mode='edge'),axis=0); x=(c[k:]-c[:-k])/k
    c=np.cumsum(np.pad(x,((0,0),(r+1,r)),mode='edge'),axis=1); return (c[:,k:]-c[:,:-k])/k
near=box_blur((alpha>0.1).astype(np.float32),4)>0.001
lab=np.zeros((H,W),np.int32); comps=[]
ys,xs=np.nonzero(near)
for y0,x0 in zip(ys,xs):
    if lab[y0,x0]: continue
    n=len(comps)+1; q=deque([(y0,x0)]); lab[y0,x0]=n; pts=[]
    while q:
        y,x=q.popleft(); pts.append((y,x))
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
            yy,xx=y+dy,x+dx
            if 0<=yy<H and 0<=xx<W and near[yy,xx] and not lab[yy,xx]:
                lab[yy,xx]=n; q.append((yy,xx))
    comps.append(np.array(pts))
os.makedirs('out',exist_ok=True)
for f in glob.glob('out/cloud_*.png'): os.remove(f)
comps=[c for c in comps if (alpha[c[:,0],c[:,1]]>0.3).sum()>150]
comps.sort(key=lambda c:(c[:,1].min()))
info=[]
for k,c in enumerate(comps):
    y0,y1,x0,x1=c[:,0].min(),c[:,0].max()+1,c[:,1].min(),c[:,1].max()+1
    own=(lab[y0:y1,x0:x1]==lab[c[0,0],c[0,1]])
    sub=np.where(own,alpha[y0:y1,x0:x1],0)
    cc=np.clip(C[y0:y1,x0:x1],0,255)
    cc=cc*0.5+255*0.5                                   # clouds are white, not tinted
    cc[...,0]=np.minimum(cc[...,0],cc[...,1]); cc[...,2]=np.maximum(cc[...,2],cc[...,1])   # never pink
    rgb=np.where(sub[...,None]>0.03,cc,255)
    Image.fromarray(np.dstack([rgb,sub*255]).astype(np.uint8),'RGBA').save('out/cloud_%d.png'%k)
    info.append({'i':k,'x':int(x0),'y':int(y0),'w':int(x1-x0),'h':int(y1-y0)}); print(info[-1])
json.dump(info,open('out/clouds.json','w'))
plate=np.asarray(Image.open('plate_raw.png').convert('RGB')).astype(np.float32)
for d in info:
    im=np.asarray(Image.open('out/cloud_%d.png'%d['i'])).astype(np.float32)
    al=im[...,3:]/255; sl=(slice(d['y'],d['y']+d['h']),slice(d['x'],d['x']+d['w']))
    plate[sl]=plate[sl]*(1-al)+im[...,:3]*al
Image.fromarray(np.clip(plate,0,255).astype(np.uint8)).save('recomposed.png')
print('mean abs err',np.abs(plate-a).mean())
