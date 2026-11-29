"""3.2 Scarf and collar: a heavy wrap that spills over the shoulders, three wrapped bands around
the neck, a cowl over the chest, and long, torn tails streaming back and to the character's left
(+X), as on the master sheet."""
from parts import mat
from shapes import loft, ribbon, ring, sector, teeth

NAME, LAYER, PASS = "scarf and collar", 7, "D0"


def build(ctx):
    m = mat("scarf")
    out = []
    # The wrap's drape over the shoulders and upper back: the bulk that frames the head.
    drape = [ring((0, 0.0, 1.49), 0.12, 0.105), ring((0, 0.01, 1.44), 0.21, 0.155),
             ring((0, 0.015, 1.38), 0.245, 0.17, drop=teeth(7.0, 0.07, 9))]
    out.append((loft("ScarfDrape", drape, m, segments=36, thickness=0.006), "body"))
    for i, (z, rx, ry, dy) in enumerate([(1.45, 0.14, 0.118, -0.004), (1.49, 0.12, 0.104, -0.01), (1.525, 0.1, 0.092, -0.014)]):
        band = [ring((0, dy, z - 0.026), rx, ry), ring((0, dy - 0.004, z + 0.026), rx * 0.93, ry * 0.93)]
        out.append((loft(f"CollarBand{i}", band, m, segments=14, thickness=0.006, flat=True), "body"))
    cowl = [sector((0, -0.02, 1.5), 0.115, 0.11, 0, 170), sector((0, -0.05, 1.42), 0.15, 0.14, 0, 150),
            sector((0, -0.06, 1.34), 0.14, 0.14, 0, 110, drop=teeth(5.0, 0.06, 4, span=6.2832 * 110 / 360))]
    out.append((loft("Cowl", cowl, m, segments=16, thickness=0.004), "body"))
    tails = [
        [(0.12, 0.06, 1.47), (0.28, 0.1, 1.4), (0.43, 0.13, 1.26), (0.54, 0.15, 1.08), (0.6, 0.16, 0.9)],
        [(0.1, 0.1, 1.46), (0.24, 0.2, 1.42), (0.38, 0.28, 1.32), (0.5, 0.33, 1.16)],
        [(0.05, 0.12, 1.47), (0.1, 0.3, 1.44), (0.16, 0.46, 1.36), (0.2, 0.56, 1.22)],
        [(-0.03, 0.14, 1.44), (-0.02, 0.19, 1.26), (0.02, 0.22, 1.06)],
    ]
    widths = [[0.1, 0.09, 0.075, 0.06, 0.04], [0.08, 0.07, 0.055, 0.04], [0.08, 0.065, 0.05, 0.03],
              [0.13, 0.11, 0.08]]
    for i, (path, w) in enumerate(zip(tails, widths)):
        out.append((ribbon(f"ScarfTail{i}", path, w, m, normal=(0.2, -1, 0.15), ragged=0.08), "Chest"))
    return out
