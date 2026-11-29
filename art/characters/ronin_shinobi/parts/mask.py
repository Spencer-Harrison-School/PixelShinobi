"""Sculpted eye surround, eyelid silhouettes and a folded mask over the nose bridge."""

import math
from parts import mat
from fabric import grid
from shapes import tube, ellipsoid

NAME, LAYER, PASS = "mask", 7, "D0"


def face_y(x):
    return -0.119 + 0.043 * (abs(x) / 0.089) ** 1.7


def build(ctx):
    def skin(v, u):
        x = (u - 0.5) * 0.18
        return (
            x,
            face_y(x) + 0.008 * (v - 0.54) ** 2 + 0.018 * (abs(x) / 0.09) ** 5,
            1.659 - 0.013 * abs(x / 0.09) + (0.046 - 0.033 * abs(x / 0.09) ** 2) * v,
        )

    out = [(grid("Eye surround", skin, 7, 30, mat("skin")), "Head")]

    def veil(v, u):
        a = (u - 0.5) * math.pi * 1.26
        x = 0.09 * math.sin(a) * (0.67 + 0.33 * math.sin(v * 1.62))
        ridge = math.exp(-abs(a) * 3)
        y = -0.015 - (0.083 + 0.028 * v + 0.018 * ridge * v) * math.cos(a)
        z = 1.542 + 0.107 * v + 0.020 * ridge * v**2 + 0.008 * abs(math.sin(a)) * v
        y -= (0.0038 * math.sin(15 * v + 2.6 * abs(a)) + 0.0020 * math.sin(22 * v - 2 * a)) * math.cos(a)
        return x, y + 0.013 * (1 - v) ** 2, z + 0.014 * (1 - v) ** 3

    out.append((grid("Folded face veil", veil, 9, 28, mat("mask")), "Head"))
    for side in (-1, 1):

        def eye(v, u):
            x = side * (0.012 + 0.051 * u)
            lid = math.sin(math.pi * u) ** 0.8
            return (
                x,
                face_y(x) - 0.0025 - 0.002 * lid * math.sin(math.pi * v),
                1.666 + 0.009 * u + lid * (0.009 * v - 0.0037),
            )

        out.append((grid(f"Eye white {side}", eye, 4, 14, mat("hair")), "Head"))
        cx = side * 0.037
        iris = ellipsoid(
            f"Iris {side}", (cx, face_y(cx) - 0.005, 1.6713), (0.0048, 0.0018, 0.0045), mat("gold")
        )
        pupil = ellipsoid(
            f"Pupil {side}", (cx, face_y(cx) - 0.007, 1.6715), (0.0024, 0.001, 0.0038), mat("mask"), 12
        )
        glint = ellipsoid(
            f"Catchlight {side}",
            (cx - 0.0014, face_y(cx) - 0.008, 1.6734),
            (0.001, 0.0007, 0.001),
            mat("hair"),
            8,
        )
        out += [(iris, "Head"), (pupil, "Head"), (glint, "Head")]
        for label, h, r in (("Upper lid", 1, 0.00165), ("Lower lid", 0, 0.0008)):
            out.append(
                (tube(f"{label} {side}", [eye(h, i / 12) for i in range(13)], r, mat("mask"), 6), "Head")
            )

        def brow(v, u):
            x = side * (0.009 + 0.063 * u)
            return (
                x,
                face_y(x) - 0.0025,
                1.680
                + 0.015 * u
                + 0.004 * math.sin(math.pi * u)
                + (v - 0.5) * (0.004 + 0.003 * math.sin(math.pi * u)) * (1 - u**3),
            )

        out.append((grid(f"Brow {side}", brow, 1, 12, mat("mask")), "Head"))
    return out
