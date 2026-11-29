"""Under-robe with staggered, separately bendable gores."""

import math
from parts import mat
from shapes import loft, ring
from fabric import panel

NAME, LAYER, PASS = "mid robe", 2, "D0"


def gore(name, facing, drift, length, spread, width, color, seed, outer=False):
    path = []
    for t in (0, 0.30, 0.65, 1):
        a = math.radians(facing + drift * t**1.3)
        rx = 0.147 + (0.115 + spread) * t + 0.022 * math.sin(math.pi * t)
        ry = 0.113 + (0.055 + spread * 0.5) * t
        if outer:
            rx += 0.007 + 0.072 * t
            ry += 0.008 + 0.103 * t
        forward = max(0, math.cos(math.radians(facing)))
        clearance = (0.067 if outer else 0.095) * forward * math.sin(math.pi * 0.75 * t)
        path.append(
            (
                rx * math.sin(a)
                + 0.086 * t**2
                + (0.052 if outer else 0.029) * math.sin(math.pi * t) * math.sin(2 * a)
                + (0.11 if facing > 60 and facing < 140 else -0.072 if -145 < facing < -45 else 0) * t**2,
                -ry * math.cos(a) + 0.066 * t * t + 0.036 * math.sin(math.pi * t + seed) * t - clearance,
                0.973 - length * t,
            )
        )
    obj, spec = panel(name, path, width, mat(color), seed, 0.19, 0.31, True)
    return obj, ("Hips", spec)


def build(ctx):
    profile = [
        (1.455, 0.085, 0.074),
        (1.40, 0.158, 0.108),
        (1.28, 0.17, 0.118),
        (1.10, 0.15, 0.108),
        (0.97, 0.157, 0.116),
    ]
    out = [
        (
            loft(
                "Mid robe bodice",
                [ring((0, 0, z), rx, ry) for z, rx, ry in reversed(profile)],
                mat("mid_robe"),
            ),
            "body",
        )
    ]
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
