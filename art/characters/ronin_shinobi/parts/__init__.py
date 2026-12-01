"""Ronin Shinobi parts (T-048 onward). One module per part of the build plan; build.py runs them.

Shared here: the working palette (the master sheet's colours, picked by eye at D0; Phase 5
replaces them with nature-ready material slots) and small geometry helpers.
"""

from mathutils import Vector

from rig import SIDES, arm_axes  # noqa: F401  (re-exported for the part modules)
from shapes import material

PALETTE = {
    "outer_robe": "322e37",
    "mid_robe": "49424a",
    "scarf": "302c34",
    "pattern": "403944",
    "gold": "a48a6d",
    "linen": "85776f",
    "leather": "40363b",
    "rope": "6c2c35",
    "inner": "615a66",
    "collar": "6b6470",
    # T-053: the shared markings material (hood marks, coat hem scrollwork, armour engraving).
    # Baseline is pale gold; each chakra nature recolours it and makes it glow.
    "markings": "c9a56a",
    "armour": "36323a",
    "mask": "26232b",
    "hair": "cdc2b4",
    "skin": "bb9280",
}
# T-105: the waist sits higher, just under the ribs as on the sheet, so the coat reads as a coat
# rather than a skirt from the hips. Pre-stretch metres added to the obi, the rope and the top of
# every skirt panel; the hems stay where they were.
WAIST_LIFT = 0.145
# T-105: how much the robe skirts flare out below the waist (1.0 = the T-053 cut). Lower is a
# sleeker, straighter fall like the sheet.
SKIRT_FLARE = 0.6

SHARED = {"trousers": "scarf", "obi": "mask", "tabi": "mask", "hood": "outer_robe"}


def mat(key):
    key = SHARED.get(key, key)
    return material(key, PALETTE[key])


def leg_x(side_x, z):
    """Centre of the leg at height z (the leg runs from the hip joint to the ankle)."""
    t = max(0.0, min(1.0, (0.93 - z) / (0.93 - 0.09)))
    return side_x * (0.085 + 0.01 * t)


def along_arm(j, s, distance):
    """A point `distance` metres down the arm from the shoulder joint (A-pose: a straight line)."""
    x = -1.0 if s == "L" else 1.0
    return j["shoulder_" + s] + arm_axes(x)[0] * distance


def up_out(x):
    """Unit vector across the A-pose arm pointing up and away from the body."""
    return Vector((x * 0.7071, 0, 0.7071))


def set_nature(name):
    """Recolour every slot from natures.json before a build (T-053); 'baseline' is the default."""
    import json
    from pathlib import Path

    data = json.loads((Path(__file__).resolve().parents[1] / "natures.json").read_text())["natures"][name]
    PALETTE.update(data["slots"])
    return data
