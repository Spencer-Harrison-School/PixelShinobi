"""3.1 Hood: oversized, deep, peaked toward the back; its lower edge tucks under the scarf. The
strongest single read of the character. The face sits in the hood's shadow: a dark shade band
under the brim leaves only the eye line and the mask to read, as on the sheet."""
from parts import mat
from shapes import loft, ring, sector

NAME, LAYER, PASS = "hood", 8, "D0"


def build(ctx):
    rings = [ring((0, 0.01, 1.47), 0.12, 0.115), ring((0, 0.005, 1.51), 0.145, 0.14),
             ring((0, -0.02, 1.56), 0.14, 0.15, gap=95), ring((0, -0.035, 1.66), 0.135, 0.155, gap=100),
             ring((0, -0.035, 1.735), 0.115, 0.14, gap=80), ring((0, -0.01, 1.785), 0.085, 0.11),
             ring((0, 0.015, 1.815), 0.045, 0.065), ring((0, 0.035, 1.83), 0.012, 0.02)]
    out = [(loft("Hood", rings, mat("hood"), segments=20, thickness=0.006, cap_top=True), "body")]
    shade = [sector((0, -0.012, 1.672), 0.092, 0.107, 0, 150), sector((0, -0.02, 1.745), 0.1, 0.118, 0, 150)]
    out.append((loft("HoodShade", shade, mat("mask"), segments=12), "Head"))
    return out
