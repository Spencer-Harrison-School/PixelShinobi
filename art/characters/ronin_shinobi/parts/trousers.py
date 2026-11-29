"""Gathered hakama with biased thigh pleats and stacked compression folds at the cuff."""

import math
from parts import SIDES, leg_x, mat
from shapes import loft, ring

NAME, LAYER, PASS = "trousers", 1, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        profile = [
            (0.31, 0.049),
            (0.339, 0.064),
            (0.358, 0.063),
            (0.38, 0.088),
            (0.398, 0.105),
            (0.427, 0.096),
            (0.459, 0.111),
            (0.504, 0.117),
            (0.575, 0.113),
            (0.66, 0.114),
            (0.757, 0.101),
            (0.846, 0.079),
            (0.94, 0.055),
        ]
        rings = []
        for z, r in profile:

            def pleat(a, z=z):
                return 1 + 0.11 * math.sin(6 * a + z * 9) + 0.045 * math.sin(10 * a - z * 12)

            def bias(a, z=z):
                return (0.023 if z < 0.53 else 0.011) * math.sin(a * 2 + z * 13)

            rings.append(
                ring(
                    (leg_x(x, z) * (1.16 - 0.26 * max(0, (z - 0.65) / 0.29)), 0, z),
                    r,
                    r * 1.04,
                    shape=pleat,
                    drop=bias,
                )
            )
        out.append((loft("Hakama " + s, rings, mat("trousers"), 32), "body_" + s))
    return out
