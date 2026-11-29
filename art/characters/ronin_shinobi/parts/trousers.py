"""1.2 Hakama-style trousers, D2: full through the thigh and knee, gathered into the shin wraps.

Each leg is a dense woven surface (fabric.grid) over the volume profile set at Phase 0, with
three kinds of fold that the sheet shows:

- pressed pleats: crisp vertical ridges hanging from the waist, fading out toward the knee;
- drag lines: diagonal folds pulled from the inner hip toward the outer knee by the stance;
- compression folds: stacked horizontal bunching where the cloth blouses over the wraps, then
  tucks in under them.
"""
import math

from fabric import grid
from parts import SIDES, leg_x, mat

NAME, LAYER, PASS = "trousers", 1, "D2"

# (height, radius): the leg's volume, from the cuff tucked under the wrap up to the waist.
PROFILE = [(0.31, 0.049), (0.339, 0.064), (0.358, 0.068), (0.38, 0.092), (0.398, 0.108), (0.427, 0.1),
           (0.459, 0.111), (0.504, 0.117), (0.575, 0.113), (0.66, 0.114), (0.757, 0.101), (0.846, 0.079),
           (0.94, 0.055)]
BOTTOM, TOP = PROFILE[0][0], PROFILE[-1][0]


def radius(z):
    for (z0, r0), (z1, r1) in zip(PROFILE, PROFILE[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0)
            t = t * t * (3 - 2 * t)
            return r0 + (r1 - r0) * t
    return PROFILE[0][1] if z < BOTTOM else PROFILE[-1][1]


def ridge(x):
    """A pressed crease: sharp at the fold line, soft between (period 1)."""
    f = x - math.floor(x)
    return 1.0 - 2.0 * abs(f - 0.5)


def folds(a, z, seed):
    # Pressed pleats from the waist, strongest at mid-thigh, fading by the knee.
    pleat_band = max(0.0, min(1.0, (z - 0.55) / 0.2)) * max(0.0, min(1.0, (0.93 - z) / 0.08))
    pleats = 0.011 * pleat_band * (ridge(7 * a / (2 * math.pi) + 0.15 * seed) - 0.5) * 2
    # Drag lines: slanted folds from the inner hip toward the outer knee.
    slant = a + 2.4 * (0.9 - z)
    drag_band = max(0.0, math.sin(math.pi * max(0.0, min(1.0, (z - 0.45) / 0.4))))
    drag = 0.009 * drag_band * math.sin(3 * slant + seed) ** 3
    # Compression folds stacked above the wrap: accordion bunching with a little twist.
    stack = max(0.0, min(1.0, (0.5 - z) / 0.1)) * max(0.0, min(1.0, (z - 0.335) / 0.03))
    bunch = 0.014 * stack * math.sin(z * 150 + 1.6 * math.sin(2 * a + seed))
    return pleats + drag + bunch


def build(ctx):
    out = []
    for s, x in SIDES:
        seed = 1.3 if s == "L" else 4.1

        def point(v, u, x=x, seed=seed):
            z = TOP + (BOTTOM - TOP) * v
            a = 2 * math.pi * u
            r = radius(z) * (1 + 0.04 * math.sin(2 * a + z * 13))
            r += folds(a, z, seed)
            cx = leg_x(x, z) * (1.16 - 0.26 * max(0.0, (z - 0.65) / 0.29))
            return (cx + r * math.sin(a), -r * 1.04 * math.cos(a), z)

        out.append((grid("Hakama " + s, point, 60, 64, mat("trousers"), 0.002), "body_" + s))
    return out
