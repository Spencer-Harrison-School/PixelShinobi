"""1.4 Sleeves: the fitted inner and middle layers, shoulder to mid-forearm, ending in a slanted
cut (the loose outer sleeve is part of the outer robe)."""
from parts import SIDES, along_arm, arm_axes, mat
from shapes import loft, ring, teeth

NAME, LAYER, PASS = "sleeves", 2, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        along, _palm = arm_axes(x)
        profile = [(-0.02, 0.064), (0.12, 0.06), (0.295, 0.057), (0.4, 0.064)]
        rings = [ring(along_arm(ctx.j, s, d), r, r, axis=along, front=(0, -1, 0)) for d, r in profile]
        rings[-1]["drop"] = teeth(2.0 + x, 0.03, 3)
        out.append((loft("Sleeve_" + s, rings, mat("mid_robe"), segments=16, thickness=0.003), "body"))
    return out
