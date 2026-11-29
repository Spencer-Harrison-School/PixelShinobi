"""1.5 Outer robe: a fitted travel coat over the shoulders and chest, opening below the obi into
separate layered skirt panels with long torn points (the trousers show between them, as on the
sheet). Loose outer sleeves are open panels over the upper arm. The two patterned flaps hang at
the front."""
from parts import SIDES, along_arm, arm_axes, mat, up_out
from shapes import loft, ribbon, ring, sector, teeth

NAME, LAYER, PASS = "outer robe", 5, "D0"

# Skirt panels: (facing degrees, width degrees, radius offset for layering, hem height, tooth depth)
PANELS = [
    (180, 96, 0.0, 0.42, 0.2),  # back
    (130, 46, 0.014, 0.47, 0.18), (-130, 46, 0.014, 0.47, 0.18),  # back corners, a layer over the back
    (86, 40, 0.006, 0.45, 0.2), (-86, 40, 0.006, 0.45, 0.2),  # sides: gaps either side show the trousers
    (46, 34, 0.02, 0.55, 0.16), (-46, 34, 0.02, 0.55, 0.16),  # front corners, shorter, outermost
]


def build(ctx):
    m = mat("outer_robe")
    coat = [ring((0, -0.005, 1.45), 0.095, 0.08), ring((0, 0, 1.41), 0.2, 0.128), ring((0, 0, 1.3), 0.18, 0.13),
            ring((0, 0, 1.15), 0.162, 0.122), ring((0, 0, 1.0), 0.17, 0.128)]
    out = [(loft("OuterCoat", coat, m, segments=28, thickness=0.004), "body")]
    for i, (facing, width, layer, hem, depth) in enumerate(PANELS):
        r = 1.0 + layer * 6
        profile = [(0.98, 0.172 * r, 0.13 * r), (0.8, 0.215 * r, 0.17 * r), (0.62, 0.255 * r, 0.205 * r)]
        rings = [sector((0, 0, z), rx, ry, facing, width) for z, rx, ry in profile]
        count = max(3, round(width / 16))
        rings.append(sector((0, 0, hem), 0.29 * r, 0.235 * r, facing, width,
                            drop=teeth(i * 1.7 + 0.3, depth, count, span=6.2832 * width / 360)))
        out.append((loft(f"SkirtPanel{i}", rings, m, segments=count * 4, thickness=0.003), "body"))
    for s, x in SIDES:
        along, _palm = arm_axes(x)
        up = up_out(x)
        rings = [ring(along_arm(ctx.j, s, d), r, r * 0.95, axis=along, front=-up, gap=110) for d, r in
                 [(-0.02, 0.078), (0.12, 0.09)]]
        rings.append(ring(along_arm(ctx.j, s, 0.25), 0.105, 0.1, axis=along, front=-up, gap=110,
                          drop=teeth(4 + x, 0.07, 5, span=6.2832 * 250 / 360)))
        out.append((loft("OuterSleeve_" + s, rings, m, segments=20, thickness=0.003), "body"))
    for x in (-1, 1):
        path = [(x * 0.055, -0.16, 0.93), (x * 0.06, -0.19, 0.75), (x * 0.066, -0.225, 0.6), (x * 0.07, -0.24, 0.5)]
        out.append((ribbon(f"FrontFlap_{x:+d}", path, [0.1, 0.105, 0.11, 0.11], mat("pattern"), ragged=0.06), "body"))
        band = [(x * 0.064, -0.228, 0.63), (x * 0.068, -0.236, 0.55)]
        out.append((ribbon(f"FrontFlapBand_{x:+d}", band, 0.112, mat("gold"), normal=(0, -1, 0)), "body"))
    return out
