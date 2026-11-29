"""2.1 Lamellar shoulder armour on both shoulders (decision 1): four thin, faceted slats stacked
like shingles over the shoulder, each a little wider than the one above. At D0 the top two ride
the clavicle and the lower two the upper arm; at D5 each slat gets its own short chain so they
fan apart when the arm rises."""
from parts import SIDES, along_arm, arm_axes, mat, up_out
from shapes import loft, ring

NAME, LAYER, PASS = "shoulder armour", 6, "D0"
SLATS = 4


def build(ctx):
    out = []
    for s, x in SIDES:
        along, _palm = arm_axes(x)
        up = up_out(x)
        for k in range(SLATS):
            start = along_arm(ctx.j, s, -0.03 + 0.048 * k)
            size = 0.092 + 0.011 * k
            rings = [ring(start, size, size, axis=along, front=-up, gap=190),
                     ring(start + along * 0.058, size + 0.012, size + 0.014, axis=along, front=-up, gap=190)]
            bone = ("Clavicle_" if k < 2 else "UpperArm_") + s
            out.append((loft(f"Lamellar{k}_{s}", rings, mat("armour"), segments=7, thickness=0.005, flat=True), bone))
    return out
