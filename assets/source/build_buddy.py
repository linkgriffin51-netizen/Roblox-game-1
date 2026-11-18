"""The glossy buddy (in the style of the old messenger icon): a bell-shaped body, a round
head sitting on it, and two round hands floating beside it, Mii-style (not attached).
Each part is its own object centred on its own origin, so the game can bob them separately.
Blender, Z up, 1 unit = 1 stud. No images. Names: Buddy_Body, Buddy_Head, Buddy_HandL, Buddy_HandR.

Run: python build_buddy.py -- <out_dir>
"""
import bpy, bmesh, math, sys, os

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("Buddy")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.1, 0.45, 1.0, 1)


def lathe(name, profile, location, segments=48):
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-4:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / segments), r * math.sin(2 * math.pi * k / segments), z)) for k in range(segments)])
    for a, b in zip(rings, rings[1:]):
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
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat)
    o.location = location
    return o


def sphere_profile(radius, rings=24):
    return [(radius * math.sin(math.pi * i / rings), -radius * math.cos(math.pi * i / rings)) for i in range(rings + 1)]


# Body: a soft bell like the icon: a wide, nearly flat base with rounded edges,
# sides curving in to round shoulders.
keys = [(0.0, 0.0), (1.5, 0.0), (1.82, 0.22), (1.95, 0.7), (1.9, 1.3), (1.74, 1.9), (1.46, 2.5), (1.06, 2.95), (0.56, 3.22), (0.0, 3.3)]
def catmull(p0, p1, p2, p3, t):
    return tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3))
body = []
for i in range(len(keys) - 1):
    p0 = keys[max(i - 1, 0)]; p1 = keys[i]; p2 = keys[i + 1]; p3 = keys[min(i + 2, len(keys) - 1)]
    for k in range(6):
        r, z = catmull(p0, p1, p2, p3, k / 6)
        body.append((max(r, 0.0), z - 1.65))
body.append((0.0, 3.3 - 1.65))
lathe("Buddy_Body", body, (0, 0, 1.65))
lathe("Buddy_Head", sphere_profile(1.2), (0, 0, 4.25))
for side, name in ((1, "Buddy_HandL"), (-1, "Buddy_HandR")):
    lathe(name, sphere_profile(0.78, 20), (0, side * 2.95, 1.85), segments=36)

bpy.ops.object.select_all(action='DESELECT')
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Buddy.glb"), export_format='GLB', export_yup=True, use_selection=True, export_apply=False)
print("exported")
