"""Travel coat fitted above the sash with overlapping wind-pulled skirt leaves."""

import math

from mathutils import Vector
from parts import SIDES, WAIST_LIFT, along_arm, arm_axes, mat
from shapes import loft, ring
from parts.mid_robe import gore
import random

import bmesh

from fabric import grid, strip_geometry, tears
from garment import band, radii, seam
from parts.mid_robe import BODICE

CLEARANCE = 0.016  # metres between the mid robe surface and the coat

NAME, LAYER, PASS = "outer robe", 5, "D2"

# The coat hangs open over the chest so the crossed kimono front shows (as on the sheet),
# narrowing to the waist where it tucks under the obi. Opening width in degrees by height.
# T-105: narrowest at the raised sash.
OPENING = [(0.988, 80), (1.14, 82), (1.24, 98), (1.32, 116), (1.402, 130), (1.45, 150)]


def coat_gap(z):
    for (z0, g0), (z1, g1) in zip(OPENING, OPENING[1:]):
        if z0 <= z <= z1:
            return g0 + (g1 - g0) * (z - z0) / (z1 - z0)
    return OPENING[0][1] if z < OPENING[0][0] else OPENING[-1][1]


def build(ctx):
    profile = [
        (1.45, 0.094, 0.079),
        (1.402, 0.184, 0.119),
        (1.32, 0.183, 0.135),
        (1.22, 0.163, 0.126),
        (1.10, 0.149, 0.115),
        (1.076, 0.153, 0.121),
        (1.055, 0.155, 0.122),
        (1.038, 0.149, 0.117),
        (1.018, 0.159, 0.12),
        (0.988, 0.151, 0.115),
    ]
    # D1 fit: the coat must clear the mid robe everywhere, its lapels and collar bands included
    # (up to 13 mm off the bodice), allowing for the coat's own folds pulling in by ~5 %.
    profile = [(z, max(rx, (radii(BODICE, z)[0] + CLEARANCE) / 0.95), max(ry, (radii(BODICE, z)[1] + CLEARANCE) / 0.95))
               for z, rx, ry in profile]

    def folds(a):
        return 1 + 0.035 * math.sin(7 * a + 0.4) + 0.014 * math.cos(13 * a)

    out = [
        (
            loft(
                "Open coat",
                [
                    ring(
                        (0, 0, z),
                        rx,
                        ry,
                        gap=coat_gap(z),
                        shape=folds,
                        drop=lambda a, z=z: 0.021 * math.sin(2 * a + z * 13),
                    )
                    for z, rx, ry in reversed(profile)
                ],
                mat("outer_robe"),
                32,
                0.002,
            ),
            "torso",
        )
    ]
    # D2: the coat's front edges, a darker facing turned back along each side of the opening.
    for side in (-1, 1):
        edge = [(side * (coat_gap(z) / 2 + 3), z) for z, _rx, _ry in profile]
        out.append((band(f"Coat facing {side:+d}", profile, edge, 0.03, mat("scarf"), 0.006, 0.003,
                         wobble=0.002), "torso"))
    # D3: the coat's sewn seams, following its folded surface: centre back, both sides from the
    # armpit down, and over the top of each shoulder.
    seams = [("Coat seam back", [(180, 1.45), (180, 1.2), (180, 0.99)])]
    for side in (-1, 1):
        seams += [(f"Coat seam side {side:+d}", [(side * 100, 1.36), (side * 100, 1.15), (side * 100, 0.99)]),
                  (f"Coat seam shoulder {side:+d}", [(side * 90, 1.448), (side * 90, 1.425), (side * 90, 1.405)])]
    for name, path in seams:
        out.append((seam(name, profile, path, mat("scarf"), 0.0025, shape=folds), "torso"))
    # Gathered fabric buckles on a diagonal as it disappears under the obi.
    for k in range(3):

        def crease(v, u):
            a = (u - 0.5) * 2.74 + 0.12 * k
            r = 0.153 + 0.004 * math.sin(math.pi * v) + 0.003 * k
            z = 1.036 + WAIST_LIFT + k * 0.024 + 0.047 * math.sin(a + 0.75 * k) + v * 0.028
            return (r * math.sin(a), -(0.122 + 0.006 * math.sin(math.pi * v)) * math.cos(a), z)

        out.append((grid(f"Coat gather {k}", crease, 4, 24, mat("outer_robe")), "torso"))
    for i, (angle, drift, length, flare, width, color) in enumerate(
        [
            # T-053: the coat is the prominent layer (the human's reference, reference/coat_layer.png):
            # one cloth all round (only the two front flaps are patterned), longer and wider so the
            # panels overlap into a continuous flared skirt.
            (-8, -44, 0.52, 0.066, 0.15, "pattern"),
            (23, 28, 0.47, 0.064, 0.145, "pattern"),
            (-58, -29, 0.74, 0.13, 0.235, "outer_robe"),
            (67, 36, 0.77, 0.18, 0.25, "outer_robe"),
            (-118, -17, 0.81, 0.1, 0.255, "outer_robe"),
            (115, 15, 0.76, 0.18, 0.26, "outer_robe"),
            (160, 12, 0.84, 0.09, 0.27, "outer_robe"),
            (-176, -16, 0.78, 0.09, 0.26, "outer_robe"),
        ]
    ):
        out.append(gore(f"Over robe {i + 1:02}", angle, drift, length, flare, width, color, 11 + i, True))
    for s, x in SIDES:
        out.append((outer_sleeve(ctx, s, x), "arm_" + s))
    return out


def outer_sleeve(ctx, s, x, length=0.43, seed=None):
    """1.4 / D2: the loose outer kimono sleeve. It widens from the shoulder seam to an open end
    near the elbow, and its underside drops into the hanging bag of a kimono sleeve (the sode).
    The opening is torn, deeper at the bag. Weighted along the arm (build.arm_weights) until D5
    gives the bag a chain.

    The bag hangs behind and below the arm, not inward: a lowered arm would swing an inward bag
    into the torso (T-049 fit check)."""
    along, palm = arm_axes(x)
    hang = (palm * 0.35 + Vector((0, 1, 0)) * 0.94)  # mostly toward the back, a little down
    hang = (hang - along * along.dot(hang)).normalized()
    side = along.cross(hang).normalized()
    seed = 5.0 + x if seed is None else seed

    def point(v, u):
        theta = 2 * math.pi * u
        down = max(0.0, math.cos(theta)) ** 1.6  # 1 on the underside, 0 above the arm
        end = 1.0 - 0.2 * tears(u, seed) - 0.12 * down * (0.5 + 0.5 * math.sin(7 * u + seed))
        d = -0.02 + (length + 0.02) * v * end
        # T-105: slimmer than the T-049 cut (0.078 + 0.06 v, bag 0.085), to sit under sleeker armour.
        r = 0.072 + 0.038 * v ** 0.8  # roomier at the shoulder seam, opening toward the end
        bag = 0.06 * v ** 1.15 * down
        fold = 0.012 * v * math.sin(6 * theta + 4 * v + seed) + 0.006 * math.sin(11 * theta - 9 * v)
        direction = hang * math.cos(theta) + side * math.sin(theta)
        return along_arm(ctx.j, s, d) + direction * (r + bag + fold) + hang * 0.25 * bag

    sleeve = grid(f"Outer sleeve {s}", point, 12, 36, mat("outer_robe"), 0.0025)
    # Dangling torn strips from the open end, mostly from the hanging underside.
    rnd = random.Random(int(seed * 1000))
    bm = bmesh.new()
    bm.from_mesh(sleeve.data)
    for k in range(5):
        u = (rnd.random() - 0.5) * 0.45 % 1.0
        root, above = point(0.97, u), point(0.88, u)
        across = (point(0.97, (u + 0.01) % 1.0) - point(0.97, (u - 0.01) % 1.0)).normalized()
        strip_geometry(bm, root, root - above, across, 0.06 + 0.1 * rnd.random(), 0.008 + 0.012 * rnd.random(),
                       rnd.random() * 1000)
    bm.to_mesh(sleeve.data)
    bm.free()
    return sleeve
