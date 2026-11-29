"""Overlapping kimono lapels with a broad worn linen facing."""

import math
from fabric import grid, spline
from parts import mat

NAME, LAYER, PASS = "chest wraps", 3, "D0"


def build(ctx):
    out = []
    for s, color, offset, width in ((-1, "scarf", 0, 0.084), (1, "linen", -0.015, 0.050)):
        path = [
            (s * 0.130, -0.068, 1.441),
            (s * 0.117, -0.115, 1.372),
            (s * 0.065, -0.141, 1.289),
            (-s * 0.010, -0.145, 1.205),
            (-s * 0.079, -0.127, 1.114),
            (-s * 0.117, -0.114, 0.992),
        ]

        def point(t, u):
            c = spline(path, t)
            fold = 0.005 * math.sin(9 * u + 8 * t) + 0.002 * math.cos(15 * u - 18 * t)
            return (
                c.x + (u - 0.5) * width,
                c.y + offset - 0.005 * (1 - abs(2 * u - 1)) + fold,
                c.z - s * (u - 0.5) * width * 0.75,
            )

        out.append((grid(f"Wrap facing {s}", point, 15, 5, mat(color), 0.001), "body"))
    return out
