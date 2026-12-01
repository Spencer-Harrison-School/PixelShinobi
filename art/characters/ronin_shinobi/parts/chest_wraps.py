"""3.4 Chest wraps: two worn linen straps crossing in an X over the kimono front, from each
shoulder to the opposite hip, as in the sheet's "chest wrap" close-up. The strap from the left
shoulder lies on top, like the robe beneath it. (The kimono lapels themselves are in mid_robe.)"""
from garment import band
from parts import mat
from parts.mid_robe import BODICE

NAME, LAYER, PASS = "chest wraps", 3, "D2"


def build(ctx):
    out = []
    # Clear of the lapel (5.2 mm + 4 mm folds + 2.5 mm cloth) and its collar band (8.5 + 4.5 mm).
    for side, lift in ((-1, 0.017), (1, 0.0195)):
        # T-105: the straps cross high on the chest and end in the raised sash, as on the sheet.
        path = [(side * 62, 1.43), (side * 40, 1.38), (side * 18, 1.31), (0, 1.245), (-side * 22, 1.18),
                (-side * 42, 1.1)]
        strap = band(f"Chest strap {side:+d}", BODICE, path, 0.042, mat("linen"), lift, 0.003, wobble=0.0012)
        out.append((strap, "torso"))
    return out
