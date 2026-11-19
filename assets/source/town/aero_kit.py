"""Shared shape kit for the Frutiger Aero models (Blender bpy, Z up, 1 unit = 1 stud).

Pieces are named by look, which the game turns into materials (house.gd style()):
  White_ glossy white, Aqua_ glossy aqua, Lime_ glossy lime green, Dark_ glossy charcoal,
  Glass_ glass, Lamp_ glowing, Floor_ pale floor, Chrome_ shiny metal, Bondi_ see-through plastic.
No images. Every shape is soft and rounded: superellipsoid "pillows", lathed shapes, tubes.
"""
import bpy, bmesh, math
from mathutils import Vector, Matrix

COLORS = {
    "White": (0.95, 0.97, 1.0), "Aqua": (0.15, 0.7, 0.95), "Lime": (0.45, 0.85, 0.2),
    "Dark": (0.08, 0.1, 0.14), "Glass": (0.6, 0.85, 1.0), "Lamp": (0.6, 0.95, 1.0),
    "Floor": (0.86, 0.93, 1.0), "Chrome": (0.8, 0.82, 0.86), "Bondi": (0.0, 0.55, 0.65),
}
LOOKS = {}
counter = {}
PARENT = [None]   # objects made now are parented to this empty (one per house)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    LOOKS.clear(); counter.clear(); PARENT[0] = None


def look(prefix):
    if prefix not in LOOKS:
        m = bpy.data.materials.new(prefix)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*COLORS[prefix], 1)
        b.inputs["Roughness"].default_value = 0.12
        LOOKS[prefix] = m
    return LOOKS[prefix]


def group(name, location=(0, 0, 0)):
    """Start a new group (an empty); following pieces become its children."""
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = location
    PARENT[0] = e
    return e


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
    o.data.materials.append(look(prefix))
    o.location = location
    o.rotation_euler = (0, 0, angle)
    if PARENT[0] is not None:
        o.parent = PARENT[0]
    return o


def pillow(prefix, label, size, location, angle=0.0, exponent=2.6, n=6):
    """A superellipsoid: exponent 2 = ellipsoid, higher = boxier with soft edges."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    for v in bm.verts:
        d = v.co.normalized()
        p = Vector([math.copysign(abs(c) ** (2.0 / exponent), c) for c in d])
        v.co = Vector((p.x * size[0] / 2, p.y * size[1] / 2, p.z * size[2] / 2))
    return finish(prefix, label, bm, location, angle)


def lathe(prefix, label, profile, location, segments=40, angle=0.0, scale_xy=(1.0, 1.0)):
    """Turn a (radius, height) outline round the vertical axis (optionally squashed in x/y)."""
    bm = bmesh.new()
    rings = []
    sx, sy = scale_xy
    for r, z in profile:
        if r < 1e-4:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((sx * r * math.cos(2 * math.pi * k / segments), sy * r * math.sin(2 * math.pi * k / segments), z)) for k in range(segments)])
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


def round_profile(radius, height, bevel=0.3, steps=5, z0=0.0):
    """A disc with soft rounded edges, as a lathe outline."""
    pts = [(0.0, z0)]
    bevel = min(bevel, height / 2.0, radius)
    for i in range(steps + 1):
        a = -math.pi / 2 + (math.pi / 2) * i / steps
        pts.append((radius - bevel + bevel * math.cos(a), z0 + bevel + bevel * math.sin(a)))
    for i in range(steps + 1):
        a = (math.pi / 2) * i / steps
        pts.append((radius - bevel + bevel * math.cos(a), z0 + height - bevel + bevel * math.sin(a)))
    pts.append((0.0, z0 + height))
    return pts


def dome_profile(radius, height, z0=0.0, steps=14, lip=0.0):
    """A dome (half ellipsoid) sitting at z0."""
    pts = []
    if lip:
        pts.append((radius + lip, z0)); pts.append((radius + lip, z0 + 0.25))
    for i in range(steps + 1):
        a = (math.pi / 2) * i / steps
        pts.append((radius * math.cos(a), z0 + height * math.sin(a)))
    pts[-1] = (0.0, z0 + height)
    return pts


def torus(prefix, label, major, minor, location, segments=48, ring=12, angle=0.0, tilt_x=0.0, scale_xy=(1.0, 1.0)):
    bm = bmesh.new()
    rings = []
    sx, sy = scale_xy
    for i in range(segments):
        u = 2 * math.pi * i / segments
        rings.append([bm.verts.new((sx * (major + minor * math.cos(2 * math.pi * k / ring)) * math.cos(u),
                                    sy * (major + minor * math.cos(2 * math.pi * k / ring)) * math.sin(u),
                                    minor * math.sin(2 * math.pi * k / ring))) for k in range(ring)])
    for i in range(segments):
        a, b = rings[i], rings[(i + 1) % segments]
        for k in range(ring):
            k2 = (k + 1) % ring
            bm.faces.new([a[k], a[k2], b[k2], b[k]])
    if tilt_x:
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(tilt_x, 3, 'X'))
    return finish(prefix, label, bm, location, angle)


def tube(prefix, label, points, radius, m=12, location=(0, 0, 0)):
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
    return finish(prefix, label, bm, location)


def arc_points(cx, cy, z, r, a0, a1, n=24):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + r * math.sin(a0 + (a1 - a0) * i / n), z) for i in range(n + 1)]


def export(path):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, use_selection=True, export_apply=True)
