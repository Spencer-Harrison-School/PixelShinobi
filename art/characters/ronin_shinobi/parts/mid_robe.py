"""1.3 Mid robe: a cross-front kimono tunic, left over right (decision 2). Fitted through the
chest, with its skirt split into panels that show between the outer robe's."""
from parts import mat
from shapes import loft, ring, sector, teeth

NAME, LAYER, PASS = "mid robe", 2, "D0"


def build(ctx):
    m = mat("mid_robe")
    top = [ring((0, -0.005, 1.455), 0.085, 0.074), ring((0, 0, 1.4), 0.158, 0.108), ring((0, 0, 1.28), 0.17, 0.118),
           ring((0, 0, 1.1), 0.15, 0.108), ring((0, 0, 0.97), 0.157, 0.116)]
    out = [(loft("MidRobe", top, m, segments=28, thickness=0.004), "body")]
    for i, (facing, width) in enumerate([(0, 70), (60, 60), (-60, 60), (130, 80), (-130, 80)]):
        rings = [sector((0, 0, 0.98), 0.162, 0.12, facing, width), sector((0, 0, 0.78), 0.195, 0.155, facing, width),
                 sector((0, 0, 0.58), 0.215, 0.17, facing, width,
                        drop=teeth(i + 9.0, 0.09, 4, span=6.2832 * width / 360))]
        out.append((loft(f"MidSkirt{i}", rings, m, segments=16, thickness=0.003), "body"))
    return out
