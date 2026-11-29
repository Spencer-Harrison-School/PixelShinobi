"""3.5 Obi: the wide dark sash the rope sits on."""
from parts import mat
from shapes import loft, ring

NAME, LAYER, PASS = "obi", 4, "D0"


def build(ctx):
    rings = [ring((0, 0, 0.91), 0.166, 0.127), ring((0, 0, 0.96), 0.17, 0.13), ring((0, 0, 1.02), 0.162, 0.123)]
    return [(loft("Obi", rings, mat("obi"), thickness=0.01), "Hips")]
