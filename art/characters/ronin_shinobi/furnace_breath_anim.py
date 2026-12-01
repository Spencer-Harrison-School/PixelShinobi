"""T-091: Hand-authored Furnace Breath cast start, breath loop, and end animations for the Ronin Shinobi.

Solved natively against the Ronin skeleton via weave_signs.RoninWeaveSolver:
- `furnace_breath_start` (0.20 s): inhale gather — chest swells, hands snap up to a Tiger-cupped
  mouth seal with elbows flared wide so the silhouette reads at game zoom.
- `furnace_breath_loop` (0.60 s, loop): sustained flame breath — torso leans into the stream,
  hands cupped near the mask framing the breath cone, rhythmic chest pulse.
- `furnace_breath_end` (0.24 s): crisp recoil and return to neutral combat stance.

Designed for upper-body layering in PlayerAnimator so the legs keep walking while channelling.
"""
import math
from mathutils import Vector

import weave_signs as ws

START_DURATION = 0.20
LOOP_DURATION = 0.60
END_DURATION = 0.24

FINGER_BREATH_SEAL = {
    "Thumb": (22.0, 16.0, 12.0, -16.0, 10.0),
    "Index": (10.0, 12.0, 8.0, -4.0, -4.0),
    "Middle": (12.0, 14.0, 10.0, 0.0, 0.0),
    "Ring": (28.0, 32.0, 24.0, 6.0, 6.0),
    "Pinky": (34.0, 36.0, 28.0, 10.0, 10.0),
}


def _breath_spec(lean, pulse, open_w):
    return {
        "root_loc": (0.0, -0.02 * lean, -0.04 * lean),
        "Hips": (4.0 * lean, 0.0, 0.0),
        "Spine": (10.0 * lean + 2.0 * pulse, 0.0, 0.0),
        "Chest": (12.0 * lean + 2.5 * pulse, 0.0, 0.0),
        "Neck": (-8.0 * lean, 0.0, 0.0),
        "Head": (-10.0 * lean - 1.5 * pulse, 0.0, 0.0),
        "Clavicle_L": (0.0, -3.0 * lean, -6.0),
        "Clavicle_R": (0.0, 3.0 * lean, 6.0),
        "legs_L": {"Thigh": (-12.0, 10.0, 8.0), "Shin": (22.0, -3.0, 0.0), "Foot": (-10.0, -7.0, 0.0), "Toe": (0.0, 0.0, 0.0)},
        "legs_R": {"Thigh": (-12.0, -10.0, -8.0), "Shin": (22.0, 3.0, 0.0), "Foot": (-10.0, 7.0, 0.0), "Toe": (0.0, 0.0, 0.0)},
        "hand_L": {
            "wrist": Vector((-0.11 - 0.14 * open_w, -0.34 - 0.04 * lean, 1.48 + 0.02 * pulse)),
            "pole": Vector((-0.56, -0.14, 1.32)),
            "finger_dir": Vector((0.35, -0.88, 0.30)).normalized(),
            "palm_dir": Vector((0.88, 0.36, 0.30)).normalized(),
            "fingers": FINGER_BREATH_SEAL,
        },
        "hand_R": {
            "wrist": Vector((0.11 + 0.14 * open_w, -0.34 - 0.04 * lean, 1.48 + 0.02 * pulse)),
            "pole": Vector((0.56, -0.14, 1.32)),
            "finger_dir": Vector((-0.35, -0.88, 0.30)).normalized(),
            "palm_dir": Vector((-0.88, 0.36, 0.30)).normalized(),
            "fingers": FINGER_BREATH_SEAL,
        },
        "cloth_impulse": 0.75 * lean + 0.25 * pulse,
    }


def make_furnace_breath_start(rig):
    solver = ws.RoninWeaveSolver(rig)

    def sampler(t):
        e = ws._ease_out_cubic(t)
        return solver.solve(_breath_spec(lean=e, pulse=0.0, open_w=1.0 - e))

    sampler.native_quats = True
    return sampler


def make_furnace_breath_loop(rig):
    solver = ws.RoninWeaveSolver(rig)

    def sampler(t):
        pulse = math.sin(t * math.tau * 2.0)
        return solver.solve(_breath_spec(lean=1.0, pulse=pulse, open_w=0.0))

    sampler.native_quats = True
    return sampler


def make_furnace_breath_end(rig):
    solver = ws.RoninWeaveSolver(rig)

    def sampler(t):
        e = ws._smoothstep(0.0, 1.0, t)
        return solver.solve(_breath_spec(lean=1.0 - e, pulse=0.0, open_w=e))

    sampler.native_quats = True
    return sampler


def build_clips(rig):
    return [
        ("furnace_breath_start", START_DURATION, False, make_furnace_breath_start(rig), False),
        ("furnace_breath_loop", LOOP_DURATION, True, make_furnace_breath_loop(rig), False),
        ("furnace_breath_end", END_DURATION, False, make_furnace_breath_end(rig), False),
    ]
