"""3.3 Face mask: fitted over the nose and mouth, under the hood."""
from parts import mat
from shapes import loft, ring

NAME, LAYER, PASS = "mask", 7, "D0"


def build(ctx):
    rings = [ring((0, -0.016, z), rx, ry, front=(0, 1, 0), gap=150) for z, rx, ry in
             [(1.55, 0.07, 0.083), (1.6, 0.087, 0.104), (1.645, 0.088, 0.104)]]
    return [(loft("Mask", rings, mat("mask"), segments=20, thickness=0.003), "Head")]
