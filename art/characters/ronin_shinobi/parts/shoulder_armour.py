"""Four overlapping lacquered lames with a turned brass edge and paired cord bindings."""

import math
from parts import SIDES, along_arm, arm_axes, mat, up_out
from fabric import grid
from shapes import tube

NAME, LAYER, PASS = "shoulder armour", 6, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        axis, _ = arm_axes(x)
        up = up_out(x)
        front = axis.cross(up).normalized()
        for k in range(4):
            start = along_arm(ctx.j, s, -0.062 + 0.041 * k)
            bone = "UpperArm_" + s

            def plate(v, u):
                a = (u - 0.5) * (3.48 + 0.10 * k)
                radius = 0.085 + 0.003 * k + 0.027 * v + 0.004 * math.sin(math.pi * v)
                p = start + up * (radius * math.cos(a)) + front * (radius * 1.21 * math.sin(a))
                return p + axis * (0.064 * v + 0.016 * (1 - math.cos(a)) + 0.004 * math.sin(a))

            name = f"Lame {s}{k + 1}"
            obj = grid(name, plate, 3, 16, mat("armour"), 0.003)
            out.append((obj, bone))
            out.append(
                (
                    tube(
                        name + " piping",
                        [
                            plate(1, i / 24)
                            + 0.003
                            * (
                                up * math.cos((i / 24 - 0.5) * (3.48 + 0.10 * k))
                                + front * math.sin((i / 24 - 0.5) * (3.48 + 0.10 * k))
                            )
                            for i in range(25)
                        ],
                        0.0018,
                        mat("gold"),
                        6,
                    ),
                    bone,
                )
            )
            for j, u in enumerate((0.16, 0.22, 0.78, 0.84)):
                path = [
                    plate(v, u + 0.008 * t)
                    + 0.004
                    * (
                        up * math.cos((u - 0.5) * (3.48 + 0.10 * k))
                        + front * math.sin((u - 0.5) * (3.48 + 0.10 * k))
                    )
                    for t, v in enumerate((0.22, 0.38, 0.56))
                ]
                out.append((tube(f"{name} silk {j}", path, 0.0023, mat("rope"), 6), bone))
    return out
