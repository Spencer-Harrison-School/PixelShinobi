"""3.4 Chest wraps: the light crossed bands over the mid robe, front and back."""
from parts import mat
from shapes import ribbon

NAME, LAYER, PASS = "chest wraps", 3, "D0"


def build(ctx):
    out = []
    for side in (-1, 1):
        for face, y_sign in (("Front", -1), ("Back", 1)):
            path = [(side * 0.15, y_sign * 0.05, 1.43), (side * 0.1, y_sign * 0.118, 1.36), (0, y_sign * 0.132, 1.22),
                    (-side * 0.1, y_sign * 0.128, 1.08), (-side * 0.14, y_sign * 0.112, 1.0)]
            out.append((ribbon(f"ChestWrap{face}_{side:+d}", path, 0.034, mat("linen"), normal=(0, y_sign, 0)), "body"))
    return out
