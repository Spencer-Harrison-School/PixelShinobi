"""A laid three-ply sash cord, an off-centre knot and weighted silk tassels."""

import math
from mathutils import Vector
from fabric import spline, grid
from parts import WAIST_LIFT, mat
from shapes import tube

NAME, LAYER, PASS = "rope, knot and tassels", 4, "D0"


def braid(name, path, material, radius, turns, closed=False):
    out = []
    for strand in range(3):
        pts = []
        for j, p in enumerate(path):
            axis = (path[min(j + 1, len(path) - 1)] - path[max(0, j - 1)]).normalized()
            up = Vector((0, -1, 0)) if abs(axis.z) > 0.75 else Vector((0, 0, 1))
            normal = axis.cross(up).normalized()
            across = axis.cross(normal)
            a = 2 * math.pi * (turns * j / (len(path) - (0 if closed else 1)) + strand / 3)
            pts.append(p + radius * 0.55 * (normal * math.cos(a) + across * math.sin(a)))
        out.append((tube(f"{name} ply {strand + 1}", pts, radius * 0.64, material, 4, closed), "Hips"))
    return out


def build(ctx):
    out = []
    for i in range(2):
        path = []
        for j in range(112):
            a = 2 * math.pi * j / 112
            path.append(
                Vector(
                    (
                        0.166 * math.sin(a),
                        -0.133 * math.cos(a),
                        0.970 + WAIST_LIFT + 0.020 * i + 0.012 * math.sin(a - 0.6 + i * 0.9),
                    )
                )
            )
        out += braid(f"Obi winding {i + 1}", path, mat("linen"), 0.010, 18, True)
    knot = [
        (-0.021, -0.142, 0.977 + WAIST_LIFT),
        (-0.049, -0.161, 0.990 + WAIST_LIFT),
        (-0.072, -0.159, 0.963 + WAIST_LIFT),
        (-0.049, -0.173, 0.943 + WAIST_LIFT),
        (-0.026, -0.165, 0.970 + WAIST_LIFT),
        (-0.044, -0.173, 0.985 + WAIST_LIFT),
        (-0.069, -0.156, 0.965 + WAIST_LIFT),
        (-0.064, -0.155, 0.944 + WAIST_LIFT),
    ]
    out += braid("Cinch knot", [spline(knot, i / 60) for i in range(61)], mat("linen"), 0.010, 6)
    for i, (x, length, color) in enumerate(((-0.066, 0.164, "linen"), (-0.019, 0.248, "rope"))):
        path = [(-0.048, -0.151, 0.951 + WAIST_LIFT), (x - 0.008, -0.19, 0.913 + WAIST_LIFT), (x + 0.012, -0.242, 0.954 + WAIST_LIFT - length)]
        out += braid(f"Tassel {i + 1}", [spline(path, j / 32) for j in range(33)], mat(color), 0.006, 5)

        def tuft(v, u):
            a = u * 2 * math.pi
            r = (0.007 + 0.013 * v) * (0.94 + 0.12 * math.cos(9 * a))
            return (
                x + 0.012 + r * math.sin(a) - 0.010 * v,
                -0.242 - r * math.cos(a) - 0.021 * v,
                0.955 + WAIST_LIFT - length - 0.077 * v + 0.005 * v * math.cos(5 * a),
            )

        out.append((grid(f"Brush fringe {i + 1}", tuft, 7, 30, mat(color)), "Hips"))
    return out
