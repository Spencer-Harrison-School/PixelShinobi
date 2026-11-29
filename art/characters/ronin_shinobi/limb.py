"""T-050: pieces built around a limb: spiral wraps, crossed ties, bands, knots and buckles.

A `Limb` is a straight segment (start to end) with a radius that can change along it, and a
fixed `up` direction for angle 0. Points are placed by position along the limb (t, 0..1), angle
around it, and an extra lift off its surface. The armour and bindings use it:

- `spiral_wrap`: a strip wound in a helix. Each turn's leading edge rides up over the one before,
  like shingles, so the wrap reads as layered strips rather than a tube.
- `cross_ties`: two cords wound in opposite directions, crossing in repeated X's.
- `cord_band`: a cord wound a few times round in one place (a binding).
- `knot`: a small bound knot with two loops and short trailing ends.
- `buckle`: a strap with a rectangular metal frame.
"""
import math

from mathutils import Vector

from fabric import grid
from shapes import tube


class Limb:
    def __init__(self, start, end, up, radius):
        self.a, self.b = Vector(start), Vector(end)
        self.length = (self.b - self.a).length
        self.axis = (self.b - self.a).normalized()
        up = Vector(up)
        self.up = (up - self.axis * self.axis.dot(up)).normalized()
        self.side = self.axis.cross(self.up)
        self.radius = radius if callable(radius) else (lambda t, r=radius: r)

    def direction(self, angle):
        return self.up * math.cos(angle) + self.side * math.sin(angle)

    def point(self, t, angle, lift=0.0):
        return self.a.lerp(self.b, t) + self.direction(angle) * (self.radius(t) + lift)


def spiral_wrap(name, limb, t0, t1, turns, material, lift=0.004, step=0.0022, overlap=1.35,
                thick=0.0015, phase=0.0, handed=1, seed=0.0):
    """A strip wound `turns` times from t0 to t1. Its width is the pitch times `overlap`, so each
    turn covers part of the last; across the width the lift rises by `step`, so the new turn sits
    over the old one's edge."""
    pitch = (t1 - t0) / turns  # in t units
    width = pitch * overlap

    def point(v, u):
        angle = handed * 2 * math.pi * turns * v + phase
        t = t0 + (t1 - t0) * v + (u - 0.5) * width
        wobble = 0.0007 * math.sin(41 * v + 7 * u + seed) + 0.0005 * math.sin(13 * v - seed)
        return limb.point(max(0.0, min(1.0, t)), angle, lift + step * u + wobble)

    return grid(name, point, max(12, int(turns * 40)), 3, material, thick)


def cross_ties(name, limb, t0, t1, crossings, material, radius=0.003, lift=0.008, phase=0.0):
    """Two cords wound in opposite directions from t0 to t1, crossing `crossings` times on each
    side, the way a shin binding is laced. Returns two tubes."""
    out = []
    for hand in (1, -1):
        pts = []
        for k in range(97):
            v = k / 96
            angle = hand * math.pi * crossings * v + phase
            pts.append(limb.point(t0 + (t1 - t0) * v, angle, lift + 0.0012 * math.sin(math.pi * 2 * crossings * v)))
        out.append(tube(f"{name} {'+' if hand > 0 else '-'}", pts, radius, material, 6))
    return out


def cord_band(name, limb, t, turns, material, radius=0.0035, lift=0.006, spread=0.02):
    """A cord wound `turns` times round the limb near t, each turn beside the last."""
    pts = []
    count = int(turns * 32) + 1
    for k in range(count):
        v = k / (count - 1)
        angle = 2 * math.pi * turns * v
        tt = t + (v - 0.5) * spread / max(limb.length, 1e-6)
        pts.append(limb.point(tt, angle, lift + radius * 0.8 * math.sin(2 * angle)))
    return tube(name, pts, radius, material, 6)


def knot(name, limb, t, angle, material, size=0.012, lift=0.009, tails=0.035):
    """A bound knot on the limb's surface: two loops either side of a wrapped core, and two short
    trailing ends hanging down the limb. Returns tubes."""
    centre = limb.point(t, angle, lift)
    n = limb.direction(angle)
    across = n.cross(limb.axis).normalized()
    out = []
    core = [centre + (limb.axis * math.cos(a) + n * math.sin(a)) * size * 0.35 for a in
            [2 * math.pi * k / 12 for k in range(13)]]
    out.append(tube(name + " core", core, size * 0.3, material, 6))
    for side in (-1, 1):
        loop = [centre + across * side * size * (0.4 + 0.6 * math.sin(a / 2)) + limb.axis * size * 0.5 * math.sin(a)
                + n * size * 0.25 * math.sin(a / 2) for a in [2 * math.pi * k / 16 for k in range(17)]]
        out.append(tube(f"{name} loop {side:+d}", loop, size * 0.22, material, 6))
        tail = [centre + across * side * size * 0.3 - limb.axis * tails * f + n * size * 0.2 * (1 - f)
                + across * side * 0.006 * math.sin(3 * f) for f in [k / 8 for k in range(9)]]
        out.append(tube(f"{name} tail {side:+d}", tail, size * 0.2, material, 6))
    return out


def tubes(name, paths, radius, material, segments=5):
    """Several short cords as one mesh (lacing stitches): one object instead of dozens."""
    from shapes import _object

    verts, faces = [], []
    for path in paths:
        pts = [Vector(p) for p in path]
        base = len(verts)
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = t.orthogonal().normalized()
            w = t.cross(u)
            for k in range(segments):
                a = 2 * math.pi * k / segments
                verts.append(p + (u * math.cos(a) + w * math.sin(a)) * radius)
        for i in range(len(pts) - 1):
            for k in range(segments):
                a, b = base + i * segments + k, base + i * segments + (k + 1) % segments
                faces.append((a, b, b + segments, a + segments))
    return _object(name, verts, faces, material)


def studs(name, points, normals, radius, material):
    """Small domed studs (rivets) as one mesh: a low pyramid on each point, facing its normal."""
    from shapes import _object

    verts, faces = [], []
    for p, n in zip(points, normals):
        n = Vector(n).normalized()
        u = n.orthogonal().normalized()
        w = n.cross(u)
        base = len(verts)
        ring = [Vector(p) + (u * math.cos(a) + w * math.sin(a)) * radius for a in [2 * math.pi * k / 6 for k in range(6)]]
        verts += ring + [Vector(p) + n * radius * 0.7]
        for k in range(6):
            faces.append((base + k, base + (k + 1) % 6, base + 6))
    return _object(name, verts, faces, material)


def add_bone(rig, name, head, tail, parent):
    """A deform bone added to the rig in rest pose (for armour tiers and similar)."""
    import bpy

    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bone = rig.data.edit_bones.new(name)
    bone.head, bone.tail = Vector(head), Vector(tail)
    bone.parent = rig.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return name


def buckle(name, limb, t, angle, strap_material, metal_material, width=0.022, lift=0.007):
    """A strap round the limb at t with a rectangular metal frame at `angle`."""
    def strap(v, u):
        a = 2 * math.pi * v
        tt = t + (u - 0.5) * width / limb.length
        return limb.point(tt, a, lift)

    out = [grid(name + " strap", strap, 40, 2, strap_material, 0.0015)]
    centre_n = limb.direction(angle)
    across = centre_n.cross(limb.axis).normalized()
    c = limb.point(t, angle, lift + 0.003)
    h, w = width * 0.62, width * 0.48
    frame = [c + limb.axis * h + across * w, c + limb.axis * h - across * w, c - limb.axis * h - across * w,
             c - limb.axis * h + across * w]
    out.append(tube(name + " frame", frame, 0.0016, metal_material, 6, closed=True))
    return out
