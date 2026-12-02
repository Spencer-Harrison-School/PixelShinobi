"""T-109: powerful running gait on the T-059 planted-foot cycle.

The sheet's run row (reference/locomotion/, kept local) is two steps of four beats each. Each
step goes stretch → flight → gather → drive:

    STRETCH  rear leg pushes off far behind, front leg reaches, torso long and low
    FLIGHT   both feet off the floor, legs scissored wide, rear leg trailing high
    GATHER   front foot planted under the body, knee deep, rear heel tucked to the seat;
             the most compact shape of the cycle
    DRIVE    the swing knee drives forward and the body rises into the next stretch

The character of the run comes from the shape change between STRETCH and GATHER. The torso
leans about 40 degrees from the hips, the arms drive against the legs, the head stays level,
and the feet land lightly on the balls. See beats.md beside the sheets.

How it's built:
- The feet follow planned paths. While a foot is planted, its ball moves backward at the run
  speed (the character moves forward at that speed in game), so it's fixed in the world. Each
  leg is solved with two-bone IK onto the Ronin's real (stretched) leg lengths, so there's no
  foot slide. `export_game_glb.py` bakes it, and the GUT test
  `test_ninja_run_plants_feet_without_sliding` measures it in the GLB.
- Everything else is keyed to the same phase with deliberate lag (§4.2 of
  docs/tech/combat-animation-principles.md). The pelvis leads; spine, chest, shoulders, arms,
  hands and cloth follow a few frames behind, so nothing starts and stops together.

Output follows the hand-keyed convention in art/characters/shinobi/rig_and_animate.py: Euler
degrees per bone in armature axes, applied parent-relative (X pitch, positive moves a
hanging limb backward; arms are authored against the old downward rest and aligned by the
exporter). Root location is in metres in armature space (Z up, forward is -Y). Set
`ninja_run.native_root` so the exporter doesn't rescale it for the old leg length.
"""
import math

RUN_SPEED = 9.0          # m/s, PlayerController.move_speed; the cycle is planted for this speed (T-114: was 6)
# T-114: twice T-109's step rate (was 42 frames, a floaty 2.1 m lope per step). Two steps in 20
# whole 60 fps frames (each foot's touchdown on a whole frame, so the plant holds): 1.5 m a step at 9 m/s,
# six steps a second, with an airborne beat between every contact.
CYCLE = 20 / 60
STANCE = 0.24            # share of the cycle each foot is down: ~5 frames of contact, ~5 of flight a step
LAND_F, LIFT_F = 0.34, -0.38   # ball of foot ahead of / behind the pelvis at touchdown / toe-off: 0.72 m of contact at 9 m/s
BOB_MEAN, BOB_AMP = -0.08, 0.035  # pelvis stays level: a sprinter glides, it doesn't hop (human, 2026-11-29)
GATHER_T = 0.09          # cycle time of the lowest, most compact beat (just after touchdown)
MAX_REACH = 0.985        # leg never fully locks

# T-114 torso (degrees; T-109 values in brackets): a driving sprint lean, only a little twist.
HIP_LEAN = 42.0          # pelvis pitch forward [30]
SPINE_LEAN = 9.0         # [4]
CHEST_LEAN = 6.0         # [2]
HIP_TWIST = 6.0          # pelvis yaw toward the reaching leg [10]; 16 looked silly (human)
SPINE_TWIST = 5.0        # spine yaw against it [9]
CHEST_TWIST = 4.0        # chest yaw against it [7]

# T-114 arm carriage (degrees; T-109 values in brackets): tighter to the body.
ARM_PITCH = -18.0        # upper-arm swing centre [-18]
ARM_SWING = 46.0         # upper-arm swing amplitude [52]
ARM_SPLAY = 10.0         # upper arm away from the body [20]
ARM_SHRUG = 7.0          # clavicle [12]
ARM_ELBOW = -82.0        # elbow bend at mid-swing [-65]

# Foot pitch below horizontal (degrees) for the ankle→ball line. 28.4 is flat on the floor.
FOOT_LAND, FOOT_MID, FOOT_LIFT = 46.0, 34.0, 84.0

# Swing path of the ankle in pelvis space: (share of swing, forward m, height m, foot pitch).
# Trailing stretch (FLIGHT), heel to the seat (GATHER), knee drive (DRIVE), reach, then a slight
# paw-back into touchdown so the foot meets the floor already moving backward.
# T-114: a shorter, quicker loop: the foot flicks off behind, snaps straight up to the seat and
# punches forward, so the feet read as strong, fast strikes rather than a long lazy arc.
SWING_KEYS = (
    (0.12, -0.58, 0.25, 82.0),   # push-off flick: the leg stays long behind for an instant
    (0.36, -0.28, 0.58, 55.0),   # heel snaps up under the seat
    (0.62, 0.28, 0.48, 26.0),    # knee drive: thigh near horizontal, shin hanging below the knee
    (0.84, 0.42, 0.22, 34.0),    # reach, then paw back into the floor
)


class LegGeometry:
    """The Ronin's leg in the sagittal plane (f = forward = -Y, z = up), after LEG_STRETCH."""

    def __init__(self, rig_module):
        j = rig_module.joints()
        s = rig_module.stretch_z

        def fz(name):
            p = j[name]
            return (-p.y, s(p.z))

        self.hips_head = fz("hips")
        self.hip = fz("hip_R")
        knee, ankle, ball, toe = fz("knee_R"), fz("ankle_R"), fz("ball_R"), fz("toe_R")
        self.ground_ball_z = ball[1]
        self.thigh = _dist(self.hip, knee)
        self.shin = _dist(knee, ankle)
        self.foot = _dist(ankle, ball)
        self.thigh_rest = _down_angle(self.hip, knee)
        self.shin_rest = _down_angle(knee, ankle)
        self.foot_rest = _below_horizontal(ankle, ball)
        self.toe_rest = _below_horizontal(ball, toe)


def _dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def _down_angle(a, b):
    """Angle of a→b from straight down, positive forward (degrees)."""
    return math.degrees(math.atan2(b[0] - a[0], a[1] - b[1]))


def _below_horizontal(a, b):
    return math.degrees(math.atan2(a[1] - b[1], b[0] - a[0]))


def _smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3.0 - 2.0 * x)


def _wave(t, lag=0.0, freq=2.0):
    """Body rhythm, two beats per cycle: 1 at GATHER (lowest), -1 near mid-flight."""
    return math.cos(2.0 * math.pi * freq * (t - GATHER_T - lag))


# ---------------------------------------------------------------- 3x3 rotations (Blender XYZ Euler)

def _rx(a):
    c, s = math.cos(a), math.sin(a)
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def _ry(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def _rz(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def _mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def _apply(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def _transpose(m):
    return tuple(tuple(m[j][i] for j in range(3)) for i in range(3))


def _euler_matrix(deg):
    x, y, z = (math.radians(v) for v in deg)
    return _mul(_rz(z), _mul(_ry(y), _rx(x)))


def _matrix_euler(m):
    """Inverse of _euler_matrix (XYZ order, matrix = Rz·Ry·Rx), in degrees."""
    y = math.asin(max(-1.0, min(1.0, -m[2][0])))
    x = math.atan2(m[2][1], m[2][2])
    z = math.atan2(m[1][0], m[0][0])
    return (math.degrees(x), math.degrees(y), math.degrees(z))


# ---------------------------------------------------------------- feet

def _stance_ball_f(p):
    """Ball of the foot during stance (p in [0, STANCE)): fixed in the world."""
    return LAND_F - RUN_SPEED * CYCLE * p


def _stance_pitch(p):
    u = p / STANCE
    if u < 0.4:
        return FOOT_LAND + (FOOT_MID - FOOT_LAND) * _smooth(u / 0.4)
    return FOOT_MID + (FOOT_LIFT - FOOT_MID) * _smooth((u - 0.4) / 0.6) ** 1.4


def _stance_ankle(p, geo):
    f = _stance_ball_f(p)
    psi = _stance_pitch(p)
    r = math.radians(psi)
    return (f - geo.foot * math.cos(r), geo.ground_ball_z + geo.foot * math.sin(r), psi)


def _hermite(p0, p1, m0, m1, s):
    s2, s3 = s * s, s * s * s
    return ((2 * s3 - 3 * s2 + 1) * p0 + (s3 - 2 * s2 + s) * m0
            + (-2 * s3 + 3 * s2) * p1 + (s3 - s2) * m1)


def _swing_ankle(u, geo):
    """Ankle (f, z, pitch) during swing, u in [0, 1]: a C1 spline from toe-off to touchdown."""
    dp = 1e-4
    lift = _stance_ankle(STANCE - 1e-9, geo)
    land = _stance_ankle(0.0, geo)
    swing_len = 1.0 - STANCE
    # Stance velocity at both ends (per unit of cycle, scaled to per unit of swing), so the foot
    # leaves and meets the floor without a kink.
    before_lift = _stance_ankle(STANCE - dp, geo)
    after_land = _stance_ankle(dp, geo)
    v_lift = tuple((a - b) / dp * swing_len for a, b in zip(lift, before_lift))
    v_land = tuple((b - a) / dp * swing_len for a, b in zip(land, after_land))
    knots = [(0.0, lift)] + [(k[0], k[1:]) for k in SWING_KEYS] + [(1.0, land)]
    tangents = []
    for i, (ui, pi) in enumerate(knots):
        if i == 0:
            tangents.append(v_lift)
        elif i == len(knots) - 1:
            tangents.append(v_land)
        else:
            (ua, pa), (ub, pb) = knots[i - 1], knots[i + 1]
            tangents.append(tuple((b - a) / (ub - ua) for a, b in zip(pa, pb)))
    for i in range(len(knots) - 1):
        (ua, pa), (ub, pb) = knots[i], knots[i + 1]
        if u <= ub or i == len(knots) - 2:
            h = ub - ua
            s = min(1.0, max(0.0, (u - ua) / h))
            return tuple(_hermite(pa[c], pb[c], tangents[i][c] * h, tangents[i + 1][c] * h, s) for c in range(3))
    return land


def foot_target(t, offset, geo):
    """(ankle f, ankle z, foot pitch, planted) for a foot whose touchdown is at cycle time offset."""
    p = (t - offset) % 1.0
    if p < STANCE:
        return _stance_ankle(p, geo) + (True,)
    return _swing_ankle((p - STANCE) / (1.0 - STANCE), geo) + (False,)


def solve_leg(hip, ankle, geo):
    """Two-bone IK in the sagittal plane, knee forward. Returns (thigh, shin) angles from down."""
    df, dz = ankle[0] - hip[0], ankle[1] - hip[1]
    reach = (geo.thigh + geo.shin) * MAX_REACH
    r = math.hypot(df, dz)
    if r > reach:
        df, dz, r = df * reach / r, dz * reach / r, reach
    r = max(r, abs(geo.thigh - geo.shin) + 1e-4)
    phi = math.atan2(df, -dz)
    a = math.acos(max(-1.0, min(1.0, (geo.thigh ** 2 + r * r - geo.shin ** 2) / (2 * geo.thigh * r))))
    b = math.acos(max(-1.0, min(1.0, (geo.shin ** 2 + r * r - geo.thigh ** 2) / (2 * geo.shin * r))))
    return math.degrees(phi + a), math.degrees(phi - b)


# ---------------------------------------------------------------- the clip

def make_ninja_run(rig_module):
    geo = LegGeometry(rig_module)

    def ninja_run(t):
        t %= 1.0
        bob = _wave(t)                       # 1 at GATHER
        stride = math.cos(2.0 * math.pi * (t - 0.02))   # +1 as the right leg reaches forward

        # Pelvis: leads everything. Yaws toward the reaching leg, rolls down over the swing side.
        # T-114: a sprinter's lean (was 30) and a gentler pelvis twist (was 10).
        hips = (HIP_LEAN - 1.5 * bob, -3.0 * math.sin(2.0 * math.pi * (t - 0.05)), -HIP_TWIST * stride)
        # y is backward in armature space: the pelvis lags at the braking GATHER and surges at
        # push-off. The drop is sharpened at both ends so GATHER hits and FLIGHT floats.
        root = (0.0, 0.02 * _wave(t, 0.03), BOB_MEAN - BOB_AMP * 0.5 * (bob + bob ** 3))
        pose = {"Hips": hips}

        hips_m = _euler_matrix(hips)
        hips_head = (0.0, -geo.hips_head[0], geo.hips_head[1])
        for side, x_sign, offset in (("R", 1.0, 0.0), ("L", -1.0, 0.5)):
            hip_local = (x_sign * 0.085, -(geo.hip[0] - geo.hips_head[0]), geo.hip[1] - geo.hips_head[1])
            hp = _apply(hips_m, hip_local)
            hip = (-(root[1] + hips_head[1] + hp[1]), root[2] + hips_head[2] + hp[2])
            af, az, psi, planted = foot_target(t, offset, geo)
            th, sh = solve_leg(hip, (af, az), geo)
            thigh_world = _rx(math.radians(-(th - geo.thigh_rest)))
            pose["Thigh_" + side] = _matrix_euler(_mul(_transpose(hips_m), thigh_world))
            pose["Shin_" + side] = ((th - geo.thigh_rest) - (sh - geo.shin_rest), 0.0, 0.0)
            pose["Foot_" + side] = ((psi - geo.foot_rest) + (sh - geo.shin_rest), 0.0, 0.0)
            # Toes stay flat on the floor while planted (they bend as the heel rises), then relax.
            toe_flat = -(psi - geo.foot_rest)
            pose["Toe_" + side] = (min(0.0, toe_flat) if planted else -8.0, 0.0, 0.0)

        # Spine and chest follow the pelvis a few frames late (overlap), and counter its yaw
        # through neutral so the shoulders counter-rotate against the hips.
        # T-114: the spine and chest add to the lean (were 4 and 2) and counter-twist (were
        # 9 and 7) only lightly: the human found strong twist silly.
        spine = (SPINE_LEAN + 1.5 * _wave(t, 0.04), 2.0 * math.sin(2.0 * math.pi * (t - 0.1)),
                 SPINE_TWIST * math.cos(2.0 * math.pi * (t - 0.06)))
        chest = (CHEST_LEAN + 1.0 * _wave(t, 0.08), 1.5 * math.sin(2.0 * math.pi * (t - 0.14)),
                 CHEST_TWIST * math.cos(2.0 * math.pi * (t - 0.11)))
        pose["Spine"], pose["Chest"] = spine, chest
        torso_pitch = hips[0] + spine[0] + chest[0]
        torso_yaw = hips[2] + spine[2] + chest[2]
        # Head stays level and on target: it takes up what the torso does, with a tiny late nod.
        head_pitch = 14.0 - torso_pitch + 1.5 * _wave(t, 0.13)
        pose["Neck"] = (head_pitch * 0.4, 0.0, -torso_yaw * 0.4)
        pose["Head"] = (head_pitch * 0.6, -(hips[1] + spine[1] + chest[1]) * 0.8, -torso_yaw * 0.6)

        # T-109: opposite arm drives with the reaching leg. Shoulder, elbow and wrist lag
        # in sequence; the bent elbows keep the arc compact and the hands outside the coat.
        # Positive pitch takes a hanging arm backward in the exporter's armature convention.
        # T-114: tucked in: less splay and shrug, elbows folded tighter, a shorter pumping arc.
        for side, x_sign in (("L", -1.0), ("R", 1.0)):
            drive = x_sign * math.cos(2.0 * math.pi * (t - 0.055))
            elbow = x_sign * math.cos(2.0 * math.pi * (t - 0.09))
            wrist = x_sign * math.cos(2.0 * math.pi * (t - 0.13))
            pose["Clavicle_" + side] = (0.0, -x_sign * (1.0 + 2.0 * drive), x_sign * ARM_SHRUG)
            pose["UpperArm_" + side] = (ARM_PITCH + ARM_SWING * drive, -x_sign * ARM_SPLAY, 0.0)
            pose["Forearm_" + side] = (ARM_ELBOW + 14.0 * elbow, 0.0, x_sign * 4.0)
            pose["Hand_" + side] = (4.0 + 6.0 * wrist, 0.0, 0.0)

        # Cloth: since T-069 the game's soft cloth (ClothChainModifier) does the trailing and
        # flutter from the real motion, so the clip only leans the coat and scarf back a little
        # and keeps a faint step rhythm. Each segment is a touch later: a travelling wave.
        phase = 2.0 * math.pi * 2.0 * (t - GATHER_T)
        for i in range(1, 4):
            lag = i * 0.9
            pose[f"ScarfLong{i}"] = (8.0 - i * 1.5 + 3.0 * math.sin(phase - lag), 0.0, 1.5 * math.sin(phase * 0.5 - lag))
            pose[f"ScarfSecond{i}"] = (7.0 - i * 1.5 + 2.5 * math.sin(phase - lag + 0.8), 0.0, 0.0)
            pose[f"ScarfWind{i}"] = (6.0 - i * 1.5 + 2.5 * math.sin(phase - lag + 0.4),
                                     1.5 * math.sin(phase * 0.5 - lag), 0.0)
        pose["PonchoFront"] = (-4.0 + 1.5 * math.sin(phase - 1.2), 0.0, 0.0)
        pose["PonchoBack"] = (10.0 + 2.5 * math.sin(phase - 1.5), 0.0, 0.0)
        return pose, root

    ninja_run.native_root = True
    ninja_run.geometry = geo
    return ninja_run
