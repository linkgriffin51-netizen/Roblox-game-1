"""Y2K / Frutiger Aero furniture for the glass house (Blender, Z up, 1 unit = 1 stud).

Everything is soft and rounded: superellipsoid "pillows", lathed (turned) shapes and tubes,
no plain boxes. Pieces are named by look, which the game turns into materials:
  White_ glossy white, Aqua_ glossy aqua, Bondi_ see-through coloured plastic (like the old
  translucent computers), Chrome_ shiny metal, Glass_ glass, Lamp_ glowing, Screen_ the
  computer's screen (a live desktop drawn by a shader).
No images. Positions are in the house's space (Blender +Y is the game's -Z).

  - Desk on the east side (game +X) with an iMac-style translucent computer, keyboard, mouse,
    clear speakers, and a pod chair.
  - Round glass dinner table on the west side with four pod chairs.
  - A glass globe lamp hanging from the dome's crown.
  - A side table by the sofa with a see-through CD player.

Run: python build_furniture.py -- <out_dir>
"""
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

LOOKS = {}
def look(prefix, color, rough=0.12):
    if prefix not in LOOKS:
        m = bpy.data.materials.new(prefix)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Roughness"].default_value = rough
        LOOKS[prefix] = m
    return LOOKS[prefix]

COLORS = {
    "White": (0.95, 0.97, 1.0), "Aqua": (0.15, 0.7, 0.95), "Bondi": (0.0, 0.55, 0.65),
    "Chrome": (0.8, 0.82, 0.86), "Glass": (0.6, 0.85, 1.0), "Lamp": (0.6, 0.95, 1.0),
    "Screen": (0.3, 0.6, 0.95),
}
counter = {}


def finish(prefix, label, bm, location=(0, 0, 0), angle=0.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    key = f"{prefix}_{label}"
    counter[key] = counter.get(key, 0) + 1
    name = key if counter[key] == 1 else f"{key}{counter[key]}"
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(look(prefix, COLORS[prefix]))
    o.location = location
    o.rotation_euler = (0, 0, angle)
    return o


def pillow(prefix, label, size, location, angle=0.0, exponent=2.6, n=6):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    for v in bm.verts:
        d = v.co.normalized()
        p = Vector([math.copysign(abs(c) ** (2.0 / exponent), c) for c in d])
        v.co = Vector((p.x * size[0] / 2, p.y * size[1] / 2, p.z * size[2] / 2))
    return finish(prefix, label, bm, location, angle)


def lathe(prefix, label, profile, location, segments=32, angle=0.0):
    """Turn a (radius, height) outline round the vertical axis."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-4:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / segments), r * math.sin(2 * math.pi * k / segments), z)) for k in range(segments)])
    for a, b in zip(rings, rings[1:]):
        if len(a) == 1 and len(b) == 1:
            continue
        if len(a) == 1:
            for k in range(segments):
                bm.faces.new([a[0], b[k], b[(k + 1) % segments]])
        elif len(b) == 1:
            for k in range(segments):
                bm.faces.new([a[k], b[0], a[(k + 1) % segments]])
        else:
            for k in range(segments):
                k2 = (k + 1) % segments
                bm.faces.new([a[k], a[k2], b[k2], b[k]])
    return finish(prefix, label, bm, location, angle)


def round_profile(radius, height, bevel=0.2, steps=5, z0=0.0):
    """A disc with soft rounded edges, as a lathe outline."""
    pts = [(0.0, z0)]
    for i in range(steps + 1):
        a = -math.pi / 2 + (math.pi / 2) * i / steps
        pts.append((radius - bevel + bevel * math.cos(a), z0 + bevel + bevel * math.sin(a)))
    for i in range(steps + 1):
        a = (math.pi / 2) * i / steps
        pts.append((radius - bevel + bevel * math.cos(a), z0 + height - bevel + bevel * math.sin(a)))
    pts.append((0.0, z0 + height))
    return pts


def torus(prefix, label, major, minor, location, segments=40, ring=12, angle=0.0, tilt=0.0):
    bm = bmesh.new()
    rings = []
    for i in range(segments):
        u = 2 * math.pi * i / segments
        rings.append([bm.verts.new(((major + minor * math.cos(2 * math.pi * k / ring)) * math.cos(u),
                                    (major + minor * math.cos(2 * math.pi * k / ring)) * math.sin(u),
                                    minor * math.sin(2 * math.pi * k / ring))) for k in range(ring)])
    for i in range(segments):
        a, b = rings[i], rings[(i + 1) % segments]
        for k in range(ring):
            k2 = (k + 1) % ring
            bm.faces.new([a[k], a[k2], b[k2], b[k]])
    if tilt:
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(tilt, 3, 'Y'))
    return finish(prefix, label, bm, location, angle)


def tube(prefix, label, points, radius, m=12):
    bm = bmesh.new()
    rings = []
    n = len(points)
    for i, p in enumerate(points):
        a, b = points[max(i - 1, 0)], points[min(i + 1, n - 1)]
        t = (Vector(b) - Vector(a)).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(ref).normalized()
        w = u.cross(t).normalized()
        rings.append([bm.verts.new(Vector(p) + (u * math.cos(2 * math.pi * k / m) + w * math.sin(2 * math.pi * k / m)) * radius) for k in range(m)])
    for i in range(n - 1):
        for k in range(m):
            k2 = (k + 1) % m
            bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
    for ring, end in ((rings[0], points[0]), (rings[-1], points[-1])):
        c = bm.verts.new(end)
        for k in range(m):
            bm.faces.new([ring[k], ring[(k + 1) % m], c])
    return finish(prefix, label, bm)


def rot(x, y, angle):
    return (x * math.cos(angle) - y * math.sin(angle), x * math.sin(angle) + y * math.cos(angle))


def pod_chair(cx, cy, facing, label):
    """A Y2K pod chair: chrome stem on a round base, aqua seat, rounded white shell behind.
    `facing` is the direction the sitter looks (radians, 0 = +X)."""
    lathe("White", f"{label}Base", round_profile(0.95, 0.22, 0.1), (cx, cy, 0.0))
    lathe("Chrome", f"{label}Stem", [(0.0, 0.2), (0.14, 0.2), (0.11, 0.7), (0.11, 1.05), (0.22, 1.2), (0.0, 1.2)], (cx, cy, 0.0), segments=20)
    pillow("Aqua", f"{label}Seat", (1.7, 1.7, 0.45), (cx, cy, 1.35), facing, exponent=2.8)
    bx, by = rot(-0.85, 0.0, facing)
    pillow("White", f"{label}Back", (0.45, 1.8, 1.9), (cx + bx, cy + by, 2.2), facing, exponent=2.6)
    for side in (-1, 1):
        ax, ay = rot(-0.1, side * 0.95, facing)
        pillow("White", f"{label}Arm", (1.5, 0.35, 0.6), (cx + ax, cy + ay, 1.75), facing, exponent=2.6)


# ---------------------------------------------------------------- desk + computer
DX, DY = 12.5, 2.0          # desk centre (game x = 12.5, z = -2)
TOP = 2.3
pillow("White", "DeskTop", (3.6, 8.2, 0.36), (DX, DY, TOP - 0.18), exponent=3.4, n=7)
pillow("Aqua", "DeskEdge", (3.75, 8.35, 0.12), (DX, DY, TOP - 0.36), exponent=3.4, n=6)
for side in (-1, 1):
    pillow("Bondi", "DeskLeg", (3.1, 0.38, TOP - 0.4), (DX, DY + side * 3.7, (TOP - 0.4) / 2), exponent=3.2)
tube("Chrome", "DeskBar", [(DX + 0.6, DY - 3.6, 0.55), (DX + 0.6, DY + 3.6, 0.55)], 0.1)
pillow("White", "DeskDrawer", (2.6, 2.0, 0.7), (DX + 0.2, DY + 2.3, TOP - 0.75), exponent=3.0)
pillow("Aqua", "DeskDrawerHandle", (0.12, 0.9, 0.12), (DX - 1.12, DY + 2.3, TOP - 0.75), exponent=2.4, n=4)

# iMac-style computer facing -X (towards the chair)
MX, MY, MZ = DX + 0.5, DY - 0.4, TOP + 1.3
pillow("Bondi", "ComputerShell", (2.5, 2.7, 2.4), (MX + 0.15, MY, MZ), exponent=2.5, n=8)
pillow("White", "ComputerBezel", (0.35, 2.45, 2.05), (MX - 0.95, MY, MZ + 0.1), exponent=3.6, n=6)
# the screen: a gently curved panel with UVs (the game draws a desktop on it)
bm = bmesh.new()
uv = bm.loops.layers.uv.new()
W, H, NU, NV = 1.95, 1.55, 12, 10
grid = [[bm.verts.new((-0.08 * (1 - 0.5 * ((2 * i / NU - 1) ** 2 + (2 * j / NV - 1) ** 2)), (i / NU - 0.5) * W, (j / NV - 0.5) * H)) for i in range(NU + 1)] for j in range(NV + 1)]
for j in range(NV):
    for i in range(NU):
        f = bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
        for loop, (ii, jj) in zip(f.loops, [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]):
            loop[uv].uv = (1 - ii / NU, jj / NV)
screen = finish("Screen", "Computer", bm, (MX - 1.13, MY, MZ + 0.15))
torus("Aqua", "ComputerHandle", 0.45, 0.09, (MX + 0.15, MY, MZ + 1.25), tilt=math.pi / 2, angle=0.0)
lathe("Bondi", "ComputerFoot", round_profile(0.75, 0.18, 0.08), (MX + 0.1, MY, TOP))
lathe("Chrome", "ComputerNeck", [(0.0, 0.0), (0.22, 0.0), (0.18, 0.25), (0.0, 0.25)], (MX + 0.1, MY, TOP + 0.15), segments=16)
pillow("Aqua", "PowerLight", (0.06, 0.18, 0.06), (MX - 1.15, MY, MZ - 0.8), exponent=2.0, n=3)
# keyboard, mouse, speakers
pillow("White", "Keyboard", (0.95, 2.7, 0.16), (DX - 1.05, MY, TOP + 0.08), exponent=3.0)
pillow("Bondi", "KeyboardRim", (1.05, 2.8, 0.08), (DX - 1.05, MY, TOP + 0.03), exponent=3.0)
for row in range(3):
    pillow("White", "Keys", (0.18, 2.3, 0.1), (DX - 1.35 + row * 0.27, MY, TOP + 0.2), exponent=2.4, n=4)
pillow("Bondi", "Mouse", (0.5, 0.33, 0.2), (DX - 1.0, MY + 1.9, TOP + 0.1), exponent=2.2, n=5)
for side in (-1, 1):
    lathe("Glass", "Speaker", [(0.0, 0.0), (0.32, 0.0), (0.36, 0.3), (0.34, 1.6), (0.24, 1.85), (0.0, 1.9)], (MX - 0.2, MY + side * 2.15, TOP), segments=20)
    lathe("Chrome", "SpeakerCore", [(0.0, 0.1), (0.14, 0.1), (0.14, 1.5), (0.0, 1.6)], (MX - 0.2, MY + side * 2.15, TOP), segments=12)
    torus("Bondi", "SpeakerRing", 0.33, 0.05, (MX - 0.2, MY + side * 2.15, TOP + 0.9))
pod_chair(DX - 3.0, DY, 0.0, "DeskChair")

# ---------------------------------------------------------------- dinner table
TX, TY = -10.5, 1.0
TT = 2.3
lathe("Glass", "TableTop", round_profile(3.2, 0.16, 0.07), (TX, TY, TT - 0.16), segments=48)
torus("Chrome", "TableRim", 3.2, 0.09, (TX, TY, TT - 0.08), segments=64)
lathe("Chrome", "TableStem", [(0.0, 0.15), (0.3, 0.15), (0.2, 0.6), (0.18, TT - 0.6), (0.45, TT - 0.25), (0.0, TT - 0.2)], (TX, TY, 0.0), segments=24)
pillow("Bondi", "TableBulb", (1.1, 1.1, 0.9), (TX, TY, 1.05), exponent=2.0, n=6)
lathe("White", "TableBase", round_profile(1.5, 0.28, 0.12), (TX, TY, 0.0), segments=40)
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    cx, cy = TX + 4.6 * math.cos(a), TY + 4.6 * math.sin(a)
    pod_chair(cx, cy, a + math.pi, f"DinnerChair{k}")
# a little glass bowl with aqua orbs in the middle of the table
lathe("Glass", "Bowl", [(0.0, 0.0), (0.5, 0.0), (0.85, 0.25), (1.0, 0.55), (0.95, 0.6), (0.8, 0.3), (0.45, 0.08), (0.0, 0.08)], (TX, TY, TT), segments=32)
for k, (ox, oy) in enumerate([(0.25, 0.1), (-0.2, 0.2), (0.0, -0.28)]):
    pillow("Aqua", "Orb", (0.42, 0.42, 0.42), (TX + ox, TY + oy, TT + 0.32), exponent=2.0, n=4)

# ---------------------------------------------------------------- hanging lamp
LZ = 13.9
tube("Chrome", "LampCord", [(0, 0, 21.0), (0, 0, LZ + 1.45)], 0.07, m=8)
lathe("Chrome", "LampCap", [(0.0, LZ + 1.8), (0.18, LZ + 1.8), (0.55, LZ + 1.45), (0.62, LZ + 1.3), (0.0, LZ + 1.3)], (0, 0, 0), segments=24)
lathe("Glass", "LampGlobe", [(0.0, LZ - 1.5)] + [(1.5 * math.sin(math.pi * i / 16), LZ - 1.5 * math.cos(math.pi * i / 16)) for i in range(1, 16)] + [(0.0, LZ + 1.5)], (0, 0, 0), segments=32)
pillow("Lamp", "LampCore", (1.2, 1.2, 1.2), (0, 0, LZ), exponent=2.0, n=6)
torus("Bondi", "LampBand", 1.52, 0.12, (0, 0, LZ), segments=48)
torus("White", "LampRing", 0.62, 0.1, (0, 0, LZ + 1.3), segments=32)

# ---------------------------------------------------------------- side table + CD player
SX, SY = 7.2, -12.0
lathe("Glass", "SideTableTop", round_profile(1.4, 0.14, 0.06), (SX, SY, 2.0), segments=40)
torus("Chrome", "SideTableRim", 1.4, 0.07, (SX, SY, 2.07), segments=48)
lathe("Chrome", "SideTableStem", [(0.0, 0.1), (0.12, 0.1), (0.1, 2.0), (0.0, 2.0)], (SX, SY, 0.0), segments=16)
lathe("Bondi", "SideTableBase", round_profile(0.9, 0.22, 0.1), (SX, SY, 0.0), segments=32)
lathe("Bondi", "CDPlayer", round_profile(0.78, 0.22, 0.09), (SX, SY, 2.14), segments=40)
lathe("Chrome", "CD", [(0.0, 0.0), (0.62, 0.0), (0.62, 0.02), (0.0, 0.02)], (SX, SY, 2.37), segments=40)
lathe("Glass", "CDLid", [(0.0, 0.0), (0.76, 0.0), (0.7, 0.08), (0.4, 0.14), (0.0, 0.16)], (SX, SY, 2.36), segments=40)
pillow("Aqua", "CDButton", (0.18, 0.18, 0.08), (SX + 0.55, SY + 0.35, 2.4), exponent=2.0, n=3)

tris = 0
for o in bpy.context.scene.objects:
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
print("furniture objects:", len(bpy.context.scene.objects), "triangles:", tris)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Furniture.glb"), export_format='GLB', export_yup=True, use_selection=True, export_apply=True)
print("exported")
