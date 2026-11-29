"""Lacquered bracers with overlapping leather cuffs and red binding."""

import math
from parts import SIDES, along_arm, arm_axes, mat, up_out
from fabric import grid
from shapes import tube

NAME, LAYER, PASS = "forearm guards", 6, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        axis, _ = arm_axes(x)
        up = up_out(x)
        fw = axis.cross(up)

        def cuff(v, u):
            a = u * math.pi * 2
            d = 0.36 + 0.208 * v
            r = 0.053 - 0.020 * v + 0.003 * math.sin(math.pi * v)
            return along_arm(ctx.j, s, d) + r * (up * math.cos(a) + fw * math.sin(a))

        out.append((grid("Bracer base " + s, cuff, 5, 20, mat("leather")), "body"))

        def plate(v, u):
            t = 0.025 + 0.94 * v
            a = (u - 0.5) * 2.87
            return cuff(t, a / (2 * math.pi)) + 0.003 * (up * math.cos(a) + fw * math.sin(a))

        out.append((grid("Vambrace " + s, plate, 6, 16, mat("leather"), 0.001), "body"))
        for j, t in enumerate((0.09, 0.47, 0.85)):
            pts = []
            for k in range(33):
                a = 2 * math.pi * k / 32
                pts.append(
                    cuff(t + 0.034 * math.cos(a), k / 32) + 0.004 * (up * math.cos(a) + fw * math.sin(a))
                )
            out.append((tube(f"Bracer binding {s}{j}", pts, 0.004, mat("rope"), 5), "body"))
    return out
