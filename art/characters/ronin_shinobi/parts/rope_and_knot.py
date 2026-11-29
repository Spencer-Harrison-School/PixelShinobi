"""4.1-4.2 The red braided rope around the obi, the large central knot (a core with two side loops)
and the two long tassels ending in tufts."""
import math

from parts import mat
from shapes import ellipsoid, loft, ring, tube

NAME, LAYER, PASS = "rope, knot and tassels", 4, "D0"


def _loop(z, rx, ry, count=28):
    return [(rx * math.sin(2 * math.pi * k / count), -ry * math.cos(2 * math.pi * k / count), z) for k in range(count)]


def build(ctx):
    m = mat("rope")
    out = [(tube("Rope0", _loop(0.985, 0.176, 0.137), 0.008, m, closed=True), "Hips"),
           (tube("Rope1", _loop(0.962, 0.178, 0.139), 0.008, m, closed=True), "Hips"),
           (tube("Rope2", _loop(0.94, 0.177, 0.138), 0.008, m, closed=True), "Hips"),
           (ellipsoid("Knot", (0, -0.148, 0.962), (0.03, 0.018, 0.028), m), "Hips")]
    for x in (-1, 1):
        loop = [(x * 0.02, -0.15, 0.975), (x * 0.05, -0.152, 0.992), (x * 0.068, -0.148, 0.965),
                (x * 0.05, -0.152, 0.94), (x * 0.02, -0.15, 0.955)]
        out.append((tube(f"KnotLoop_{x:+d}", loop, 0.009, m), "Hips"))
        cord = [(x * 0.015, -0.156, 0.94), (x * 0.022, -0.162, 0.8), (x * 0.028, -0.166, 0.7)]
        out.append((tube(f"TasselCord_{x:+d}", cord, 0.005, m), "Hips"))
        tuft = [ring((x * 0.028, -0.166, 0.7), 0.008, 0.008), ring((x * 0.03, -0.167, 0.67), 0.014, 0.012),
                ring((x * 0.032, -0.168, 0.56), 0.02, 0.016)]
        out.append((loft(f"TasselTuft_{x:+d}", tuft, m, segments=8, flat=True), "Hips"))
    return out
