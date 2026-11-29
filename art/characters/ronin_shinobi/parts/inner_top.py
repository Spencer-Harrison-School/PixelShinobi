"""1.1 Inner wrap top: fitted, mostly hidden (layer 1)."""
from parts import mat
from shapes import loft, ring

NAME, LAYER, PASS = "inner wrap top", 1, "D0"


def build(ctx):
    rings = [ring((0, 0, 0.94), 0.145, 0.108), ring((0, 0, 1.07), 0.132, 0.098), ring((0, 0, 1.28), 0.165, 0.114),
             ring((0, -0.004, 1.4), 0.152, 0.1), ring((0, -0.005, 1.46), 0.07, 0.065)]
    return [(loft("InnerTop", rings, mat("inner"), thickness=0.004), "body")]
