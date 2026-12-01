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


def keyed(rig, keys, mirrored=True):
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
        return solver.solve(pose_at(t))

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
# Anticipation: coil onto the back leg, the jian drawn back level beside the hip, point aimed
# down the line; the ninjato comes up across the chest as a shield.
SWORD_DRAW = pose(
    SWORD_GUARD,
    root_loc=(0.02, 0.06, -0.07),
    Hips=(1.0, 0.0, 12.0),
    Spine=(-2.0, 0.0, 6.0),
    Chest=(-4.0, 0.0, 10.0),
    Neck=(-1.0, 0.0, -14.0),
    Head=(0.0, 0.0, -10.0),
    Clavicle_R=(0.0, 7.0, -6.0),
    legs_L=legs((-18.0, 6.0, 8.0), (20.0, 0.0, 0.0), (-4.0, 0.0, 0.0)),
    legs_R=legs((6.0, -10.0, -12.0), (40.0, 0.0, 0.0), (-22.0, 0.0, 0.0)),
    hand_R=jian((0.3, 0.06, 1.24), (0.5, 0.24, 1.12), (-0.05, -0.99, 0.08), (-0.95, 0.0, -0.3)),
    hand_L=ninjato((-0.12, -0.34, 1.32), (-0.44, -0.1, 1.18), (0.85, -0.3, 0.42), (0.1, -0.9, -0.3)),
    cloth_impulse=0.35,
)
# Contact: a long lunge, back leg driving straight, the main arm at full reach and the jian level
# along it; the chest turns through behind the point. The ninjato stays in guard low.
SWORD_THRUST = pose(
    SWORD_GUARD,
    root_loc=(-0.02, -0.12, -0.12),
    Hips=(8.0, 0.0, -16.0),
    Spine=(6.0, 0.0, -8.0),
    Chest=(6.0, 0.0, -10.0),
    Neck=(-10.0, 0.0, 16.0),
    Head=(-6.0, 0.0, 10.0),
    Clavicle_R=(0.0, -10.0, 6.0),
    Clavicle_L=(0.0, 4.0, 4.0),
    legs_L=legs((-52.0, 6.0, 6.0), (62.0, 0.0, 0.0), (-2.0, 0.0, 0.0)),
    legs_R=legs((30.0, -6.0, -10.0), (4.0, 0.0, 0.0), (-34.0, 0.0, 0.0)),
    hand_R=jian((0.14, -0.72, 1.36), (0.42, -0.36, 1.18), (-0.02, -0.99, -0.06), (-0.95, 0.0, -0.3)),
    hand_L=ninjato((-0.26, -0.18, 1.1), (-0.5, 0.06, 1.04), (0.45, -0.8, 0.1), (0.6, 0.0, -0.8)),
    cloth_impulse=1.0,
)
SWORD_THRUST_HOLD = pose(
    SWORD_THRUST,
    root_loc=(-0.02, -0.13, -0.125),
    hand_R=jian((0.14, -0.75, 1.36), (0.42, -0.38, 1.18), (-0.02, -0.99, -0.08), (-0.95, 0.0, -0.3)),
    cloth_impulse=0.8,
)

SWORD_STRIKE_DURATION = 0.68
# Fractions match game/data/tools/sword.tres: contact 0.3, recovery from 0.5.
SWORD_STRIKE_KEYS = [
    (0.0, SWORD_GUARD, "linear"),
    (0.24, SWORD_DRAW, "inout"),
    (0.3, SWORD_THRUST, "out"),
    (0.5, SWORD_THRUST_HOLD, "linear"),
    (0.74, pose(SWORD_GUARD, root_loc=(0.0, -0.05, -0.07), cloth_impulse=0.4), "inout"),
    (1.0, SWORD_GUARD, "inout"),
]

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
        ("tool_shuriken_slash", SHURIKEN_SLASH_DURATION, False, keyed(rig, SHURIKEN_SLASH_KEYS), False),
        ("tool_shuriken_throw", SHURIKEN_THROW_DURATION, False, keyed(rig, SHURIKEN_THROW_KEYS), False),
        ("tool_sword_strike", SWORD_STRIKE_DURATION, False, keyed(rig, SWORD_STRIKE_KEYS), False),
        # T-104: the twin spin's startup, looping spin and recovery (PlayerAnimator plays one per phase).
        ("tool_sword_spin_start", SPIN_START_DURATION, False, keyed(rig, SPIN_START_KEYS), False),
        ("tool_sword_spin", SPIN_LOOP_DURATION, True, keyed(rig, SPIN_LOOP_KEYS), False),
        ("tool_sword_spin_end", SPIN_END_DURATION, False, keyed(rig, SPIN_END_KEYS), False),
    ]
