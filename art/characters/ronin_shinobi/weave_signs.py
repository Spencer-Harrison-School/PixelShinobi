"""T-071: Ronin-native hand-sign weaving animations (prayer clap + 4 directional seals + twin weave).

Every clip is solved directly against the live Ronin Shinobi skeleton (111 bones, 5-finger hands,
clavicles, forearm twist) using exact 2-bone analytical arm IK and palm-frame orientation so:
- Wrist positions hit their exact chest/seal targets without torso clipping.
- Palms face their intended normals with forearm pronation/supination smoothly shared across
  ForearmTwist (65%) and Hand (35%).
- All 30 finger bones articulate authentic shinobi mudras (flat prayer palms, kuji sword fingers,
  interlocked earth press).

Clips:
- `weave`       (0.75 s, hold): rapid entry clap into flat chest prayer pose (Gassho) + poised hold.
- `weave_up`    (0.38 s, hold): pull apart -> rapid snap into high vertical Sky Spire seal (UP).
- `weave_right` (0.38 s, hold): pull apart -> rapid snap into right-shifted Kuji Blade seal (RIGHT).
- `weave_down`  (0.38 s, hold): pull apart -> rapid slam into low wide-elbow Earth Press seal (DOWN).
- `weave_left`  (0.38 s, hold): pull apart -> rapid snap into left-shifted Cross Blade seal (LEFT).
- `twin_weave`  (1.20 s, loop): rooted twin-hand symmetrical kuji focus pulse.

Blender armature conventions: +X = right (R), -X = left (L), -Y = forward, +Z = up.
"""
import math
from mathutils import Euler, Matrix, Quaternion, Vector

WEAVE_ENTRY_DURATION = 0.75
SIGN_DURATION = 0.38
TWIN_WEAVE_DURATION = 1.20


def _clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def _smoothstep(edge0, edge1, x):
    t = _clamp((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _ease_out_cubic(x):
    t = _clamp(x, 0.0, 1.0)
    return 1.0 - (1.0 - t) ** 3


def _ease_in_cubic(x):
    t = _clamp(x, 0.0, 1.0)
    return t * t * t


def _ease_in_out_quad(x):
    t = _clamp(x, 0.0, 1.0)
    return 2.0 * t * t if t < 0.5 else 1.0 - ((-2.0 * t + 2.0) ** 2) * 0.5


def _v3(v):
    return v if isinstance(v, Vector) else Vector(v)


def _lerp_v3(a, b, w):
    return _v3(a).lerp(_v3(b), w)


def _slerp_dir(a, b, w):
    va = _v3(a).normalized()
    vb = _v3(b).normalized()
    dot = _clamp(va.dot(vb), -1.0, 1.0)
    if dot < -0.999:
        # Orthogonal fallback for 180-deg flip
        axis = va.cross(Vector((0.0, 0.0, 1.0)))
        if axis.length < 1e-4:
            axis = va.cross(Vector((1.0, 0.0, 0.0)))
        return Quaternion(axis.normalized(), math.pi * w) @ va
    return (va.lerp(vb, w)).normalized()


def _lerp_tuple(a, b, w):
    return tuple(ai + (bi - ai) * w for ai, bi in zip(a, b))


# ----------------------------------------------------------------- Finger mudra presets
# Each finger maps to (j1_curl, j2_curl, j3_curl, j1_splay_deg).
# Positive curl around local +X curls the finger into the palm (rig.py convention).
# Thumb uses (j1_curl, j2_curl, j3_curl, j1_roll_y, j1_abduct_z).

FINGER_FLAT_PRAYER = {
    "Thumb":  (6.0,  4.0,  2.0, -8.0, 10.0),
    "Index":  (3.0,  2.0,  2.0,  1.0),
    "Middle": (3.0,  2.0,  2.0,  0.0),
    "Ring":   (4.0,  3.0,  2.0, -1.0),
    "Pinky":  (5.0,  4.0,  3.0, -2.0),
}

FINGER_OPEN_SPREAD = {
    "Thumb":  (8.0,  6.0,  4.0, -14.0, 18.0),
    "Index":  (10.0, 8.0,  6.0,  8.0),
    "Middle": (12.0, 10.0, 8.0,  1.0),
    "Ring":   (15.0, 12.0, 10.0, -5.0),
    "Pinky":  (18.0, 15.0, 12.0, -10.0),
}

# Classic shinobi kuji sword-fingers: index & middle straight blade, ring & pinky tightly curled,
# thumb folded across the ring fingernail.
FINGER_KUJI_SWORD = {
    "Thumb":  (36.0, 32.0, 22.0, 20.0, -18.0),
    "Index":  (2.0,  2.0,  2.0,  0.5),
    "Middle": (2.0,  2.0,  2.0, -0.5),
    "Ring":   (78.0, 82.0, 58.0, 0.0),
    "Pinky":  (82.0, 86.0, 62.0, 0.0),
}

# Flat knife-hand (supporting palm in horizontal/cross seals).
FINGER_KNIFE_HAND = {
    "Thumb":  (18.0, 12.0, 8.0, 12.0, -10.0),
    "Index":  (4.0,  3.0,  2.0,  0.0),
    "Middle": (4.0,  3.0,  2.0,  0.0),
    "Ring":   (5.0,  4.0,  3.0,  0.0),
    "Pinky":  (6.0,  5.0,  4.0,  0.0),
}

# Tight interlocked earth seal (Boar / Serpent press): all four fingers strongly flexed,
# thumbs braced firmly along the top ridge.
FINGER_EARTH_CLENCH = {
    "Thumb":  (22.0, 18.0, 12.0, 10.0, -8.0),
    "Index":  (68.0, 74.0, 52.0,  2.0),
    "Middle": (72.0, 78.0, 56.0,  0.0),
    "Ring":   (74.0, 80.0, 58.0, -2.0),
    "Pinky":  (76.0, 82.0, 60.0, -3.0),
}


def _lerp_fingers(a, b, w):
    out = {}
    for k in ("Thumb", "Index", "Middle", "Ring", "Pinky"):
        out[k] = _lerp_tuple(a[k], b[k], w)
    return out


# ----------------------------------------------------------------- Arm & body IK solver

class RoninWeaveSolver:
    """Solves exact local bone quaternions on the live Ronin skeleton."""

    def __init__(self, rig):
        self.rig = rig
        self.rest_mat = {}
        self.rest_quat = {}
        self.head = {}
        self.tail = {}
        self.parent = {}
        for b in rig.data.bones:
            m = b.matrix_local.to_3x3()
            self.rest_mat[b.name] = m
            self.rest_quat[b.name] = m.to_quaternion()
            self.head[b.name] = b.head_local.copy()
            self.tail[b.name] = b.tail_local.copy()
            self.parent[b.name] = b.parent.name if b.parent else None

        # Real arm segment lengths on the stretched Ronin.
        self.upper_len = {}
        self.forearm_len = {}
        for s in ("L", "R"):
            self.upper_len[s] = (self.tail["UpperArm_" + s] - self.head["UpperArm_" + s]).length
            self.forearm_len[s] = (self.tail["ForearmTwist_" + s] - self.head["Forearm_" + s]).length

        # Reference vertical offset of the Ronin's stretched chest relative to rest.
        self.chest_z = self.head["Chest"].z
        self.hip_z = self.head["Hips"].z

        # Classify cloth bones once for subtle weave impulse follow-through.
        self.cloth_bones = {}
        for b in rig.data.bones:
            if b.name.startswith(("Ash pennon.", "Sable pennon.", "Madder pennon.", "Smoke pennon.",
                                  "Over robe ", "Under robe ")):
                self.cloth_bones[b.name] = b.head_local.y < 0.0

    def _local_from_world_delta(self, bname, d_world, parent_d_world):
        """Convert desired world delta quaternion into bone-local pose quaternion."""
        q_world = parent_d_world.inverted() @ d_world
        rest = self.rest_quat[bname]
        return rest.inverted() @ q_world @ rest

    def _local_from_target_matrix(self, bname, r_target, parent_d_world):
        """Convert desired armature-space 3x3 orientation matrix into bone-local pose quaternion."""
        d_world = (r_target @ self.rest_mat[bname].inverted()).to_quaternion()
        return self._local_from_world_delta(bname, d_world, parent_d_world), d_world

    def _euler_delta(self, deg):
        return Euler((math.radians(deg[0]), math.radians(deg[1]), math.radians(deg[2])), "XYZ").to_quaternion()

    def solve(self, spec):
        """Given a frame spec dict, return (bone_quats_dict, root_location_vec)."""
        quats = {}
        d_world = {}
        pos_world = {}

        root_loc = _v3(spec.get("root_loc", (0.0, 0.0, 0.0)))
        quats["Root"] = Quaternion()
        d_world["Root"] = Quaternion()
        pos_world["Root"] = root_loc.copy()

        # Torso & head chain (world-axis Euler deltas composed parent-to-child).
        torso_chain = ("Hips", "Spine", "Chest", "Neck", "Head")
        for bname in torso_chain:
            pname = self.parent[bname]
            pd = d_world[pname]
            pos_world[bname] = pos_world[pname] + (pd @ (self.head[bname] - self.head[pname]))
            e = spec.get(bname, (0.0, 0.0, 0.0))
            d_b = pd @ self._euler_delta(e)
            d_world[bname] = d_b
            quats[bname] = self._local_from_world_delta(bname, d_b, pd)

        # Grounded standing legs (only seen in standalone clips / idle; overridden by lower-body
        # locomotion when layered in PlayerAnimator).
        for s, x_sign in (("L", -1.0), ("R", 1.0)):
            leg_specs = spec.get("legs_" + s, {
                "Thigh": (-10.0, x_sign * 4.0, x_sign * -4.0),
                "Shin": (20.0, 0.0, 0.0),
                "Foot": (-10.0, 0.0, 0.0),
                "Toe": (0.0, 0.0, 0.0),
            })
            for part in ("Thigh", "Shin", "Foot", "Toe"):
                bname = f"{part}_{s}"
                pname = self.parent[bname]
                pd = d_world[pname]
                e = leg_specs.get(part, (0.0, 0.0, 0.0))
                d_b = pd @ self._euler_delta(e)
                d_world[bname] = d_b
                quats[bname] = self._local_from_world_delta(bname, d_b, pd)

        # Arms: Clavicle -> exact 2-bone IK (UpperArm, Forearm, ForearmTwist) -> Hand -> 5 Fingers.
        chest_pos = pos_world["Chest"]
        chest_d = d_world["Chest"]
        for s, x_sign in (("L", -1.0), ("R", 1.0)):
            clav_name = "Clavicle_" + s
            clav_e = spec.get(clav_name, (0.0, 0.0, 0.0))
            pos_world[clav_name] = chest_pos + (chest_d @ (self.head[clav_name] - self.head["Chest"]))
            d_clav = chest_d @ self._euler_delta(clav_e)
            d_world[clav_name] = d_clav
            quats[clav_name] = self._local_from_world_delta(clav_name, d_clav, chest_d)

            ua_name = "UpperArm_" + s
            fa_name = "Forearm_" + s
            ft_name = "ForearmTwist_" + s
            hd_name = "Hand_" + s

            shoulder_pos = pos_world[clav_name] + (d_clav @ (self.head[ua_name] - self.head[clav_name]))

            hand_cfg = spec["hand_" + s]
            # Wrist target & elbow pole are authored in chest-frame coordinates (shifted by rest
            # chest Z so numbers read naturally as character-space coordinates: X right, -Y forward, Z up),
            # then transformed with the torso's live yaw/pitch so hands always stay locked in front of chest!
            wrist_local = _v3(hand_cfg["wrist"]) - Vector((0.0, 0.0, self.chest_z))
            pole_local = _v3(hand_cfg["pole"]) - Vector((0.0, 0.0, self.chest_z))
            wrist_target = chest_pos + (chest_d @ wrist_local)
            elbow_pole = chest_pos + (chest_d @ pole_local)

            finger_dir = (chest_d @ _v3(hand_cfg["finger_dir"])).normalized()
            palm_dir = (chest_d @ _v3(hand_cfg["palm_dir"])).normalized()

            # 2-bone analytical IK.
            l1 = self.upper_len[s]
            l2 = self.forearm_len[s]
            to_wrist = wrist_target - shoulder_pos
            dist = to_wrist.length
            max_reach = (l1 + l2) * 0.985
            min_reach = abs(l1 - l2) + 0.015
            if dist < 1e-5:
                dir_sw = Vector((0.0, -1.0, 0.0))
                dist = min_reach
            else:
                dir_sw = to_wrist / dist
                if dist > max_reach:
                    dist = max_reach
                    wrist_target = shoulder_pos + dir_sw * dist
                elif dist < min_reach:
                    dist = min_reach
                    wrist_target = shoulder_pos + dir_sw * dist

            cos_a = _clamp((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
            sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))

            pole_vec = elbow_pole - shoulder_pos
            bend_dir = pole_vec - dir_sw * pole_vec.dot(dir_sw)
            if bend_dir.length < 1e-5:
                bend_dir = Vector((x_sign, 0.2, -0.5))
                bend_dir = bend_dir - dir_sw * bend_dir.dot(dir_sw)
            bend_dir.normalize()

            elbow_pos = shoulder_pos + (dir_sw * cos_a + bend_dir * sin_a) * l1
            upper_y = (elbow_pos - shoulder_pos).normalized()
            forearm_y = (wrist_target - elbow_pos).normalized()

            # Build UpperArm orientation via swing from rest + soft alignment toward bend plane.
            r_ua_rest = self.rest_mat[ua_name]
            ua_rest_y = Vector((r_ua_rest[0][1], r_ua_rest[1][1], r_ua_rest[2][1])).normalized()
            r_ua_target = ua_rest_y.rotation_difference(upper_y).to_matrix() @ r_ua_rest
            q_ua, d_ua = self._local_from_target_matrix(ua_name, r_ua_target, d_clav)
            quats[ua_name] = q_ua
            d_world[ua_name] = d_ua

            # Build Forearm orientation by swinging naturally from UpperArm's carry-over frame.
            r_fa_carry = d_ua.to_matrix() @ self.rest_mat[fa_name]
            fa_carry_y = Vector((r_fa_carry[0][1], r_fa_carry[1][1], r_fa_carry[2][1])).normalized()
            r_fa_target = fa_carry_y.rotation_difference(forearm_y).to_matrix() @ r_fa_carry
            q_fa, d_fa = self._local_from_target_matrix(fa_name, r_fa_target, d_ua)
            quats[fa_name] = q_fa
            d_world[fa_name] = d_fa

            # Build exact target Hand orientation from (finger_dir, palm_dir).
            # In rig.py: Hand local +Y = finger_dir, local +Z = palm_dir, local +X = Y x Z.
            y_h = finger_dir
            z_h = palm_dir - y_h * palm_dir.dot(y_h)
            if z_h.length < 1e-5:
                z_h = Vector((-x_sign, 0.0, 0.0))
                z_h = z_h - y_h * z_h.dot(y_h)
            z_h.normalize()
            x_h = y_h.cross(z_h).normalized()
            r_hand_target = Matrix((
                (x_h.x, y_h.x, z_h.x),
                (x_h.y, y_h.y, z_h.y),
                (x_h.z, y_h.z, z_h.z),
            ))

            # Distribute 65% of forearm pronation/supination twist onto ForearmTwist so sleeves
            # never pinch at the wrist.
            r_hand_from_fa = d_fa.to_matrix() @ self.rest_mat[hd_name]
            hand_from_fa_y = Vector((r_hand_from_fa[0][1], r_hand_from_fa[1][1], r_hand_from_fa[2][1])).normalized()
            r_hand_aligned = hand_from_fa_y.rotation_difference(y_h).to_matrix() @ r_hand_from_fa
            z_no_twist = Vector((r_hand_aligned[0][2], r_hand_aligned[1][2], r_hand_aligned[2][2])).normalized()
            cross_z = z_no_twist.cross(z_h)
            twist_angle = math.atan2(cross_z.dot(y_h), _clamp(z_no_twist.dot(z_h), -1.0, 1.0))

            q_ft_spin = Quaternion(forearm_y, twist_angle * 0.65)
            r_ft_target = q_ft_spin.to_matrix() @ (d_fa.to_matrix() @ self.rest_mat[ft_name])
            q_ft, d_ft = self._local_from_target_matrix(ft_name, r_ft_target, d_fa)
            quats[ft_name] = q_ft
            d_world[ft_name] = d_ft

            # Exact Hand quaternion relative to ForearmTwist.
            q_hd, d_hd = self._local_from_target_matrix(hd_name, r_hand_target, d_ft)
            quats[hd_name] = q_hd
            d_world[hd_name] = d_hd

            # All 15 finger bones on this hand.
            fingers = hand_cfg.get("fingers", FINGER_FLAT_PRAYER)
            for fname in ("Thumb", "Index", "Middle", "Ring", "Pinky"):
                vals = fingers[fname]
                for seg in (1, 2, 3):
                    fb = f"{fname}{seg}_{s}"
                    curl = math.radians(vals[seg - 1])
                    if fname == "Thumb" and seg == 1:
                        roll_y = math.radians(vals[3] * x_sign)
                        abd_z = math.radians(vals[4] * x_sign)
                        quats[fb] = Euler((curl, roll_y, abd_z), "XYZ").to_quaternion()
                    elif seg == 1 and len(vals) >= 4:
                        splay_z = math.radians(vals[3] * x_sign)
                        quats[fb] = Euler((curl, 0.0, splay_z), "XYZ").to_quaternion()
                    else:
                        quats[fb] = Euler((curl, 0.0, 0.0), "XYZ").to_quaternion()

        # Subtle authored cloth pulse on scarf pennons & skirt panels so claps breathe even
        # before Godot's ClothChainModifier adds live secondary drag.
        impulse = spec.get("cloth_impulse", 0.0)
        for bname, is_front in self.cloth_bones.items():
            seg = int(bname.rsplit(".", 1)[1])
            if bname.startswith(("Ash pennon.", "Sable pennon.", "Madder pennon.", "Smoke pennon.")):
                pitch = (4.0 + impulse * 7.0) / max(1.0, seg * 0.7)
                quats[bname] = Euler((math.radians(pitch), 0.0, 0.0), "XYZ").to_quaternion()
            else:
                pitch = (-3.0 - impulse * 3.0) if is_front else (4.0 + impulse * 4.0)
                quats[bname] = Euler((math.radians(pitch / max(1.0, seg)), 0.0, 0.0), "XYZ").to_quaternion()

        return quats, root_loc


# ----------------------------------------------------------------- Pose templates (chest-relative Z around 1.28)
# Helper note: on the stretched Ronin, chest_z ~ 1.29, shoulder_z ~ 1.49, neck_z ~ 1.52,
# chin ~ 1.58, waist/obi ~ 1.04. Front is -Y (chest front surface is around y ~ -0.14).

def _blend_hand(a, b, w):
    return {
        "wrist": _lerp_v3(a["wrist"], b["wrist"], w),
        "pole": _lerp_v3(a["pole"], b["pole"], w),
        "finger_dir": _slerp_dir(a["finger_dir"], b["finger_dir"], w),
        "palm_dir": _slerp_dir(a["palm_dir"], b["palm_dir"], w),
        "fingers": _lerp_fingers(a["fingers"], b["fingers"], w),
    }


def _prayer_hands(spread=0.0, z_shift=0.0, y_shift=0.0, fingers=FINGER_FLAT_PRAYER):
    """Flat palms pressed together in front of chest (Gassho prayer pose)."""
    # At spread = 0, wrists sit at x = +/- 0.020 m, pushed well forward (y = -0.42) so the
    # flat praying palms and glowing-edge wrists read cleanly from the 35-deg ortho camera.
    wx = 0.020 + spread
    wy = -0.42 + y_shift
    wz = 1.37 + z_shift
    px = 0.42 + spread * 0.55
    py = -0.10
    pz = 1.24 + z_shift * 0.6
    # Fingertips point up and forward so the flat prayer silhouette reads clearly from above.
    fdir = Vector((0.0, -0.34, 0.94)).normalized()
    return {
        "L": {
            "wrist": Vector((-wx, wy, wz)),
            "pole": Vector((-px, py, pz)),
            "finger_dir": fdir,
            "palm_dir": Vector((1.0, 0.0, 0.0)),
            "fingers": fingers,
        },
        "R": {
            "wrist": Vector((wx, wy, wz)),
            "pole": Vector((px, py, pz)),
            "finger_dir": fdir,
            "palm_dir": Vector((-1.0, 0.0, 0.0)),
            "fingers": fingers,
        },
    }


def _pull_apart_hands(width=0.44, z_center=1.37, y_depth=-0.34, bias_x=0.0, bias_z_l=0.0, bias_z_r=0.0):
    """High-contrast open anticipation pose: arms whipped wide outside the cloak silhouette
    before snapping rapidly back together into a directional seal."""
    return {
        "L": {
            "wrist": Vector((-width + bias_x, y_depth, z_center + bias_z_l)),
            "pole": Vector((-0.56, 0.06, z_center - 0.12 + bias_z_l * 0.5)),
            "finger_dir": Vector((-0.42, -0.66, 0.62)).normalized(),
            "palm_dir": Vector((0.86, -0.44, -0.25)).normalized(),
            "fingers": FINGER_OPEN_SPREAD,
        },
        "R": {
            "wrist": Vector((width + bias_x, y_depth, z_center + bias_z_r)),
            "pole": Vector((0.56, 0.06, z_center - 0.12 + bias_z_r * 0.5)),
            "finger_dir": Vector((0.42, -0.66, 0.62)).normalized(),
            "palm_dir": Vector((-0.86, -0.44, -0.25)).normalized(),
            "fingers": FINGER_OPEN_SPREAD,
        },
    }


# 4 distinct directional seal target poses (each tuned for 640x360 game-zoom silhouette readability):

def _seal_up_hands(overshoot=0.0):
    """UP (Sky Spire): Hands snapped high & forward above brow/hood line, twin index+middle pointing up."""
    z = 1.54 + overshoot * 0.035
    y = -0.43 - overshoot * 0.02
    fdir = Vector((0.0, -0.24, 0.97)).normalized()
    return {
        "L": {
            "wrist": Vector((-0.022, y, z)),
            "pole": Vector((-0.24, -0.22, 1.24)),
            "finger_dir": fdir,
            "palm_dir": Vector((1.0, 0.0, 0.0)),
            "fingers": FINGER_KUJI_SWORD,
        },
        "R": {
            "wrist": Vector((0.022, y, z)),
            "pole": Vector((0.24, -0.22, 1.24)),
            "finger_dir": fdir,
            "palm_dir": Vector((-1.0, 0.0, 0.0)),
            "fingers": FINGER_KUJI_SWORD,
        },
    }


def _seal_right_hands(overshoot=0.0):
    """RIGHT (Right Kuji Blade): Shifted boldly right (+X); Right hand upright sword-fingers with
    high flared right elbow, Left forearm slicing across chest pointing right."""
    ox = 0.22 + overshoot * 0.03
    return {
        "L": {
            # Left hand sweeps across the sternum pointing RIGHT (+X), flat knife-hand bracing right wrist.
            "wrist": Vector((ox - 0.09, -0.42, 1.34)),
            "pole": Vector((-0.24, -0.22, 1.20)),
            "finger_dir": Vector((0.97, -0.18, 0.14)).normalized(),
            "palm_dir": Vector((0.18, 0.97, -0.10)).normalized(),
            "fingers": FINGER_KNIFE_HAND,
        },
        "R": {
            # Right hand snaps upright well right-of-center with kuji sword fingers & flared wing elbow.
            "wrist": Vector((ox + 0.02, -0.41, 1.38 + overshoot * 0.02)),
            "pole": Vector((0.56, -0.02, 1.44)),
            "finger_dir": Vector((0.18, -0.28, 0.94)).normalized(),
            "palm_dir": Vector((-0.94, 0.28, 0.18)).normalized(),
            "fingers": FINGER_KUJI_SWORD,
        },
    }


def _seal_down_hands(overshoot=0.0):
    """DOWN (Earth Press): Elbows flared dramatically high & wide, wrists slammed low & forward in
    front of waist with clenched knuckles/fingers pointing down."""
    z = 1.09 - overshoot * 0.035
    y = -0.44 - overshoot * 0.02
    fdir = Vector((0.0, -0.35, -0.935)).normalized()
    return {
        "L": {
            "wrist": Vector((-0.032, y, z)),
            "pole": Vector((-0.54, -0.04, 1.40 + overshoot * 0.025)),
            "finger_dir": fdir,
            "palm_dir": Vector((0.92, 0.35, -0.15)).normalized(),
            "fingers": FINGER_EARTH_CLENCH,
        },
        "R": {
            "wrist": Vector((0.032, y, z)),
            "pole": Vector((0.54, -0.04, 1.40 + overshoot * 0.025)),
            "finger_dir": fdir,
            "palm_dir": Vector((-0.92, 0.35, -0.15)).normalized(),
            "fingers": FINGER_EARTH_CLENCH,
        },
    }


def _seal_left_hands(overshoot=0.0):
    """LEFT (Left Cross Seal): Shifted boldly left (-X); Left hand upright sword-fingers with
    high flared left elbow, Right forearm slicing across chest pointing left (-X)."""
    ox = -0.22 - overshoot * 0.03
    return {
        "L": {
            "wrist": Vector((ox - 0.02, -0.41, 1.38 + overshoot * 0.02)),
            "pole": Vector((-0.56, -0.02, 1.44)),
            "finger_dir": Vector((-0.18, -0.28, 0.94)).normalized(),
            "palm_dir": Vector((0.94, 0.28, 0.18)).normalized(),
            "fingers": FINGER_KUJI_SWORD,
        },
        "R": {
            "wrist": Vector((ox + 0.09, -0.42, 1.34)),
            "pole": Vector((0.24, -0.22, 1.20)),
            "finger_dir": Vector((-0.97, -0.18, 0.14)).normalized(),
            "palm_dir": Vector((-0.18, 0.97, -0.10)).normalized(),
            "fingers": FINGER_KNIFE_HAND,
        },
    }


# ----------------------------------------------------------------- Clip builders

def _base_stance(drop=0.028):
    """Athletic grounded shoulder-width lower-body stance for standalone clips (idle-compatible)."""
    # Negative Y roll on Thigh_R / positive Y roll on Thigh_L abducts legs cleanly outward!
    return {
        "root_loc": (0.0, 0.0, -drop),
        "Hips": (4.0, 0.0, 0.0),
        "legs_L": {
            "Thigh": (-14.0, 9.0, 6.0),
            "Shin": (24.0, -4.0, 0.0),
            "Foot": (-10.0, -5.0, 0.0),
            "Toe": (0.0, 0.0, 0.0),
        },
        "legs_R": {
            "Thigh": (-14.0, -9.0, -6.0),
            "Shin": (24.0, 4.0, 0.0),
            "Foot": (-10.0, 5.0, 0.0),
            "Toe": (0.0, 0.0, 0.0),
        },
    }


def make_weave_entry(rig):
    """`weave`: Entry clap into flat-palm prayer pose in front of the chest, then focused hold."""
    solver = RoninWeaveSolver(rig)

    def sampler(t):
        t = _clamp(t, 0.0, 1.0)
        spec = _base_stance(drop=0.03)

        # 0.00 -> 0.13 (0.00 -> 0.098s): Rapid inward clap from wide open hands to flat prayer pose.
        # 0.13 -> 0.24 (0.098 -> 0.18s): Impact settle (subtle downward absorb + shoulder lock).
        # 0.24 -> 1.00: Calm, poised prayer hold with gentle chakra breathing.
        if t < 0.13:
            w = _ease_in_cubic(t / 0.13)
            open_h = _prayer_hands(spread=0.40, z_shift=-0.02, y_shift=0.08, fingers=FINGER_OPEN_SPREAD)
            clap_h = _prayer_hands(spread=0.0, z_shift=0.005, y_shift=0.0, fingers=FINGER_FLAT_PRAYER)
            hands = {s: _blend_hand(open_h[s], clap_h[s], w) for s in ("L", "R")}
            spine_pitch = 3.0 + 3.0 * w
            chest_pitch = 2.0 + 3.5 * w
            head_pitch = -3.0 - 2.0 * w
            clav_drop = -3.0 * w
            cloth_imp = w
        elif t < 0.24:
            u = (t - 0.13) / 0.11
            recoil = math.sin(u * math.pi)
            hands = _prayer_hands(
                spread=0.0,
                z_shift=0.005 - 0.018 * recoil,
                y_shift=-0.014 * recoil,
                fingers=FINGER_FLAT_PRAYER,
            )
            spine_pitch = 6.0 + 2.0 * recoil
            chest_pitch = 5.5 + 2.5 * recoil
            head_pitch = -5.0 + 1.5 * recoil
            clav_drop = -3.0 - 3.0 * recoil
            cloth_imp = 1.0 - 0.7 * u
        else:
            u = (t - 0.24) / 0.76
            breath = math.sin(u * math.pi * 2.0) * 0.5
            hands = _prayer_hands(
                spread=0.0,
                z_shift=0.006 * breath,
                y_shift=-0.004 * breath,
                fingers=FINGER_FLAT_PRAYER,
            )
            spine_pitch = 5.5 + 0.8 * breath
            chest_pitch = 4.5 + 1.0 * breath
            head_pitch = -4.5 - 0.8 * breath
            clav_drop = -2.5 + 0.8 * breath
            cloth_imp = 0.25 * (1.0 - u)

        spec["Spine"] = (spine_pitch, 0.0, 0.0)
        spec["Chest"] = (chest_pitch, 0.0, 0.0)
        spec["Neck"] = (head_pitch * 0.45, 0.0, 0.0)
        spec["Head"] = (head_pitch * 0.55, 0.0, 0.0)
        spec["Clavicle_L"] = (0.0, -clav_drop, -7.0)
        spec["Clavicle_R"] = (0.0, clav_drop, 7.0)
        spec["hand_L"] = hands["L"]
        spec["hand_R"] = hands["R"]
        spec["cloth_impulse"] = cloth_imp
        return solver.solve(spec)

    sampler.native_quats = True
    return sampler


def make_sign_clip(rig, direction):
    """Build one of the 4 directional sign clips: pull apart -> rapid snap together -> seal hold."""
    solver = RoninWeaveSolver(rig)

    # Direction-specific choreography parameters.
    configs = {
        "up": {
            "seal_fn": _seal_up_hands,
            "pull_kwargs": {"width": 0.44, "z_center": 1.35, "y_depth": -0.34},
            "torso_seal": (-3.0, 0.0, 0.0),     # torso lifts upright so spire pops above hood
            "chest_seal": (-6.0, 0.0, 0.0),
            "head_seal": (-6.0, 0.0, 0.0),      # chin lifts with sky spire
            "clav_y": 7.0,                      # slight shoulder lift
            "drop": 0.018,
        },
        "right": {
            "seal_fn": _seal_right_hands,
            "pull_kwargs": {"width": 0.44, "z_center": 1.37, "y_depth": -0.34, "bias_x": -0.05, "bias_z_r": 0.05},
            "torso_seal": (5.0, 0.0, 8.0),      # +Z yaw turns forward (-Y) toward right (+X)
            "chest_seal": (4.0, 0.0, 10.0),
            "head_seal": (-4.0, 0.0, -17.0),    # head stays locked forward on target
            "clav_y": -2.0,
            "drop": 0.032,
        },
        "down": {
            "seal_fn": _seal_down_hands,
            "pull_kwargs": {"width": 0.46, "z_center": 1.43, "y_depth": -0.34},
            "torso_seal": (12.0, 0.0, 0.0),     # grounded forward crunch
            "chest_seal": (11.0, 0.0, 0.0),
            "head_seal": (-14.0, 0.0, 0.0),     # eyes locked forward under brow
            "clav_y": -6.0,                     # shoulders press down & forward
            "drop": 0.048,
        },
        "left": {
            "seal_fn": _seal_left_hands,
            "pull_kwargs": {"width": 0.44, "z_center": 1.37, "y_depth": -0.34, "bias_x": 0.05, "bias_z_l": 0.05},
            "torso_seal": (5.0, 0.0, -8.0),     # -Z yaw turns forward (-Y) toward left (-X)
            "chest_seal": (4.0, 0.0, -10.0),
            "head_seal": (-4.0, 0.0, 17.0),     # head stays locked forward on target
            "clav_y": -2.0,
            "drop": 0.032,
        },
    }
    cfg = configs[direction]
    start_hands = _prayer_hands(spread=0.0, fingers=FINGER_FLAT_PRAYER)
    pull_hands = _pull_apart_hands(**cfg["pull_kwargs"])
    snap_over = cfg["seal_fn"](overshoot=1.0)
    seal_hold = cfg["seal_fn"](overshoot=0.0)

    def sampler(t):
        t = _clamp(t, 0.0, 1.0)

        # Consistent 3-phase tactile sign rhythm:
        # Phase 1 (0.00 -> 0.22): Sharp pull apart from chest center (open silhouette anticipation).
        # Phase 2 (0.22 -> 0.38): Rapid whip back together into directional seal with slight overshoot.
        # Phase 3 (0.38 -> 0.52): Crisp lock-in settle from overshoot into clean seal hold.
        # Phase 4 (0.52 -> 1.00): Poised seal hold with subtle chakra tension micro-pulse.
        if t < 0.22:
            w = _ease_out_cubic(t / 0.22)
            hands = {s: _blend_hand(start_hands[s], pull_hands[s], w) for s in ("L", "R")}
            pose_w = -0.25 * w   # subtle chest-open counter-anticipation
            clav_spread = -8.0 * w
            drop = 0.026 - 0.008 * w
            cloth_imp = 0.55 * w
        elif t < 0.38:
            w = _ease_in_cubic((t - 0.22) / 0.16)
            hands = {s: _blend_hand(pull_hands[s], snap_over[s], w) for s in ("L", "R")}
            pose_w = -0.25 + 1.40 * w
            clav_spread = -8.0 + 18.0 * w
            drop = 0.018 + (cfg["drop"] + 0.010 - 0.018) * w
            cloth_imp = 0.55 + 0.65 * w
        elif t < 0.52:
            w = _smoothstep(0.38, 0.52, t)
            hands = {s: _blend_hand(snap_over[s], seal_hold[s], w) for s in ("L", "R")}
            pose_w = 1.15 - 0.15 * w
            clav_spread = 10.0 - 3.0 * w
            drop = cfg["drop"] + 0.010 * (1.0 - w)
            cloth_imp = 1.20 * (1.0 - 0.65 * w)
        else:
            u = (t - 0.52) / 0.48
            pulse = math.sin(u * math.pi) * 0.18
            hands = cfg["seal_fn"](overshoot=pulse)
            pose_w = 1.0 + 0.04 * pulse
            clav_spread = 7.0
            drop = cfg["drop"]
            cloth_imp = 0.42 * (1.0 - u)

        spec = _base_stance(drop=drop)
        spec["Spine"] = tuple(v * pose_w for v in cfg["torso_seal"])
        spec["Chest"] = tuple(v * pose_w for v in cfg["chest_seal"])
        spec["Neck"] = tuple(v * 0.45 * pose_w for v in cfg["head_seal"])
        spec["Head"] = tuple(v * 0.55 * pose_w for v in cfg["head_seal"])
        cy = cfg["clav_y"] * max(0.0, pose_w)
        spec["Clavicle_L"] = (0.0, -cy, -clav_spread)
        spec["Clavicle_R"] = (0.0, cy, clav_spread)
        spec["hand_L"] = hands["L"]
        spec["hand_R"] = hands["R"]
        spec["cloth_impulse"] = cloth_imp
        return solver.solve(spec)

    sampler.native_quats = True
    return sampler


def make_twin_weave(rig):
    """`twin_weave`: Grounded, wide-stance twin-hand chakra focus loop."""
    solver = RoninWeaveSolver(rig)

    def sampler(t):
        t %= 1.0
        pulse = math.sin(t * math.pi * 2.0)
        pulse2 = math.sin(t * math.pi * 4.0)

        spec = {
            "root_loc": (0.0, 0.0, -0.075 - 0.012 * pulse),
            "Hips": (9.0 + 1.5 * pulse, 0.0, 0.0),
            "Spine": (6.0 + 1.5 * pulse, 0.0, 0.0),
            "Chest": (5.0 + 1.5 * pulse, 0.0, 0.0),
            "Neck": (-6.0 - 1.0 * pulse, 0.0, 0.0),
            "Head": (-9.0 - 1.5 * pulse, 0.0, 0.0),
            "Clavicle_L": (0.0, -2.0 * pulse, -5.0),
            "Clavicle_R": (0.0, 2.0 * pulse, 5.0),
            "legs_L": {
                "Thigh": (-24.0, 14.0, 12.0),
                "Shin": (44.0, -5.0, 0.0),
                "Foot": (-20.0, -9.0, 0.0),
                "Toe": (0.0, 0.0, 0.0),
            },
            "legs_R": {
                "Thigh": (-24.0, -14.0, -12.0),
                "Shin": (44.0, 5.0, 0.0),
                "Foot": (-20.0, 9.0, 0.0),
                "Toe": (0.0, 0.0, 0.0),
            },
            "hand_L": {
                "wrist": Vector((-0.34 - 0.03 * pulse, -0.39 - 0.015 * pulse2, 1.37 + 0.02 * pulse)),
                "pole": Vector((-0.52, -0.04, 1.26)),
                "finger_dir": Vector((0.12, -0.25, 0.96)).normalized(),
                "palm_dir": Vector((0.88, -0.42, 0.22)).normalized(),
                "fingers": FINGER_KUJI_SWORD,
            },
            "hand_R": {
                "wrist": Vector((0.34 + 0.03 * pulse, -0.39 - 0.015 * pulse2, 1.37 + 0.02 * pulse)),
                "pole": Vector((0.52, -0.04, 1.26)),
                "finger_dir": Vector((-0.12, -0.25, 0.96)).normalized(),
                "palm_dir": Vector((-0.88, -0.42, 0.22)).normalized(),
                "fingers": FINGER_KUJI_SWORD,
            },
            "cloth_impulse": 0.6 + 0.4 * pulse,
        }
        return solver.solve(spec)

    sampler.native_quats = True
    return sampler


def build_clips(rig):
    """Return exporter clip tuples `(name, duration, loop, sampler, is_mocap)` for all weave clips."""
    return [
        ("weave", WEAVE_ENTRY_DURATION, False, make_weave_entry(rig), False),
        ("weave_up", SIGN_DURATION, False, make_sign_clip(rig, "up"), False),
        ("weave_right", SIGN_DURATION, False, make_sign_clip(rig, "right"), False),
        ("weave_down", SIGN_DURATION, False, make_sign_clip(rig, "down"), False),
        ("weave_left", SIGN_DURATION, False, make_sign_clip(rig, "left"), False),
        ("twin_weave", TWIN_WEAVE_DURATION, True, make_twin_weave(rig), False),
    ]
