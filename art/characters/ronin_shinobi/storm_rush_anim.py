"""T-093: Hand-authored Storm Rush zip and contact strike poses for the Ronin Shinobi.

Solved natively against the Ronin skeleton via weave_signs.RoninWeaveSolver:
- `storm_rush_strike_a` (0.12 s): low diagonal right-hand lightning chop held at full extension.
- `storm_rush_strike_b` (0.12 s): inverted left-hand cross-slash held at full extension.
- `storm_rush_strike_c` (0.12 s): driving double-palm thunder thrust held at full extension.

Each pose is designed to hold cleanly for 2-3 frames per contact so Storm Rush reads as a
sequence of sharp sakuga strikes rather than a blur.
"""
from mathutils import Vector

import weave_signs as ws

STRIKE_DURATION = 0.12

FINGER_BLADE = {
    "Thumb": (30.0, 22.0, 14.0, -18.0, 12.0),
    "Index": (6.0, 6.0, 4.0, 0.0, 0.0),
    "Middle": (6.0, 6.0, 4.0, 0.0, 0.0),
    "Ring": (8.0, 8.0, 6.0, 2.0, 2.0),
    "Pinky": (10.0, 10.0, 8.0, 4.0, 4.0),
}


def make_rush_strike(rig, variant="a"):
    solver = ws.RoninWeaveSolver(rig)

    def sampler(t):
        s = ws._ease_out_cubic(min(1.0, t * 3.0))
        if variant == "a":
            wrist_l = Vector((-0.34, 0.12, 1.15))
            wrist_r = Vector((0.18, -0.62, 1.28))
            twist_z = -24.0 * s
        elif variant == "b":
            wrist_l = Vector((-0.18, -0.62, 1.30))
            wrist_r = Vector((0.36, 0.14, 1.14))
            twist_z = 24.0 * s
        else:
            wrist_l = Vector((-0.16, -0.58, 1.26))
            wrist_r = Vector((0.16, -0.58, 1.26))
            twist_z = 0.0

        spec = {
            "root_loc": (0.0, -0.08 * s, -0.10 * s),
            "Hips": (12.0 * s, 0.0, twist_z * 0.4),
            "Spine": (14.0 * s, 0.0, twist_z * 0.6),
            "Chest": (14.0 * s, 0.0, twist_z),
            "Neck": (-10.0 * s, 0.0, -twist_z * 0.4),
            "Head": (-14.0 * s, 0.0, -twist_z * 0.5),
            "Clavicle_L": (0.0, -4.0, -8.0),
            "Clavicle_R": (0.0, 4.0, 8.0),
            "legs_L": {"Thigh": (-34.0, 14.0, 12.0), "Shin": (52.0, -4.0, 0.0), "Foot": (-18.0, -8.0, 0.0), "Toe": (0.0, 0.0, 0.0)},
            "legs_R": {"Thigh": (18.0, -14.0, -12.0), "Shin": (26.0, 4.0, 0.0), "Foot": (-22.0, 8.0, 0.0), "Toe": (0.0, 0.0, 0.0)},
            "hand_L": {
                "wrist": wrist_l,
                "pole": Vector((-0.62, 0.05, 1.20)),
                "finger_dir": Vector((0.10, -0.96, 0.25)).normalized(),
                "palm_dir": Vector((0.88, 0.10, -0.45)).normalized(),
                "fingers": FINGER_BLADE,
            },
            "hand_R": {
                "wrist": wrist_r,
                "pole": Vector((0.62, 0.05, 1.20)),
                "finger_dir": Vector((-0.10, -0.96, 0.25)).normalized(),
                "palm_dir": Vector((-0.88, 0.10, -0.45)).normalized(),
                "fingers": FINGER_BLADE,
            },
            "cloth_impulse": 1.0,
        }
        return solver.solve(spec)

    sampler.native_quats = True
    return sampler


def build_clips(rig):
    return [
        ("storm_rush_strike_a", STRIKE_DURATION, False, make_rush_strike(rig, "a"), False),
        ("storm_rush_strike_b", STRIKE_DURATION, False, make_rush_strike(rig, "b"), False),
        ("storm_rush_strike_c", STRIKE_DURATION, False, make_rush_strike(rig, "c"), False),
    ]
