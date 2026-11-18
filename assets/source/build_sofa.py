"""Builds a soft, pillowy sofa (Blender, Z up, front toward -Y) covered in one water
texture, with separate seat cushions, back cushions, arm rolls and a base. No legs.
Run: blender --background --python build_sofa.py -- <texture.jpg> <out_dir>
"""
import bpy, bmesh, math, sys, os, random
from mathutils import Vector, Matrix

out = sys.argv[-1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

# A plain material: the water look is a shader in the game, so the model carries no image.
mat = bpy.data.materials.new("WaterFabric")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.55, 0.95, 1)
mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.22

def pillow(name, size, center, exponent=3.2, n=11, rot=(0, 0, 0), dent=0.0, seed=0):
    """A soft cushion: a cube turned into a rounded 'superellipsoid', with an
    optional button dent in the middle of its front face and a little lumpiness."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    rnd = random.Random(seed)
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    for v in bm.verts:
        d = v.co.normalized()
        p = Vector([math.copysign(abs(c) ** (2.0 / exponent), c) for c in d])
        # Soft lumps so it doesn't look machined.
        p *= 1 + 0.015 * math.sin(p.x * 5 + seed) * math.cos(p.z * 4 + seed * 2)
        if dent:
            # A button-tuft dent on the front (-Y) and back faces.
            r2 = p.x * p.x + p.z * p.z
            p.y -= math.copysign(1, p.y) * dent * math.exp(-r2 * 14) * (abs(p.y) ** 4)
        v.co = Vector((p.x * sx, p.y * sy, p.z * sz))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = rot
    o.location = center
    o.data.materials.append(mat)
    return o

W = 2.6   # overall width
D = 1.05  # depth
parts = []
# Base: a chunky rounded block, so the sofa sits right on the floor (no feet).
parts.append(pillow("Base", (W, D, 0.5), (0, 0, 0.25), exponent=5, seed=1))
# Back frame behind the cushions.
parts.append(pillow("BackFrame", (W, 0.34, 0.95), (0, D / 2 - 0.17, 0.78), exponent=4.2, seed=2))
# Arms: big soft rolls at each end.
for i, sx in enumerate((-1, 1)):
    parts.append(pillow(f"Arm{i}", (0.42, D, 0.82), (sx * (W / 2 - 0.21), 0, 0.62), exponent=2.7, seed=3 + i))
# Seat cushions (three).
inner = W - 0.84
cw = inner / 3
for i in range(3):
    x = -inner / 2 + cw * (i + 0.5)
    parts.append(pillow(f"SeatCushion{i}", (cw * 0.98, 0.78, 0.3), (x, -0.08, 0.62), exponent=3.0, dent=0.03, seed=10 + i))
# Back cushions (three), leaning back a little, with a button dent.
for i in range(3):
    x = -inner / 2 + cw * (i + 0.5)
    parts.append(pillow(f"BackCushion{i}", (cw * 0.96, 0.32, 0.62), (x, 0.28, 1.0), exponent=3.0, rot=(math.radians(-10), 0, 0), dent=0.06, seed=20 + i))

for o in parts:
    o.data.calc_loop_triangles()
print("triangles:", sum(len(o.data.loop_triangles) for o in parts))
bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "Sofa.glb"), export_format='GLB', export_yup=True, use_selection=True, export_apply=True)
print("exported")
