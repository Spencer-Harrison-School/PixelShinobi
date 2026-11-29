"""3.7 Tabi boots: split toe (on the toe bone), wrap-around ties, thin flexible sole."""
from parts import SIDES, mat
from shapes import loft, ring

NAME, LAYER, PASS = "tabi", 1, "D0"


def build(ctx):
    out = []
    for s, x in SIDES:
        cx = x * 0.098
        foot = [ring((cx, y, 0.045), rx, rz, axis=(0, -1, 0), front=(0, 0, 1))
                for y, rx, rz in [(0.07, 0.032, 0.034), (0.04, 0.042, 0.044), (-0.06, 0.044, 0.036), (-0.15, 0.04, 0.026),
                                  (-0.195, 0.018, 0.015)]]
        out.append((loft("TabiFoot_" + s, foot, mat("tabi"), segments=20, thickness=0.004), "body"))
        ankle = [ring((cx, 0.01, z), r, r) for z, r in [(0.04, 0.047), (0.12, 0.043), (0.18, 0.045)]]
        out.append((loft("TabiAnkle_" + s, ankle, mat("tabi"), segments=20, thickness=0.004), "body"))
    return out
