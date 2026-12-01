"""2.1 Lamellar shoulder armour on both shoulders (decision 1), D1-D3, after the sheet's "shoulder
plate" close-up.

Four broad lames cascade from the shoulder cap to mid upper arm, each overlapping the one above.
Each lame is a row of small lacquered plates: every plate's trailing edge stands a little proud
of the next, with a groove at the joint, so the row reads as separate plates. On each lame:

- a turned brass lip along the lower edge;
- a horizontal lace woven through the plates, and vertical lacing at each joint;
- a rivet on each plate.

A quilted pad sits beneath.

Bones (D5 preparation): each lame has its own bone. The top lame hangs from the collarbone and
the rest from the upper arm, so the tiers can later be given springs to fan apart when the arm
rises (T-054).
"""
import math

from fabric import grid
from limb import add_bone, studs, tubes
from parts import SIDES, along_arm, arm_axes, mat, up_out
from shapes import tube

NAME, LAYER, PASS = "shoulder armour", 6, "D3"
LAMES = 4
# T-105: sleeker armour, closer to the arm like the sheet (was 0.1 + 0.007 k + 0.03 v, arc 3.55).
LAME_RADIUS, LAME_TIER, LAME_FLARE, LAME_DEPTH = 0.09, 0.005, 0.017, 1.1


def lame_frame(ctx, s, x, k):
    """Point on lame k at (v down the lame, u across its arc), lifted `lift` off it."""
    axis, _ = arm_axes(x)
    up = up_out(x)
    front = axis.cross(up).normalized()
    start = along_arm(ctx.j, s, -0.085 + 0.05 * k)
    arc = 3.35 + 0.1 * k

    def point(v, u, lift=0.0):
        a = (u - 0.5) * arc
        radius = LAME_RADIUS + LAME_TIER * k + LAME_FLARE * v + 0.004 * math.sin(math.pi * v) + lift
        return start + up * (radius * math.cos(a)) + front * (radius * LAME_DEPTH * math.sin(a)) + axis * (
            0.076 * v + 0.016 * (1 - math.cos(a)))

    def normal(u):
        a = (u - 0.5) * arc
        return (up * math.cos(a) + front * math.sin(a) / LAME_DEPTH).normalized()

    return point, normal


def build(ctx):
    out = []
    for s, x in SIDES:
        axis, _ = arm_axes(x)
        up = up_out(x)
        front = axis.cross(up).normalized()

        # The quilted pad beneath the lames: padded cloth, with stitched channels.
        pad_start = along_arm(ctx.j, s, -0.1)

        def pad(v, u, pad_start=pad_start, up=up, front=front, axis=axis):
            a = (u - 0.5) * 3.9
            quilt = 0.0022 * abs(math.sin(math.pi * v * 8))
            radius = 0.08 + 0.016 * v + quilt
            return pad_start + up * (radius * math.cos(a)) + front * (radius * 1.06 * math.sin(a)) + axis * (0.23 * v)

        out.append((grid(f"Shoulder pad {s}", pad, 24, 28, mat("scarf"), 0.003), "arm_" + s))

        for k in range(LAMES):
            point, normal = lame_frame(ctx, s, x, k)
            plates = 7 + k

            def plate(v, u, point=point, plates=plates):
                f = (u * plates) % 1.0
                shingle = 0.0055 * f  # each plate's trailing edge stands proud of the next
                groove = -0.0022 * max(0.0, 1.0 - f / 0.08)
                return point(v, u, shingle + groove)

            parent = "Clavicle_" + s if k == 0 else "UpperArm_" + s
            bone = add_bone(ctx.rig, f"Lame {s}{k + 1}", point(0, 0.5, 0.01), point(1, 0.5, 0.01), parent)
            name = f"Lame {s}{k + 1}"
            lame = grid(name, plate, 5, plates * 6, mat("armour"), 0.003)
            lame["pattern_rows"], lame["pattern_columns"] = 5, plates * 6 + 1  # for markings.py
            out.append((lame, bone))
            # Turned brass lip on the lower edge.
            lip = [point(1, i / 48, 0.0042) for i in range(49)]
            out.append((tube(name + " lip", lip, 0.0021, mat("gold"), 6), bone))
            # Horizontal lace woven through the plates, and vertical lacing at each joint.
            weave = [point(0.46, i / 96, 0.0046 + 0.0014 * math.sin(2 * math.pi * plates * i / 96)) for i in range(97)]
            stitches = [[point(v, j / plates, 0.0044) for v in (0.12, 0.3, 0.46, 0.62, 0.8)] for j in range(1, plates)]
            out.append((tube(name + " lace", weave, 0.0015, mat("rope"), 5), bone))
            out.append((tubes(name + " joint lacing", stitches, 0.0012, mat("rope")), bone))
            # A rivet on each plate.
            rivets = [point(0.22, (j + 0.55) / plates, 0.0045) for j in range(plates)]
            out.append((studs(name + " rivets", rivets, [normal((j + 0.55) / plates) for j in range(plates)],
                              0.0024, mat("gold")), bone))
    return out
