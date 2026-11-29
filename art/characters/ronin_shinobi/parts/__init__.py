"""Ronin Shinobi parts (T-048 onward). One module per part of the build plan; build.py runs them.

Shared here: the working palette (the master sheet's colours, picked by eye at D0; Phase 5
replaces them with nature-ready material slots) and small geometry helpers.
"""
from mathutils import Vector

from rig import SIDES, arm_axes  # noqa: F401  (re-exported for the part modules)
from shapes import material

PALETTE = {
    "outer_robe": "2c2834", "mid_robe": "3a3542", "inner": "6a6170", "trousers": "25222c",
    "pattern": "352f3c", "gold": "b08a4a", "linen": "8f7c62", "obi": "2a2630", "rope": "c8452e",
    "armour": "3b322b", "leather": "5a4035", "tabi": "24222b", "scarf": "342d3f", "hood": "2e2936",
    "mask": "1c1b22", "hair": "c9c1b4", "skin": "d9bea0",
}


def mat(key):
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
