"""Bias-cut cowl crossing the breast and three separate, twisting scarf ends."""

import math
from parts import mat
from fabric import grid, panel

NAME, LAYER, PASS = "scarf and collar", 7, "D0"


def build(ctx):
    out = []
    for i, (z, rx, ry, height, color) in enumerate(
        [
            (1.424, 0.184, 0.146, 0.073, "scarf"),
            (1.460, 0.178, 0.155, 0.059, "mid_robe"),
            (1.493, 0.157, 0.137, 0.055, "linen"),
            (1.524, 0.135, 0.122, 0.052, "mid_robe"),
        ]
    ):

        def wrap(v, u):
            a = 2 * math.pi * u
            fold = (
                0.009 * math.sin(math.pi * v)
                + 0.006 * math.sin(math.pi * 2 * v + 2 * a)
                + 0.006 * math.sin(3 * a + 2 * v + i)
            )
            drape = (
                -0.043 * math.cos(a + 0.28)
                + 0.065 * math.sin(a + 0.32 * i)
                - 0.020 * math.cos(2 * a - 0.45 * i)
            )
            return (
                (rx + fold - 0.009 * v) * math.sin(a),
                -(ry + fold - 0.006 * v) * math.cos(a),
                z + drape + (v - 0.5) * height,
            )

        out.append((grid(f"Cowl fold {i + 1}", wrap, 5, 32, mat(color)), "Chest"))
    paths = [
        (
            "Ash pennon",
            [
                (0.08, 0.07, 1.50),
                (0.24, 0.15, 1.57),
                (0.43, 0.19, 1.706),
                (0.59, 0.14, 1.718),
                (0.704, 0.11, 1.578),
            ],
            0.095,
            "linen",
            1,
        ),
        (
            "Sable pennon",
            [
                (0.075, 0.10, 1.47),
                (0.24, 0.25, 1.49),
                (0.53, 0.31, 1.57),
                (0.58, 0.24, 1.46),
                (0.423, 0.28, 1.28),
            ],
            0.115,
            "scarf",
            2,
        ),
        (
            "Madder pennon",
            [
                (-0.09, 0.085, 1.47),
                (-0.25, 0.14, 1.56),
                (-0.42, 0.19, 1.53),
                (-0.527, 0.13, 1.38),
                (-0.505, 0.07, 1.235),
            ],
            0.084,
            "rope",
            3,
        ),
        (
            "Smoke pennon",
            [
                (0.025, 0.11, 1.43),
                (0.11, 0.29, 1.32),
                (0.36, 0.40, 1.20),
                (0.61, 0.35, 1.26),
                (0.69, 0.27, 1.15),
                (0.61, 0.24, 1.01),
            ],
            0.103,
            "mid_robe",
            4,
        ),
    ]
    for name, path, width, color, seed in paths:
        obj, spec = panel(name, path, width, mat(color), seed, 0.23, 1.05)
        out.append((obj, ("Chest", spec)))
    return out
