"""Closed split-toe shoes with a low welt, instep wraps and a fitted ankle."""

import math
from parts import SIDES, mat
from shapes import loft, ring, tube
from fabric import grid

NAME, LAYER, PASS = "tabi", 1, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        cx = x * 0.097
        for label, shift, radius, toe_y in (
            ("great toe", -x * 0.024, 0.021, -0.185),
            ("outer toes", x * 0.015, 0.032, -0.177),
        ):

            def toe(v, u):
                a = math.pi * 2 * u
                y = 0.066 + (toe_y - 0.066) * v
                end = max(0.018, (1 - v**7) ** 0.48)
                heel = 0.72 + 0.30 * math.sin(v * 2.2)
                return (
                    cx + shift * (0.4 + 0.6 * v) + radius * heel * end * math.sin(a),
                    y,
                    0.017
                    + (0.031 + 0.027 * math.exp(-(((v - 0.49) / 0.31) ** 2)))
                    * (0.5 + 0.5 * math.cos(a))
                    * end,
                )

            out.append((grid("Tabi " + label + " " + s, toe, 14, 16, mat("tabi")), "Foot_" + s))
        rings = [
            ring((cx, 0.011, z), rx, ry)
            for z, rx, ry in (
                (0.026, 0.041, 0.058),
                (0.055, 0.048, 0.068),
                (0.082, 0.047, 0.048),
                (0.12, 0.043, 0.044),
                (0.16, 0.047, 0.046),
            )
        ]
        out.append((loft("Ankle wrap " + s, rings, mat("leather"), 24), "Foot_" + s))
        for k in range(3):
            pts = []
            for j in range(36):
                a = 2 * math.pi * j / 36
                pts.append(
                    (
                        cx + 0.047 * math.sin(a),
                        0.006 - 0.053 * math.cos(a),
                        0.076 + k * 0.014 + 0.008 * math.sin(a + k),
                    )
                )
            out.append((tube(f"Tabi tie {s}{k}", pts, 0.0038, mat("linen"), 5, True), "Foot_" + s))
    return out
