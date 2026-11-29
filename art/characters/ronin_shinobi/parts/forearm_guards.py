"""2.2 Forearm guards, D1-D3, after the sheet's "forearm guard" close-up: layered wrap guards
with leather straps and knots.

Built on each forearm, from just below the elbow to the wrist:

- a leather base cuff;
- three diagonal leather wraps, each overlapping the last like shingles;
- a red cord band wound round the middle;
- thin crossed ties over the wraps;
- a buckled strap at the wrist.

Weighted from the arm beneath (`armskin`), so the guard follows the forearm's twist.
"""
import math

from fabric import grid
from limb import Limb, buckle, cord_band, cross_ties, spiral_wrap
from parts import SIDES, along_arm, mat, up_out

NAME, LAYER, PASS = "forearm guards", 6, "D3"


def build(ctx):
    out = []
    for s, x in SIDES:
        limb = Limb(along_arm(ctx.j, s, 0.355), along_arm(ctx.j, s, 0.568), up_out(x),
                    lambda t: 0.05 - 0.017 * t + 0.003 * (1 - abs(2 * t - 1)))
        skin = "armskin_" + s

        def cuff(v, u, limb=limb):
            return limb.point(v, 2 * math.pi * u)

        out.append((grid("Bracer base " + s, cuff, 8, 24, mat("leather"), 0.0015), skin))
        for i, (t0, t1, phase) in enumerate(((0.02, 0.36, 0.0), (0.3, 0.66, 2.1), (0.6, 0.97, 4.2))):
            out.append((spiral_wrap(f"Bracer wrap {s}{i + 1}", limb, t0, t1, 1.15, mat("leather"),
                                    lift=0.0035 + 0.0022 * i, phase=phase, handed=1 if s == "R" else -1,
                                    seed=i + (3 if s == "R" else 0)), skin))
        out.append((cord_band("Bracer cord " + s, limb, 0.42, 3, mat("rope"), 0.0038, 0.0115, 0.022), skin))
        out += [(tie, skin) for tie in cross_ties("Bracer ties " + s, limb, 0.08, 0.86, 2, mat("rope"), 0.0018, 0.0105)]
        out += [(piece, skin) for piece in buckle("Bracer strap " + s, limb, 0.93, 0.6, mat("leather"), mat("gold"),
                                                   0.02, 0.0105)]
    return out
