"""Woven surfaces with regular UVs. A movable panel keeps its seam and its own bend chain."""

import math
from mathutils import Vector
import bpy
import bmesh
from shapes import _object


def grid(name, point, rows, cols, material, thick=0.0, reverse=False):
    verts = [point(j / rows, i / cols) for j in range(rows + 1) for i in range(cols + 1)]
    faces = []
    for j in range(rows):
        for i in range(cols):
            a = j * (cols + 1) + i
            face = (a, a + 1, a + cols + 2, a + cols + 1)
            faces.append(face[::-1] if reverse else face)
    obj = _object(name, verts, faces, material, thick)
    uv = obj.data.uv_layers.new(name="Cut pattern")
    for loop in obj.data.loops:
        j, i = divmod(loop.vertex_index, cols + 1)
        uv.data[loop.index].uv = (i / cols, 1 - j / rows)
    # Wraps close around a limb. Weld that UV seam so the normal remains continuous.
    pairs = [
        (j * (cols + 1) + cols, j * (cols + 1))
        for j in range(rows + 1)
        if (Vector(verts[j * (cols + 1)]) - Vector(verts[j * (cols + 1) + cols])).length < 0.000001
    ]
    if pairs:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.weld_verts(bm, targetmap={bm.verts[a]: bm.verts[b] for a, b in pairs})
        bm.to_mesh(obj.data)
        bm.free()
    return obj


def spline(points, t):
    """Interpolating cubic through the artist's seam or flight-line controls."""
    points = [Vector(p) for p in points]
    x = max(0, min(1, t)) * (len(points) - 1)
    i = min(len(points) - 2, int(x))
    a, b = points[i], points[i + 1]
    c = (b - points[max(0, i - 1)]) / 6
    d = (points[min(i + 2, len(points) - 1)] - a) / 6
    u = x - i
    return (1 - u) ** 3 * a + 3 * u * (1 - u) ** 2 * (a + c) + 3 * u * u * (1 - u) * (b - d) + u**3 * b


def tears(u, seed):
    # A few deep, asymmetric splits amid many shallow nicks. Continuous across the width.
    cuts = ((0.14, 0.045, 0.62), (0.38, 0.085, 0.96), (0.67, 0.035, 0.54), (0.83, 0.055, 0.85))
    value = 0
    for x, width, depth in cuts:
        x += 0.035 * math.sin(seed * 3 + x * 16)
        value += depth * max(0, 1 - abs(u - x) / width)
    return value + 0.09 * abs(math.sin(u * 32 + seed))


def panel(name, coords, width, material, seed, rip=0.22, twist=0.0, skirt=False):
    """A folded strip following a compound curve. Its two edges travel different distances."""

    def point(v, u):
        end = 1 - rip * tears(u, seed) - 0.085 * (u if seed % 2 else 1 - u)
        t = v * end
        center = spline(coords, t)
        tangent = (spline(coords, t + 0.001) - spline(coords, t - 0.001)).normalized()
        if skirt:
            outward = Vector((center.x, center.y * 1.7, 0)).normalized()
            across = tangent.cross(outward).normalized()
        else:
            across = tangent.cross(Vector((0, -1, 0.08))).normalized()
        normal = across.cross(tangent).normalized()
        roll = twist * math.sin(5.7 * t + 0.84 * seed) * (0.14 + 0.86 * t)
        if not skirt:
            roll += 1.20 * math.sin(7.4 * t + seed) * t
        across = across * math.cos(roll) + normal * math.sin(roll)
        normal = across.cross(tangent).normalized()
        pleat = 0.062 * math.sin(
            2 * math.pi * (1.49 * u + 0.41 * math.sin(4 * t + seed)) + seed
        ) + 0.048 * math.sin(2 * math.pi * (3.6 * u - 0.18 * t) + seed)
        w = width * (0.73 + 0.41 * math.sin(t * 2.7) - 0.50 * t**3)
        # Wind splits the selvedge as well as the transverse hem.
        left = 0.19 * max(0, 1 - abs(t - 0.76 - 0.032 * math.sin(seed)) / 0.075)
        right = 0.22 * max(0, 1 - abs(t - 0.87 - 0.027 * math.cos(seed)) / 0.06)
        offset = (u - 0.5) + left * (1 - u) ** 3 - right * u**3
        return center + across * (offset * w) + normal * (w * pleat)

    rows, cols = 14, 24
    obj = grid(name, point, rows, cols, material, CLOTH_THICKNESS)  # D2: real cloth thickness
    return obj, (rows, cols, [point(i / PANEL_BONES, 0.5) for i in range(PANEL_BONES + 1)])


def bind_panel(obj, rig, spec, parent):
    """Roots follow the body. Downstream bones interpolate smoothly along the cut pattern."""
    rows, cols, path = spec
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    prev = rig.data.edit_bones[parent]
    names = []
    for i, (a, b) in enumerate(zip(path, path[1:])):
        bone = rig.data.edit_bones.new(f"{obj.name}.{i + 1:02}")
        bone.head, bone.tail, bone.parent = a, b, prev
        bone.use_connect = i > 0
        prev = bone
        names.append(bone.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = [obj.vertex_groups.new(name=n) for n in [parent, *names]]
    for j in range(rows + 1):
        s = min(PANEL_BONES, PANEL_BONES * 1.0667 * j / rows)
        k = int(s)
        ids = list(range(j * (cols + 1), (j + 1) * (cols + 1)))
        groups[k].add(ids, 1 - (s - k), "REPLACE")
        if k < PANEL_BONES and s > k:
            groups[k + 1].add(ids, s - k, "REPLACE")
    obj["seam_parent"] = parent
    obj["pattern_columns"] = cols + 1
    obj["pattern_rows"] = rows


def pose_cloth(rig, objects, drive, follow):
    """Bend each independent tail through the anticipation, strike and recovery."""
    for obj in objects:
        if "seam_parent" not in obj:
            continue
        phase = sum(map(ord, obj.name)) % 9
        for i in range(1, PANEL_BONES + 1):
            p = rig.pose.bones[f"{obj.name}.{i:02}"]
            p.rotation_mode = "XYZ"
            sign = 1 if obj["seam_parent"] == "Chest" else -0.62
            # Same total bend as the old three bones, spread over PANEL_BONES.
            u = 3.0 / PANEL_BONES
            p.rotation_euler.x = sign * math.radians(((6 + i * u * 2.6) * follow + 0.9 * drive) * u)
            p.rotation_euler.z = math.radians((3 + phase * 0.8) * follow * u)


CLOTH_THICKNESS = 0.0022  # metres: a worn, medium-weight cotton
# T-069: bones down every coat panel and scarf pennon, so the game's soft cloth (ClothChainModifier)
# can curve them smoothly. Each bone is one fifth of the piece; the last one ends at the hem.
PANEL_BONES = 5


def fray(obj, rows, cols, bone, seed, chance=0.42):
    """D3: loose threads and torn slivers trailing from a panel's torn end.

    At irregular columns of the last row a thin sliver hangs on, continuing the panel's own
    downward direction with a slight curl. Each one is weighted to the panel's last bone, so it
    swings with the tip. Lengths vary from a stray thread to a torn strip."""
    import random

    rnd = random.Random(seed)
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    first_new = len(bm.verts)
    grid_co = [v.co.copy() for v in bm.verts]  # read before adding anything
    width_of = lambda j, i: grid_co[j * (cols + 1) + i]
    for i in range(1, cols):
        if rnd.random() > chance:
            continue
        base, above = width_of(rows, i), width_of(rows - 1, i)
        down = (base - above).normalized()
        across = (width_of(rows, i + 1) - width_of(rows, i - 1)).normalized()
        length = 0.012 + 0.05 * rnd.random() ** 2.2
        width = 0.0018 if length < 0.025 else 0.0035 + 0.004 * rnd.random()
        curl = across * (0.012 * (rnd.random() - 0.5))
        previous = None
        for k in range(4):
            t = k / 3
            centre = base + down * length * t + curl * t * t
            w = width * (1 - 0.75 * t)
            pair = (bm.verts.new(centre - across * w / 2), bm.verts.new(centre + across * w / 2))
            if previous:
                bm.faces.new((previous[0], previous[1], pair[1], pair[0]))
            previous = pair
    added = len(bm.verts) - first_new
    bm.to_mesh(mesh)
    bm.free()
    if added:
        group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
        group.add(list(range(first_new, first_new + added)), 1.0, "REPLACE")
        for poly in mesh.polygons[-added // 2:]:
            poly.use_smooth = True
    return added // 8


def fray_all(objects):
    """Fray every bound panel's torn end. Run after the fit pass has eased the hems."""
    count = 0
    for obj in objects:
        if "seam_parent" in obj and "pattern_rows" in obj:
            count += fray(obj, obj["pattern_rows"], obj["pattern_columns"] - 1, f"{obj.name}.{PANEL_BONES:02}",
                          sum(map(ord, obj.name)))
            rags(obj, obj["pattern_rows"], obj["pattern_columns"] - 1, f"{obj.name}.{PANEL_BONES:02}", sum(map(ord, obj.name)),
                 3 if obj["seam_parent"] == "Hips" else 2)
    return count


def strip_geometry(bm, root, down, across, length, width, seed, segments=7):
    """Add one dangling torn strip to a bmesh: it leaves `root` along `down`, falls under gravity,
    sways and twists a little, and tapers to a torn point. Returns the new vertices."""
    import random

    rnd = random.Random(seed)
    gravity = Vector((0, 0, -1))
    sway = across * (rnd.random() - 0.5) * 0.5
    twist = (rnd.random() - 0.5) * 1.6
    verts, previous = [], None
    position = Vector(root)
    heading = Vector(down).normalized()
    step = length / segments
    for k in range(segments + 1):
        t = k / segments
        w = width * (1.0 - 0.8 * t ** 1.3) * (0.85 + 0.3 * rnd.random())
        a = twist * t
        side = (across * math.cos(a) + heading.cross(across).normalized() * math.sin(a)).normalized()
        pair = (bm.verts.new(position - side * w / 2), bm.verts.new(position + side * w / 2 + heading * 0.002 * (k == segments)))
        verts += pair
        if previous:
            bm.faces.new((previous[0], previous[1], pair[1], pair[0]))
        previous = pair
        heading = (heading * 0.55 + gravity * 0.45 + sway * 0.3).normalized()
        position = position + heading * step
    return verts


def rags(obj, rows, cols, bone, seed, count=3):
    """D3: long torn strips dangling from a panel's torn end, weighted to its last bone so they
    swing with the tip (the human asked for more stray ragged bits that dangle)."""
    import random

    rnd = random.Random(seed * 31 + 7)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    co = [v.co.copy() for v in bm.verts]
    added = []
    for _ in range(count):
        i = rnd.randint(2, cols - 2)
        base, above = co[rows * (cols + 1) + i], co[(rows - 1) * (cols + 1) + i]
        across = (co[rows * (cols + 1) + i + 1] - co[rows * (cols + 1) + i - 1]).normalized()
        added += strip_geometry(bm, base, base - above, across, 0.06 + 0.11 * rnd.random(),
                                0.008 + 0.012 * rnd.random(), rnd.random() * 1000)
    bm.to_mesh(obj.data)
    bm.free()
    first = len(obj.data.vertices) - len(added)
    group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
    group.add(list(range(first, len(obj.data.vertices))), 1.0, "REPLACE")
    return count
