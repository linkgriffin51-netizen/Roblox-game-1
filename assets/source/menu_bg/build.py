import numpy as np, json
from PIL import Image
from collections import deque
a=np.asarray(Image.open('art.png').convert('RGB')).astype(np.float32)
H,W,_=a.shape
R,G,B=a[...,0],a[...,1],a[...,2]
green=(G-B)>15
top=np.full(W,H,int)
for x in range(W):
    ys=np.where(green[:,x])[0]
    if len(ys): top[x]=ys[0]
rows=np.arange(H)[:,None]; cols=np.arange(W)[None,:]
sky=(rows<(top[None,:]-1))
SUN=(1452,103)
rs=np.sqrt((cols-SUN[0])**2+(rows-SUN[1])**2)
BOXES=[(205,95,640,270),(865,50,1145,165),(590,305,830,395),(1275,215,1630,350),(1612,50,1672,122),
       (0,365,165,445),(0,425,670,600),(1265,392,1435,448),(1118,438,1245,484),(1440,380,1672,492)]
BOXES=[(max(0,x0-14),max(0,y0-14),min(W,x1+14),min(H,y1+14)) for x0,y0,x1,y1 in BOXES]
inbox=np.zeros((H,W),bool)
for x0,y0,x1,y1 in BOXES: inbox[y0:y1,x0:x1]=True
# baseline sky R per row from outside the boxes and the sun zone
base=np.zeros(H)
for y in range(H):
    ok=sky[y]&~inbox[y]&(rs[y]>360)
    base[y]=np.percentile(R[y][ok],30) if ok.sum()>50 else (base[y-1] if y else 0)
base=np.convolve(np.pad(base,9,mode='edge'),np.ones(19)/19,'valid')
bright=R-base[:,None]
zone=rs<360
m=sky&inbox&(((~zone)&(bright>9))|(zone&(R>185)&(rs>96)))
# drop thin/tiny components
lab=np.zeros((H,W),np.int32); n=0; keep=np.zeros((H,W),bool)
ys,xs=np.nonzero(m)
for y0,x0 in zip(ys,xs):
    if lab[y0,x0]: continue
    n+=1; q=deque([(y0,x0)]); lab[y0,x0]=n; pts=[]
    while q:
        y,x=q.popleft(); pts.append((y,x))
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1)):
            yy,xx=y+dy,x+dx
            if 0<=yy<H and 0<=xx<W and m[yy,xx] and not lab[yy,xx]:
                lab[yy,xx]=n; q.append((yy,xx))
    p=np.array(pts); h=np.ptp(p[:,0])+1; w=np.ptp(p[:,1])+1
    if len(pts)<40 or (max(h,w)/max(1,min(h,w))>6 and len(pts)<1500): continue
    keep[p[:,0],p[:,1]]=True
def box_blur(x,r):
    k=2*r+1
    c=np.cumsum(np.pad(x,((r+1,r),(0,0)) if x.ndim==2 else ((r+1,r),(0,0),(0,0)),mode='edge'),axis=0)
    x=(c[k:]-c[:-k])/k
    c=np.cumsum(np.pad(x,((0,0),(r+1,r)) if x.ndim==2 else ((0,0),(r+1,r),(0,0)),mode='edge'),axis=1)
    return (c[:,k:]-c[:,:-k])/k
def dilate(mk,r):
    return box_blur(mk.astype(np.float32),r)>0.0001
support=dilate(keep,10)&sky
rect=np.zeros((H,W),bool)
for x0,y0,x1,y1 in BOXES: rect[y0:y1,x0:x1]=True
yarc=405+(cols-400)*0.333
rect&=~((cols>380)&(cols<740)&(rows<yarc+26))     # keep the painted light arc
corridor=(cols>330)&(cols<740)&(np.abs(rows-(405+(cols-400)*0.333))<20)   # the painted arc
rectm=(rect|dilate(keep,7))
mask=rectm&sky&~corridor
# ---- fill the masked sky: multi-scale normalised blur over the unmasked pixels ----
known=((~mask)&(rows<(top[None,:]-10))).astype(np.float32)
filled=a.copy()
est=np.zeros_like(a); wsum=np.zeros((H,W),np.float32)
valid=known[...,None]
kn=known[...,None]>0
rowmean=np.zeros((H,3),np.float32)
for y in range(H):
    sel=known[y]>0
    rowmean[y]=a[y][sel].mean(0) if sel.sum()>20 else (rowmean[y-1] if y else a[0,0])
fill=np.repeat(rowmean[:,None,:],W,axis=1).astype(np.float32)
for r in [160,80,40,20,10,5]:
    num=box_blur(box_blur(box_blur(a*valid,r),r),r)
    den=box_blur(box_blur(box_blur(valid[...,0],r),r),r)
    cand=num/np.maximum(den[...,None],1e-6)
    wgt=np.clip((den-0.02)*3.0,0,1)[...,None]
    fill=fill*(1-wgt)+cand*wgt
# near the horizon the sky is a plain haze gradient (lighter towards the hills): use the
# clean strip between the hills (x 690-1060) as the sky behind the low clouds
grad=np.zeros((H,3),np.float32)
for y in range(H):
    sel=known[y,690:1060]>0
    grad[y]=np.median(a[y,690:1060][sel],axis=0) if sel.sum()>30 else (grad[y-1] if y else a[0,0])
grad=np.apply_along_axis(lambda v:np.convolve(np.pad(v,7,mode='edge'),np.ones(15)/15,'valid'),0,grad)
wlow=np.clip((rows-340)/80.0,0,1)[...,None]
# ...plus a gentle sideways drift measured from the sky around each patch, so the patch
# matches its surroundings at the edges
resid=(a-grad[:,None,:])*valid
num=box_blur(box_blur(box_blur(resid,60),60),60)
den=box_blur(box_blur(box_blur(valid[...,0],60),60),60)
off=num/np.maximum(den[...,None],1e-3)*np.clip(den*4,0,1)[...,None]
lowfill=grad[:,None,:]+off
fill=fill*(1-wlow)+lowfill*wlow
# ring structure round the sun: radial profile of the residual (orig - smooth) over known pixels
smooth=fill.copy()
res=(a-smooth)
ring=(rs<360)&~mask&sky&(rows<(top[None,:]-10))
rbin=np.clip(rs.astype(int),0,400)
prof=np.zeros((401,3))
for r in range(401):
    sel=ring&(rbin==r)
    if sel.sum()>30: prof[r]=res[sel].mean(0)
prof=np.apply_along_axis(lambda v:np.convolve(np.pad(v,2,mode='edge'),np.ones(5)/5,'valid'),0,prof)
inring=mask&(rs<360)
fill[inring]=np.clip(fill[inring]+prof[rbin[inring]],0,255)
# soften the fill so it blends with its surroundings
plate=a.copy(); plate[mask]=fill[mask]
Image.fromarray(np.clip(plate,0,255).astype(np.uint8)).save('plate_raw.png')
# ---- sprites: premultiplied recovery  pix = a*C + (1-a)*bg ----
alpha=np.clip((R-fill[...,0])/np.maximum(255-fill[...,0],40),0,1)
alpha=np.where(support&mask,alpha,0)
# fade alpha to 0 at the mask edge so sprites have no hard border
edge=np.clip((box_blur(rectm.astype(np.float32),26)-0.5)/0.45,0,1)
# clouds cut by the picture's own edge fade out there instead of ending in a straight line
xs_=np.arange(W)[None,:].astype(np.float32)
edge=edge*np.clip(xs_/60.0,0,1)*np.clip((W-1-xs_)/60.0,0,1)
alpha*=np.minimum(edge*1.0,1.0)
alpha=np.clip(alpha*1.15,0,1)  # a bit of gain: R-difference understates thin edges
C=np.where(alpha[...,None]>0.02,(a-(1-alpha[...,None])*fill)/np.maximum(alpha[...,None],0.02),255)
C=np.clip(C,0,255)
np.save('alpha.npy',alpha); np.save('C.npy',C); np.save('fill.npy',fill); np.save('mask.npy',mask)
Image.fromarray((mask*255).astype(np.uint8)).save('mask_final.png')
print('mask px',mask.sum())
