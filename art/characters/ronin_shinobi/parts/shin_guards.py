"""2.3 Shin guards: wrapped guards over the trouser cuffs, below the knee to the ankle."""
from parts import SIDES, leg_x, mat
from shapes import loft, ring

NAME, LAYER, PASS = "shin guards", 6, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        rings = [ring((leg_x(x, z), -0.004, z), r, r) for z, r in [(0.33, 0.058), (0.24, 0.053), (0.14, 0.047)]]
        out.append((loft("ShinGuard_" + s, rings, mat("tabi"), segments=10, thickness=0.004, flat=True), "body"))
    return out
