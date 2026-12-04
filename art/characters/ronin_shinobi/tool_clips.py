"""T-096 onward: hand-keyed ninja tool clips for the Ronin, solved natively (no retarget).

Each clip is a list of key poses at clip fractions, and every segment eases into its key
(`ease`: "out" snaps then settles, "in" winds up, "inout" glides, "hold" stays). Poses are
solved by weave_signs.RoninWeaveSolver (2-bone arm IK, palm frames, world-axis torso Eulers), so
the numbers read as character space: +X the Ronin's right, -Y forward, +Z up.

Blade-held hands are written by where the blade points (`blade`) and which way the palm faces
(`palm`): `blade_hand` turns that into the hand frame for the tool's grip (T-095: forward grips
exit the index side of the fist, reverse grips the pinky side). In the game the grip's finger
pose (GripPoseModifier) closes the fingers; the clip only bakes a matching fist.

Torso Eulers: X + leans forward, Z + turns the chest toward +X. Thigh X - swings the leg
forward, Shin X + bends the knee, Foot X - points the toe.

Sides: the rig's `_R` bones sit at +X, which is the Ronin's anatomical LEFT (he faces -Y; the
garments already treat +X as the wearer's left). The tools live in his anatomical right hand,
the `_L` bones. Poses here are written the intuitive way round (main hand `hand_R` at +X, as if
+X were his right) and `mirror()` flips them onto the real right side before solving.
"""
import math

from mathutils import Vector

import weave_signs as ws

FIST = {
    "Thumb": (26.0, 30.0, 22.0, 12.0, -10.0),
    "Index": (62.0, 76.0, 46.0, 0.0),
    "Middle": (68.0, 80.0, 48.0, 0.0),
    "Ring": (72.0, 80.0, 48.0, 0.0),
    "Pinky": (76.0, 80.0, 46.0, 0.0),
}
GUARD_OPEN = {
    "Thumb": (12.0, 10.0, 6.0, -6.0, 12.0),
    "Index": (8.0, 10.0, 8.0, 3.0),
    "Middle": (10.0, 12.0, 9.0, 0.0),
    "Ring": (14.0, 15.0, 11.0, -3.0),
    "Pinky": (18.0, 18.0, 13.0, -6.0),
}

EASES = {
    "out": ws._ease_out_cubic,
    "in": ws._ease_in_cubic,
    "inout": ws._ease_in_out_quad,
    "linear": lambda x: ws._clamp(x, 0.0, 1.0),
    "hold": lambda x: 0.0,
}


def blade_hand(side, blade, palm, reverse=False, tilt=0.0):
    """(finger_dir, palm_dir) that point a held blade along `blade` with the palm toward `palm`.

    Hand frame (rig.py): +Y the fingers, +Z out of the palm, X = Y x Z. A forward grip's blade
    leaves the index side: -X on the right hand, +X on the left; a reverse grip the other side.
    `tilt` (degrees) is a diagonal grip that turns the blade from the index side toward the
    fingertips (T-103: the swords, 35)."""
    sign = -1.0 if side == "R" else 1.0
    if reverse:
        sign = -sign
    b = Vector(blade).normalized()
    z_h = Vector(palm)
    z_h = (z_h - b * z_h.dot(b)).normalized()
    t = math.radians(tilt)
    # In the hand plane the blade is sign*cos(t)*X + sin(t)*Y. With n = Z x b (so b x n = Z):
    n = z_h.cross(b).normalized()
    if sign > 0:
        x_h = b * math.cos(t) - n * math.sin(t)
        y_h = b * math.sin(t) + n * math.cos(t)
    else:
        n = -n  # X' = -X keeps (X', Y) left-handed; b x n = -Z
        x_h = -(b * math.cos(t) - n * math.sin(t))
        y_h = b * math.sin(t) + n * math.cos(t)
    return y_h.normalized(), z_h


def hand(wrist, pole, blade=None, palm=(0.0, 0.0, -1.0), side="R", reverse=False, fingers=None,
         finger_dir=None, tilt=0.0):
    """One hand key: a blade-held hand (`blade` given) or a free hand (`finger_dir`)."""
    if blade is not None:
        f, p = blade_hand(side, blade, palm, reverse, tilt)
    else:
        f, p = Vector(finger_dir).normalized(), Vector(palm).normalized()
    return {"wrist": Vector(wrist), "pole": Vector(pole), "finger_dir": f, "palm_dir": p,
            "fingers": fingers or (FIST if blade is not None else GUARD_OPEN)}


def legs(thigh, shin, foot=(0.0, 0.0, 0.0), toe=(0.0, 0.0, 0.0)):
    return {"Thigh": tuple(thigh), "Shin": tuple(shin), "Foot": tuple(foot), "Toe": tuple(toe)}


def _lerp(a, b, w):
    if isinstance(a, dict):
        return {k: _lerp(a[k], b[k], w) for k in a}
    if isinstance(a, Vector):
        return a.lerp(b, w)
    if isinstance(a, tuple):
        return tuple(x + (y - x) * w for x, y in zip(a, b))
    return a + (b - a) * w


def _blend(a, b, w):
    out = {}
    for k, va in a.items():
        vb = b[k]
        if k.startswith("hand_"):
            out[k] = {
                "wrist": va["wrist"].lerp(vb["wrist"], w),
                "pole": va["pole"].lerp(vb["pole"], w),
                "finger_dir": ws._slerp_dir(va["finger_dir"], vb["finger_dir"], w),
                "palm_dir": ws._slerp_dir(va["palm_dir"], vb["palm_dir"], w),
                "fingers": ws._lerp_fingers(va["fingers"], vb["fingers"], w),
            }
        else:
            out[k] = _lerp(va, vb, w)
    return out


def _flip_euler(e):
    return (e[0], -e[1], -e[2])


def _flip_vec(v):
    return Vector((-v.x, v.y, v.z))


def mirror(p):
    """Reflect a pose across the body's mid plane (x -> -x): left and right swap."""
    out = {}
    for k, v in p.items():
        if k == "root_loc":
            out[k] = (-v[0], v[1], v[2])
        elif k in ("Hips", "Spine", "Chest", "Neck", "Head"):
            out[k] = _flip_euler(v)
        elif k.startswith(("Clavicle_", "legs_", "hand_")):
            other = k[:-1] + ("L" if k.endswith("R") else "R")
            if k.startswith("Clavicle_"):
                out[other] = _flip_euler(v)
            elif k.startswith("legs_"):
                out[other] = {part: _flip_euler(e) for part, e in v.items()}
            else:
                out[other] = dict(v, wrist=_flip_vec(v["wrist"]), pole=_flip_vec(v["pole"]),
                                  finger_dir=_flip_vec(v["finger_dir"]), palm_dir=_flip_vec(v["palm_dir"]))
        else:
            out[k] = v
    return out


def keyed(rig, keys, mirrored=True, sword_step=None):
    """Sampler over [(t, pose, ease)] keys (t in 0..1, first key at 0, last at 1). `mirrored`
    flips poses written main-hand-at-+X onto the Ronin's real right hand (see the module doc)."""
    solver = ws.RoninWeaveSolver(rig)
    keys = sorted(((t, mirror(p) if mirrored else p, e) for t, p, e in keys), key=lambda k: k[0])

    def pose_at(t):
        if t <= keys[0][0]:
            return keys[0][1]
        for (t0, p0, _e0), (t1, p1, e1) in zip(keys, keys[1:]):
            if t <= t1:
                w = EASES[e1]((t - t0) / max(1e-6, t1 - t0))
                return _blend(p0, p1, w)
        return keys[-1][1]

    def sampler(t):
        spec = pose_at(t)
        quats, location = solver.solve(spec)
        if sword_step is not None:
            _plant_sword_step(solver, quats, location, spec, t, *sword_step)
        return quats, location

    sampler.native_quats = True
    sampler.pose_at = pose_at
    return sampler


def pose(base, **changes):
    """A copy of `base` with keys replaced (hands and legs replaced whole)."""
    out = dict(base)
    out.update(changes)
    return out


# ------------------------------------------------------------------------------- kunai (T-096)

# Fighting guard, kunai in the main hand (forward grip), off hand up and open, off-side foot
# forward. Written main hand at +X (see `mirror`). The blade points forward and a little up.
KUNAI_GUARD = {
    "root_loc": (0.0, 0.0, -0.03),
    "Hips": (3.0, 0.0, -6.0),
    "Spine": (1.0, 0.0, 2.0),
    "Chest": (2.0, 0.0, 2.0),
    "Neck": (-2.0, 0.0, 1.0),
    "Head": (-1.0, 0.0, 1.0),
    "Clavicle_L": (0.0, 0.0, 0.0),
    "Clavicle_R": (0.0, 0.0, 0.0),
    "legs_L": legs((-22.0, 6.0, 8.0), (26.0, 0.0, 0.0), (-6.0, 0.0, 0.0)),
    "legs_R": legs((10.0, -8.0, -12.0), (18.0, 0.0, 0.0), (-12.0, 0.0, 0.0)),
    "hand_L": hand((-0.14, -0.4, 1.38), (-0.44, -0.12, 1.14), palm=(0.6, -0.2, -0.2), side="L",
                   finger_dir=(0.1, -0.55, 0.83)),
    "hand_R": hand((0.2, -0.32, 1.2), (0.44, 0.0, 1.04), blade=(-0.15, -0.85, 0.5), palm=(-0.9, 0.0, -0.3)),
    "cloth_impulse": 0.15,
}

# Anticipation: settle onto the back leg and coil the main side back; the kunai chambers at the
# hip, the off hand reaches out to measure the distance.
KUNAI_COIL = pose(
    KUNAI_GUARD,
    root_loc=(0.01, 0.04, -0.06),
    Hips=(1.0, 0.0, 8.0),
    Spine=(-2.0, 0.0, 5.0),
    Chest=(-3.0, 0.0, 7.0),
    Neck=(-1.0, 0.0, -10.0),
    Head=(0.0, 0.0, -8.0),
    Clavicle_R=(0.0, 5.0, -7.0),
    legs_L=legs((-18.0, 6.0, 8.0), (20.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((6.0, -10.0, -12.0), (34.0, 0.0, 0.0), (-20.0, 0.0, 0.0)),
    hand_L=hand((-0.12, -0.52, 1.36), (-0.42, -0.26, 1.16), palm=(0.4, -0.6, -0.2), side="L",
                finger_dir=(0.05, -0.85, 0.5)),
    hand_R=hand((0.3, 0.0, 1.06), (0.45, 0.2, 1.2), blade=(-0.1, -0.88, 0.45), palm=(-0.8, 0.0, -0.6)),
    cloth_impulse=0.3,
)

# Contact: drive off the back leg into a lunge; the chest turns through, putting the main
# shoulder behind a rising stab at full reach; the off hand pulls back to the chest.
KUNAI_STAB = pose(
    KUNAI_GUARD,
    root_loc=(-0.01, -0.06, -0.075),
    Hips=(5.0, 0.0, -12.0),
    Spine=(4.0, 0.0, -6.0),
    Chest=(5.0, 0.0, -8.0),
    Neck=(-6.0, 0.0, 12.0),
    Head=(-4.0, 0.0, 8.0),
    Clavicle_R=(0.0, -8.0, 6.0),
    Clavicle_L=(0.0, 4.0, 4.0),
    legs_L=legs((-36.0, 6.0, 6.0), (42.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((22.0, -6.0, -10.0), (8.0, 0.0, 0.0), (-26.0, 0.0, 0.0)),
    hand_L=hand((-0.2, -0.18, 1.3), (-0.46, 0.06, 1.12), palm=(0.7, 0.2, -0.3), side="L",
                finger_dir=(0.2, -0.35, 0.9)),
    hand_R=hand((0.16, -0.66, 1.36), (0.4, -0.3, 1.14), blade=(-0.05, -0.8, 0.6), palm=(-0.85, 0.0, -0.5)),
    cloth_impulse=1.0,
)
# Held contact: the same line, pushed a hair further (the hit lands here).
KUNAI_STAB_HOLD = pose(
    KUNAI_STAB,
    root_loc=(-0.01, -0.07, -0.08),
    hand_R=hand((0.16, -0.69, 1.37), (0.4, -0.32, 1.14), blade=(-0.05, -0.78, 0.63), palm=(-0.85, 0.0, -0.5)),
    cloth_impulse=0.8,
)

KUNAI_LINK_DURATION = 0.56
# Fractions match game/data/tools/kunai.tres: contact 0.34, recovery from 0.55.
KUNAI_LINK_KEYS = [
    (0.0, KUNAI_GUARD, "linear"),
    (0.26, KUNAI_COIL, "inout"),
    (0.34, KUNAI_STAB, "out"),
    (0.55, KUNAI_STAB_HOLD, "linear"),
    (0.8, pose(KUNAI_GUARD, root_loc=(0.0, -0.03, -0.05), cloth_impulse=0.4), "inout"),
    (1.0, KUNAI_GUARD, "inout"),
]


# ------------------------------------------------------------------------------- kunai throw (T-097)

# Cock: the kunai goes back beside the head (blade pointing back and up), the chest turns the main
# side away, the off arm points at the target to aim.
KUNAI_THROW_COCK = pose(
    KUNAI_GUARD,
    root_loc=(0.01, 0.03, -0.045),
    Hips=(0.0, 0.0, 8.0),
    Spine=(-3.0, 0.0, 6.0),
    Chest=(-5.0, 0.0, 9.0),
    Neck=(0.0, 0.0, -12.0),
    Head=(1.0, 0.0, -8.0),
    Clavicle_R=(0.0, 4.0, 10.0),
    legs_L=legs((-16.0, 6.0, 8.0), (18.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((8.0, -10.0, -12.0), (30.0, 0.0, 0.0), (-18.0, 0.0, 0.0)),
    hand_L=hand((-0.06, -0.58, 1.42), (-0.4, -0.3, 1.26), palm=(0.3, -0.2, -0.9), side="L",
                finger_dir=(0.05, -0.97, 0.2)),
    hand_R=hand((0.34, 0.12, 1.44), (0.5, 0.18, 1.12), blade=(0.1, 0.55, 0.83), palm=(-0.7, 0.3, 0.2)),
    cloth_impulse=0.35,
)
# Release: the arm whips through to full reach at shoulder height, the blade aimed forward; the
# chest turns through and the weight lands on the front leg; the off hand tucks to the chest.
KUNAI_THROW_RELEASE = pose(
    KUNAI_GUARD,
    root_loc=(-0.01, -0.05, -0.06),
    Hips=(4.0, 0.0, -10.0),
    Spine=(4.0, 0.0, -6.0),
    Chest=(6.0, 0.0, -10.0),
    Neck=(-6.0, 0.0, 14.0),
    Head=(-4.0, 0.0, 8.0),
    Clavicle_R=(0.0, -6.0, 4.0),
    legs_L=legs((-30.0, 6.0, 6.0), (34.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((18.0, -6.0, -10.0), (10.0, 0.0, 0.0), (-24.0, 0.0, 0.0)),
    hand_L=hand((-0.2, -0.2, 1.3), (-0.46, 0.04, 1.12), palm=(0.7, 0.2, -0.3), side="L",
                finger_dir=(0.2, -0.35, 0.9)),
    hand_R=hand((0.14, -0.64, 1.38), (0.42, -0.26, 1.22), blade=(-0.05, -0.95, 0.3), palm=(-0.5, 0.0, -0.85)),
    cloth_impulse=1.0,
)
# Follow-through: the hand snaps on down and across the body, palm down.
KUNAI_THROW_FOLLOW = pose(
    KUNAI_THROW_RELEASE,
    root_loc=(-0.01, -0.06, -0.07),
    Chest=(8.0, 0.0, -14.0),
    hand_R=hand((-0.04, -0.46, 1.08), (0.3, -0.3, 1.1), blade=(-0.6, -0.7, -0.3), palm=(-0.2, 0.0, -1.0)),
    cloth_impulse=0.7,
)

KUNAI_THROW_DURATION = 0.4
# Fractions match game/data/tools/kunai.tres: release (active) at 0.4, recovery from 0.48.
KUNAI_THROW_KEYS = [
    (0.0, KUNAI_GUARD, "linear"),
    (0.3, KUNAI_THROW_COCK, "inout"),
    (0.4, KUNAI_THROW_RELEASE, "out"),
    (0.48, KUNAI_THROW_RELEASE, "hold"),
    (0.66, KUNAI_THROW_FOLLOW, "out"),
    (1.0, KUNAI_GUARD, "inout"),
]

# ------------------------------------------------------------------------------- giant shuriken (T-100..T-102)

# Ready guard with the giant shuriken held horizontally by its hub on the main side, clear of the
# torso so the 4 blades read cleanly in silhouette. Palm down keeps the disc flat (hub normal = +Z).
GIANT_GUARD = pose(
    KUNAI_GUARD,
    root_loc=(0.0, 0.0, -0.04),
    Hips=(4.0, 0.0, -4.0),
    Spine=(2.0, 0.0, 2.0),
    Chest=(3.0, 0.0, 4.0),
    Neck=(-3.0, 0.0, -2.0),
    Head=(-2.0, 0.0, -2.0),
    hand_L=hand((-0.20, -0.40, 1.34), (-0.46, -0.14, 1.14), palm=(0.6, -0.2, -0.2), side="L",
                finger_dir=(0.1, -0.55, 0.83)),
    hand_R=hand((0.38, -0.22, 1.14), (0.54, 0.04, 1.18), blade=(-0.2, -0.98, 0.0), palm=(0.0, 0.08, -0.99)),
    cloth_impulse=0.2,
)

# T-100: wide horizontal AoE sweep (Y). Starts already loading back (no dead guard) so the
# anticipation reads immediately on button press.
GIANT_SWEEP_START = pose(
    GIANT_GUARD,
    root_loc=(0.03, 0.04, -0.07),
    Hips=(4.0, 0.0, 14.0),
    Spine=(2.0, 0.0, 12.0),
    Chest=(4.0, 0.0, 18.0),
    Neck=(-2.0, 0.0, -18.0),
    Head=(0.0, 0.0, -14.0),
    Clavicle_R=(0.0, 4.0, -6.0),
    legs_L=legs((-20.0, 6.0, 8.0), (24.0, 0.0, 0.0), (-6.0, 0.0, 0.0)),
    legs_R=legs((8.0, -10.0, -12.0), (32.0, 0.0, 0.0), (-18.0, 0.0, 0.0)),
    hand_L=hand((-0.22, -0.48, 1.30), (-0.46, -0.22, 1.14), palm=(0.5, -0.4, -0.2), side="L",
                finger_dir=(0.05, -0.82, 0.56)),
    hand_R=hand((0.52, 0.16, 1.16), (0.60, 0.28, 1.24), blade=(0.6, -0.8, 0.0), palm=(-0.12, 0.05, -0.99)),
    cloth_impulse=0.35,
)

# Peak anticipation: deep crouch, torso coiled wide to main side, shuriken loaded far back-right.
GIANT_SWEEP_COIL = pose(
    GIANT_SWEEP_START,
    root_loc=(0.05, 0.07, -0.10),
    Hips=(4.0, 0.0, 24.0),
    Spine=(2.0, 0.0, 18.0),
    Chest=(4.0, 0.0, 26.0),
    Neck=(-2.0, 0.0, -28.0),
    Head=(0.0, 0.0, -22.0),
    Clavicle_R=(0.0, 6.0, -10.0),
    legs_L=legs((-18.0, 8.0, 10.0), (22.0, 0.0, 0.0), (-6.0, 0.0, 0.0)),
    legs_R=legs((6.0, -12.0, -14.0), (40.0, 0.0, 0.0), (-22.0, 0.0, 0.0)),
    hand_L=hand((-0.18, -0.54, 1.30), (-0.44, -0.28, 1.16), palm=(0.4, -0.5, -0.2), side="L",
                finger_dir=(0.05, -0.88, 0.45)),
    hand_R=hand((0.58, 0.28, 1.14), (0.64, 0.38, 1.24), blade=(0.85, -0.52, 0.0), palm=(-0.14, 0.04, -0.99)),
    cloth_impulse=0.45,
)

# T-108: arc from the right into a 45-degree frontal spinning buzzsaw hold in front of the Ronin.
GIANT_SWEEP_MID = pose(
    GIANT_GUARD,
    root_loc=(0.01, -0.06, -0.09),
    Hips=(8.0, 0.0, -4.0),
    Spine=(6.0, 0.0, -4.0),
    Chest=(8.0, 0.0, -6.0),
    Neck=(-6.0, 0.0, 6.0),
    Head=(-4.0, 0.0, 4.0),
    Clavicle_R=(0.0, -6.0, 4.0),
    Clavicle_L=(0.0, 4.0, 4.0),
    legs_L=legs((-34.0, 6.0, 6.0), (40.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((20.0, -6.0, -10.0), (12.0, 0.0, 0.0), (-24.0, 0.0, 0.0)),
    hand_L=hand((-0.34, -0.04, 1.24), (-0.50, 0.14, 1.14), palm=(0.7, 0.2, -0.2), side="L",
                finger_dir=(-0.15, 0.1, 0.96)),
    hand_R=hand((0.32, -0.66, 1.18), (0.54, -0.28, 1.20), blade=(-0.45, -0.88, 0.1), palm=(-0.28, -0.58, -0.76)),
    cloth_impulse=1.0,
)

# 45-degree frontal spinning hold: braced low, shuriken held squarely in front at 45 deg forward pitch.
GIANT_SWEEP_FRONT_45 = pose(
    GIANT_SWEEP_MID,
    root_loc=(-0.01, -0.08, -0.10),
    Hips=(10.0, 0.0, -10.0),
    Spine=(8.0, 0.0, -8.0),
    Chest=(10.0, 0.0, -12.0),
    Neck=(-8.0, 0.0, 10.0),
    Head=(-5.0, 0.0, 8.0),
    Clavicle_R=(0.0, -8.0, 6.0),
    hand_L=hand((-0.32, -0.12, 1.24), (-0.50, 0.08, 1.12), palm=(0.7, 0.2, -0.2), side="L",
                finger_dir=(0.05, -0.2, 0.96), fingers=FIST),
    hand_R=hand((0.08, -0.68, 1.18), (0.42, -0.34, 1.16), blade=(-0.15, -0.70, 0.70), palm=(0.0, -0.707, -0.707)),
    cloth_impulse=1.0,
)

GIANT_SWEEP_HOLD_PULSE = pose(
    GIANT_SWEEP_FRONT_45,
    root_loc=(-0.01, -0.085, -0.11),
    Chest=(12.0, 0.0, -14.0),
    hand_R=hand((0.06, -0.70, 1.20), (0.42, -0.36, 1.16), blade=(-0.15, -0.70, 0.70), palm=(0.0, -0.707, -0.707)),
    cloth_impulse=0.95,
)

GIANT_SWEEP_DURATION = 0.68
# Fractions match game/data/tools/giant_shuriken.tres: contact 0.30, recovery from 0.60.
GIANT_SWEEP_KEYS = [
    (0.0, GIANT_SWEEP_START, "linear"),
    (0.22, GIANT_SWEEP_COIL, "inout"),
    (0.30, GIANT_SWEEP_MID, "out"),
    (0.45, GIANT_SWEEP_FRONT_45, "out"),
    (0.60, GIANT_SWEEP_HOLD_PULSE, "linear"),
    (0.84, pose(GIANT_GUARD, root_loc=(-0.01, -0.03, -0.06), cloth_impulse=0.45), "inout"),
    (1.0, GIANT_GUARD, "inout"),
]

GIANT_SWEEP_HOLD_DURATION = 0.40
GIANT_SWEEP_HOLD_KEYS = [
    (0.0, GIANT_SWEEP_FRONT_45, "linear"),
    (0.5, GIANT_SWEEP_HOLD_PULSE, "inout"),
    (1.0, GIANT_SWEEP_FRONT_45, "inout"),
]


# T-101: slow, heavy horizontal throw (B) and catch clip.
GIANT_THROW_START = pose(
    GIANT_GUARD,
    root_loc=(0.03, 0.04, -0.06),
    Hips=(2.0, 0.0, 14.0),
    Spine=(-2.0, 0.0, 12.0),
    Chest=(-3.0, 0.0, 16.0),
    Neck=(1.0, 0.0, -16.0),
    Head=(1.0, 0.0, -14.0),
    hand_L=hand((-0.12, -0.52, 1.36), (-0.42, -0.26, 1.20), palm=(0.3, -0.2, -0.9), side="L",
                finger_dir=(0.05, -0.95, 0.3)),
    hand_R=hand((0.48, 0.14, 1.28), (0.58, 0.24, 1.24), blade=(0.5, -0.86, 0.0), palm=(0.0, 0.0, -1.0)),
    cloth_impulse=0.35,
)

# Heavy wind-up: coiled back onto rear leg, shuriken held flat and far back, off arm sighting.
GIANT_THROW_WINDUP = pose(
    GIANT_THROW_START,
    root_loc=(0.05, 0.09, -0.09),
    Hips=(2.0, 0.0, 26.0),
    Spine=(-4.0, 0.0, 20.0),
    Chest=(-6.0, 0.0, 28.0),
    Neck=(2.0, 0.0, -28.0),
    Head=(2.0, 0.0, -24.0),
    Clavicle_R=(0.0, 6.0, 8.0),
    legs_L=legs((-14.0, 6.0, 8.0), (16.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((8.0, -12.0, -14.0), (38.0, 0.0, 0.0), (-22.0, 0.0, 0.0)),
    hand_L=hand((-0.08, -0.60, 1.38), (-0.40, -0.32, 1.24), palm=(0.25, -0.2, -0.94), side="L",
                finger_dir=(0.04, -0.98, 0.18)),
    hand_R=hand((0.58, 0.30, 1.30), (0.66, 0.38, 1.26), blade=(0.8, -0.6, 0.0), palm=(0.0, 0.0, -1.0)),
    cloth_impulse=0.5,
)

# Release: big step forward, arm whips flat through to full forward reach at throw height.
GIANT_THROW_RELEASE = pose(
    GIANT_GUARD,
    root_loc=(-0.02, -0.08, -0.08),
    Hips=(6.0, 0.0, -16.0),
    Spine=(5.0, 0.0, -12.0),
    Chest=(8.0, 0.0, -18.0),
    Neck=(-6.0, 0.0, 18.0),
    Head=(-4.0, 0.0, 14.0),
    Clavicle_R=(0.0, -8.0, 6.0),
    legs_L=legs((-34.0, 6.0, 6.0), (40.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((20.0, -6.0, -10.0), (10.0, 0.0, 0.0), (-26.0, 0.0, 0.0)),
    hand_L=hand((-0.34, 0.14, 1.26), (-0.52, 0.26, 1.14), palm=(0.7, 0.3, -0.2), side="L",
                finger_dir=(-0.15, 0.15, 0.95)),
    hand_R=hand((0.14, -0.72, 1.24), (0.44, -0.32, 1.22), blade=(-0.1, -0.99, 0.0), palm=(0.0, 0.0, -1.0)),
    cloth_impulse=1.0,
)

# Follow-through: arm carries across and slightly down after the heavy release.
GIANT_THROW_FOLLOW = pose(
    GIANT_THROW_RELEASE,
    root_loc=(-0.02, -0.09, -0.085),
    Chest=(10.0, 0.0, -26.0),
    Neck=(-7.0, 0.0, 24.0),
    Head=(-5.0, 0.0, 20.0),
    hand_R=hand((-0.32, -0.52, 1.12), (0.04, -0.52, 1.20), palm=(-0.2, 0.0, -0.98),
                finger_dir=(-0.7, -0.7, -0.1), fingers=GUARD_OPEN),
    cloth_impulse=0.75,
)

GIANT_EMPTY_GUARD = pose(
    GIANT_GUARD,
    hand_R=hand((0.26, -0.34, 1.24), (0.48, -0.04, 1.12), palm=(-0.7, -0.2, -0.3),
                finger_dir=(-0.1, -0.65, 0.75), fingers=GUARD_OPEN),
    cloth_impulse=0.15,
)

GIANT_THROW_DURATION = 0.60
# Fractions match game/data/tools/giant_shuriken.tres: release (active) at 0.40, recovery from 0.50.
GIANT_THROW_KEYS = [
    (0.0, GIANT_THROW_START, "linear"),
    (0.30, GIANT_THROW_WINDUP, "inout"),
    (0.40, GIANT_THROW_RELEASE, "out"),
    (0.50, GIANT_THROW_RELEASE, "hold"),
    (0.72, GIANT_THROW_FOLLOW, "out"),
    (1.0, GIANT_EMPTY_GUARD, "inout"),
]

# T-101: catch clip when the returning giant shuriken reaches the hand (plays upper-body layered).
GIANT_CATCH_REACH = pose(
    GIANT_GUARD,
    Hips=(4.0, 0.0, -8.0),
    Spine=(3.0, 0.0, -6.0),
    Chest=(5.0, 0.0, -10.0),
    Neck=(-4.0, 0.0, 10.0),
    Head=(-3.0, 0.0, 8.0),
    Clavicle_R=(0.0, -4.0, 4.0),
    hand_L=hand((-0.24, -0.32, 1.32), (-0.48, -0.08, 1.14), palm=(0.6, -0.2, -0.2), side="L",
                finger_dir=(0.1, -0.5, 0.85)),
    hand_R=hand((0.24, -0.64, 1.24), (0.48, -0.28, 1.18), palm=(0.0, 0.0, -1.0),
                finger_dir=(-0.1, -0.98, 0.15), fingers=GUARD_OPEN),
    cloth_impulse=0.35,
)

GIANT_CATCH_GRAB = pose(
    GIANT_GUARD,
    Hips=(2.0, 0.0, 8.0),
    Spine=(0.0, 0.0, 8.0),
    Chest=(-2.0, 0.0, 12.0),
    Neck=(1.0, 0.0, -10.0),
    Head=(1.0, 0.0, -8.0),
    Clavicle_R=(0.0, 4.0, -4.0),
    hand_L=hand((-0.22, -0.42, 1.34), (-0.46, -0.16, 1.14), palm=(0.6, -0.2, -0.2), side="L",
                finger_dir=(0.1, -0.6, 0.8)),
    hand_R=hand((0.40, -0.24, 1.24), (0.56, 0.02, 1.20), blade=(-0.15, -0.98, 0.0), palm=(0.0, 0.06, -0.99)),
    cloth_impulse=0.8,
)

GIANT_CATCH_HOLD = pose(
    GIANT_CATCH_GRAB,
    hand_R=hand((0.42, -0.18, 1.20), (0.56, 0.06, 1.18), blade=(-0.15, -0.98, 0.0), palm=(0.0, 0.08, -0.99)),
    cloth_impulse=0.5,
)

GIANT_CATCH_DURATION = 0.34
GIANT_CATCH_KEYS = [
    (0.0, GIANT_CATCH_REACH, "linear"),
    (0.28, GIANT_CATCH_GRAB, "out"),
    (0.55, GIANT_CATCH_HOLD, "linear"),
    (1.0, GIANT_GUARD, "inout"),
]


# T-102: upper-body wire-steer hold stance (layered over idle/run while LT is held).
GIANT_WIRE_HOLD = pose(
    GIANT_GUARD,
    Hips=(3.0, 0.0, -8.0),
    Spine=(2.0, 0.0, -10.0),
    Chest=(3.0, 0.0, -14.0),
    Neck=(-3.0, 0.0, 12.0),
    Head=(-2.0, 0.0, 10.0),
    Clavicle_R=(0.0, -4.0, 4.0),
    Clavicle_L=(0.0, 3.0, 2.0),
    hand_L=hand((-0.24, -0.26, 1.32), (-0.48, -0.02, 1.14), palm=(0.6, 0.1, -0.3), side="L",
                finger_dir=(0.1, -0.45, 0.88), fingers=FIST),
    hand_R=hand((0.20, -0.62, 1.22), (0.44, -0.24, 1.14), blade=(-0.1, -0.95, 0.25), palm=(-0.4, 0.0, -0.9)),
    cloth_impulse=0.3,
)

GIANT_WIRE_TUG = pose(
    GIANT_WIRE_HOLD,
    Spine=(1.0, 0.0, -12.0),
    Chest=(2.0, 0.0, -16.0),
    hand_R=hand((0.18, -0.58, 1.24), (0.44, -0.20, 1.14), blade=(-0.1, -0.95, 0.25), palm=(-0.4, 0.0, -0.9)),
    cloth_impulse=0.4,
)

GIANT_WIRE_HOLD_DURATION = 0.60
GIANT_WIRE_HOLD_KEYS = [
    (0.0, GIANT_WIRE_HOLD, "linear"),
    (0.5, GIANT_WIRE_TUG, "inout"),
    (1.0, GIANT_WIRE_HOLD, "inout"),
]


# ------------------------------------------------------------------------------- shuriken slash (T-098)

# The star is pinched between thumb and index (T-095 `shuriken_pinch`) and lies in the plane of
# the palm. Palm down, it lies flat in a horizontal arc, its edge leading on the thumb side as the
# hand sweeps across the body.
def _star_hand(wrist, pole, fingers_to):
    return hand(wrist, pole, palm=(0.0, 0.1, -1.0), finger_dir=fingers_to, fingers=FIST)


SHURIKEN_GUARD = pose(
    KUNAI_GUARD,
    hand_R=_star_hand((0.22, -0.34, 1.3), (0.46, -0.02, 1.12), (0.15, -0.97, 0.15)),
)
# Wind: a short pull of the hand out to the main side, chest turned a touch away.
SHURIKEN_WIND = pose(
    SHURIKEN_GUARD,
    root_loc=(0.01, 0.02, -0.04),
    Hips=(1.0, 0.0, 5.0),
    Spine=(-1.0, 0.0, 4.0),
    Chest=(-2.0, 0.0, 8.0),
    Neck=(-1.0, 0.0, -8.0),
    Head=(0.0, 0.0, -6.0),
    Clavicle_R=(0.0, 3.0, 4.0),
    hand_R=_star_hand((0.54, -0.12, 1.42), (0.58, 0.18, 1.18), (0.8, -0.56, 0.2)),
    cloth_impulse=0.25,
)
# Contact: a flat, fast sweep across the body at chest height; the chest snaps through and the
# off hand tucks in. Short, so the recovery is quick.
SHURIKEN_CUT = pose(
    SHURIKEN_GUARD,
    root_loc=(-0.01, -0.04, -0.05),
    Hips=(3.0, 0.0, -9.0),
    Spine=(3.0, 0.0, -6.0),
    Chest=(4.0, 0.0, -12.0),
    Neck=(-4.0, 0.0, 14.0),
    Head=(-3.0, 0.0, 8.0),
    Clavicle_R=(0.0, -5.0, 4.0),
    legs_L=legs((-28.0, 6.0, 6.0), (32.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((16.0, -6.0, -10.0), (12.0, 0.0, 0.0), (-20.0, 0.0, 0.0)),
    hand_L=hand((-0.2, -0.22, 1.3), (-0.46, 0.02, 1.12), palm=(0.7, 0.2, -0.3), side="L",
                finger_dir=(0.2, -0.35, 0.9)),
    hand_R=_star_hand((-0.32, -0.5, 1.38), (0.16, -0.4, 1.2), (-0.7, -0.7, 0.08)),
    cloth_impulse=0.9,
)
SHURIKEN_CUT_HOLD = pose(
    SHURIKEN_CUT,
    hand_R=_star_hand((-0.38, -0.44, 1.37), (0.12, -0.42, 1.2), (-0.78, -0.6, 0.08)),
    cloth_impulse=0.7,
)

SHURIKEN_SLASH_DURATION = 0.32
# Fractions match game/data/tools/shuriken.tres: contact 0.3, recovery from 0.5.
SHURIKEN_SLASH_KEYS = [
    (0.0, SHURIKEN_GUARD, "linear"),
    (0.22, SHURIKEN_WIND, "inout"),
    (0.3, SHURIKEN_CUT, "out"),
    (0.5, SHURIKEN_CUT_HOLD, "linear"),
    (1.0, SHURIKEN_GUARD, "inout"),
]

# ------------------------------------------------------------------------------- shuriken throw (T-099)

# A flat backhand flick built to chain into itself: it starts and ends cocked (the star by the off
# shoulder, palm down, forearm across the chest), flicks out to full reach on the release frame
# with the palm still down so the star leaves flat, and snaps straight back.
SHURIKEN_READY = pose(
    SHURIKEN_GUARD,
    root_loc=(0.0, 0.01, -0.035),
    Chest=(1.0, 0.0, -6.0),
    Neck=(-2.0, 0.0, 5.0),
    Clavicle_R=(0.0, -3.0, 2.0),
    hand_R=_star_hand((-0.1, -0.3, 1.38), (0.32, -0.22, 1.18), (-0.92, -0.35, 0.1)),
)
SHURIKEN_FLICK = pose(
    SHURIKEN_READY,
    root_loc=(0.0, -0.025, -0.04),
    Hips=(3.0, 0.0, -2.0),
    Chest=(4.0, 0.0, 4.0),
    Neck=(-4.0, 0.0, -2.0),
    Clavicle_R=(0.0, -4.0, 6.0),
    hand_R=_star_hand((0.2, -0.64, 1.4), (0.48, -0.26, 1.24), (0.35, -0.93, 0.05)),
    cloth_impulse=0.5,
)

SHURIKEN_THROW_DURATION = 0.2
# Fractions match game/data/tools/shuriken.tres: release at 0.36, recovery from 0.52.
SHURIKEN_THROW_KEYS = [
    (0.0, SHURIKEN_READY, "linear"),
    (0.36, SHURIKEN_FLICK, "out"),
    (0.52, SHURIKEN_FLICK, "hold"),
    (1.0, SHURIKEN_READY, "inout"),
]

# ------------------------------------------------------------------------------- sword strike (T-103)

SWORD_TILT = 35.0  # the sword grips lie diagonally across the palm (T-103 grip data)


def jian(wrist, pole, blade, palm):
    return hand(wrist, pole, blade=blade, palm=palm, tilt=SWORD_TILT)


def ninjato(wrist, pole, blade, palm):
    return hand(wrist, pole, blade=blade, palm=palm, side="L", tilt=SWORD_TILT)


# Guard: jian in the main hand, point at throat height; ninjato low across the body in the off
# hand, point forward. Written main hand at +X (see `mirror`).
SWORD_GUARD = pose(
    KUNAI_GUARD,
    hand_R=jian((0.18, -0.34, 1.24), (0.44, -0.04, 1.06), (-0.12, -0.85, 0.5), (-0.95, 0.0, -0.3)),
    hand_L=ninjato((-0.2, -0.24, 1.12), (-0.46, 0.0, 1.04), (0.35, -0.85, 0.2), (0.6, 0.0, -0.8)),
)
# T-124: connected fencing steps and alternating diagonal cuts.
# The pelvis starts each cut, then chest, then blade. These keys are in source-clip fractions,
# mapped to unchanged gameplay windows by sword.tres / PlayerAnimator.sync_move.
SWORD_C1_COIL = pose(
    SWORD_GUARD, root_loc=(0.0, 0.0, -0.065),
    Hips=(6.0, 0.0, -18.0), Spine=(3.0, 0.0, -6.0), Chest=(4.0, 0.0, -10.0),
    Neck=(-3.0, 0.0, 18.0), Head=(-2.0, 0.0, 12.0),
    hand_R=jian((-0.08, -0.22, 1.10), (0.22, -0.05, 1.10), (-0.65, -0.55, -0.30), (-0.3, -0.6, 0.7)),
    hand_L=ninjato((-0.30, -0.20, 1.04), (-0.48, 0.02, 1.10), (-0.75, -0.45, -0.20), (0.4, -0.6, 0.7)),
    cloth_impulse=0.35,
)
SWORD_C1_ENTRY = pose(SWORD_C1_COIL, Hips=(4.0, 0.0, -10.0), Chest=(2.0, 0.0, -6.0), root_loc=(0.0, 0.0, -0.045))
SWORD_C1_SLASH = pose(
    SWORD_GUARD, root_loc=(0.015, 0.0, -0.075),
    Hips=(5.0, 0.0, 16.0), Spine=(3.0, 0.0, 7.0), Chest=(2.0, 0.0, 12.0),
    Neck=(-3.0, 0.0, -18.0), Head=(-2.0, 0.0, -10.0),
    hand_R=jian((0.43, -0.35, 1.52), (0.54, -0.05, 1.30), (0.65, -0.60, 0.46), (-0.4, -0.4, -0.8)),
    hand_L=ninjato((0.12, -0.40, 1.42), (-0.14, -0.22, 1.28), (0.58, -0.65, 0.40), (0.3, -0.4, -0.8)),
    cloth_impulse=1.0,
)
SWORD_C1_HOLD = pose(
    SWORD_C1_SLASH, Chest=(1.0, 0.0, 16.0),
    hand_R=jian((0.48, -0.28, 1.61), (0.56, 0.0, 1.36), (0.78, -0.44, 0.44), (-0.4, -0.4, -0.8)),
    hand_L=ninjato((0.20, -0.35, 1.51), (-0.08, -0.16, 1.32), (0.66, -0.57, 0.48), (0.3, -0.4, -0.8)),
    cloth_impulse=0.8,
)
# The first rising cut carries up into the second cut's high outside load.
SWORD_C2_ENTRY = pose(
    SWORD_C1_HOLD, root_loc=(0.01, 0.0, -0.055),
    Hips=(3.0, 0.0, 17.0), Chest=(0.0, 0.0, 10.0),
    hand_R=jian((0.45, -0.10, 1.65), (0.56, 0.08, 1.38), (0.60, -0.30, 0.74), (-0.4, -0.5, -0.7)),
    hand_L=ninjato((0.21, -0.22, 1.52), (-0.04, -0.02, 1.33), (0.58, -0.42, 0.65), (0.3, -0.5, -0.7)),
    cloth_impulse=0.45,
)
SWORD_C2_COIL = pose(SWORD_C2_ENTRY, root_loc=(0.01, 0.0, -0.07), Hips=(5.0, 0.0, 20.0), Chest=(-2.0, 0.0, 14.0))
SWORD_C2_SLASH = pose(
    SWORD_GUARD, root_loc=(-0.015, 0.0, -0.075),
    Hips=(5.0, 0.0, -17.0), Spine=(3.0, 0.0, -7.0), Chest=(3.0, 0.0, -12.0),
    Neck=(-3.0, 0.0, 18.0), Head=(-2.0, 0.0, 10.0),
    hand_R=jian((-0.17, -0.39, 1.16), (0.12, -0.20, 1.25), (-0.70, -0.65, -0.28), (-0.3, -0.4, -0.8)),
    hand_L=ninjato((-0.43, -0.30, 1.07), (-0.54, -0.04, 1.26), (-0.72, -0.58, -0.38), (0.4, -0.4, -0.8)),
    cloth_impulse=1.0,
)
SWORD_C2_HOLD = pose(
    SWORD_C2_SLASH, Chest=(5.0, 0.0, -16.0),
    hand_R=jian((-0.22, -0.32, 1.09), (0.08, -0.16, 1.22), (-0.76, -0.48, -0.43), (-0.3, -0.4, -0.8)),
    hand_L=ninjato((-0.47, -0.22, 1.00), (-0.56, 0.02, 1.20), (-0.78, -0.44, -0.45), (0.4, -0.4, -0.8)),
    cloth_impulse=0.8,
)
SWORD_C3_ENTRY = pose(SWORD_C2_HOLD, root_loc=(-0.01, 0.0, -0.055), Hips=(3.0, 0.0, -15.0), cloth_impulse=0.45)
SWORD_C3_OPEN = pose(
    SWORD_GUARD, root_loc=(0.0, 0.0, -0.09),
    Hips=(2.0, 0.0, -5.0), Spine=(-2.0, 0.0, 0.0), Chest=(-5.0, 0.0, 3.0),
    Neck=(2.0, 0.0, 0.0), Head=(2.0, 0.0, 0.0),
    hand_R=jian((0.48, -0.18, 1.46), (0.55, 0.12, 1.32), (0.70, -0.42, 0.58), (0.0, -0.6, -0.8)),
    hand_L=ninjato((-0.48, -0.18, 1.46), (-0.55, 0.12, 1.32), (-0.70, -0.42, 0.58), (0.0, -0.6, -0.8)),
    cloth_impulse=0.6,
)
SWORD_C3_CROSS = pose(
    SWORD_GUARD, root_loc=(0.0, 0.0, -0.11),
    Hips=(10.0, 0.0, 4.0), Spine=(5.0, 0.0, 0.0), Chest=(6.0, 0.0, -4.0),
    Neck=(-5.0, 0.0, 0.0), Head=(-3.0, 0.0, 0.0),
    hand_R=jian((-0.18, -0.39, 1.13), (0.15, -0.18, 1.24), (-0.62, -0.68, -0.38), (0.2, -0.3, -0.9)),
    hand_L=ninjato((0.18, -0.40, 1.25), (-0.15, -0.19, 1.29), (0.62, -0.68, -0.38), (-0.2, -0.3, -0.9)),
    cloth_impulse=1.0,
)
SWORD_C3_HOLD = pose(
    SWORD_C3_CROSS, Chest=(9.0, 0.0, -4.0),
    hand_R=jian((-0.28, -0.30, 1.04), (0.10, -0.12, 1.20), (-0.76, -0.48, -0.44), (0.2, -0.3, -0.9)),
    hand_L=ninjato((0.28, -0.30, 1.16), (-0.10, -0.12, 1.25), (0.76, -0.48, -0.44), (-0.2, -0.3, -0.9)),
    cloth_impulse=0.9,
)


def _sword_cut_keys(entry, coil, contact, follow, carry, contact_at, recovery_at, recovery_seconds):
    """Foot/pelvis lead, chest follows, blades describe a curved passing pose before contact."""
    drive = pose(coil, Hips=contact["Hips"], Spine=contact["Spine"], root_loc=contact["root_loc"])
    passing = _blend(drive, contact, 0.48)
    passing["Chest"] = contact["Chest"]
    for side in ("L", "R"):
        h = dict(passing["hand_" + side])
        h["wrist"] = h["wrist"] + Vector((0.0, -0.05, 0.06))
        passing["hand_" + side] = h
    handoff = recovery_at + (1.0 - recovery_at) * 0.06 / recovery_seconds
    return [
        (0.0, entry, "linear"),
        (contact_at - 0.12, coil, "inout"),
        (contact_at - 0.065, drive, "in"),
        (contact_at - 0.03, passing, "in"),
        (contact_at, contact, "in"),
        (contact_at + 0.025, contact, "hold"),
        (recovery_at - 0.05, follow, "out"),
        (handoff, carry, "inout"),
        (1.0, SWORD_GUARD, "inout"),
    ]


SWORD_STRIKE_DURATION = 0.58
SWORD_STRIKE_2_DURATION = 0.58
SWORD_STRIKE_3_DURATION = 0.72
SWORD_STRIKE_KEYS = _sword_cut_keys(SWORD_C1_ENTRY, SWORD_C1_COIL, SWORD_C1_SLASH, SWORD_C1_HOLD, SWORD_C2_ENTRY, 0.30, 0.54, 0.34)
SWORD_STRIKE_2_KEYS = _sword_cut_keys(SWORD_C2_ENTRY, SWORD_C2_COIL, SWORD_C2_SLASH, SWORD_C2_HOLD, SWORD_C3_ENTRY, 0.30, 0.54, 0.34)
SWORD_STRIKE_3_KEYS = _sword_cut_keys(SWORD_C3_ENTRY, SWORD_C3_OPEN, SWORD_C3_CROSS, SWORD_C3_HOLD, SWORD_C1_ENTRY, 0.34, 0.56, 0.40)


def _smooth_fraction(value):
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def _plant_sword_step(solver, quats, location, spec, fraction, contact_at, recovery_at, recovery_seconds):
    """Short lead-foot advance followed by a rear-foot catch-up. Targets compensate actor travel.

    The shared source and sword.tres movement curve cover 90% of the 0.3 m step at contact,
    and the remainder by the active window's end. Both feet finish catch-up at the legal
    chain hand-off, so the next cut starts from the exact same support coordinates.
    """
    if fraction < contact_at:
        seconds = fraction / contact_at * 0.2
    elif fraction < recovery_at:
        seconds = 0.2 + (fraction - contact_at) / (recovery_at - contact_at) * 0.14
    else:
        seconds = 0.34 + (fraction - recovery_at) / (1.0 - recovery_at) * recovery_seconds
    lead = _smooth_fraction(seconds / 0.2)
    rear = _smooth_fraction((seconds - 0.2) / 0.2)
    travel = 0.3 * (0.9 * lead + 0.1 * _smooth_fraction((seconds - 0.2) / 0.14))
    hips_delta = solver._euler_delta(spec["Hips"])
    hips_position = Vector(location) + solver.head["Hips"] - solver.head["Root"]
    for side, step in (("L", lead), ("R", rear)):
        thigh, shin, foot, toe = (part + "_" + side for part in ("Thigh", "Shin", "Foot", "Toe"))
        hip = hips_position + hips_delta @ (solver.head[thigh] - solver.head["Hips"])
        ankle = solver.head[foot].copy()
        ankle.y += travel - 0.3 * step
        ankle.z += 0.065 * math.sin(math.pi * step)
        upper_length = (solver.head[shin] - solver.head[thigh]).length
        lower_length = (solver.head[foot] - solver.head[shin]).length
        offset = ankle - hip
        distance = min(offset.length, (upper_length + lower_length) * 0.985)
        direction = offset.normalized()
        pole = Vector((0.12 if side == "R" else -0.12, -1.0, 0.0))
        pole = (pole - direction * pole.dot(direction)).normalized()
        along = (upper_length * upper_length + distance * distance - lower_length * lower_length) / (2.0 * distance)
        height = math.sqrt(max(0.0, upper_length * upper_length - along * along))
        knee = hip + direction * along + pole * height
        upper_delta = (solver.head[shin] - solver.head[thigh]).rotation_difference(knee - hip)
        lower_delta = (solver.head[foot] - solver.head[shin]).rotation_difference(ankle - knee)
        flat_delta = solver._euler_delta((0.0, 0.0, 0.0))
        quats[thigh] = solver._local_from_world_delta(thigh, upper_delta, hips_delta)
        quats[shin] = solver._local_from_world_delta(shin, lower_delta, upper_delta)
        quats[foot] = solver._local_from_world_delta(foot, flat_delta, lower_delta)
        quats[toe] = solver._local_from_world_delta(toe, flat_delta, flat_delta)


# ------------------------------------------------------------------------------- twin spin (T-104)

# Arms flung out level to both sides, both blades straight out along them, palms down: the
# silhouette is the circle the spin hits. The whole body turns about the hips (Hips Z), so the
# feet pivot with it; the game moves the body (half the dash) and sets its facing.
def _spin_pose(turn, crouch=0.0, impulse=1.0):
    return pose(
        SWORD_GUARD,
        root_loc=(0.0, 0.0, -0.06 - crouch),
        Hips=(3.0, 0.0, turn),
        Spine=(2.0, 0.0, 0.0),
        Chest=(2.0, 0.0, 0.0),
        Neck=(-2.0, 0.0, 0.0),
        Head=(-2.0, 0.0, 0.0),
        Clavicle_R=(0.0, 0.0, 6.0),
        Clavicle_L=(0.0, 0.0, -6.0),
        legs_L=legs((-12.0, 14.0, 10.0), (24.0 + 40 * crouch, 0.0, 0.0), (-10.0, 0.0, 0.0)),
        legs_R=legs((-12.0, -14.0, -10.0), (24.0 + 40 * crouch, 0.0, 0.0), (-10.0, 0.0, 0.0)),
        hand_R=jian((0.66, -0.12, 1.4), (0.45, 0.12, 1.55), (1.0, -0.22, 0.04), (0.0, 0.0, -1.0)),
        hand_L=ninjato((-0.66, -0.12, 1.4), (-0.45, 0.12, 1.55), (-1.0, -0.22, 0.04), (0.0, 0.0, -1.0)),
        cloth_impulse=impulse,
    )


SPIN_OUT = _spin_pose(0.0)
# Startup: wind the body the other way with both blades crossed in front, sink, then unwind and
# fling the arms out into the spin.
SPIN_COIL = pose(
    _spin_pose(36.0, crouch=0.05, impulse=0.4),
    hand_R=jian((-0.12, -0.36, 1.3), (0.34, -0.1, 1.12), (-0.8, -0.5, 0.3), (0.0, -0.4, -0.9)),
    hand_L=ninjato((0.1, -0.3, 1.2), (-0.36, -0.06, 1.06), (0.8, -0.45, -0.2), (0.0, -0.4, -0.9)),
)
SPIN_START_DURATION = 0.14
SPIN_START_KEYS = [
    (0.0, SWORD_GUARD, "linear"),
    (0.55, SPIN_COIL, "inout"),
    (1.0, SPIN_OUT, "out"),
]
# The loop: one full turn at constant speed (0.3 s), ending where it began.
SPIN_LOOP_DURATION = 0.3
SPIN_LOOP_KEYS = [
    (0.0, SPIN_OUT, "linear"),
    (1.0, _spin_pose(-360.0), "linear"),
]
# Recovery: brake with a short overshoot as the arms swing in, then settle into guard.
SPIN_BRAKE = pose(
    _spin_pose(-24.0, crouch=0.06, impulse=0.7),
    hand_R=jian((0.42, -0.36, 1.3), (0.5, -0.02, 1.2), (0.5, -0.8, 0.2), (-0.4, 0.0, -0.9)),
    hand_L=ninjato((-0.44, -0.26, 1.24), (-0.54, 0.02, 1.14), (-0.4, -0.85, 0.1), (0.5, 0.0, -0.85)),
)
SPIN_END_DURATION = 0.28
SPIN_END_KEYS = [
    (0.0, SPIN_OUT, "linear"),
    (0.3, SPIN_BRAKE, "out"),
    (1.0, SWORD_GUARD, "inout"),
]

def build_clips(rig):
    """Exporter clip tuples `(name, duration, loop, sampler, is_mocap)`."""
    return [
        ("tool_kunai_link", KUNAI_LINK_DURATION, False, keyed(rig, KUNAI_LINK_KEYS), False),
        ("tool_kunai_throw", KUNAI_THROW_DURATION, False, keyed(rig, KUNAI_THROW_KEYS), False),
        ("tool_giant_sweep", GIANT_SWEEP_DURATION, False, keyed(rig, GIANT_SWEEP_KEYS), False),
        ("tool_giant_sweep_hold", GIANT_SWEEP_HOLD_DURATION, True, keyed(rig, GIANT_SWEEP_HOLD_KEYS), False),
        ("tool_giant_throw", GIANT_THROW_DURATION, False, keyed(rig, GIANT_THROW_KEYS), False),
        ("tool_giant_catch", GIANT_CATCH_DURATION, False, keyed(rig, GIANT_CATCH_KEYS), False),
        ("tool_giant_wire_hold", GIANT_WIRE_HOLD_DURATION, True, keyed(rig, GIANT_WIRE_HOLD_KEYS), False),
        ("tool_shuriken_slash", SHURIKEN_SLASH_DURATION, False, keyed(rig, SHURIKEN_SLASH_KEYS), False),
        ("tool_shuriken_throw", SHURIKEN_THROW_DURATION, False, keyed(rig, SHURIKEN_THROW_KEYS), False),
        ("tool_sword_strike", SWORD_STRIKE_DURATION, False, keyed(rig, SWORD_STRIKE_KEYS, sword_step=(0.30, 0.54, 0.34)), False),
        ("tool_sword_strike_2", SWORD_STRIKE_2_DURATION, False, keyed(rig, SWORD_STRIKE_2_KEYS, sword_step=(0.30, 0.54, 0.34)), False),
        ("tool_sword_strike_3", SWORD_STRIKE_3_DURATION, False, keyed(rig, SWORD_STRIKE_3_KEYS, sword_step=(0.34, 0.56, 0.40)), False),
        # T-104: the twin spin's startup, looping spin and recovery (PlayerAnimator plays one per phase).
        ("tool_sword_spin_start", SPIN_START_DURATION, False, keyed(rig, SPIN_START_KEYS), False),
        ("tool_sword_spin", SPIN_LOOP_DURATION, True, keyed(rig, SPIN_LOOP_KEYS), False),
        ("tool_sword_spin_end", SPIN_END_DURATION, False, keyed(rig, SPIN_END_KEYS), False),
    ]
