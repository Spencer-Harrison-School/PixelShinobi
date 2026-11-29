"""3.8 Fingerless gloves: leather over the palm and the back of the hand, fingers bare."""
from parts import SIDES, arm_axes, mat
from shapes import loft, ring

NAME, LAYER, PASS = "gloves", 1, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        along, palm = arm_axes(x)
        wrist = ctx.j["wrist_" + s]
        rings = [ring(wrist + along * d, rx, ry, axis=along, front=palm) for d, rx, ry in
                 [(-0.03, 0.032, 0.03), (0.02, 0.046, 0.022), (0.075, 0.047, 0.018)]]
        out.append((loft("Glove_" + s, rings, mat("leather"), segments=16, thickness=0.003), "body"))
    return out
