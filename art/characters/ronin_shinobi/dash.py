"""T-078: the Ronin Shinobi's dash (burst + lunge) and its landing, built to match the T-059 run.

Two clips:

    dash       BURST → LUNGE (held) → REACH. Stretched by the game to `dash_duration` (0.16 s).
               Frame 0 is already a hard push-off (no wind-up; the purple smoke puff covers it).
               The lunge is one long, low power pose: the right knee drives forward, the left leg
               is fully extended behind, the torso is pitched hard forward and the arms are swept
               back during the lunge. The last beat eases into the run's alternating-arm REACH pose
               (`RUN_ENTRY`), so with the stick held the game hands straight over to `run` at that
               phase and the right foot lands as the run's next touchdown.
    dash_land  Played when the dash ends with no stick input: a skid stop. The game slides the
               body on a little further; the lead leg slams down in front, heel first, braced
               against the momentum, the back knee drops, the torso is thrown back and the arms
               fling forward. Ends in a low braced crouch. Played at its natural rate and fully
               interruptible by the game.

How it's built: the same way as the run (locomotion.py). Feet follow keyed targets given as the
ball of the foot (forward m, height above the floor m, foot pitch); legs are solved with the
run's two-bone IK on the Ronin's real leg lengths, so a planted ball never moves. Everything
above the hips is keyed separately and sampled a few frames late (overlap and drag, §4.2 of
docs/tech/combat-animation-principles.md). Euler and root conventions match locomotion.py;
both samplers set `native_root`.
"""
import math

import locomotion as loco

DASH_CLIP = 0.3          # s as authored; the game stretches it to dash_duration
LAND_CLIP = 22 / 60      # s, whole 60 fps frames; interruptible, so control never waits on it
RUN_ENTRY = 0.9          # (T-114: on the 30 fps import grid, 0.1 steps) run phase the dash hands over to: right leg reaching, left trailing
LAND_ENTRY = 0.8         # run phase the skid stop's first key is drawn from (it blends in from the live pose)
LAUNCH_CLIP = 10 / 60    # s, the run-start accent; the game plays it at its natural rate
LAUNCH_ENTRY = 0.7       # (T-114: on the 30 fps import grid, 0.1 steps) run phase the launch hands over to: left foot driving off, right knee up
UPPER_LAG = 0.06         # share of the clip the upper body trails the pelvis by
CLOTH_LAG = 0.12         # and the cloth trails the upper body by


def _smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3.0 - 2.0 * x)


def _lerp(a, b, s):
    if isinstance(a, tuple):
        return tuple(_lerp(x, y, s) for x, y in zip(a, b))
    if isinstance(a, dict):
        out = {}
        for k in set(a) | set(b):
            out[k] = _lerp(a.get(k, (0.0, 0.0, 0.0)), b.get(k, (0.0, 0.0, 0.0)), s)
        return out
    return a + (b - a) * s


def _track(keys, t, field):
    """Sample `field` across keys [(t, params), ...] with eased segments (holds at each key)."""
    t = min(1.0, max(0.0, t))
    for (ta, pa), (tb, pb) in zip(keys, keys[1:]):
        if t <= tb:
            return _lerp(pa[field], pb[field], _smooth((t - ta) / max(tb - ta, 1e-9)))
    return keys[-1][1][field]


def _lagged(t, lag):
    """Clip time sampled `lag` late, closing to zero at the end so the last frame lands on its key."""
    return t - lag * (1.0 - t)


def _head_level(torso_pitch, torso_yaw=0.0, look=14.0):
    """Neck and head take up the torso's pitch so the eyes stay on the horizon (as in the run)."""
    p = look - torso_pitch
    return {"Neck": (p * 0.4, 0.0, -torso_yaw * 0.4), "Head": (p * 0.6, 0.0, -torso_yaw * 0.6)}


def _arms(upper, forearm, hand, clav_back, clav_up=12.0, splay=14.0):
    out = {}
    for side, x in (("L", -1.0), ("R", 1.0)):
        out["Clavicle_" + side] = (0.0, -x * clav_back, x * clav_up)
        out["UpperArm_" + side] = (upper, -x * splay, 0.0)
        out["Forearm_" + side] = (forearm, 0.0, x * 6.0)
        out["Hand_" + side] = (hand, 0.0, 0.0)
    return out


def _cloth(scarf, poncho_front, poncho_back):
    out = {}
    for i in range(1, 4):
        out[f"ScarfLong{i}"] = (scarf - i * 1.5, 0.0, 0.0)
        out[f"ScarfSecond{i}"] = (scarf * 0.85 - i * 1.5, 0.0, 0.0)
        out[f"ScarfWind{i}"] = (scarf * 0.75 - i * 1.5, 0.0, 0.0)
    out["PonchoFront"] = (poncho_front, 0.0, 0.0)
    out["PonchoBack"] = (poncho_back, 0.0, 0.0)
    return out


class _Body:
    """Rest measurements of the Ronin needed to place the feet."""

    def __init__(self, rig_module):
        self.geo = loco.LegGeometry(rig_module)
        j = rig_module.joints()
        self.rest_ball_f = -j["ball_R"].y
        self.run = loco.make_ninja_run(rig_module)

    def ball_from_ankle(self, ankle):
        af, az, psi = ankle[:3]
        r = math.radians(psi)
        return (af + self.geo.foot * math.cos(r), az - self.geo.foot * math.sin(r) - self.geo.ground_ball_z, psi)

    def ankle_from_ball(self, ball):
        bf, bz, psi = ball
        r = math.radians(psi)
        return (bf - self.geo.foot * math.cos(r), self.geo.ground_ball_z + bz + self.geo.foot * math.sin(r))

    def rest_ball(self):
        return (self.rest_ball_f, 0.0, self.geo.foot_rest)

    def solve(self, root, hips, feet, upper, planted):
        """Legs by IK (as locomotion.make_ninja_run), plus the keyed upper body and cloth."""
        geo = self.geo
        pose = {"Hips": hips}
        hips_m = loco._euler_matrix(hips)
        hips_head = (0.0, -geo.hips_head[0], geo.hips_head[1])
        for side, x_sign in (("R", 1.0), ("L", -1.0)):
            hip_local = (x_sign * 0.085, -(geo.hip[0] - geo.hips_head[0]), geo.hip[1] - geo.hips_head[1])
            hp = loco._apply(hips_m, hip_local)
            hip = (-(root[1] + hips_head[1] + hp[1]), root[2] + hips_head[2] + hp[2])
            ball = feet[side]
            ankle = self.ankle_from_ball(ball)
            psi = ball[2]
            th, sh = loco.solve_leg(hip, ankle, geo)
            thigh_world = loco._rx(math.radians(-(th - geo.thigh_rest)))
            pose["Thigh_" + side] = loco._matrix_euler(loco._mul(loco._transpose(hips_m), thigh_world))
            pose["Shin_" + side] = ((th - geo.thigh_rest) - (sh - geo.shin_rest), 0.0, 0.0)
            pose["Foot_" + side] = ((psi - geo.foot_rest) + (sh - geo.shin_rest), 0.0, 0.0)
            toe_flat = -(psi - geo.foot_rest)
            pose["Toe_" + side] = (min(0.0, toe_flat) if planted[side] else -8.0, 0.0, 0.0)
        pose.update(upper)
        return pose, root

    def run_entry_key(self, phase=RUN_ENTRY):
        """A run beat as keys: exact feet, pelvis and upper body of run(phase)."""
        pose, root = self.run(phase)
        feet = {}
        for side, offset in (("R", 0.0), ("L", 0.5)):
            feet[side] = self.ball_from_ankle(loco.foot_target(phase, offset, self.geo))
        legs = {"Hips", "Thigh_L", "Thigh_R", "Shin_L", "Shin_R", "Foot_L", "Foot_R", "Toe_L", "Toe_R"}
        upper = {k: v for k, v in pose.items() if k not in legs}
        return {"root": tuple(root), "hips": tuple(pose["Hips"]), "R": feet["R"], "L": feet["L"], "upper": upper}


def _key(root_y, root_z, hips, r, l, upper):
    return {"root": (0.0, root_y, root_z), "hips": hips, "R": r, "L": l, "upper": upper}


def _upper(spine, chest, arms, cloth, yaw=0.0):
    out = {"Spine": (spine, 0.0, 0.0), "Chest": (chest, 0.0, 0.0)}
    out.update(arms)
    out.update(cloth)
    return out


def make_dash(rig_module):
    body = _Body(rig_module)
    entry = body.run_entry_key()

    def with_head(spine, chest, hips_pitch, arms, cloth):
        u = _upper(spine, chest, arms, cloth)
        u.update(_head_level(hips_pitch + spine + chest))
        return u

    # BURST: back (left) ball still on the floor pushing off, right knee punching forward and up.
    burst = _key(0.0, -0.14, (36.0, 0.0, 6.0),
                 (0.14, 0.30, 50.0), (-0.40, 0.0, 78.0),
                 with_head(6.0, 7.0, 36.0, _arms(34.0, -14.0, 22.0, 7.0), _cloth(14.0, -6.0, 16.0)))
    # LUNGE: long and low. Front knee driving, back leg straight out behind with the toe pointed.
    lunge = _key(0.02, -0.21, (44.0, 0.0, 4.0),
                 (0.66, 0.20, 32.0), (-0.92, 0.16, 92.0),
                 with_head(8.0, 6.0, 44.0, _arms(52.0, -4.0, 30.0, 11.0, clav_up=16.0, splay=18.0),
                           _cloth(24.0, -12.0, 24.0)))
    # The lunge is held, but never dead still: it keeps stretching a touch while it flies.
    lunge_hold = _key(0.03, -0.19, (45.0, 0.0, 3.0),
                      (0.70, 0.19, 30.0), (-0.95, 0.18, 94.0),
                      with_head(8.5, 6.5, 45.0, _arms(55.0, -3.0, 32.0, 12.0, clav_up=16.0, splay=19.0),
                                _cloth(27.0, -13.0, 27.0)))
    keys = [(0.0, burst), (0.22, lunge), (0.72, lunge_hold), (1.0, entry)]

    def dash(t):
        root = _track(keys, t, "root")
        hips = _track(keys, t, "hips")
        feet = {"R": _track(keys, t, "R"), "L": _track(keys, t, "L")}
        upper = _track(keys, _lagged(t, UPPER_LAG), "upper")
        cloth_keys = {k for k in upper if k.startswith(("Scarf", "Poncho"))}
        cloth = _track(keys, _lagged(t, UPPER_LAG + CLOTH_LAG), "upper")
        upper.update({k: cloth[k] for k in cloth_keys})
        planted = {"R": False, "L": t <= 0.0}
        return body.solve(root, hips, feet, upper, planted)

    dash.native_root = True
    dash.keys = keys
    dash.body = body
    return dash


def _side_arms(left, right):
    """Per-side arms: each is (upper pitch, forearm, hand, clavicle back, splay)."""
    out = {}
    for side, x, (upper, forearm, hand, clav_back, splay) in (("L", -1.0, left), ("R", 1.0, right)):
        out["Clavicle_" + side] = (0.0, -x * clav_back, x * 12.0)
        out["UpperArm_" + side] = (upper, -x * splay, 0.0)
        out["Forearm_" + side] = (forearm, 0.0, x * 6.0)
        out["Hand_" + side] = (hand, 0.0, 0.0)
    return out


def make_dash_land(rig_module, idle_sampler=None):
    """The skid stop, for a dash that ends with no stick input.

    The game carries the body on for a short slide (PlayerController.dash_slide_distance), so
    here the feet are pinned in skeleton space while they're down: they skid along the floor with
    the body. The lead (right) leg slams down far in front, heel first and toes up, and braces
    against the momentum; the back knee drops deep; the torso is thrown back; the arms fling
    forward for balance; the coat and scarf overshoot forward. It ends in a low braced crouch,
    not standing: the game blends to idle (or the run) from there.
    """
    body = _Body(rig_module)
    # T-114: a grid step before RUN_ENTRY, right foot still high in its swing, so the skid's
    # heel-down brace is the lowest that foot gets. The clip blends in from the live pose anyway.
    entry = body.run_entry_key(LAND_ENTRY)
    rest_ankle_z = body.ankle_from_ball(body.rest_ball())[1]

    def heel_down(f, psi):
        """Ball params for a foot whose heel is on the floor, ankle f ahead, toes up by -psi."""
        return body.ball_from_ankle((f, rest_ankle_z, psi))

    def with_head(spine, chest, hips_pitch, arms, cloth):
        u = _upper(spine, chest, arms, cloth)
        u.update(_head_level(hips_pitch + spine + chest))
        return u

    brace = heel_down(0.61, -32.0)        # lead leg: long, angled forward, heel digging in
    kneel = (-0.30, 0.0, 66.0)            # back foot on its ball, knee low
    # SLAM: lead heel hits far in front; the torso is already coming up out of the lean.
    slam = _key(0.0, -0.24, (2.0, 0.0, -4.0), brace, (-0.66, 0.16, 84.0),
                with_head(-6.0, -8.0, 2.0,
                          _side_arms((-30.0, -20.0, 10.0, 2.0, 16.0), (18.0, -10.0, 20.0, 8.0, 20.0)),
                          _cloth(26.0, -14.0, 26.0)))
    # SKID: deepest point. Torso thrown back against the stop, back knee dropped, arms flung
    # forward and out; the coat and scarf whip forward past the body.
    skid = _key(0.0, -0.30, (-8.0, 0.0, -6.0), brace, kneel,
                with_head(-12.0, -10.0, -8.0,
                          _side_arms((-72.0, -18.0, 16.0, -4.0, 28.0), (-26.0, -30.0, 8.0, 4.0, 30.0)),
                          _cloth(-18.0, 16.0, -14.0)))
    # CATCH: brief rebound above the final crouch as the slide dies; feet remain pinned.
    # Squash/stretch is in the bent legs and torso, preserving volume with unit bone scales.
    catch = _key(0.0, -0.22, (14.0, 0.0, -4.0), brace, kneel,
                 with_head(2.0, 0.0, 14.0,
                           _side_arms((-40.0, -34.0, 6.0, 0.0, 20.0), (-6.0, -40.0, 4.0, 2.0, 22.0)),
                           _cloth(-6.0, 6.0, -4.0)))
    # BRACED: a low, ready crouch facing forward, guard up. Held to the end of the clip.
    braced = _key(0.0, -0.27, (22.0, 0.0, -3.0), brace, kneel,
                  with_head(4.0, 2.0, 22.0,
                            _side_arms((-24.0, -60.0, 0.0, 2.0, 16.0), (4.0, -54.0, 0.0, 3.0, 18.0)),
                            _cloth(2.0, 2.0, 4.0)))
    keys = [(0.0, entry), (0.16, slam), (0.36, skid), (0.66, catch), (1.0, braced)]
    plant_r_from, plant_l_from = 0.16, 0.36

    def dash_land(t):
        root = _track(keys, t, "root")
        hips = _track(keys, t, "hips")
        feet = {"R": _track(keys, t, "R"), "L": _track(keys, t, "L")}
        upper = _track(keys, _lagged(t, UPPER_LAG), "upper")
        cloth_keys = {k for k in upper if k.startswith(("Scarf", "Poncho"))}
        cloth = _track(keys, _lagged(t, UPPER_LAG + CLOTH_LAG), "upper")
        upper.update({k: cloth[k] for k in cloth_keys})
        planted = {"R": t >= plant_r_from, "L": t >= plant_l_from}
        return body.solve(root, hips, feet, upper, planted)

    dash_land.native_root = True
    dash_land.keys = keys
    dash_land.body = body
    dash_land.plant_windows = {"R": (plant_r_from, 1.0), "L": (plant_l_from, 1.0)}
    return dash_land


def make_run_launch(rig_module):
    """T-078: the run start. From a standstill the Ronin loads low, then explodes off the left
    foot with the right knee punching forward, landing on the run's DRIVE beat (LAUNCH_ENTRY), so
    the run carries straight on from it. A third of a dash's burst, in 10 frames: control never
    waits (the game reaches full speed in about two frames regardless). A smoke kick covers the
    feet while they catch up with the body.
    """
    body = _Body(rig_module)
    entry = body.run_entry_key(LAUNCH_ENTRY)
    rest = body.rest_ball()

    def with_head(spine, chest, hips_pitch, arms, cloth):
        u = _upper(spine, chest, arms, cloth)
        u.update(_head_level(hips_pitch + spine + chest))
        return u

    # LOAD: sink and pitch forward over a planted left foot, the right heel already lifting.
    load = _key(0.0, -0.18, (30.0, 0.0, 4.0), (rest[0] + 0.06, 0.0, 58.0), (rest[0] - 0.12, 0.0, 40.0),
                with_head(5.0, 5.0, 30.0,
                          _side_arms((-28.0, -80.0, 0.0, 2.0, 20.0), (16.0, -55.0, 4.0, 4.0, 20.0)),
                          _cloth(8.0, -4.0, 10.0)))
    # PUSH: the left leg drives long behind on its ball, the right knee punches forward and up,
    # the opposite arm drives forward; the scarf and coat follow behind. The body opens
    # out of its compressed load without changing mesh or skeleton scale.
    push = _key(0.0, -0.075, (38.0, 0.0, 6.0), (0.30, 0.30, 44.0), (-0.40, 0.0, 80.0),
                with_head(5.0, 4.0, 38.0,
                          _side_arms((-68.0, -80.0, -2.0, 0.0, 20.0), (32.0, -48.0, 8.0, 5.0, 20.0)),
                          _cloth(22.0, -10.0, 22.0)))
    keys = [(0.0, load), (0.45, push), (1.0, entry)]

    def run_launch(t):
        root = _track(keys, t, "root")
        hips = _track(keys, t, "hips")
        feet = {"R": _track(keys, t, "R"), "L": _track(keys, t, "L")}
        upper = _track(keys, _lagged(t, UPPER_LAG), "upper")
        cloth_keys = {k for k in upper if k.startswith(("Scarf", "Poncho"))}
        cloth = _track(keys, _lagged(t, UPPER_LAG + CLOTH_LAG), "upper")
        upper.update({k: cloth[k] for k in cloth_keys})
        planted = {"R": t <= 0.1, "L": True}
        return body.solve(root, hips, feet, upper, planted)

    run_launch.native_root = True
    run_launch.keys = keys
    return run_launch
