"""Soft bias folds stack above each bracer and turn over its upper edge."""

import math
from parts import SIDES, along_arm, arm_axes, mat
from shapes import loft, ring

NAME, LAYER, PASS = "sleeves", 2, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        along, _ = arm_axes(x)
        rings = []
        for d, r in [
            (0.20, 0.049),
            (0.26, 0.048),
            (0.282, 0.049),
            (0.298, 0.050),
            (0.316, 0.052),
            (0.336, 0.065),
            (0.348, 0.069),
            (0.365, 0.073),
            (0.380, 0.062),
            (0.39, 0.051),
        ]:

            def fold(a, d=d):
                return 1 + 0.10 * math.sin(5 * a + 18 * d) + 0.04 * math.cos(3 * a - 8 * d)

            rings.append(
                ring(
                    along_arm(ctx.j, s, d),
                    r,
                    r,
                    axis=along,
                    shape=fold,
                    drop=lambda a, d=d: 0.013 * math.cos(2 * a + 19 * d),
                )
            )
        out.append((loft("Kimono sleeve " + s, rings, mat("mid_robe"), 30), "body"))
    return out
