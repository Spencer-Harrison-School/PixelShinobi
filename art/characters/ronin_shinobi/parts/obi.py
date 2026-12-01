"""Overlapping waist wraps covering the join between bodice and skirts."""

import math
from parts import WAIST_LIFT, mat
from fabric import grid

NAME, LAYER, PASS = "obi", 4, "D0"


def build(ctx):
    out = []
    for i, (z, r, h, color) in enumerate(
        ((0.974 + WAIST_LIFT, 0.162, 0.115, "obi"), (0.99 + WAIST_LIFT, 0.165, 0.048, "scarf"),
         (1.014 + WAIST_LIFT, 0.16, 0.035, "mid_robe"))
    ):

        def wrap(v, u):
            a = 2 * math.pi * u
            ripple = 0.003 * math.sin(8 * a + v * 2) + 0.004 * math.cos(6 * v)
            return (
                (r + ripple) * math.sin(a),
                -(r * 0.79 + ripple) * math.cos(a),
                z + (v - 0.5) * h + 0.012 * math.sin(a + 0.55 * i),
            )

        out.append((grid(f"Wrapped obi {i + 1}", wrap, 5, 36, mat(color)), "Hips"))
    return out
