"""1.2 Hakama-style trousers: full below the knee and gathered into the shin wraps, slim through
the seat. Width between the two sheets (decision 3)."""
from parts import SIDES, leg_x, mat
from shapes import loft, ring

NAME, LAYER, PASS = "trousers", 1, "D0"
BILLOW = 0.122  # widest leg radius, just below the knee


def build(ctx):
    m = mat("trousers")
    out = [(loft("TrousersSeat", [ring((0, 0, 1.0), 0.145, 0.108), ring((0, 0, 0.9), 0.16, 0.118),
                                  ring((0, 0.005, 0.82), 0.168, 0.12)], m, segments=24, thickness=0.004), "body")]
    for s, x in SIDES:
        profile = [(0.86, 0.1), (0.68, 0.12), (0.52, BILLOW), (0.42, BILLOW + 0.008), (0.35, 0.115), (0.3, 0.058)]
        rings = [ring((leg_x(x, z) * 1.3, 0, z), r, r * 0.92) for z, r in profile]
        out.append((loft("TrouserLeg_" + s, rings, m, segments=9, thickness=0.004, flat=True), "body"))  # facets read as pleats
    return out
