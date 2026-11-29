"""2.3 Shin guards, D1-D3, after the sheet's "shin wrap" close-up: wrapped shin guards with
crisscross red ties, over the trouser cuffs.

Built on each shin, from the ankle to below the knee:

- a leather greave;
- a cloth wrap wound up over it, each turn lapping the last;
- a binding cord round the top;
- thick red cords crossing in three X's down the front;
- a knot at the top front, with short trailing ends.

Rigid on the shin, as before.
"""
import math

from fabric import grid
from limb import Limb, cord_band, cross_ties, knot, spiral_wrap
from parts import SIDES, leg_x, mat

NAME, LAYER, PASS = "shin guards", 6, "D3"
BOTTOM, TOP = 0.092, 0.36


def build(ctx):
    out = []
    for s, x in SIDES:
        limb = Limb((leg_x(x, BOTTOM), 0.006, BOTTOM), (leg_x(x, TOP), 0.006, TOP), (0, -1, 0),
                    lambda t: 0.048 + 0.016 * t + 0.007 * math.sin(math.pi * t))  # clears the calf (fit check)
        bone = "Shin_" + s

        def greave(v, u, limb=limb):
            return limb.point(v, 2 * math.pi * u)

        out.append((grid("Greave leather " + s, greave, 8, 24, mat("leather"), 0.0015), bone))
        out.append((spiral_wrap("Shin wrap " + s, limb, 0.04, 0.94, 4.5, mat("scarf"), lift=0.003, step=0.0024,
                                overlap=1.4, phase=0.4, handed=1 if s == "R" else -1, seed=7 + x), bone))
        out.append((cord_band("Shin top binding " + s, limb, 0.93, 2.5, mat("linen"), 0.0034, 0.0095, 0.018), bone))
        out += [(tie, bone) for tie in cross_ties("Shin cross ties " + s, limb, 0.1, 0.86, 3, mat("rope"), 0.0042,
                                                   0.0112)]
        out += [(piece, bone) for piece in knot("Shin knot " + s, limb, 0.88, 0.0, mat("rope"), 0.011, 0.0135, 0.04)]
    return out
