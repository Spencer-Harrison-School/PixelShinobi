"""Fingerless kote, with an open thumb and individual sleeves over the proximal knuckles."""

from parts import SIDES, arm_axes, mat
from shapes import loft, ring

NAME, LAYER, PASS = "gloves", 1, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        along, palm = arm_axes(x)
        wrist = ctx.j["wrist_" + s]
        rings = [
            ring(wrist + along * d, rx, ry, axis=along, front=palm)
            for d, rx, ry in [
                (-0.018, 0.031, 0.023),
                (0.019, 0.040, 0.022),
                (0.054, 0.042, 0.021),
                (0.076, 0.039, 0.017),
            ]
        ]
        out.append((loft("Fingerless palm " + s, rings, mat("leather"), 20, 0.001), "body_" + s))
        for finger in ("Index", "Middle", "Ring", "Pinky", "Thumb"):
            f = finger.lower()
            a, b = ctx.j[f + "0_" + s], ctx.j[f + "1_" + s]
            axis = (b - a).normalized()
            width = 0.010 if finger != "Thumb" else 0.013
            rings = [
                ring(a.lerp(b, t), width * r, width * 0.91 * r, axis=axis, front=palm)
                for t, r in ((-0.12, 1), (0.44, 1.02), (0.63, 0.96))
            ]
            out.append((loft(f"{finger} glove {s}", rings, mat("leather"), 10), finger + "1_" + s))
    return out
