"""2.2 Forearm guards: layered wrap guards with leather straps, mid-forearm to wrist."""
from parts import SIDES, along_arm, arm_axes, mat
from shapes import loft, ring

NAME, LAYER, PASS = "forearm guards", 6, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        along, _palm = arm_axes(x)
        rings = [ring(along_arm(ctx.j, s, d), r, r * 0.92, axis=along, front=(0, -1, 0))
                 for d, r in [(0.37, 0.046), (0.47, 0.043), (0.56, 0.038)]]
        out.append((loft("ForearmGuard_" + s, rings, mat("leather"), segments=10, thickness=0.004, flat=True), "body"))
    return out
