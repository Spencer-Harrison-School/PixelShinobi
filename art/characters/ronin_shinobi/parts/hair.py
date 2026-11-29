"""3.9 Hair: a few pale strands escaping the hood at the sides of the face."""
from parts import mat
from shapes import ribbon

NAME, LAYER, PASS = "hair", 8, "D0"


def build(ctx):
    out = []
    for x in (-1, 1):
        for i, (dx, top, bottom) in enumerate([(0.072, 1.72, 1.6), (0.085, 1.7, 1.57)]):
            path = [(x * dx, -0.085, top), (x * (dx + 0.008), -0.09, (top + bottom) / 2), (x * (dx + 0.012), -0.08, bottom)]
            out.append((ribbon(f"Hair{i}_{x:+d}", path, 0.014, mat("hair"), normal=(x, -1, 0), ragged=0.02), "Head"))
    return out
