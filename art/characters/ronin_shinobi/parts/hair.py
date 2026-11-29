"""Layered spear-shaped locks, with a raised spine and a darker undersurface."""

import math
from fabric import grid, spline
from parts import mat

NAME, LAYER, PASS = "hair", 8, "D0"


def build(ctx):
    out = []
    locks = [
        (0.038, 1.733, -0.025, 1.707, -0.118, 1.664, 0.035),
        (0.014, 1.738, -0.030, 1.696, -0.135, 1.636, 0.031),
        (-0.012, 1.731, -0.055, 1.695, -0.148, 1.655, 0.029),
        (-0.035, 1.71, -0.073, 1.67, -0.128, 1.601, 0.024),
        (0.076, 1.707, 0.087, 1.685, 0.106, 1.654, 0.018),
        (0.056, 1.725, 0.041, 1.704, 0.013, 1.680, 0.020),
        (0.078, 1.709, 0.070, 1.674, 0.092, 1.631, 0.017),
        (-0.072, 1.699, -0.085, 1.658, -0.12, 1.643, 0.014),
        (0.085, 1.686, 0.086, 1.647, 0.103, 1.622, 0.012),
    ]
    for i, (x0, z0, x1, z1, x2, z2, width) in enumerate(locks):

        def lock(t, u):
            x, z = spline([(x0, z0), (x1, z1), (x2, z2)], t)
            w = width * (0.48 + 0.72 * math.sin(math.pi * t)) * (1 - t**2.2) + 0.0003
            x += (u - 0.5) * w
            y = (
                -0.151
                + 0.027 * (abs(x) / 0.10) ** 2
                + 0.022 * (1 - t) ** 3
                + 0.004 * i / 8
                - 0.009 * (1 - abs(2 * u - 1)) * math.sin(math.pi * t)
            )
            return x, y, z

        out.append((grid(f"Silver lock {i + 1}", lock, 9, 4, mat("hair")), "Head"))
    return out
