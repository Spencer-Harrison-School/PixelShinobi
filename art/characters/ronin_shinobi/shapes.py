"""T-048: shape helpers for building garments and parts by script.

- `loft`: a surface through a list of elliptical rings, each in its own plane. It can leave an
  angular gap (an open front), and the last ring can be cut jagged (a tattered hem).
- `tube`: a round tube along a path (rope, tassels, scarf loops, bindings).
- `ribbon`: a flat strip along a path (scarf tails, straps, hanging panels).
- `material`: one shared material per name and colour (viewport colour for Workbench renders).

All lengths are in metres, Blender Z-up, front -Y.
"""
import math

import bpy
from mathutils import Vector


def material(name, hex_color):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    rgb = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    mat.diffuse_color = (*lin, 1.0)
    return mat


def _object(name, verts, faces, mat, thickness=0.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    if thickness:
        mod = obj.modifiers.new("Thickness", "SOLIDIFY")
        mod.thickness = thickness
        mod.offset = 1.0
    return obj


def _frame(axis, ref):
    axis = Vector(axis).normalized()
    u = Vector(ref) - axis * axis.dot(Vector(ref))
    if u.length < 1e-6:
        u = axis.orthogonal()
    u.normalize()
    return axis, u, axis.cross(u)


def ring(center, rx, ry, axis=(0, 0, 1), front=(0, -1, 0), gap=0.0, drop=None, shape=None):
    """A ring description for `loft`. `front` is the direction of angle 0 (the gap is centred
    there); rx runs across, ry front to back. `drop(angle)` lowers points along -axis (a ragged
    hem); `shape(angle)` scales the radius."""
    return {"center": Vector(center), "rx": rx, "ry": ry, "axis": Vector(axis), "front": Vector(front),
            "gap": gap, "drop": drop, "shape": shape}


def loft(name, rings, mat, segments=32, thickness=0.0, cap_top=False, flat=False):
    verts, faces = [], []
    for r in rings:
        axis, f, side = _frame(r["axis"], r["front"])
        g = math.radians(r["gap"])
        for k in range(segments + 1):
            a = g / 2 + (2 * math.pi - g) * k / segments  # angle from the front, around the axis
            scale = r["shape"](a) if r["shape"] else 1.0
            p = r["center"] + f * math.cos(a) * r["ry"] * scale + side * math.sin(a) * r["rx"] * scale
            if r["drop"]:
                p = p - axis * r["drop"](a)
            verts.append(p)
    n = segments + 1
    for i in range(len(rings) - 1):
        for k in range(segments):
            a, b = i * n + k, i * n + k + 1
            faces.append((a, b, b + n, a + n))
    if cap_top:
        centre = len(verts)
        verts.append(rings[-1]["center"])
        last = (len(rings) - 1) * n
        for k in range(segments):
            faces.append((last + k + 1, last + k, centre))
    obj = _object(name, verts, faces, mat, thickness)
    if flat:
        for poly in obj.data.polygons:
            poly.use_smooth = False
    return obj


def tube(name, points, radius, mat, segments=10, closed=False):
    """Round tube along a polyline; `radius` is a number or a list per point."""
    pts = [Vector(p) for p in points]
    radii = radius if isinstance(radius, (list, tuple)) else [radius] * len(pts)
    verts, faces = [], []
    count = len(pts)
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % count] - pts[i - 1]).normalized()
        else:
            t = (pts[min(i + 1, count - 1)] - pts[max(i - 1, 0)]).normalized()
        u = t.orthogonal().normalized()
        v = t.cross(u)
        for k in range(segments):
            a = 2 * math.pi * k / segments
            verts.append(p + (u * math.cos(a) + v * math.sin(a)) * radii[i])
    rows = count if closed else count - 1
    for i in range(rows):
        j = (i + 1) % count
        for k in range(segments):
            faces.append((i * segments + k, i * segments + (k + 1) % segments,
                          j * segments + (k + 1) % segments, j * segments + k))
    return _object(name, verts, faces, mat)


def ribbon(name, points, widths, mat, normal=(0, -1, 0), thickness=0.004, ragged=0.0):
    """A flat strip along a polyline, facing `normal`; `ragged` cuts the last edge into teeth."""
    pts = [Vector(p) for p in points]
    widths = widths if isinstance(widths, (list, tuple)) else [widths] * len(pts)
    verts, faces = [], []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        across = t.cross(Vector(normal)).normalized()
        verts += [p - across * widths[i] / 2, p + across * widths[i] / 2]
    for i in range(len(pts) - 1):
        faces.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
    if ragged:
        t = (pts[-1] - pts[-2]).normalized()
        a, b = verts[-2], verts[-1]
        tip = len(verts)
        verts += [a.lerp(b, 0.25) + t * ragged, a.lerp(b, 0.7) + t * ragged * 0.6]
        faces += [(tip - 2, len(verts) - 2, tip - 1), (len(verts) - 2, len(verts) - 1, tip - 1)]
    return _object(name, verts, faces, mat, thickness)


def ellipsoid(name, center, radii, mat, segments=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, location=center)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def _hash(i, seed):
    v = math.sin(i * 12.9898 + seed * 78.233) * 43758.5453
    return v - math.floor(v)


def teeth(seed, depth, count=9, span=2 * math.pi):
    """Sharp torn hem: triangular points of uneven depth, `count` across `span` radians. Use with
    enough segments (about 4 per tooth) for the points to stay sharp."""
    def drop(a):
        x = a * count / span
        i = math.floor(x)
        f = x - i
        point = 1.0 - abs(2.0 * f - 1.0)
        return depth * (0.35 + 0.65 * _hash(i, seed)) * point
    return drop


def sector(center, rx, ry, facing_deg, width_deg, **kwargs):
    """A ring covering only `width_deg` of arc, centred on the direction `facing_deg` (0 = front,
    90 = the character's left, +X). For panels: hanging skirt strips, plates, open sleeves."""
    a = math.radians(facing_deg + 180.0)
    front = (math.sin(a), -math.cos(a), 0.0) if "axis" not in kwargs else kwargs.pop("front")
    return ring(center, rx, ry, front=front, gap=360.0 - width_deg, **kwargs)


def tatter(seed, depth, teeth=9):
    """A deterministic ragged-hem function of the angle: uneven teeth up to `depth` deep."""
    def drop(a):
        x = a * teeth / (2 * math.pi)
        tooth = abs(math.sin(math.pi * x)) ** 0.6
        wobble = 0.5 + 0.5 * math.sin(a * 3.1 + seed) * math.cos(a * 1.7 + seed * 2.3)
        return depth * tooth * (0.35 + 0.65 * wobble)
    return drop
