"""The Frutiger Aero delivery truck (Blender bpy). Front = +X, ground at z = 0.
A round glossy white bubble van: big wrap-round glass canopy over the cab, an aqua swoosh
down each side, a glowing roof light, round lamps, chrome bumpers and fat glossy wheels
with aqua hubs. Wheels (Dark_Wheel*, Chrome_Hub*) each sit on their own origin at the axle,
so the game can spin them.
Run: python build_truck.py -- <out_dir>
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Matrix
import aero_kit as K

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
K.reset()

AXLE_Z = 1.35
WHEELS = [(4.1, 2.75), (4.1, -2.75), (-3.9, 2.75), (-3.9, -2.75)]

# Cargo box and the cab: two big soft pillows that melt into each other.
K.pillow("White", "Cargo", (9.6, 6.2, 5.8), (-1.9, 0, 4.25), exponent=3.2, n=8)
K.pillow("White", "Cab", (5.8, 6.0, 4.6), (3.7, 0, 3.15), exponent=2.5, n=8)
# Glass canopy over the cab (a squashed bubble), and a skirt under everything.
K.pillow("Bondi", "Canopy", (4.7, 5.5, 3.3), (4.4, 0, 4.4), exponent=2.3, n=8)
K.pillow("White", "Skirt", (13.6, 5.6, 1.6), (0.6, 0, 1.85), exponent=3.0, n=6)
K.pillow("Aqua", "Belt", (14.0, 6.35, 0.55), (0.6, 0, 2.45), exponent=3.4, n=6)

# Aqua swoosh down each side, and a round glowing badge.
for side in (1, -1):
    y = side * 3.13
    pts = [(-6.4 + 11.0 * i / 20, y, 4.1 + 1.0 * math.sin(math.pi * i / 20 * 1.6) - 0.4 * i / 20) for i in range(21)]
    K.tube("Aqua", "Swoosh", pts, 0.22)
    pts2 = [(-6.2 + 9.6 * i / 20, y, 3.3 + 0.9 * math.sin(math.pi * i / 20 * 1.5)) for i in range(21)]
    K.tube("Aqua", "Swoosh", pts2, 0.12)
    # bubbles on the side of the cargo box: glossy rings with see-through middles
    for bx, bz, br in ((-2.6, 5.0, 1.05), (-0.5, 5.9, 0.62), (-4.5, 5.95, 0.48), (-1.2, 4.0, 0.38)):
        K.torus("Aqua", "Bubble", br, 0.12, (bx, side * 3.12, bz), tilt_x=math.pi / 2)
        K.pillow("Bondi", "Bubble", (br * 1.9, 0.18, br * 1.9), (bx, side * 3.1, bz), exponent=2.0)
    # side mirrors
    K.tube("Chrome", "MirrorArm", [(5.2, side * 2.9, 4.0), (5.3, side * 3.5, 4.3)], 0.08)
    K.pillow("White", "Mirror", (0.35, 0.5, 0.75), (5.25, side * 3.6, 4.45), exponent=2.4)

# Roof light bar on the cab and a little aqua roof fin.
K.pillow("Lamp", "Roof", (1.3, 3.0, 0.5), (2.4, 0, 5.5), exponent=2.4)
K.pillow("Aqua", "Fin", (6.5, 0.6, 0.5), (-2.4, 0, 7.0), exponent=2.6)

# Lamps: round headlights, a glowing grille strip, tail lights.
for side in (1, -1):
    K.pillow("Lamp", "Headlight", (0.5, 1.2, 1.0), (6.55, side * 1.9, 2.75), exponent=2.2)
    K.pillow("Lamp", "Tail", (0.4, 0.9, 1.4), (-6.75, side * 2.3, 4.0), exponent=2.4)
K.pillow("Aqua", "Grille", (0.4, 2.0, 0.5), (6.6, 0, 2.55), exponent=2.6)
# Chrome bumpers, and the rear doors' seam.
K.pillow("Chrome", "Bumper", (1.0, 6.0, 0.8), (6.3, 0, 1.95), exponent=3.0)
K.pillow("Chrome", "Bumper", (0.9, 6.0, 0.8), (-6.55, 0, 1.95), exponent=3.0)
K.pillow("Aqua", "DoorSeam", (0.15, 0.2, 4.2), (-6.78, 0, 4.4), exponent=2.4)

# Wheels: built round the axle at the origin, then placed.
def wheel(x, y):
    bm = bmesh.new()
    major, minor, seg, ring = 0.95, 0.42, 40, 14
    rings = []
    for i in range(seg):
        u = 2 * math.pi * i / seg
        rings.append([bm.verts.new(((major + minor * math.cos(2 * math.pi * k / ring)) * math.cos(u),
                                    (major + minor * math.cos(2 * math.pi * k / ring)) * math.sin(u),
                                    minor * 1.25 * math.sin(2 * math.pi * k / ring))) for k in range(ring)])
    for i in range(seg):
        a, b = rings[i], rings[(i + 1) % seg]
        for k in range(ring):
            bm.faces.new([a[k], a[(k + 1) % ring], b[(k + 1) % ring], b[k]])
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
    K.finish("Dark", "Wheel", bm, (x, y, AXLE_Z))
    # hub: a domed aqua cap with a chrome ring, facing outwards
    bm = bmesh.new()
    prof = K.dome_profile(0.85, 0.35, z0=0.0, steps=8)
    seg = 28
    ringsv = []
    for r, z in prof:
        if r < 1e-4:
            ringsv.append([bm.verts.new((0, 0, z))])
        else:
            ringsv.append([bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for a, b in zip(ringsv, ringsv[1:]):
        if len(b) == 1:
            for k in range(seg):
                bm.faces.new([a[k], b[0], a[(k + 1) % seg]])
        else:
            for k in range(seg):
                bm.faces.new([a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]])
    side = 1 if y > 0 else -1
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(-side * math.pi / 2, 3, 'X'))
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, side * 0.42, 0))
    K.finish("Aqua", "HubWheel", bm, (x, y, AXLE_Z))

for x, y in WHEELS:
    wheel(x, y)
    # soft white wheel arch over each wheel
    K.torus("White", "Arch", 1.55, 0.3, (x, y * 1.02, AXLE_Z), segments=40, ring=10, tilt_x=math.pi / 2)

K.export(os.path.join(out, "Truck.glb"))
print("exported truck")
