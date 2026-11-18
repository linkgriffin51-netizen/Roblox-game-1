"""The arched bridge from the house's porch across the moat (Blender, Z up, 1 unit = 1 stud).

Same style as the house: a pillowy white deck swept along a gentle arch, glossy aqua hand
rails on white pillowy posts, an aqua rib under the deck and glowing lamps on the four corner
posts. It runs along +Y (the game's -Z), from the porch (y = 25) to the outer bank (y = 45).
Must match moat.gd / moat_shape.gd. No images.

Run: python build_bridge.py -- <out_dir>
"""
import bpy, bmesh, math, sys, os
from mathutils import Vector

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

Y0, Y1 = 25.0, 45.0
H0, H1 = -0.02, -0.35
ARCH = 1.4
HALF_W = 3.5
RAIL_X = 3.15
RAIL_H = 1.3
STEPS = 60


def deck_top(s):
    return H0 + (H1 - H0) * s + ARCH * math.sin(math.pi * s)


def look(name, color, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    return m


WHITE = look("White", (0.95, 0.97, 1.0), 0.12)
AQUA = look("Aqua", (0.15, 0.7, 0.95), 0.1)
LAMP = look("Lamp", (0.6, 0.95, 1.0), 0.1)
GLASS = look("Glass", (0.6, 0.85, 1.0), 0.02)


def finish(name, bm, material):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    return o


def soft_rect(w, h, m=20, e=6.0):
    pts = []
    for k in range(m):
        t = 2 * math.pi * k / m
        c, s = math.cos(t), math.sin(t)
        pts.append((w * math.copysign(abs(c) ** (2 / e), c), h * math.copysign(abs(s) ** (2 / e), s)))
    return pts


def sweep_along_y(points, profile, name, material):
    """points: list of (x, y, z) centres; profile: (dx, dz) offsets."""
    bm = bmesh.new()
    rings = [[bm.verts.new((p[0] + dx, p[1], p[2] + dz)) for dx, dz in profile] for p in points]
    m = len(profile)
    for i in range(len(rings) - 1):
        for k in range(m):
            k2 = (k + 1) % m
            bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
    for ring in (rings[0], rings[-1]):
        c = bm.verts.new(sum((v.co for v in ring), Vector()) / m)
        for k in range(m):
            bm.faces.new([ring[k], ring[(k + 1) % m], c])
    return finish(name, bm, material)


def pillow(name, size, center, material, exponent=2.4, n=7):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    for v in bm.verts:
        d = v.co.normalized()
        p = Vector([math.copysign(abs(c) ** (2.0 / exponent), c) for c in d])
        v.co = Vector((p.x * size[0] / 2 + center[0], p.y * size[1] / 2 + center[1], p.z * size[2] / 2 + center[2]))
    return finish(name, bm, material)


samples = [(0.0, Y0 + (Y1 - Y0) * i / STEPS, deck_top(i / STEPS)) for i in range(STEPS + 1)]
# Deck: a soft slab whose top follows the arch.
sweep_along_y([(x, y, z - 0.35) for x, y, z in samples], soft_rect(HALF_W, 0.35), "White_BridgeDeck", WHITE)
# Rib under the deck.
sweep_along_y([(x, y, z - 0.85) for x, y, z in samples[3:-3]], soft_rect(0.45, 0.3, m=14, e=2.4), "Aqua_BridgeRib", AQUA)
# Hand rails.
for side in (-1, 1):
    sweep_along_y([(side * RAIL_X, y, z + RAIL_H) for x, y, z in samples], soft_rect(0.18, 0.18, m=12, e=2.0), f"Aqua_BridgeRail{(side + 1) // 2}", AQUA)
# Glass side panels between the deck and the rails (a curved glass balustrade).
for side in (-1, 1):
    sweep_along_y([(side * RAIL_X, y, z + RAIL_H / 2 + 0.05) for x, y, z in samples], soft_rect(0.06, RAIL_H / 2 - 0.12, m=12, e=8), f"Glass_BridgePanel{(side + 1) // 2}", GLASS)
# Posts along the rails, lamps on the corner posts.
posts = 7
for i in range(posts):
    s = i / (posts - 1)
    y = Y0 + (Y1 - Y0) * s
    z = deck_top(s)
    for side in (-1, 1):
        x = side * RAIL_X
        corner = i in (0, posts - 1)
        if corner:
            pillow(f"White_BridgeNewel{i}_{side}", (0.95, 0.95, RAIL_H + 1.0), (x, y, z + (RAIL_H + 1.0) / 2 - 0.1), WHITE, exponent=2.3)
            pillow(f"Lamp_Bridge{i}_{side}", (0.9, 0.9, 0.9), (x, y, z + RAIL_H + 1.25), LAMP, exponent=2.0)
        else:
            pillow(f"White_BridgePost{i}_{side}", (0.5, 0.5, RAIL_H + 0.25), (x, y, z + (RAIL_H + 0.25) / 2 - 0.1), WHITE, exponent=2.3)

tris = 0
for o in bpy.context.scene.objects:
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
print("bridge objects:", len(bpy.context.scene.objects), "triangles:", tris)
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Bridge.glb"), export_format='GLB', export_yup=True, use_selection=True, export_apply=True)
print("exported")
