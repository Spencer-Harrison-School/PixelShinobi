"""Cut hood with an overhanging arched brim, contrasting lining and a laced side seam."""

import math
from mathutils import Vector
from fabric import grid, spline
from parts import mat
from shapes import tube

NAME, LAYER, PASS = "hood", 8, "D0"

# Profile of the open rim, clockwise as seen from the front.
RIM = [
    (0, -0.157, 1.746),
    (0.047, -0.148, 1.725),
    (0.093, -0.119, 1.681),
    (0.133, -0.087, 1.607),
    (0.143, -0.062, 1.565),
    (0.122, -0.076, 1.546),
    (0.064, -0.103, 1.535),
    (0, -0.108, 1.534),
    (-0.070, -0.106, 1.535),
    (-0.132, -0.091, 1.550),
    (-0.148, -0.080, 1.570),
    (-0.124, -0.096, 1.621),
    (-0.09, -0.126, 1.68),
    (-0.046, -0.151, 1.72),
    (0, -0.157, 1.746),
]


def shell(v, u):
    a = spline(RIM, u)
    cx, cz = -0.012 * v, 1.641 + 0.029 * v
    w = (1 - v**2.6) ** 0.58
    crown = max(0, (a.z - 1.59) / 0.16)
    raised = math.sin(math.pi * v) ** 0.78
    return Vector(
        (
            cx + a.x * w * (1 + 0.08 * raised),
            a.y * (1 - v) + 0.155 * v,
            cz
            + (a.z - 1.641) * w
            + raised * (0.049 * crown - 0.017 * (1 - crown))
            + 0.007 * math.sin(u * 44 + 3 * v) * raised,
        )
    )


def build(ctx):
    hood = grid("Hood mantle", shell, 13, 42, mat("hood"), 0.0016)
    lining = grid(
        "Brim facing", lambda v, u: shell(0.11 * v, u) + Vector((0, 0.001, -0.003)), 3, 42, mat("scarf")
    )
    out = [(hood, "Head"), (lining, "Head")]
    for side in (0.025, 0.975):
        pts = [
            shell(v, side) + Vector((0, 0, 0.001)) for v in (0.01, 0.1, 0.23, 0.38, 0.55, 0.72, 0.87, 0.96)
        ]
        out.append((tube(f"Hood crown seam {side}", pts, 0.00135, mat("mid_robe"), 6), "Head"))
    for i in range(5):
        u = 0.082 + 0.021 * i
        pts = [
            shell(v, u + du) + Vector((0.003, -0.001, 0.002))
            for v, du in ((0.50, 0), (0.48, -0.008), (0.38, -0.008), (0.33, 0.012), (0.30, 0.012))
        ]
        out.append((tube(f"Madder hood stitch {i}", pts, 0.0027, mat("markings"), 7), "Head"))  # T-053: glowing marks
    return out
