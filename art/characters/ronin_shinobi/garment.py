"""T-049: garment pieces that lie on a robe's surface.

A robe's torso is described by a profile: (height, half width, half depth) rings, as the parts
already use for their lofts. Here a point is placed on that surface by angle and height (angle 0
is the front, +90 the character's left, +X), lifted off it along the surface normal. On top of
that:

- `band`: a strip of cloth following a path drawn on the surface (collar bands, lapel edges,
  straps), with real thickness;
- `flap`: a region of the surface between two edge curves (an overlapping lapel panel, the V of
  an under-layer), lifted so it lies over what is beneath.

Lifts are how layers stay apart: a flap at 5 mm sits over the bodice, and its collar band at
8 mm sits over the flap.
"""
import math

from mathutils import Vector

from fabric import grid, spline


def radii(profile, z):
    """Half width and half depth of the profile at height z (linear between rings, clamped)."""
    rings = sorted(profile)
    if z <= rings[0][0]:
        return rings[0][1:]
    if z >= rings[-1][0]:
        return rings[-1][1:]
    for (z0, rx0, ry0), (z1, rx1, ry1) in zip(rings, rings[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            return rx0 + (rx1 - rx0) * t, ry0 + (ry1 - ry0) * t
    return rings[-1][1:]


def on_surface(profile, angle, z, lift=0.0, shape=None):
    """(point, outward normal) on the profile at `angle` degrees and height z, lifted off it.
    `shape(radians)` scales the radius, as a loft ring's fold function does."""
    rx, ry = radii(profile, z)
    a = math.radians(angle)
    if shape:
        rx, ry = rx * shape(a), ry * shape(a)
    p = Vector((rx * math.sin(a), -ry * math.cos(a), z))
    n = Vector((math.sin(a) / rx, -math.cos(a) / ry, 0)).normalized()
    return p + n * lift, n


def band(name, profile, path, width, material, lift, thick, rows=28, wobble=0.0):
    """A strip `width` wide along `path` ((angle, height) controls), lifted `lift` off the surface."""
    def at(t):
        a, z = spline(path, max(0.0, min(1.0, t)))
        return on_surface(profile, a, z, lift)

    def point(v, u):
        p, n = at(v)
        tangent = (at(v + 0.01)[0] - at(v - 0.01)[0]).normalized()
        across = tangent.cross(n).normalized()
        ripple = wobble * math.sin(17 * v + 5 * u) * math.sin(math.pi * u)
        return p + across * (u - 0.5) * width + n * ripple

    return grid(name, point, rows, 2, material, thick)


def flap(name, profile, first, second, top, bottom, material, lift, thick, rows=16, cols=10, folds=0.0):
    """Surface between two edges, `first(z)` and `second(z)` (angles in degrees), from height `top`
    down to `bottom`. `folds` adds soft vertical drag lines (metres of relief)."""
    def point(v, u):
        z = top + (bottom - top) * v
        a0, a1 = first(z), second(z)
        p, n = on_surface(profile, a0 + (a1 - a0) * u, z, lift)
        relief = folds * math.sin(math.pi * u) * (0.6 * math.sin(11 * u + 3 * v) + 0.4 * math.sin(23 * u - 7 * v))
        return p + n * relief

    return grid(name, point, rows, cols, material, thick)


def edge_angle(path):
    """Turn an edge path of (angle, height) controls into angle(z), for flaps."""
    pts = sorted(((z, a) for a, z in path))

    def angle(z):
        if z <= pts[0][0]:
            return pts[0][1]
        if z >= pts[-1][0]:
            return pts[-1][1]
        for (z0, a0), (z1, a1) in zip(pts, pts[1:]):
            if z0 <= z <= z1:
                return a0 + (a1 - a0) * (z - z0) / (z1 - z0)
        return pts[-1][1]

    return angle


def seam(name, profile, path, material, lift, radius=0.0013, shape=None, samples=40):
    """D3: a sewn seam, a thin raised ridge along `path` ((angle, height) controls) on the
    surface. Seams are what make cloth read as cut and sewn rather than moulded in close-ups."""
    from shapes import tube

    points = []
    for k in range(samples + 1):
        a, z = spline(path, k / samples)
        points.append(on_surface(profile, a, z, lift, shape)[0])
    return tube(name, points, radius, material, 6)
