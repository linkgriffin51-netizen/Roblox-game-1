"""Builds the Frutiger Aero glass house around the sky platform (Blender, Z up, 1 unit = 1 stud).

Plan: a rounded square ("squircle") ring of walls round the 30 x 30 platform:
  - a pillowy white plinth and a glossy white lower wall,
  - a soft aqua tube running along the top of the lower wall,
  - a tall band of glass, split by pillowy white columns,
  - a rounded white top beam,
  - an arched doorway on the +Y side (that is the game's -Z, behind where you arrive),
  - a glass dome roof with white ribs and a crown,
  - an interior floor, a pillowy porch and two glowing lamps by the door.
Every piece is swept along curves or shaped as soft superellipsoids, so there are no plain boxes.
Objects are named by material: White_*, Aqua_*, Glass_*, Lamp_*, Floor_*.
No textures, so Godot never has to import an image.

Run: python build_house.py -- <out_dir>
"""
import bpy, bmesh, math, sys, os
from mathutils import Vector

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

N_EXP = 6.0        # how square the plan is (2 = circle, higher = squarer)
WALL = 18.6        # wall centre line, half-size
DOOR = 4.3         # door half-width
PATH_PTS = 200

MATS = {}
def mat(name, color, rough=0.15, alpha=1.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND' if hasattr(m, "blend_method") else None
    MATS[name] = m
    return m

WHITE = ("White", (0.95, 0.97, 1.0), 0.12)
AQUA = ("Aqua", (0.15, 0.7, 0.95), 0.1)
GLASS = ("Glass", (0.6, 0.85, 1.0), 0.02)
LAMP = ("Lamp", (0.6, 0.95, 1.0), 0.1)
FLOOR = ("Floor", (0.85, 0.94, 1.0), 0.18)


def new_obj(name, bm, look):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat(look[0], look[1], look[2]))
    return o


def squircle(a, n, t):
    c, s = math.cos(t), math.sin(t)
    return (a * math.copysign(abs(c) ** (2 / n), c), a * math.copysign(abs(s) ** (2 / n), s))


def resample_loop(a, n, count):
    """Evenly spaced points round the squircle (by length, not by angle)."""
    dense = [squircle(a, n, 2 * math.pi * i / 4000) for i in range(4000)]
    seg = [math.dist(dense[i], dense[(i + 1) % 4000]) for i in range(4000)]
    total = sum(seg)
    pts, acc, j = [], 0.0, 0
    for k in range(count):
        target = total * k / count
        while acc + seg[j] < target:
            acc += seg[j]
            j += 1
        f = (target - acc) / seg[j]
        p0, p1 = dense[j], dense[(j + 1) % 4000]
        pts.append((p0[0] + (p1[0] - p0[0]) * f, p0[1] + (p1[1] - p0[1]) * f))
    return pts, total


def in_door(p, margin=0.0):
    return p[1] > 0 and abs(p[0]) < DOOR + margin


def wall_path():
    """The wall's centre line as an open path that starts and ends at the door."""
    loop, total = resample_loop(WALL, N_EXP, PATH_PTS)
    n = len(loop)
    # rotate the loop so it starts just after the door (going round), then drop door points
    start = next(i for i in range(n) if in_door(loop[i]) and not in_door(loop[(i + 1) % n]))
    ordered = [loop[(start + 1 + k) % n] for k in range(n)]
    path = [p for p in ordered if not in_door(p)]
    # snap the two ends exactly onto the door edges
    y_end = squircle(WALL, N_EXP, math.pi / 2)[1]
    def y_at(x):
        lo, hi = 0.0, math.pi / 2
        for _ in range(60):
            mid = (lo + hi) / 2
            if squircle(WALL, N_EXP, mid)[0] > x:
                lo = mid
            else:
                hi = mid
        return squircle(WALL, N_EXP, lo)[1]
    yd = y_at(DOOR)
    first, last = path[0], path[-1]
    path = [(math.copysign(DOOR, first[0]), yd)] + path + [(math.copysign(DOOR, last[0]), yd)]
    return path


def frames2d(path, closed):
    """Outward horizontal normals along a 2D path."""
    out = []
    n = len(path)
    for i in range(n):
        a = path[i - 1] if (closed or i > 0) else path[i]
        b = path[(i + 1) % n] if (closed or i < n - 1) else path[i]
        tx, ty = b[0] - a[0], b[1] - a[1]
        l = math.hypot(tx, ty) or 1
        nx, ny = ty / l, -tx / l
        if nx * path[i][0] + ny * path[i][1] < 0:
            nx, ny = -nx, -ny
        out.append((nx, ny))
    return out


def rounded_profile(r0, r1, h0, h1, m=16, e=6.0):
    """A soft rounded rectangle in the (out, up) plane."""
    cr, ch = (r0 + r1) / 2, (h0 + h1) / 2
    wr, wh = (r1 - r0) / 2, (h1 - h0) / 2
    pts = []
    for k in range(m):
        t = 2 * math.pi * k / m
        c, s = math.cos(t), math.sin(t)
        pts.append((cr + wr * math.copysign(abs(c) ** (2 / e), c), ch + wh * math.copysign(abs(s) ** (2 / e), s)))
    return pts


def circle_profile(cr, ch, rad, m=14):
    return [(cr + rad * math.cos(2 * math.pi * k / m), ch + rad * math.sin(2 * math.pi * k / m)) for k in range(m)]


def sweep(path, profile, closed_path, name, look, cap=True):
    bm = bmesh.new()
    norms = frames2d(path, closed_path)
    rings = []
    for (px, py), (nx, ny) in zip(path, norms):
        rings.append([bm.verts.new((px + nx * r, py + ny * r, h)) for r, h in profile])
    n, m = len(rings), len(profile)
    for i in range(n if closed_path else n - 1):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for k in range(m):
            k2 = (k + 1) % m
            bm.faces.new([r0[k], r0[k2], r1[k2], r1[k]])
    if cap and not closed_path:
        for ring in (rings[0], rings[-1]):
            c = bm.verts.new(sum((v.co for v in ring), Vector()) / m)
            for k in range(m):
                bm.faces.new([ring[k], ring[(k + 1) % m], c])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm, look)


def pillow(name, size, center, look, exponent=2.6, n=7):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    for v in bm.verts:
        d = v.co.normalized()
        p = Vector([math.copysign(abs(c) ** (2.0 / exponent), c) for c in d])
        v.co = Vector((p.x * sx + center[0], p.y * sy + center[1], p.z * sz + center[2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm, look)


def tube3d(points, radius, name, look, m=12):
    """A round tube along a 3D curve."""
    bm = bmesh.new()
    rings = []
    n = len(points)
    for i, p in enumerate(points):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, n - 1)]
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
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm, look)


path = wall_path()
yd = path[0][1]

# --- walls ---
sweep(path, rounded_profile(-1.0, 1.0, -0.3, 1.0), False, "White_Plinth", WHITE)
sweep(path, rounded_profile(-0.6, 0.6, 0.6, 3.4, e=5), False, "White_LowerWall", WHITE)
sweep(path, circle_profile(0.0, 3.55, 0.42), False, "Aqua_Trim", AQUA)
sweep(path, rounded_profile(-0.08, 0.08, 3.7, 11.3, m=12, e=8), False, "Glass_Wall", GLASS)
loop, _ = resample_loop(WALL, N_EXP, PATH_PTS)
loop_closed = loop
sweep(loop_closed, rounded_profile(-0.75, 0.75, 11.0, 12.8, e=5), True, "White_TopBeam", WHITE)
sweep(loop_closed, circle_profile(0.75, 11.15, 0.24), True, "Aqua_TopTrim", AQUA)

# --- pillowy columns along the glass, evenly spaced ---
lengths = [0.0]
for i in range(1, len(path)):
    lengths.append(lengths[-1] + math.dist(path[i - 1], path[i]))
total = lengths[-1]
count = int(total // 7.0)
for c in range(count + 1):
    target = total * c / count
    j = max(1, next(i for i in range(len(lengths)) if lengths[i] >= target))
    f = (target - lengths[j - 1]) / max(lengths[j] - lengths[j - 1], 1e-6)
    x = path[j - 1][0] + (path[j][0] - path[j - 1][0]) * f
    y = path[j - 1][1] + (path[j][1] - path[j - 1][1]) * f
    big = c in (0, count)  # the two by the door are the door's pillars
    if big:
        pillow(f"White_DoorPillar{c}", (1.6, 1.6, 11.4), (x, y, 5.7), WHITE, exponent=2.3)
    else:
        pillow(f"White_Column{c}", (0.85, 0.85, 8.4), (x, y, 7.4), WHITE, exponent=2.4)

# --- the arch over the door, and glass between the arch and the top beam ---
arch_h = 7.0
arch = [(DOOR * math.cos(math.pi * k / 40), yd, arch_h + DOOR * math.sin(math.pi * k / 40)) for k in range(41)]
tube3d(arch, 0.55, "White_Arch", WHITE)
tube3d([(p[0], p[1] - 0.6, p[2]) for p in arch], 0.22, "Aqua_ArchTrim", AQUA)
bm = bmesh.new()
for side in (-0.07, 0.07):
    top = []
    low = []
    for k in range(41):
        ang = math.pi * k / 40
        x = DOOR * math.cos(ang)
        low.append(bm.verts.new((x, yd + side, arch_h + DOOR * math.sin(ang))))
        top.append(bm.verts.new((x, yd + side, 11.3)))
    for k in range(40):
        bm.faces.new([low[k], low[k + 1], top[k + 1], top[k]])
new_obj("Glass_DoorTop", bm, GLASS)

# --- glass dome roof with white ribs and a crown ---
BASE_H, RISE, RINGS, AROUND = 12.6, 8.5, 16, 96
dome_rings = []
for v in range(RINGS + 1):
    ph = (math.pi / 2) * v / RINGS
    rho = math.cos(ph) * (WALL - 0.2)
    h = BASE_H + RISE * math.sin(ph)
    n_here = N_EXP + (2.0 - N_EXP) * (v / RINGS)
    dome_rings.append([(*squircle(rho, n_here, 2 * math.pi * k / AROUND), h) for k in range(AROUND)])
bm = bmesh.new()
for layer, inward in ((0, 0.0), (1, 0.06)):
    vs = [[bm.verts.new((p[0], p[1], p[2] - inward)) for p in ring] for ring in dome_rings]
    for v in range(RINGS):
        for k in range(AROUND):
            k2 = (k + 1) % AROUND
            quad = [vs[v][k], vs[v][k2], vs[v + 1][k2], vs[v + 1][k]]
            bm.faces.new(quad if layer == 0 else list(reversed(quad)))
new_obj("Glass_Dome", bm, GLASS)
for r in range(8):
    k = int(AROUND * r / 8)
    rib = [(ring[k][0], ring[k][1], ring[k][2] + 0.12) for ring in dome_rings[:RINGS - 1]]
    tube3d(rib, 0.3, f"White_Rib{r}", WHITE)
crown_h = BASE_H + RISE * math.sin((math.pi / 2) * (RINGS - 1) / RINGS)
crown_r = math.cos((math.pi / 2) * (RINGS - 1) / RINGS) * (WALL - 0.2)
ring_pts = [(crown_r * math.cos(2 * math.pi * k / 48), crown_r * math.sin(2 * math.pi * k / 48), crown_h + 0.1) for k in range(49)]
tube3d(ring_pts, 0.35, "White_Crown", WHITE)
pillow("Aqua_CrownGem", (2.2, 2.2, 1.4), (0, 0, BASE_H + RISE + 0.4), AQUA, exponent=2.0)

# --- floor inside, porch and lamps outside ---
bm = bmesh.new()
# A ring of floor between the walls and the platform (the platform's carved top shows in the middle).
COUNT = 160
HOLE = 15.05
outer_pts, inner_pts = [], []
for k in range(COUNT):
    t = 2 * math.pi * k / COUNT
    outer_pts.append(squircle(WALL - 0.3, N_EXP, t))
    c, s_ = math.cos(t), math.sin(t)
    m = max(abs(c), abs(s_))
    inner_pts.append((HOLE * c / m, HOLE * s_ / m))   # the square hole, same direction
loops = {}
for name, pts, z in (("ot", outer_pts, -0.02), ("ob", outer_pts, -0.35), ("it", inner_pts, -0.02), ("ib", inner_pts, -0.35)):
    loops[name] = [bm.verts.new((x, y, z)) for x, y in pts]
for k in range(COUNT):
    k2 = (k + 1) % COUNT
    bm.faces.new([loops["it"][k], loops["it"][k2], loops["ot"][k2], loops["ot"][k]])   # top
    bm.faces.new([loops["ib"][k], loops["ob"][k], loops["ob"][k2], loops["ib"][k2]])   # bottom
    bm.faces.new([loops["ot"][k], loops["ot"][k2], loops["ob"][k2], loops["ob"][k]])   # outer side
    bm.faces.new([loops["it"][k], loops["ib"][k], loops["ib"][k2], loops["it"][k2]])   # inner side
new_obj("Floor_Inside", bm, FLOOR)
pillow("White_Porch", (11.0, 6.0, 0.7), (0, yd + 3.2, -0.37), WHITE, exponent=3.5)
pillow("Aqua_PorchEdge", (11.6, 6.6, 0.3), (0, yd + 3.2, -0.62), AQUA, exponent=3.5)
for sx in (-1, 1):
    x = sx * (DOOR + 2.6)
    pillow(f"White_LampPost{sx+1}", (0.9, 0.9, 3.4), (x, yd + 4.6, 1.7), WHITE, exponent=2.2)
    pillow(f"Lamp_Glow{sx+1}", (1.3, 1.3, 1.3), (x, yd + 4.6, 3.75), LAMP, exponent=2.0)

total_tris = 0
for o in bpy.context.scene.objects:
    o.data.calc_loop_triangles()
    total_tris += len(o.data.loop_triangles)
print("objects:", len(bpy.context.scene.objects), "triangles:", total_tris)

# --- quick preview render ---
sc = bpy.context.scene
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.45, 0.7, 1.0)
sun = bpy.data.lights.new("sun", 'SUN'); sun.energy = 3.0
so = bpy.data.objects.new("sun", sun); so.rotation_euler = (math.radians(55), 0, math.radians(-40)); sc.collection.objects.link(so)
bpy.ops.mesh.primitive_plane_add(size=300, location=(0, 0, -0.4))
ground = bpy.context.object
gm = bpy.data.materials.new("grass"); gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.15, 0.45, 0.08, 1)
ground.data.materials.append(gm)
cam_d = bpy.data.cameras.new("cam"); cam_d.lens = 28
cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
sc.render.resolution_x = 1280; sc.render.resolution_y = 720
for label, loc, target in []:
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out, f"preview_{label}.png")
    bpy.ops.render.render(write_still=True)

for o in (ground, so, cam):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "House.glb"), export_format='GLB', export_yup=True, use_selection=True, export_apply=True)
print("exported")
