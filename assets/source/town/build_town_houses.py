"""Six Frutiger Aero houses for the delivery town (Blender bpy). Exterior only.

Each house is a group (an empty named TownHouse_<n>) built round its own origin, ground at
z = 0, with its front porch facing +X (the game turns each one to face the road). Every porch
has a deck, steps, a canopy, a front door, lamps and a bench; an empty named PorchSeat_<n>
marks where a character will sit later.

  1 Tower   - two stacked round tiers, glass ribbon windows, a big glass dome on top, and a
              domed pod on the side.
  2 Bubbles - three round pods of different sizes, each under its own glass dome, joined
              by glass tubes.
  3 Wave    - a long low house under a swooping wave roof, with a glass dome atrium.
  4 Dome    - a white ring base under one huge glass dome with a little tree inside and an
              arched portal at the front.
  5 Saucer  - a round core holding up a wide flying-saucer floor with a glass dome; the
              saucer shades the porch.
  6 Stack   - three soft slabs stacked at angles, glass ribbons on each, a dome on top and a
              green roof garden.
Run: python build_town_houses.py -- <out_dir>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import aero_kit as K
from aero_kit import pillow, lathe, round_profile, dome_profile, torus, tube

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
K.reset()


def marker(name, location):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = location
    e.parent = K.PARENT[0]


def standing_ring(prefix, label, major, minor, location):
    """A torus standing up, facing +X (for arches and round windows on +X walls)."""
    o = torus(prefix, label, major, minor, (0, 0, 0), segments=48, ring=12)
    o.location = location
    o.rotation_euler = (0, math.pi / 2, 0)
    return o


def porch(n, x_front, width, depth=6.0, h=1.1, canopy_h=8.5, roof=True):
    """Deck, steps, door, canopy on chrome posts, lamps, railings and a bench."""
    xc = x_front + depth / 2 - 0.3
    pillow("Floor", "Deck", (depth + 0.6, width, h), (xc, 0, h / 2), exponent=3.6)
    pillow("Aqua", "DeckEdge", (depth + 0.9, width + 0.3, 0.35), (xc, 0, h - 0.4), exponent=3.6)
    for i, (sx, sh) in enumerate(((1.6, h * 0.66), (1.6, h * 0.33))):
        pillow("Floor", "Step", (sx, width * 0.45, sh), (x_front + depth + 0.5 + i * 1.5, 0, sh / 2), exponent=3.4)
    # the front door (closed), with a glowing ring round it
    pillow("Aqua", "Door", (0.7, 3.6, 7.0), (x_front - 0.05, 0, h + 3.5), exponent=3.0)
    pillow("Lamp", "DoorLight", (0.5, 4.4, 0.35), (x_front + 0.15, 0, h + 7.4), exponent=2.6)
    if roof:
        pillow("White", "Canopy", (depth + 1.6, width + 1.2, 0.6), (xc + 0.4, 0, canopy_h), exponent=3.4)
        pillow("Lamp", "CanopyGlow", (depth + 1.0, width + 0.6, 0.18), (xc + 0.4, 0, canopy_h - 0.35), exponent=3.2)
        for sy in (-1, 1):
            tube("Chrome", "Post", [(x_front + depth - 0.2, sy * (width / 2 - 0.5), h), (x_front + depth - 0.2, sy * (width / 2 - 0.5), canopy_h)], 0.22)
    # railings down the sides of the deck, with lamp globes on the corners
    for sy in (-1, 1):
        y = sy * (width / 2 - 0.25)
        tube("Chrome", "Rail", [(x_front + 0.4, y, h + 2.2), (x_front + depth - 0.4, y, h + 2.2)], 0.1)
        for xx in (x_front + 0.6, x_front + depth - 0.6):
            tube("Chrome", "Baluster", [(xx, y, h), (xx, y, h + 2.2)], 0.09)
        lathe("Lamp", "Globe", [(0, 0), (0.35, 0.05), (0.5, 0.45), (0.35, 0.85), (0, 0.9)], (x_front + depth - 0.6, y, h + 2.25), segments=16)
    # a bench against the wall, beside the door
    by = width * 0.28
    pillow("Aqua", "BenchSeat", (1.6, width * 0.3, 0.55), (x_front + 1.1, by, h + 1.5), exponent=3.0)
    pillow("White", "BenchBack", (0.5, width * 0.3, 1.8), (x_front + 0.45, by, h + 2.5), exponent=3.0)
    for sy in (-1, 1):
        tube("Chrome", "BenchLeg", [(x_front + 1.1, by + sy * width * 0.12, h), (x_front + 1.1, by + sy * width * 0.12, h + 1.3)], 0.1)
    marker(f"PorchSeat_{n}", (x_front + 1.2, by, h + 1.8))


# ---------------------------------------------------------------- 1 Tower
K.group("TownHouse_1")
lathe("White", "Tier", round_profile(9.5, 10.0, 1.6), (0, 0, 0), segments=56)
lathe("White", "Tier", round_profile(7.6, 9.0, 1.6), (-1.2, 0, 10.0), segments=56)
torus("Aqua", "Band", 9.5, 0.35, (0, 0, 10.0))
torus("Aqua", "Band", 7.6, 0.3, (-1.2, 0, 19.0))
torus("Bondi", "Ribbon", 9.45, 0.95, (0, 0, 6.5), segments=56)
torus("Bondi", "Ribbon", 7.55, 0.9, (-1.2, 0, 15.0), segments=56)
lathe("Glass", "Dome", dome_profile(7.0, 7.5, z0=19.0), (-1.2, 0, 0), segments=48)
torus("Lamp", "DomeRing", 7.05, 0.25, (-1.2, 0, 19.15))
lathe("Chrome", "Spire", [(0, 0), (0.35, 0), (0.12, 3.5), (0, 3.6)], (-1.2, 0, 26.4), segments=12)
lathe("Lamp", "SpireTip", [(0, 0), (0.4, 0.1), (0.5, 0.5), (0.4, 0.9), (0, 1.0)], (-1.2, 0, 29.8), segments=16)
# side pod with its own little dome
lathe("White", "Pod", round_profile(5.0, 6.0, 1.4), (-3.0, 9.5, 0), segments=40)
lathe("Glass", "PodDome", dome_profile(4.6, 4.2, z0=6.0), (-3.0, 9.5, 0), segments=36)
torus("Lime", "PodBand", 5.0, 0.3, (-3.0, 9.5, 6.0))
porch(1, 9.3, 10.0)

# ---------------------------------------------------------------- 2 Bubbles
K.group("TownHouse_2")
for (x, y, r, hh, dh) in ((0, 0, 6.5, 6.5, 6.0), (-4.0, 8.0, 4.8, 5.0, 4.8), (-3.0, -8.0, 4.2, 4.5, 4.2)):
    lathe("White", "Pod", round_profile(r, hh, 1.6), (x, y, 0), segments=48)
    torus("Bondi", "Ribbon", r - 0.05, 0.7, (x, y, hh * 0.55), segments=48)
    lathe("Glass", "Dome", dome_profile(r - 0.3, dh, z0=hh), (x, y, 0), segments=40)
    torus("Lime", "Band", r - 0.2, 0.3, (x, y, hh))
    lathe("Lamp", "Cap", [(0, 0), (0.45, 0.1), (0.6, 0.6), (0.45, 1.1), (0, 1.2)], (x, y, hh + dh - 0.2), segments=16)
tube("Glass", "Link", [(-1.5, 3.0, 3.0), (-3.0, 5.5, 3.0)], 1.6, m=20)
tube("Glass", "Link", [(-1.5, -3.0, 3.0), (-2.5, -5.0, 3.0)], 1.5, m=20)
porch(2, 6.4, 9.0, canopy_h=7.8)

# ---------------------------------------------------------------- 3 Wave
K.group("TownHouse_3")
pillow("White", "Body", (16.0, 32.0, 8.0), (0, 0, 4.0), exponent=3.2, n=8)
pillow("Bondi", "Ribbon", (0.5, 24.0, 3.2), (7.9, 0, 5.0), exponent=3.0)
pillow("Bondi", "Ribbon", (0.5, 24.0, 3.2), (-7.9, 0, 5.0), exponent=3.0)
# the wave roof: a soft slab that rises and falls along the house
bm = bmesh.new()
NX, NY = 10, 40
LX, LY = 20.0, 36.0
def wave_z(v):
    return 9.0 + 2.6 * math.sin(v * math.pi * 2.2 + 0.4)
top, bot = [], []
for j in range(NY + 1):
    v = j / NY
    rowt, rowb = [], []
    for i in range(NX + 1):
        u = i / NX
        x = (u - 0.5) * LX
        y = (v - 0.5) * LY
        edge = math.sin(math.pi * u) ** 0.35 * math.sin(math.pi * v) ** 0.35
        z = wave_z(v) - 1.4 * (1 - math.sin(math.pi * u))
        rowt.append(bm.verts.new((x, y, z + 0.5 * edge + 0.1)))
        rowb.append(bm.verts.new((x, y, z - 0.5 * edge - 0.1)))
    top.append(rowt); bot.append(rowb)
for j in range(NY):
    for i in range(NX):
        bm.faces.new([top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i]])
        bm.faces.new([bot[j][i], bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1]])
for j in range(NY):
    for i in (0, NX):
        bm.faces.new([top[j][i], top[j + 1][i], bot[j + 1][i], bot[j][i]])
for i in range(NX):
    for j in (0, NY):
        bm.faces.new([top[j][i], bot[j][i], bot[j][i + 1], top[j][i + 1]])
K.finish("White", "WaveRoof", bm)
for y in (-13.0, 0.0, 13.0):
    tube("Chrome", "Strut", [(6.5, y, 7.8), (6.5, y, wave_z(y / LY + 0.5) - 0.6)], 0.25)
lathe("Glass", "Atrium", dome_profile(6.0, 7.0, z0=7.5), (-1.5, 9.0, 0), segments=44)
torus("Aqua", "AtriumRing", 6.0, 0.35, (-1.5, 9.0, 7.6))
pillow("Aqua", "Stripe", (16.3, 32.3, 0.45), (0, 0, 1.3), exponent=3.4)
porch(3, 8.0, 16.0, depth=7.0, canopy_h=8.0, roof=False)
# a long glowing sill under the wave instead of a canopy
pillow("Lamp", "Sill", (0.4, 18.0, 0.3), (8.25, 0, 7.6), exponent=3.0)

# ---------------------------------------------------------------- 4 Dome
K.group("TownHouse_4")
lathe("White", "Base", round_profile(11.5, 5.0, 1.8), (0, 0, 0), segments=64)
torus("Bondi", "Ribbon", 11.45, 0.8, (0, 0, 2.8), segments=64)
lathe("Glass", "BigDome", dome_profile(11.0, 11.5, z0=5.0), (0, 0, 0), segments=64)
torus("Aqua", "DomeRing", 11.1, 0.45, (0, 0, 5.1), segments=64)
for a in range(6):   # glossy ribs over the dome
    ang = a * math.pi / 6
    pts = [(11.0 * math.cos(t) * math.cos(ang), 11.0 * math.cos(t) * math.sin(ang), 5.0 + 11.5 * math.sin(t)) for t in [math.pi * k / 24 for k in range(25)]]
    tube("Chrome", "Rib", pts, 0.12, m=8)
tube("Chrome", "TreeTrunk", [(-1.0, 0, 5.0), (-1.0, 0, 9.5)], 0.35)
pillow("Lime", "TreeTop", (5.0, 5.0, 4.2), (-1.0, 0, 11.0), exponent=2.0)
pillow("Lime", "TreeTop", (3.2, 3.2, 2.8), (-0.2, 1.4, 13.2), exponent=2.0)
lathe("Lamp", "Crown", [(0, 0), (0.6, 0.1), (0.8, 0.8), (0.6, 1.5), (0, 1.6)], (0, 0, 16.3), segments=16)
standing_ring("White", "Portal", 4.8, 0.8, (11.6, 0, 1.6))
porch(4, 11.4, 9.0, depth=6.0, roof=False)

# ---------------------------------------------------------------- 5 Saucer
K.group("TownHouse_5")
lathe("White", "Core", round_profile(7.0, 8.5, 1.6), (0, 0, 0), segments=48)
torus("Bondi", "Ribbon", 6.95, 0.8, (0, 0, 4.8), segments=48)
lens = [(0, 8.6)]
for k in range(1, 25):
    t = k / 24
    r = 15.0 * math.sin(t * math.pi / 2)
    lens.append((r, 8.6 + 0.9 * (1 - t) - 0.2))
for k in range(24, -1, -1):
    t = k / 24
    r = 15.0 * math.sin(t * math.pi / 2)
    lens.append((r, 10.2 + 2.6 * (1 - t ** 2)))
lathe("White", "Saucer", lens, (0, 0, 0), segments=64)
torus("Lamp", "Rim", 15.0, 0.35, (0, 0, 9.7), segments=64)
torus("Bondi", "SaucerWindows", 13.2, 0.55, (0, 0, 11.0), segments=64)
lathe("Glass", "Dome", dome_profile(7.5, 6.5, z0=12.4), (0, 0, 0), segments=48)
torus("Aqua", "DomeRing", 7.5, 0.35, (0, 0, 12.5))
for a in (0.9, 2.95, 5.0):
    tube("Chrome", "Leg", [(5.5 * math.cos(a), 5.5 * math.sin(a), 8.5), (12.0 * math.cos(a), 12.0 * math.sin(a), 0.0)], 0.35)
    lathe("Aqua", "Foot", round_profile(1.0, 0.4, 0.15), (12.0 * math.cos(a), 12.0 * math.sin(a), 0), segments=20)
porch(5, 6.9, 9.0, depth=6.5, roof=False)

# ---------------------------------------------------------------- 6 Stack
K.group("TownHouse_6")
pillow("White", "Slab", (20.0, 26.0, 6.5), (0, 0, 3.25), exponent=3.6, n=8)
pillow("Bondi", "Ribbon", (0.5, 20.0, 2.8), (9.95, 0, 3.6), exponent=3.0)
pillow("White", "Slab", (17.0, 21.0, 5.8), (-3.0, 4.0, 9.4), angle=math.radians(12), exponent=3.6, n=8)
pillow("Aqua", "SlabTrim", (17.3, 21.3, 0.4), (-3.0, 4.0, 6.55), angle=math.radians(12), exponent=3.6)
pillow("Bondi", "Ribbon", (0.5, 16.0, 2.6), (5.3, 5.8, 9.6), angle=math.radians(12), exponent=3.0)
pillow("White", "Slab", (13.0, 15.0, 5.2), (-1.0, -3.5, 14.9), angle=math.radians(-10), exponent=3.6, n=8)
pillow("Aqua", "SlabTrim", (13.3, 15.3, 0.4), (-1.0, -3.5, 12.35), angle=math.radians(-10), exponent=3.6)
pillow("Bondi", "Ribbon", (0.5, 11.0, 2.4), (5.4, -4.6, 15.0), angle=math.radians(-10), exponent=3.0)
lathe("Glass", "Dome", dome_profile(5.2, 5.0, z0=17.5), (-1.0, -3.5, 0), segments=40)
torus("Lamp", "DomeRing", 5.25, 0.25, (-1.0, -3.5, 17.6))
pillow("Lime", "Garden", (7.0, 8.0, 1.6), (-5.0, 9.0, 12.6), exponent=2.2)
pillow("Lime", "Garden", (4.0, 4.5, 1.6), (-8.0, 5.0, 12.8), exponent=2.0)
porch(6, 10.0, 12.0, depth=7.0, canopy_h=8.0)

K.export(os.path.join(out, "TownHouses.glb"))
print("exported houses")
