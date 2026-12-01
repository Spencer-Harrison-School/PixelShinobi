"""T-092: Hand-authored Water Prison cast animation (`cast_release`) for the Ronin Shinobi.

Solved natively against the Ronin skeleton via weave_signs.RoninWeaveSolver:
- 0.00 -> 0.22 (Gather): drop into a rooted wide stance, draw both cupped palms wide at the ribs.
- 0.22 -> 0.52 (Clamp / Release): drive torso forward and sweep both arms forward-inward to enclose
  a levitating sphere in front of the chest, palms cupping inward with spread fingers.
- 0.52 -> 1.00 (Hold & Recoil): brief crisp containment hold with subtle breath/cloth follow-through.

Blender armature conventions: +X = right (R), -X = left (L), -Y = forward, +Z = up.
"""
import math
from mathutils import Vector

import weave_signs as ws

CAST_DURATION = 0.42

# Cupped water-containment fingers: (j1_curl, j2_curl, j3_curl, j1_splay_deg, j1_abd_deg).
FINGER_CUPPED = {
    "Thumb": (24.0, 18.0, 14.0, -20.0, 12.0),
    "Index": (18.0, 22.0, 14.0, -6.0, -6.0),
    "Middle": (16.0, 24.0, 16.0, 0.0, 0.0),
    "Ring": (18.0, 24.0, 16.0, 5.0, 5.0),
    "Pinky": (22.0, 26.0, 18.0, 10.0, 10.0),
}


def make_water_prison_cast(rig):
    """Build a Ronin-native `cast_release` sampler (native_quats=True) for Water Prison."""
    solver = ws.RoninWeaveSolver(rig)

    def sampler(t):
        # Phase 1: snappy gather (0.0 -> 0.22)
        g = ws._ease_out_cubic(t / 0.22) if t < 0.22 else 1.0
        # Phase 2: decisive forward clamp (0.22 -> 0.54)
        c = ws._ease_out_cubic((t - 0.22) / 0.32) if t > 0.22 else 0.0
        # Phase 3: subtle containment recoil/settle (0.54 -> 1.0)
        r = ws._smoothstep(0.54, 1.0, t)

        # Root drops on gather, surges forward slightly on clamp.
        root_y = -0.06 * c + 0.015 * r
        root_z = -0.055 * g - 0.045 * c + 0.025 * r

        # Torso coils slightly back on gather, then drives forward into the cast.
        spine_x = -4.0 * g + 16.0 * c - 3.0 * r
        chest_x = -5.0 * g + 14.0 * c - 2.0 * r
        neck_x = 4.0 * g - 10.0 * c + 2.0 * r
        head_x = 3.0 * g - 12.0 * c + 2.0 * r

        # Wrists: gather wide near ribs -> thrust forward cupping a ~0.34 m water sphere.
        gather_L = Vector((-0.44, -0.14, 1.24))
        clamp_L = Vector((-0.19, -0.54, 1.32))
        settle_L = Vector((-0.21, -0.50, 1.35))

        gather_R = Vector((0.44, -0.14, 1.24))
        clamp_R = Vector((0.19, -0.54, 1.32))
        settle_R = Vector((0.21, -0.50, 1.35))

        wrist_L = gather_L.lerp(clamp_L, c).lerp(settle_L, r)
        wrist_R = gather_R.lerp(clamp_R, c).lerp(settle_R, r)

        # Elbows flare wide to frame the silhouette cleanly at 640x360 pixel scale.
        pole_L = Vector((-0.62, -0.10 - 0.14 * c, 1.22 + 0.04 * c))
        pole_R = Vector((0.62, -0.10 - 0.14 * c, 1.22 + 0.04 * c))

        # Fingers point forward and slightly upward; palms face inward toward each other.
        finger_L = Vector((0.22 * c, -0.92, 0.32)).normalized()
        finger_R = Vector((-0.22 * c, -0.92, 0.32)).normalized()
        palm_L = Vector((0.94, 0.20, 0.25)).normalized()
        palm_R = Vector((-0.94, 0.20, 0.25)).normalized()

        spec = {
            "root_loc": (0.0, root_y, root_z),
            "Hips": (6.0 * g + 8.0 * c - 2.0 * r, 0.0, 0.0),
            "Spine": (spine_x, 0.0, 0.0),
            "Chest": (chest_x, 0.0, 0.0),
            "Neck": (neck_x, 0.0, 0.0),
            "Head": (head_x, 0.0, 0.0),
            "Clavicle_L": (0.0, -4.0 * c, -6.0 * g + 10.0 * c),
            "Clavicle_R": (0.0, 4.0 * c, 6.0 * g - 10.0 * c),
            "legs_L": {
                "Thigh": (-18.0 * g - 12.0 * c + 4.0 * r, 14.0, 10.0),
                "Shin": (32.0 * g + 18.0 * c - 6.0 * r, -4.0, 0.0),
                "Foot": (-14.0 * g - 6.0 * c + 2.0 * r, -8.0, 0.0),
                "Toe": (0.0, 0.0, 0.0),
            },
            "legs_R": {
                "Thigh": (-18.0 * g - 10.0 * c + 4.0 * r, -14.0, -10.0),
                "Shin": (32.0 * g + 14.0 * c - 6.0 * r, 4.0, 0.0),
                "Foot": (-14.0 * g - 4.0 * c + 2.0 * r, 8.0, 0.0),
                "Toe": (0.0, 0.0, 0.0),
            },
            "hand_L": {
                "wrist": wrist_L,
                "pole": pole_L,
                "finger_dir": finger_L,
                "palm_dir": palm_L,
                "fingers": FINGER_CUPPED,
            },
            "hand_R": {
                "wrist": wrist_R,
                "pole": pole_R,
                "finger_dir": finger_R,
                "palm_dir": palm_R,
                "fingers": FINGER_CUPPED,
            },
            "cloth_impulse": 0.9 * c + 0.35 * (1.0 - r),
        }
        return solver.solve(spec)

    sampler.native_quats = True
    return sampler


def build_clip(rig):
    """Return the exporter clip tuple `(name, duration, loop, sampler, is_mocap)`."""
    return ("cast_release", CAST_DURATION, False, make_water_prison_cast(rig), False)
