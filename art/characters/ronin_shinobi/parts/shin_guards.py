"""Faced greaves bound by crossing cords, leaving the ankle free."""

import math
from parts import SIDES, leg_x, mat
from fabric import grid
from shapes import tube

NAME, LAYER, PASS = "shin guards", 6, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:

        def limb(t, u):
            z = 0.092 + 0.267 * t
            a = math.pi * 2 * u
            r = 0.041 + 0.018 * t + 0.006 * math.sin(math.pi * t)
            return leg_x(x, z) + r * math.sin(a), 0.006 - r * 1.05 * math.cos(a), z

        out.append((grid("Greave leather " + s, limb, 7, 22, mat("leather")), "Shin_" + s))

        def plate(v, u):
            t = 0.04 + 0.87 * v + 0.075 * (1 - abs(2 * u - 1)) * v
            a = (u - 0.5) * 2.35
            z = 0.092 + 0.267 * t
            r = 0.044 + 0.018 * t + 0.006 * math.sin(math.pi * t)
            return leg_x(x, z) + r * math.sin(a), 0.005 - r * 1.08 * math.cos(a), z

        out.append((grid("Greave face " + s, plate, 8, 14, mat("leather"), 0.002), "Shin_" + s))
        for sign in (-1, 1):
            pts = []
            for k in range(41):
                t = k / 40
                z = 0.103 + 0.235 * t
                a = sign * (2.5 * math.pi * t + 0.5)
                r = 0.046 + 0.019 * t + 0.005 * math.sin(math.pi * t)
                pts.append((leg_x(x, z) + r * math.sin(a), 0.005 - r * 1.09 * math.cos(a), z))
            out.append((tube(f"Greave cross tie {s}{sign}", pts, 0.0035, mat("rope"), 5), "Shin_" + s))
    return out
