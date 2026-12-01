"""Under-robe with staggered, separately bendable gores."""

import math
from parts import SKIRT_FLARE, WAIST_LIFT, mat
from shapes import loft, ring
from fabric import panel
from garment import band, edge_angle, flap, seam

NAME, LAYER, PASS = "mid robe", 2, "D2"


def gore(name, facing, drift, length, spread, width, color, seed, outer=False):
    path = []
    for t in (0, 0.30, 0.65, 1):
        a = math.radians(facing + drift * t**1.3)
        k = SKIRT_FLARE
        # T-105: the panels start at the raised waist, narrower there (under the ribs).
        rx = 0.14 + (0.115 + spread) * t * k + 0.022 * math.sin(math.pi * t) * k + 0.03 * t * (1 - k)
        ry = 0.108 + (0.055 + spread * 0.5) * t * k + 0.03 * t * (1 - k)
        if outer:
            rx += 0.007 + 0.072 * t * k
            ry += 0.008 + 0.103 * t * k
        forward = max(0, math.cos(math.radians(facing)))
        clearance = (0.067 if outer else 0.095) * forward * math.sin(math.pi * 0.75 * t)
        path.append(
            (
                rx * math.sin(a)
                + 0.086 * t**2
                + (0.052 if outer else 0.029) * math.sin(math.pi * t) * math.sin(2 * a)
                + (0.11 if facing > 60 and facing < 140 else -0.072 if -145 < facing < -45 else 0) * t**2 * k,
                -ry * math.cos(a) + 0.066 * t * t + 0.036 * math.sin(math.pi * t + seed) * t - clearance,
                0.973 + WAIST_LIFT - (length + WAIST_LIFT) * t,
            )
        )
    obj, spec = panel(name, path, width, mat(color), seed, 0.19, 0.31, True)
    return obj, ("Hips", spec)


BODICE = [
    (1.455, 0.085, 0.074),
    (1.40, 0.158, 0.108),
    (1.28, 0.17, 0.118),
    (1.10, 0.15, 0.108),
    (0.97, 0.157, 0.116),
]
# The kimono front, left over right (decision 2): the wearer's left panel (+X) crosses over the
# chest to the right hip. Its edge, as (angle, height): from behind the neck, over the left
# collarbone, crossing the centre line at the sternum, down to the right side of the waist.
TOP_EDGE = [(180, 1.465), (120, 1.46), (58, 1.445), (28, 1.39), (10, 1.315), (0, 1.265), (-20, 1.17),
            (-45, 1.07), (-58, 0.98)]
UNDER_EDGE = [(-a, z) for a, z in TOP_EDGE]


def kimono_front():
    """D1-D2: the crossed front of the mid robe and the inner layer showing in its V."""
    top, under = edge_angle(TOP_EDGE), edge_angle(UNDER_EDGE)
    collar = mat("collar")  # lighter than the robe, so the crossed collar reads (as on the sheet)
    return [
        # The inner layer filling the V above the crossing, with its lighter collar rim.
        (flap("Inner V", BODICE, under, top, 1.44, 1.255, mat("scarf"), 0.0025, 0.0015, 10, 12), "torso"),
        (band("Inner collar", BODICE, [(-52, 1.445), (-24, 1.385), (-7, 1.325), (0, 1.3), (7, 1.325),
                                       (24, 1.385), (52, 1.445)], 0.02, mat("linen"), 0.0032, 0.0025), "torso"),
        # The right panel's collar, visible until it passes under the left panel.
        (band("Under collar", BODICE, UNDER_EDGE[:6] + [(18, 1.2)], 0.034, collar, 0.0038, 0.004), "torso"),
        # The left panel lapped over the right, and its collar band along the crossing edge.
        (flap("Left lapel", BODICE, top, lambda z: min(top(z) + 78, 125), 1.4, 0.98, mat("mid_robe"),
              0.0052, 0.0025, 18, 12, folds=0.004), "torso"),
        (band("Left collar", BODICE, TOP_EDGE, 0.044, collar, 0.0085, 0.0045, wobble=0.0015), "torso"),
        # D3: the collar band's stitching, along its inner edge.
        (seam("Left collar stitch", BODICE, [(a + 7, z) for a, z in TOP_EDGE[2:]], mat("scarf"), 0.0135, 0.0009), "torso"),
    ]


def build(ctx):
    out = [
        (
            loft(
                "Mid robe bodice",
                [ring((0, 0, z), rx, ry) for z, rx, ry in reversed(BODICE)],
                mat("mid_robe"),
            ),
            "torso",
        )
    ]
    out += kimono_front()
    for i, (angle, drift, length, flare, width, color) in enumerate(
        [
            (-3, 38, 0.67, 0.061, 0.135, "linen"),
            (-18, -13, 0.76, 0.068, 0.170, "mid_robe"),
            (77, 14, 0.62, 0.19, 0.18, "rope"),
            (-90, -16, 0.68, 0.17, 0.18, "rope"),
            (142, -5, 0.72, 0.09, 0.21, "scarf"),
            (-150, 15, 0.76, 0.06, 0.21, "linen"),
            (178, -12, 0.73, 0.10, 0.22, "mid_robe"),
        ]
    ):
        out.append(gore(f"Under robe {i + 1:02}", angle, drift, length, flare, width, color, i))
    return out
