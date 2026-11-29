"""Retarget extracted mocap joints onto the Shinobi rig, with anime retiming (T-041).

Runs inside Blender (mathutils), from rig_and_animate.py. A sampler returns the same
(pose, root_location) the hand-keyed clips do: per-bone Euler XYZ degrees, each bone's rotation
relative to its parent and expressed in world axes, plus the Root offset.

Solve, per frame:
  - Hips: from the pelvis's side-to-side and front-back axes. Chest: side-to-side (shoulders)
    and up (pelvis to neck). Spine and Neck are halfway blends. Head from the head markers.
  - Limbs: each bone swings from its parent's orientation onto the captured joint-to-joint
    direction, so the rig's proportions are kept and only directions come from the capture.
  - Root: the capture's pelvis travel, raised or lowered so the lower ankle stands at the rig's
    rest ankle height (the support foot stays on the floor).

Retiming (the anime part): the capture's own key moments (chamber, full extension, end of the
hold, retraction, set-down) are found from the striking ankle's reach and height. A monotone time
warp moves them to authored beats, so the wind-up is slower and the snap and retraction faster.
"""
import json
import math
from pathlib import Path

from mathutils import Matrix, Quaternion, Vector

TORSO = ("Hips", "Spine", "Chest", "Neck", "Head")
LIMBS = [  # bone, parent, from joint, to joint
    ("Thigh_{s}", "Hips", "hip_{s}", "knee_{s}"),
    ("Shin_{s}", "Thigh_{s}", "knee_{s}", "ankle_{s}"),
    ("Foot_{s}", "Shin_{s}", "ankle_{s}", "toe_{s}"),
    ("UpperArm_{s}", "Chest", "shoulder_{s}", "elbow_{s}"),
    ("Forearm_{s}", "UpperArm_{s}", "elbow_{s}", "wrist_{s}"),
    ("Hand_{s}", "Forearm_{s}", "wrist_{s}", "hand_{s}"),
]


def _v(p):
    return Vector(p)


def _frame(lateral, second, second_is_up):
    """Rotation matrix whose X is `lateral` and whose Y (forward) or Z (up) follows `second`."""
    x = lateral.normalized()
    if second_is_up:
        z = (second - x * x.dot(second)).normalized()
        y = z.cross(x)
    else:
        y = (second - x * x.dot(second)).normalized()
        z = x.cross(y)
    return Matrix((x, y, z)).transposed()


def _align(rest_frame, target_frame):
    return (target_frame @ rest_frame.transposed()).to_quaternion()


def _swing(parent_world, rest_dir, target_dir):
    current = parent_world @ rest_dir
    return current.rotation_difference(target_dir) @ parent_world


def _monotone(points, x):
    """Fritsch-Carlson monotone cubic through (x, y) points; clamps outside the range."""
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    n = len(xs)
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else (d[i - 1] + d[i]) / 2 for i in range(1, n - 1)] + [d[-1]]
    for i in range(n - 1):
        if d[i] == 0:
            m[i] = m[i + 1] = 0.0
        else:
            a, b = m[i] / d[i], m[i + 1] / d[i]
            s = a * a + b * b
            if s > 9:
                t = 3 / math.sqrt(s)
                m[i], m[i + 1] = t * a * d[i], t * b * d[i]
    i = max(k for k in range(n - 1) if xs[k] <= x)
    h = xs[i + 1] - xs[i]
    t = (x - xs[i]) / h
    h00, h10 = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t
    h01, h11 = -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
    return h00 * ys[i] + h10 * h * m[i] + h01 * ys[i + 1] + h11 * h * m[i + 1]


def kick_beats(frames, side="R"):
    """Capture frame numbers of the kick's key moments, from the striking ankle."""
    p0 = _v(frames[0]["pelvis"])
    reach = [math.hypot(f["ankle_" + side][0] - p0.x, f["ankle_" + side][1] - p0.y) for f in frames]
    height = [f["ankle_" + side][2] for f in frames]
    peak = max(range(len(frames)), key=lambda i: reach[i] + height[i])
    top = reach[peak] + height[peak]
    lift = next(i for i in range(peak) if height[i] > height[0] + 0.05)
    chamber = next(i for i in range(lift, peak) if reach[i] + height[i] > 0.55 * top)
    extend = next(i for i in range(chamber, peak + 1) if reach[i] + height[i] > 0.92 * top)
    hold_end = max(i for i in range(peak, len(frames)) if reach[i] + height[i] > 0.92 * top)
    retract = next(i for i in range(hold_end, len(frames)) if reach[i] + height[i] < 0.55 * top)
    down = next((i for i in range(retract, len(frames)) if height[i] < height[0] + 0.02), len(frames) - 1)
    settle = min(len(frames) - 1, down + (down - retract) // 2)
    return {"start": max(0, lift - 4), "chamber": chamber, "extend": extend, "hold_end": hold_end,
            "retract": retract, "down": down, "end": settle}


class MocapClip:
    """`source` is a joints JSON path or its parsed dict. With `retime` off (non-kick captures,
    T-045) the clip plays the capture at its own pace, from `span` (first, last capture frame)."""

    def __init__(self, source, rig, beats_to=None, side="R", retime=True, span=None):
        data = source if isinstance(source, dict) else json.loads(Path(source).read_text())
        self.frames = data["frames"]
        self.rate = data["rate"]
        self.attribution = data.get("attribution", "")
        if not retime:
            first, last = span or (0, len(self.frames) - 1)
            self.beats, self.beats_to = {}, {}
            self.warp = [(0.0, float(first)), (1.0, float(last))]
        else:
            self.beats = kick_beats(self.frames, side)
            # Where each capture beat lands in the output clip (0..1). Defaults follow light_1:
            # contact at 0.34, a short hold, a fast retraction and a soft landing.
            self.beats_to = beats_to or {"start": 0.0, "chamber": 0.2, "extend": 0.34, "hold_end": 0.43,
                                         "retract": 0.6, "down": 0.86, "end": 1.0}
            self.warp = sorted((self.beats_to[k], self.beats[k]) for k in self.beats_to)
        bones = rig.data.bones
        self.rest = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in bones}
        lat_hips = (bones["Thigh_L"].head_local - bones["Thigh_R"].head_local)
        lat_chest = (bones["UpperArm_L"].head_local - bones["UpperArm_R"].head_local)
        lat_hips.z = lat_chest.z = 0.0
        fwd, up = Vector((0, -1, 0)), Vector((0, 0, 1))
        self.rest_frames = {"hips": _frame(lat_hips, fwd, False), "chest": _frame(lat_chest, up, True),
                            "head": _frame(lat_chest, fwd, False)}
        self.ankle_rest_z = bones["Foot_R"].head_local.z

    def capture_frame(self, t):
        """Capture frame number (fractional) shown at clip time t in 0..1."""
        return _monotone(self.warp, t)

    def joints(self, frame):
        i = max(0, min(len(self.frames) - 2, int(math.floor(frame))))
        a, b, w = self.frames[i], self.frames[i + 1], min(1.0, max(0.0, frame - i))
        return {k: _v(a[k]).lerp(_v(b[k]), w) for k in a}

    def solve(self, j):
        world = {}
        world["Hips"] = _align(self.rest_frames["hips"], _frame(j["hip_L"] - j["hip_R"],
                                                                 j["pelvis_front"] - j["pelvis_back"], False))
        hip_mid = (j["hip_L"] + j["hip_R"]) / 2
        world["Chest"] = _align(self.rest_frames["chest"], _frame(j["shoulder_L"] - j["shoulder_R"],
                                                                   j["neck"] - hip_mid, True))
        world["Spine"] = world["Hips"].slerp(world["Chest"], 0.5)
        world["Head"] = _align(self.rest_frames["head"], _frame(j["head_L"] - j["head_R"],
                                                                 j["head_front"] - j["head_back"], False))
        world["Neck"] = world["Chest"].slerp(world["Head"], 0.5)
        for side in "LR":
            for bone, parent, a, b in LIMBS:
                bone, parent = bone.format(s=side), parent.format(s=side)
                head, tail = self.rest[bone]
                world[bone] = _swing(world[parent], (tail - head).normalized(),
                                     (j[b.format(s=side)] - j[a.format(s=side)]).normalized())
        parents = {"Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck"}
        for side in "LR":
            for bone, parent, _a, _b in LIMBS:
                parents[bone.format(s=side)] = parent.format(s=side)
        pose = {"Hips": world["Hips"]}
        for bone, parent in parents.items():
            pose[bone] = world[parent].inverted() @ world[bone]
        return world, pose

    def ankle(self, world, loc, side):
        hips_head = self.rest["Hips"][0]
        thigh_h, thigh_t = self.rest["Thigh_" + side]
        shin_h, shin_t = self.rest["Shin_" + side]
        return (loc + hips_head + world["Hips"] @ (thigh_h - hips_head) + world["Thigh_" + side] @ (thigh_t - thigh_h)
                + world["Shin_" + side] @ (shin_t - shin_h))

    def solve_frame(self, frame):
        """(joints, world rotations, parent-relative rotations, Root offset) at a capture frame."""
        j = self.joints(frame)
        world, pose = self.solve(j)
        p0 = _v(self.frames[0]["pelvis"])
        loc = Vector((j["pelvis"].x - p0.x, j["pelvis"].y - p0.y, 0.0))
        low = min(self.ankle(world, loc, "L").z, self.ankle(world, loc, "R").z)
        loc.z = self.ankle_rest_z - low
        return j, world, pose, loc

    def sample(self, t):
        _j, _world, pose, loc = self.solve_frame(self.capture_frame(t))
        euler = {name: tuple(math.degrees(a) for a in q.to_euler("XYZ")) for name, q in pose.items()}
        return euler, tuple(loc)


def mocap_sampler(path, rig, **kwargs):
    clip = MocapClip(path, rig, **kwargs)
    return clip.sample, clip
