"""Builds the game's NIGHT sky panorama (equirectangular, 4096 x 2048) from the painted night sky
(NightSkyArt.png). Same method as build_sky.py (the day sky): see that file.

How to run:  mkdir /tmp/night && cp NightSkyArt.png /tmp/night/art.png &&
             python3 build_sky_night.py /tmp/night ../../../godot/assets/sky/sky_panorama_night.jpg

Original description:

1. The painting is placed on the sky exactly like a camera photo (rectilinear, 100 degrees
   wide), so straight edges stay straight and nothing is stretched or warped.
2. The rest of the sky is filled in the same style: a blue gradient measured from the painting
   plus real cloud patches cut from the painting itself (stretched to cancel the distortion of
   the panorama format, so clouds look the same size and shape anywhere in the sky).
"""
import numpy as np, math, random, sys
from PIL import Image

S = sys.argv[1]
OUT = sys.argv[2]
W, H = 4096, 2048
HFOV = math.radians(100.0)
E0 = math.radians(6.0)          # elevation of the painting's centre
art = np.asarray(Image.open(S + '/art.png').convert('RGB')).astype(np.float32)
AH, AW, _ = art.shape
TH = math.tan(HFOV / 2)
TV = TH * AH / AW
PPD = W / 360.0

# ---- directions of every panorama pixel ----
xs = (np.arange(W) + 0.5) / W
ys = (np.arange(H) + 0.5) / H
theta = (xs - 0.5) * 2 * math.pi            # 0 = straight ahead
phi = (0.5 - ys) * math.pi                  # + = up

# ---- 1. sky gradient (measured from the painting's blue sky) ----
keys = [(90, (0, 12, 48)), (60, (1, 20, 64)), (37, (1, 28, 90)), (25, (1, 34, 102)),
        (10, (4, 50, 130)), (-5, (6, 70, 160)), (-25, (20, 95, 180)),
        (-60, (30, 100, 185)), (-90, (10, 60, 140))]
deg = np.degrees(phi)
grad = np.zeros((H, 3), np.float32)
kd = np.array([k[0] for k in keys], np.float32)[::-1]
kc = np.array([k[1] for k in keys], np.float32)[::-1]
for c in range(3):
    grad[:, c] = np.interp(deg, kd, kc[:, c])
canvas = np.repeat(grad[:, None, :], W, axis=1).astype(np.float32)

# ---- 2. cloud patches cut from the painting ----
POOLS = {
    'dense': [(300, 690, 1150, 887), (1560, 640, 1774, 887)],
    'mid': [(440, 500, 780, 610), (820, 530, 1150, 640)],
    'high': [(240, 285, 480, 420), (940, 280, 1200, 440)],
    'stars': [(620, 10, 900, 110), (430, 200, 700, 300), (1030, 10, 1130, 250)],
}
rng = random.Random(7)

def feather(w, h, e=0.30):
    ex = max(1, int(w * e)); ey = max(1, int(h * e))
    fx = np.minimum(np.minimum(np.arange(w) + 1, w - np.arange(w)), ex) / ex
    fy = np.minimum(np.minimum(np.arange(h) + 1, h - np.arange(h)), ey) / ey
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    return np.outer(fy, fx)[:, :, None]

def make_patch(pool, lat_deg):
    x0, y0, x1, y1 = rng.choice(POOLS[pool])
    pw = rng.randint(min(240, x1 - x0), x1 - x0)
    ph = rng.randint(min(150, y1 - y0), y1 - y0)
    cx = rng.randint(x0, x1 - pw); cy = rng.randint(y0, y1 - ph)
    p = art[cy:cy + ph, cx:cx + pw]
    if rng.random() < 0.5:
        p = p[:, ::-1]
    sc = rng.uniform(0.9, 1.3) * (PPD / 13.0)
    stretch = min(1.0 / max(math.cos(math.radians(abs(lat_deg))), 0.01), 4.0)
    nw = max(8, int(pw * sc * stretch)); nh = max(8, int(ph * sc))
    img = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8)).resize((nw, nh), Image.LANCZOS)
    return np.asarray(img).astype(np.float32)

def paste(patch, cx, cy, strength=1.0):
    h, w, _ = patch.shape
    # How cloudy each pixel is (clouds are the bright, un-blue parts), so the patch's own
    # blue background is dropped and the cloud sits on the sky gradient.
    r = patch[:, :, 0]
    r0 = np.percentile(r, 3)
    cloud = np.clip((r - r0) / max(215.0 - r0, 30.0), 0, 1)[:, :, None] ** 0.62
    m = feather(w, h) * strength * cloud
    for dx in (-W, 0, W):
        x0 = int(cx - w / 2) + dx
        y0 = int(cy - h / 2)
        sx0, sx1 = max(0, x0), min(W, x0 + w)
        sy0, sy1 = max(0, y0), min(H, y0 + h)
        if sx0 >= sx1 or sy0 >= sy1:
            continue
        px0, py0 = sx0 - x0, sy0 - y0
        sub = patch[py0:py0 + (sy1 - sy0), px0:px0 + (sx1 - sx0)]
        mm = m[py0:py0 + (sy1 - sy0), px0:px0 + (sx1 - sx0)]
        canvas[sy0:sy1, sx0:sx1] = canvas[sy0:sy1, sx0:sx1] * (1 - mm) + sub * mm

# (latitude from, to, pools, coverage)
BANDS = [
    (90, 62, ['stars'], 2.0),
    (62, 38, ['high', 'mid', 'stars'], 0.55),
    (38, 12, ['mid', 'dense'], 1.5),
    (12, -22, ['dense', 'dense', 'mid'], 3.4),
    (-22, -90, ['dense'], 4.2),
]
placed = []
for hi, lo, pools, cover in BANDS:
    area_deg2 = 360.0 * math.degrees(math.sin(math.radians(hi)) - math.sin(math.radians(lo))) if False else 360.0 * (math.sin(math.radians(hi)) - math.sin(math.radians(lo))) * 180 / math.pi
    patch_deg2 = (320 / PPD) * (210 / PPD)
    count = int(cover * area_deg2 / patch_deg2)
    for _ in range(count):
        # pick latitude with sphere-area weighting
        a, b = math.sin(math.radians(lo)), math.sin(math.radians(hi))
        lat = math.degrees(math.asin(rng.uniform(a, b)))
        lon = rng.uniform(-180, 180)
        placed.append((lat, lon, rng.choice(pools)))
placed.sort(key=lambda t: -t[0])          # far (high) first, near (low) on top
for lat, lon, pool in placed:
    cx = (lon / 360.0 + 0.5) * W
    cy = (0.5 - lat / 180.0) * H
    paste(make_patch(pool, lat), cx, cy)
print('placed', len(placed), 'patches')

# ---- 2b. a sprinkle of extra little stars across the upper sky (same soft white-blue as the painting's) ----
srng = np.random.RandomState(21)
STAR_COUNT = 5200
for _ in range(STAR_COUNT):
    lat = math.degrees(math.asin(srng.uniform(math.sin(math.radians(4)), 1.0)))      # above the horizon
    lon = srng.uniform(-180, 180)
    cx = (lon / 360.0 + 0.5) * W
    cy = (0.5 - lat / 180.0) * H
    stretch = min(1.0 / max(math.cos(math.radians(lat)), 0.02), 6.0)                # (the panorama stretches sideways near the top)
    bright = srng.uniform(0.25, 1.0) ** 2.2
    size = srng.uniform(0.7, 1.6)
    fade = np.clip((lat - 4) / 22.0, 0, 1)                                          # fewer, fainter near the clouds
    if srng.rand() > 0.25 + 0.75 * fade:
        continue
    rx = int(size * stretch * 2.2) + 2; ry = int(size * 2.2) + 2
    for dx in (-W, 0, W):
        xs0 = int(cx) + dx - rx; xs1 = int(cx) + dx + rx + 1
        if xs1 <= 0 or xs0 >= W:
            continue
        ys0 = max(0, int(cy) - ry); ys1 = min(H, int(cy) + ry + 1)
        xa = max(0, xs0); xb = min(W, xs1)
        gx = (np.arange(xa, xb) - (cx + dx)) / (size * stretch)
        gy = (np.arange(ys0, ys1) - cy) / size
        glow = np.exp(-(gx[None, :] ** 2 + gy[:, None] ** 2) * 1.6) * bright
        tint = np.array([215, 232, 255], np.float32)
        canvas[ys0:ys1, xa:xb] = canvas[ys0:ys1, xa:xb] * (1 - glow[:, :, None]) + tint * glow[:, :, None]

# ---- 3. the painting itself, wrapped round the horizon like a panorama photo ----
# Vertical lines stay vertical and the picture is never stretched: 140 degrees wide.
HSPAN = math.radians(140.0)
PXRAD = AW / HSPAN                     # painting pixels per radian (same both ways)
TH_ = np.tan(phi)[:, None] - math.tan(E0)
un = np.broadcast_to((theta[None, :] / HSPAN) + 0.5, (H, W))
vn = 0.5 - TH_ * PXRAD / AH
vn = np.broadcast_to(vn, (H, W))
inside = (un >= 0) & (un <= 1) & (vn >= 0) & (vn <= 1)
idx = np.nonzero(inside)
u = un[idx] * (AW - 1); v = vn[idx] * (AH - 1)
x0 = np.floor(u).astype(int); y0 = np.floor(v).astype(int)
x1 = np.minimum(x0 + 1, AW - 1); y1 = np.minimum(y0 + 1, AH - 1)
fx = (u - x0)[:, None]; fy = (v - y0)[:, None]
samp = (art[y0, x0] * (1 - fx) * (1 - fy) + art[y0, x1] * fx * (1 - fy) + art[y1, x0] * (1 - fx) * fy + art[y1, x1] * fx * fy)
edge = np.minimum(np.minimum(un[idx], 1 - un[idx]) / 0.10, np.minimum(vn[idx], 1 - vn[idx]) / 0.16)
wgt = np.clip(edge, 0, 1)
wgt = (wgt * wgt * (3 - 2 * wgt))[:, None]
canvas[idx] = canvas[idx] * (1 - wgt) + samp * wgt

img = Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8))
img.save(OUT, quality=94)
img.resize((1600, 800), Image.LANCZOS).save(S + '/preview.png')
# where the painted moon ends up (direction in panorama coordinates, forward = +Z)
sx, sy = 332, 122
th = ((sx / AW) - 0.5) * HSPAN
tn = math.tan(E0) + (0.5 - sy / AH) * AH / PXRAD
ph = math.atan(tn)
d = (math.cos(ph) * math.sin(th), math.sin(ph), math.cos(ph) * math.cos(th))
print('moon direction (x,y,z):', [round(x, 4) for x in d], 'elevation', round(math.degrees(ph), 1))
