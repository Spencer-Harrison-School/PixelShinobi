"""T-053: the Ronin's markings, all on one shared material slot, `markings`.

The game recolours that slot per chakra nature and gives it an emissive glow
(ShinobiNatureRenderer), so every marking on the clothing and armour lights up in the nature's
colour together. Markings are thin raised strips laid onto a garment's final surface:

- scrollwork along the coat's hems: a flowing wave with a curl at each crest;
- an engraved scroll line along each shoulder lame, between the lace and the brass lip;
- the hood's stitched marks (assigned in parts/hood.py).

They are built after the fit pass has eased the panels, by sampling each host's own grid, and
copy their skin weights from the host so they swing with it.
"""
import math

import bpy
from mathutils import Vector, kdtree

from parts import mat
from shapes import _object

LIFT = 0.0038  # off the cloth surface: its 2.2 mm thickness plus a raised stitch
WIDTH = 0.0042


def grid_surface(obj):
    """point(v, u) and normal(v, u) over a grid-built object's pattern (rows x columns)."""
    rows, cols = obj["pattern_rows"], obj["pattern_columns"] - 1
    co = [obj.matrix_world @ v.co for v in obj.data.vertices]

    def point(v, u):
        y, x = max(0.0, min(1.0, v)) * rows, max(0.0, min(1.0, u)) * cols
        j, i = min(int(y), rows - 1), min(int(x), cols - 1)
        fy, fx = y - j, x - i
        a, b = co[j * (cols + 1) + i], co[j * (cols + 1) + i + 1]
        c, d = co[(j + 1) * (cols + 1) + i], co[(j + 1) * (cols + 1) + i + 1]
        return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

    def normal(v, u):
        dv = point(v + 0.01, u) - point(v - 0.01, u)
        du = point(v, u + 0.01) - point(v, u - 0.01)
        n = du.cross(dv)
        return n.normalized() if n.length > 1e-9 else Vector((0, 0, 1))

    return point, normal


def scroll(waves, curl=True, samples=160, borders=False):
    """The motif in band coordinates (s along the band, y across it, both 0..1): a wave with a
    small spiral curl at each crest, optionally framed by a border line above and below (a hem
    band). Returns a list of polylines."""
    amp = 0.22 if borders else 0.3
    lines = [[(k / samples, 0.5 + amp * math.sin(2 * math.pi * waves * k / samples)) for k in range(samples + 1)]]
    if borders:
        lines += [[(k / 40, y) for k in range(41)] for y in (0.04, 0.96)]
    if curl:
        for i in range(waves):
            cs = (i + 0.25) / waves
            spiral = []
            for k in range(25):
                t = k / 24
                a = math.pi * 0.5 + t * 2.6 * math.pi
                r = 0.16 * (1 - 0.85 * t)
                spiral.append((cs + r * math.cos(a) * 0.35 / waves, 0.5 + amp + 0.02 + r * math.sin(a) * (0.7 if borders else 1.0)))
            lines.append(spiral)
    return lines


def ribbons(name, point, normal, lines, band, material, lift=LIFT, width=WIDTH):
    """Lay polylines (band coordinates) onto a surface as thin raised strips, as one mesh.
    `band` is (u0, u1, v0, v1): where the band sits on the host's (u across, v along) pattern."""
    u0, u1, v0, v1 = band
    verts, faces = [], []
    for line in lines:
        pts, ns = [], []
        for s, y in line:
            u, v = u0 + (u1 - u0) * s, v0 + (v1 - v0) * y
            n = normal(v, u)
            pts.append(point(v, u) + n * lift)
            ns.append(n)
        base = len(verts)
        for k, (p, n) in enumerate(zip(pts, ns)):
            tangent = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
            across = n.cross(tangent).normalized() * width / 2
            verts += [p - across, p + across]
        for k in range(len(pts) - 1):
            a = base + 2 * k
            faces.append((a, a + 1, a + 3, a + 2))
    return _object(name, verts, faces, material)


def copy_weights(target, source):
    """Each target vertex takes the skin weights of the nearest source vertex."""
    tree = kdtree.KDTree(len(source.data.vertices))
    for v in source.data.vertices:
        tree.insert(source.matrix_world @ v.co, v.index)
    tree.balance()
    names = {g.index: g.name for g in source.vertex_groups}
    groups = {}
    for v in target.data.vertices:
        _co, i, _d = tree.find(target.matrix_world @ v.co)
        for g in source.data.vertices[i].groups:
            name = names[g.group]
            group = groups.get(name) or target.vertex_groups.get(name) or target.vertex_groups.new(name=name)
            groups[name] = group
            group.add([v.index], g.weight, "REPLACE")


def attach_to(marking, host, rig):
    copy_weights(marking, host)
    marking.parent = rig
    marking.modifiers.new("Armature", "ARMATURE").object = rig
    marking["part"], marking["layer"], marking["pass"] = "markings", host.get("layer", 5), "D3"
    marking["follows"] = host.name
    for c in list(marking.users_collection):
        c.objects.unlink(marking)
    for c in host.users_collection:
        c.objects.link(marking)


def build(ctx):
    """Lay every marking. Run after the fit pass (panels at their final shape)."""
    material = mat("markings")
    made = []
    for obj in list(bpy.context.scene.objects):
        if obj.type != "MESH" or "pattern_rows" not in obj:
            continue
        point, normal = grid_surface(obj)
        if obj.name.startswith("Over robe") and obj.get("seam_parent") == "Hips":
            # Hem scrollwork on the coat panels, just above where the tears begin.
            waves = 3 if obj.name in ("Over robe 01", "Over robe 02") else 4
            mark = ribbons(f"{obj.name} hem marking", point, normal, scroll(waves, borders=True), (0.06, 0.94, 0.6, 0.74),
                           material, width=0.005)
        elif obj.name.startswith("Lame "):
            # An engraved scroll between the woven lace and the brass lip.
            mark = ribbons(f"{obj.name} engraving", point, normal, scroll(5, curl=False), (0.08, 0.92, 0.66, 0.86),
                           material, lift=0.0062, width=0.0026)
        else:
            continue
        attach_to(mark, obj, ctx.rig)
        made.append(mark)
    ctx.parts["markings"] = made
    return made
