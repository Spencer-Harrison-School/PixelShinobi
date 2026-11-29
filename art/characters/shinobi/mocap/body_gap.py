"""T-045: measure what the Shinobi model is missing, with real martial arts captures as the yardstick.

    blender --background --factory-startup --python art/characters/shinobi/mocap/body_gap.py -- [poses folder]

The poses folder defaults to `poses/` at the repo root. Every martial arts capture in it (kicks,
punches, stances, forms) is measured three ways:

1. Motion: what the performer's body does that the Shinobi skeleton has no bone for. That means
   the shoulder girdle (collarbone and shoulder blade) moving against the ribcage, the forearm
   twisting, and the foot rolling onto its ball. Also the joint ranges the mesh has to survive.
2. Mesh: each capture is retargeted onto the rig the way the game's mocap clips are
   (retarget.py), and the skinned mesh is evaluated. This finds joints whose skin thins or
   pinches, hard seams where a limb part slides against the part above it, arms passing into the
   torso, and boots going into the floor.
3. Proportions: the performer's limb lengths, scaled to the rig's leg length.

Writes `body_gap.json` (every number) next to this script and
`docs/tech/model-body-gap-measurements.md` (tables). For each clip in
rig_and_animate.MOCAP_CLIPS it also writes the captured skeleton per output frame to
`game/render/mocap_reference/<clip>.json`, which the lab's review mode draws over the model.

Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0.
"""
import importlib.util
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
SHINOBI = HERE.parent
REPO = HERE.parents[3]
GROUPS = ("Male2MartialArtsKicks_c3d", "Male2MartialArtsPunches_c3d",
          "Male2MartialArtsStances_c3d", "Male2MartialArtsExtended_c3d")
MOTION_STEP = 2  # capture frames (120 Hz) between motion samples
MESH_STEP = 6  # capture frames between mesh evaluations (20 Hz)
SIDES = "LR"

# Joints of the rig: (name, parent bone, child bone, the mesh parts that cover it).
JOINTS = [
    ("neck", "Chest", "Neck", ["wrapped cowl 0", "wrapped cowl 1", "wrapped cowl 2"]),
    ("shoulder", "Chest", "UpperArm_{s}", ["{s} sleeve"]),
    ("elbow", "UpperArm_{s}", "Forearm_{s}", ["{s} sleeve"]),
    ("wrist", "Forearm_{s}", "Hand_{s}", ["{s} sleeve", "{s} glove cuff", "{s} mitten"]),
    ("waist", "Hips", "Spine", ["undershirt", "woven obi"]),
    ("ribs", "Spine", "Chest", ["undershirt"]),
    ("hip", "Hips", "Thigh_{s}", ["{s} pleated trousers"]),
    ("knee", "Thigh_{s}", "Shin_{s}", ["{s} pleated trousers", "{s} gathered cuff"]),
    ("ankle", "Shin_{s}", "Foot_{s}", ["{s} tapered gaiter", "{s} split-toe boot"]),
]
ARM_PARTS = ("sleeve", "glove cuff", "mitten")
FOOT_PARTS = ("split-toe boot", "sole")

# What the review overlay draws, and which rig bone's head each captured joint corresponds to.
OVERLAY_LINES = [("head", "neck"), ("neck", "hip_mid")]
for _s in SIDES:
    OVERLAY_LINES += [("neck", "shoulder_" + _s), ("shoulder_" + _s, "elbow_" + _s),
                      ("elbow_" + _s, "wrist_" + _s), ("wrist_" + _s, "hand_" + _s),
                      ("hip_mid", "hip_" + _s), ("hip_" + _s, "knee_" + _s), ("knee_" + _s, "ankle_" + _s),
                      ("ankle_" + _s, "heel_" + _s), ("heel_" + _s, "toe_" + _s), ("ankle_" + _s, "toe_" + _s)]
OVERLAY_BONES = {"neck": "Neck", "hip_mid": "Hips"}
for _s in SIDES:
    OVERLAY_BONES.update({"shoulder_" + _s: "UpperArm_" + _s, "elbow_" + _s: "Forearm_" + _s,
                          "wrist_" + _s: "Hand_" + _s, "hip_" + _s: "Thigh_" + _s,
                          "knee_" + _s: "Shin_" + _s, "ankle_" + _s: "Foot_" + _s})


def _load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def pct(values, q):
    s = sorted(values)
    if not s:
        return 0.0
    k = (len(s) - 1) * q
    i = int(k)
    return s[i] if i + 1 >= len(s) else s[i] + (s[i + 1] - s[i]) * (k - i)


def _angle(a, b):
    return math.degrees(a.angle(b)) if a.length > 1e-6 and b.length > 1e-6 else 0.0


def _wrap(a):
    return (a + 180.0) % 360.0 - 180.0


def _circular_spread(angles):
    """5th-95th percentile spread of angles (degrees) around their circular mean."""
    if len(angles) < 5:
        return 0.0
    c = sum(math.cos(math.radians(a)) for a in angles)
    s = sum(math.sin(math.radians(a)) for a in angles)
    mean = math.degrees(math.atan2(s, c))
    dev = [_wrap(a - mean) for a in angles]
    return pct(dev, 0.95) - pct(dev, 0.05)


def _vectors(frame):
    return {k: Vector(v) for k, v in frame.items()}


# --- 1. Motion -----------------------------------------------------------------------------

def thorax(j):
    """Ribcage axes from the trunk markers only (not the shoulders): side, forward, up."""
    f = (j["chest_front"] - j["chest_back"]).normalized()
    up = j["neck"] - (j["chest_front"] + j["chest_back"]) / 2
    u = (up - f * f.dot(up)).normalized()
    return f.cross(u), f, u


def shoulder_in_thorax(j, s):
    x, f, u = thorax(j)
    # extract_joints lowers the shoulder marker 4 cm in world Z; undo that so trunk tilt
    # doesn't leak into the measurement.
    d = j["shoulder_" + s] + Vector((0, 0, 0.04)) - j["neck"]
    return Vector((d.dot(x), d.dot(f), d.dot(u)))


def forearm_twist(j, s):
    """Wrist-bar angle about the forearm, against the elbow's bend plane. None if the arm is
    too straight for the bend plane to be defined."""
    upper = j["elbow_" + s] - j["shoulder_" + s]
    fore = j["wrist_" + s] - j["elbow_" + s]
    if _angle(upper, fore) < 25.0:
        return None
    axis = fore.normalized()
    ref = upper.cross(fore).normalized()
    bar = j["wrist_thumb_" + s] - j["wrist_pinky_" + s]
    bar = bar - axis * axis.dot(bar)
    if bar.length < 1e-4:
        return None
    bar.normalize()
    return math.degrees(math.atan2(axis.dot(ref.cross(bar)), ref.dot(bar)))


def spine_twist(j):
    up = (j["neck"] - j["pelvis"]).normalized()
    hips = j["hip_L"] - j["hip_R"]
    ribs = thorax(j)[0]
    hips, ribs = hips - up * up.dot(hips), ribs - up * up.dot(ribs)
    return math.degrees(math.atan2(up.dot(hips.cross(ribs)), hips.dot(ribs)))


def leg_length(frames):
    lengths = []
    for f in frames[::10]:
        j = _vectors(f)
        for s in SIDES:
            lengths.append((j["knee_" + s] - j["hip_" + s]).length + (j["ankle_" + s] - j["knee_" + s]).length)
    return pct(lengths, 0.5)


def motion(frames, scale):
    samples = [_vectors(f) for f in frames[::MOTION_STEP]]
    out = {}
    for s in SIDES:
        pos = [shoulder_in_thorax(j, s) for j in samples]
        med = Vector(tuple(pct([p[i] for p in pos], 0.5) for i in range(3)))
        out["girdle_travel_" + s] = 100 * scale * pct([(p - med).length for p in pos], 0.95)
        out["girdle_lift_" + s] = 100 * scale * (pct([p.z for p in pos], 0.95) - pct([p.z for p in pos], 0.05))
        out["girdle_reach_" + s] = 100 * scale * (pct([p.y for p in pos], 0.95) - pct([p.y for p in pos], 0.05))
        twists = [t for t in (forearm_twist(j, s) for j in samples) if t is not None]
        out["forearm_twist_" + s] = _circular_spread(twists)
        out["elbow_bend_" + s] = max(_angle(j["elbow_" + s] - j["shoulder_" + s], j["wrist_" + s] - j["elbow_" + s])
                                    for j in samples)
        out["wrist_bend_" + s] = max(_angle(j["wrist_" + s] - j["elbow_" + s], j["hand_" + s] - j["wrist_" + s])
                                    for j in samples)
        out["knee_bend_" + s] = max(_angle(j["knee_" + s] - j["hip_" + s], j["ankle_" + s] - j["knee_" + s])
                                   for j in samples)
        out["leg_raise_" + s] = max(_angle(j["knee_" + s] - j["hip_" + s], j["pelvis"] - j["neck"]) for j in samples)
        out["arm_raise_" + s] = max(_angle(j["elbow_" + s] - j["shoulder_" + s], j["pelvis"] - j["neck"])
                                   for j in samples)
        # Rolling onto the ball of the foot: toe on the floor while the heel is up.
        toe_floor = pct([j["toe_" + s].z for j in samples], 0.05)
        heel_floor = pct([j["heel_" + s].z for j in samples], 0.05)
        planted = [j for j in samples if j["toe_" + s].z < toe_floor + 0.02]
        lifts = [j["heel_" + s].z - heel_floor for j in planted]
        on_ball = [(lift, j) for lift, j in zip(lifts, planted) if lift > 0.04]
        out["on_ball_share_" + s] = 100.0 * len(on_ball) / max(1, len(planted))
        out["heel_lift_" + s] = 100 * scale * max(lifts, default=0.0)
        out["ball_pivot_" + s] = max((math.degrees(math.asin(min(1.0, lift / max(0.05, (j["heel_" + s] - j["toe_" + s]).length))))
                                      for lift, j in on_ball), default=0.0)
    twists = [spine_twist(j) for j in samples]
    out["spine_twist"] = max(abs(t) for t in twists)
    out["spine_twist_range"] = pct(twists, 0.95) - pct(twists, 0.05)
    out["trunk_lean"] = max(_angle(j["neck"] - j["pelvis"], Vector((0, 0, 1))) for j in samples)
    return out


# --- 2. Mesh -------------------------------------------------------------------------------

class Body:
    """The rigged, skinned Shinobi, built exactly as rig_and_animate.py builds it."""

    def __init__(self, rig_module):
        self.body = rig_module.clean_mesh()
        part_names = {g.index: g.name.removeprefix("part:") for g in self.body.vertex_groups}
        self.part = [next(part_names[g.group] for g in v.groups if g.group in part_names)
                     for v in self.body.data.vertices]
        bpy.ops.object.select_all(action="DESELECT")
        self.rig, chains = rig_module.create_armature()
        rig_module.skin(self.body, self.rig, chains)
        names = {g.index: g.name for g in self.body.vertex_groups}
        self.weights = [{names[g.group]: g.weight for g in v.groups} for v in self.body.data.vertices]
        self.rest = [v.co.copy() for v in self.body.data.vertices]
        self.bones = {b.name: b for b in self.rig.data.bones}
        self.rest_seg = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in self.rig.data.bones}
        self.joints = []
        for name, parent, child, parts in JOINTS:
            for s in (SIDES if "{s}" in child else "-"):
                p, c = parent.format(s=s), child.format(s=s)
                covered = {x.format(s=s) for x in parts}
                point = self.rest_seg[c][0]
                axis = (self.rest_seg[c][1] - point).normalized()
                # A slab across the joint: within 12 cm of it along the bone, any distance out to 30 cm.
                along = {i: (self.rest[i] - point).dot(axis) for i, part in enumerate(self.part) if part in covered}
                near = [i for i, a in along.items() if abs(a) < 0.12 and (self.rest[i] - point - axis * a).length < 0.3]
                self.joints.append({
                    "name": name if s == "-" else f"{name}_{s}", "parent": p, "child": c, "point": point,
                    "near": near,
                    "blend": sum(1 for i in near if min(self.weights[i].get(p, 0), self.weights[i].get(c, 0)) >= 0.1),
                    "loops": _loops([(self.rest[i] - point).dot(axis) for i in near]),
                    "child_side": [i for i in near if self.weights[i].get(c, 0) >= 0.9 and 0.0 < along[i] < 0.08],
                    "r0": {i: _seg_dist(self.rest[i], self.rest_seg[p], self.rest_seg[c]) for i in near},
                })
        self.arm = [i for i, part in enumerate(self.part) if part.endswith(ARM_PARTS)
                    and min((self.rest[i] - self.rest_seg["UpperArm_" + s][0]).length for s in SIDES) > 0.1]
        self.feet = [i for i, part in enumerate(self.part) if part.endswith(FOOT_PARTS)]
        self.torso = _torso_profile([self.rest[i] for i, part in enumerate(self.part) if part == "undershirt"])
        self.arm_rest_depth = {i: self._torso_depth(self.rest[i]) for i in self.arm}

    def pose(self, pose_q, loc):
        for pb in self.rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
            rest = pb.bone.matrix_local.to_quaternion()
            q = pose_q.get(pb.name)
            pb.rotation_quaternion = (rest.inverted() @ q @ rest) if q is not None else (1, 0, 0, 0)
            pb.location = (0, 0, 0)
            if pb.name == "Root":
                pb.location = rest.inverted() @ loc
        bpy.context.view_layer.update()
        evaluated = self.body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        flat = [0.0] * (3 * len(mesh.vertices))
        mesh.vertices.foreach_get("co", flat)
        evaluated.to_mesh_clear()
        co = [Vector(flat[3 * i:3 * i + 3]) for i in range(len(flat) // 3)]
        segs = {pb.name: (pb.head.copy(), pb.tail.copy()) for pb in self.rig.pose.bones}
        mats = {pb.name: pb.matrix.copy() for pb in self.rig.pose.bones}
        return co, segs, mats

    def _torso_depth(self, p):
        """How far inside the torso (cm) a rest-space point is: the undershirt's oval at that height."""
        rings = self.torso
        if not rings[0][0] < p.z < rings[-1][0]:
            return 0.0
        k = next(i for i in range(len(rings) - 1) if rings[i + 1][0] >= p.z)
        w = (p.z - rings[k][0]) / (rings[k + 1][0] - rings[k][0])
        cx, cy, hx, hy = (a + (b - a) * w for a, b in zip(rings[k][1:], rings[k + 1][1:]))
        e = math.hypot((p.x - cx) / hx, (p.y - cy) / hy)
        return max(0.0, (1.0 - e) * min(hx, hy) * 100.0)

    def measure(self, co, segs, mats):
        out = {}
        for jt in self.joints:
            p, c = jt["parent"], jt["child"]
            ratios = [_seg_dist(co[i], segs[p], segs[c]) / r0 for i, r0 in jt["r0"].items() if r0 > 0.015]
            bend = _angle(segs[p][1] - segs[p][0], segs[c][1] - segs[c][0]) - _angle(
                self.rest_seg[p][1] - self.rest_seg[p][0], self.rest_seg[c][1] - self.rest_seg[c][0])
            # Seam slide: how far the child side's skin moves against the parent bone's frame.
            to_parent = self.bones[p].matrix_local @ mats[p].inverted()
            slide = [(to_parent @ co[i] - self.rest[i]).length for i in jt["child_side"]]
            out[jt["name"]] = {"thin": pct(ratios, 0.05) if ratios else 1.0, "bend": abs(bend),
                               "slide": 100 * pct(slide, 0.95) if slide else 0.0}
        # Arms inside the torso: each arm vertex taken into the Chest (upper) or Spine (lower) frame.
        to_chest = self.bones["Chest"].matrix_local @ mats["Chest"].inverted()
        to_spine = self.bones["Spine"].matrix_local @ mats["Spine"].inverted()
        depth = 0.0
        for i in self.arm:
            q = to_chest @ co[i]
            if q.z < 1.2:
                q = to_spine @ co[i]
            depth = max(depth, self._torso_depth(q) - self.arm_rest_depth[i])
        out["arm_in_torso"] = depth
        out["boot_below_floor"] = -100 * min(0.0, min(co[i].z for i in self.feet))
        return out


def _torso_profile(points, gap=0.03):
    """(z, centre x, centre y, half width, half depth) for each ring of the torso tube, bottom up."""
    rings, current = [], []
    for p in sorted(points, key=lambda v: v.z):
        if current and p.z - current[-1].z > gap:
            rings.append(current)
            current = []
        current.append(p)
    rings.append(current)
    out = []
    for ring in rings:
        xs, ys = [p.x for p in ring], [p.y for p in ring]
        out.append((sum(p.z for p in ring) / len(ring), (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2,
                    (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2))
    return out


def _seg_dist(point, *segments):
    best = float("inf")
    for head, tail in segments:
        d = tail - head
        t = max(0.0, min(1.0, (point - head).dot(d) / max(1e-9, d.length_squared)))
        best = min(best, (point - (head + d * t)).length)
    return best


def _loops(projections, window=0.08, gap=0.012):
    """Rings of vertices within `window` of the joint along the bone: clusters of projections."""
    xs = sorted(x for x in projections if abs(x) <= window)
    if not xs:
        return 0
    return 1 + sum(1 for a, b in zip(xs, xs[1:]) if b - a > gap)


# --- 3. Proportions ------------------------------------------------------------------------

def proportions(frames, scale):
    rows = {"upper arm": [], "forearm": [], "hand (wrist to knuckles)": [], "thigh": [], "shin": [],
            "shoulder width": [], "hip width": [], "hips to neck": []}
    for f in frames[::10]:
        j = _vectors(f)
        for s in SIDES:
            rows["upper arm"].append((j["elbow_" + s] - j["shoulder_" + s]).length)
            rows["forearm"].append((j["wrist_" + s] - j["elbow_" + s]).length)
            rows["hand (wrist to knuckles)"].append((j["hand_" + s] - j["wrist_" + s]).length)
            rows["thigh"].append((j["knee_" + s] - j["hip_" + s]).length)
            rows["shin"].append((j["ankle_" + s] - j["knee_" + s]).length)
        rows["shoulder width"].append((j["shoulder_L"] - j["shoulder_R"]).length)
        rows["hip width"].append((j["hip_L"] - j["hip_R"]).length)
        rows["hips to neck"].append((j["neck"] - (j["hip_L"] + j["hip_R"]) / 2).length)
    return {k: 100 * scale * pct(v, 0.5) for k, v in rows.items()}


def rig_proportions(body):
    seg = body.rest_seg
    length = lambda n: (seg[n][1] - seg[n][0]).length * 100
    return {"upper arm": length("UpperArm_R"), "forearm": length("Forearm_R"),
            "hand (wrist to knuckles)": length("Hand_R"), "thigh": length("Thigh_R"), "shin": length("Shin_R"),
            "shoulder width": (seg["UpperArm_L"][0] - seg["UpperArm_R"][0]).length * 100,
            "hip width": (seg["Thigh_L"][0] - seg["Thigh_R"][0]).length * 100,
            "hips to neck": (seg["Neck"][0] - (seg["Thigh_L"][0] + seg["Thigh_R"][0]) / 2).length * 100}


# --- Review overlay reference ---------------------------------------------------------------

def overlay_reference(body, retarget, name, duration, joints_file, options):
    data = json.loads((HERE / joints_file).read_text())
    clip = retarget.MocapClip(data, body.rig, **options)
    scale = rig_leg(body) / leg_length(data["frames"])
    samples = [_vectors(f) for f in data["frames"]]
    medians = {}
    for s in SIDES:
        pos = [shoulder_in_thorax(j, s) for j in samples]
        medians[s] = Vector(tuple(pct([p[i] for p in pos], 0.5) for i in range(3)))
    floors = {s: pct([j["heel_" + s].z for j in samples], 0.05) for s in SIDES}
    toe_floors = {s: pct([j["toe_" + s].z for j in samples], 0.05) for s in SIDES}
    twist_mean = {}
    for s in SIDES:
        tw = [t for t in (forearm_twist(j, s) for j in samples) if t is not None]
        twist_mean[s] = math.degrees(math.atan2(sum(math.sin(math.radians(a)) for a in tw),
                                                sum(math.cos(math.radians(a)) for a in tw))) if tw else 0.0
    count = round(duration * 60)
    frames = []
    for k in range(count + 1):
        j, _world, _pose, loc = clip.solve_frame(clip.capture_frame(k / count))
        hip_mid = (j["hip_L"] + j["hip_R"]) / 2
        j["hip_mid"] = hip_mid
        j["head"] = (j["head_front"] + j["head_back"]) / 2
        anchor = loc + body.rest_seg["Hips"][0]
        points = {}
        for key in {a for line in OVERLAY_LINES for a in line}:
            p = anchor + (j[key] - hip_mid) * scale
            points[key] = [round(p.x, 4), round(p.z, 4), round(-p.y, 4)]  # Blender Z-up -> Godot Y-up
        gaps = {}
        for s in SIDES:
            gaps["girdle_" + s] = round(100 * scale * (shoulder_in_thorax(j, s) - medians[s]).length, 1)
            t = forearm_twist(j, s)
            gaps["twist_" + s] = None if t is None else round(_wrap(t - twist_mean[s]), 0)
            # Heel lift only counts while the toe is still on the floor (rolling onto the ball).
            planted = j["toe_" + s].z < toe_floors[s] + 0.02
            gaps["heel_" + s] = round(100 * scale * max(0.0, j["heel_" + s].z - floors[s]), 1) if planted else None
        gaps["spine_twist"] = round(spine_twist(j), 0)
        frames.append({"joints": points, "gaps": gaps})
    out = {"clip": name, "source": data.get("source", ""), "attribution": data.get("attribution", ""),
           "fps": 60, "scale": round(scale, 4), "lines": [list(l) for l in OVERLAY_LINES],
           "rig_bones": OVERLAY_BONES, "frames": frames}
    folder = REPO / "game/render/mocap_reference"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / (name + ".json")).write_text(json.dumps(out, separators=(",", ":")) + "\n")
    return len(frames)


def rig_leg(body):
    seg = body.rest_seg
    return (seg["Thigh_R"][1] - seg["Thigh_R"][0]).length + (seg["Shin_R"][1] - seg["Shin_R"][0]).length


# --- Report ---------------------------------------------------------------------------------

def _worst(results, key, largest=True):
    pick = max if largest else min
    name = pick(results, key=lambda n: results[n][key])
    return results[name][key], name


def write_report(motion_rows, mesh_rows, worst_frames, props, rig_props, scale, seconds, skipped):
    lines = ["# Model body gap: measurements (T-045)", "",
             "Generated by `art/characters/shinobi/mocap/body_gap.py`. Do not edit by hand; read",
             "[model-body-gap.md](model-body-gap.md) for what the numbers mean and what to build.", "",
             f"- Captures: {len(motion_rows)} ACCAD martial arts takes ({seconds:.0f} s of motion). "
             "Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0.",
             f"- Lengths are scaled to the Shinobi: the performer's leg is scaled to the rig's leg (x{scale:.2f}).",
             "- Each take gives one number (its 95th percentile or its maximum, as named). The columns are",
             "  the typical take (median of takes), a busy take (90th percentile of takes) and the most",
             "  extreme take. The extreme column can include marker glitches in the long forms.",
             f"- Skipped (a marker is missing for the whole take): {', '.join(skipped) if skipped else 'none'}.", "",
             "## 1. Motion the skeleton has no bone for", "",
             "| Measure | Typical take | Busy take | Extreme take |", "|---|---|---|---|"]

    def row(label, key, unit, fmt="{:.1f}"):
        values = [motion_rows[c][key] for c in motion_rows]
        best, name = _worst(motion_rows, key)
        lines.append(f"| {label} | {fmt.format(pct(values, 0.5))} {unit} | {fmt.format(pct(values, 0.9))} {unit} | "
                     f"{fmt.format(best)} {unit} ({name}) |")

    for s, side in (("L", "rig left"), ("R", "rig right")):
        row(f"Shoulder girdle travel against the ribcage, {side} (95th pct.)", "girdle_travel_" + s, "cm")
        row(f"Shoulder shrug range, {side}", "girdle_lift_" + s, "cm")
        row(f"Shoulder forward/back range, {side}", "girdle_reach_" + s, "cm")
        row(f"Forearm twist range, {side}", "forearm_twist_" + s, "°", "{:.0f}")
        row(f"Time a planted foot is up on its ball, {side}", "on_ball_share_" + s, "%", "{:.0f}")
        row(f"Heel lift while on the ball, {side}", "heel_lift_" + s, "cm")
        row(f"Foot roll angle on the ball, {side}", "ball_pivot_" + s, "°", "{:.0f}")
    lines += ["", "## 2. Joint ranges the mesh has to survive (each take's maximum)", "",
              "| Joint | Typical take | Busy take | Extreme take |", "|---|---|---|---|"]
    for s, side in (("L", "rig left"), ("R", "rig right")):
        row(f"Elbow bend, {side}", "elbow_bend_" + s, "°", "{:.0f}")
        row(f"Wrist bend, {side}", "wrist_bend_" + s, "°", "{:.0f}")
        row(f"Arm raise from hanging, {side}", "arm_raise_" + s, "°", "{:.0f}")
        row(f"Knee bend, {side}", "knee_bend_" + s, "°", "{:.0f}")
        row(f"Leg raise from standing, {side}", "leg_raise_" + s, "°", "{:.0f}")
    row("Hips-to-ribcage twist", "spine_twist", "°", "{:.0f}")
    row("Trunk lean from upright", "trunk_lean", "°", "{:.0f}")

    lines += ["", "## 3. The mesh at those poses", "",
              "Every capture is retargeted onto the rig (as `mocap_light_1` is) and the skinned mesh is evaluated",
              "at 20 Hz.",
              "",
              "- *Blend vertices*: vertices within 12 cm of the joint that share weight between the two bones.",
              "  0 means a hard seam, where two rigid parts meet.",
              "- *Loops*: rings of vertices within 8 cm of the joint along the bone.",
              "- *Closest to the bones*: how close the skin near the joint gets to the two bones, as a share",
              "  of its rest distance (5th percentile of vertices). Under about 70 % the joint visibly pinches,",
              "  or a part sinks into its neighbour. The typical take is the median of each take's worst frame.",
              "- *Seam slide* (hard seams only): how far the rigid part just past the joint moves against the",
              "  part above it, so how far the seam opens or overlaps.",
              "",
              "| Joint | Blend vertices | Loops | Closest to the bones, typical take | Worst take | Bend there | Seam slide, busy take |",
              "|---|---|---|---|---|---|---|"]
    for jt in BODY.joints:
        n = jt["name"]
        thins = [mesh_rows[c][n]["thin"] for c in mesh_rows]
        thin, where = min(((mesh_rows[c][n]["thin"], c) for c in mesh_rows), key=lambda x: x[0])
        slide = pct([mesh_rows[c][n]["slide"] for c in mesh_rows], 0.9)
        slide_text = f"{slide:.1f} cm" if jt["blend"] == 0 else "— (blended)"
        frame = worst_frames[(where, n)]
        lines.append(f"| {n} | {jt['blend']} | {jt['loops']} | {100 * pct(thins, 0.5):.0f} % | {100 * thin:.0f} % "
                     f"({where}, frame {frame['frame']}) | {frame['bend']:.0f}° | {slide_text} |")
    lines += ["", "| Clipping (each take's worst frame) | Typical take | Busy take | Takes over 3 cm | Extreme take |",
              "|---|---|---|---|---|"]
    for label, key in (("Arm inside the torso", "arm_in_torso"), ("Boot below the floor", "boot_below_floor")):
        values = [mesh_rows[c][key] for c in mesh_rows]
        best, name = _worst(mesh_rows, key)
        share = 100 * sum(1 for v in values if v > 3.0) / max(1, len(values))
        lines.append(f"| {label} | {pct(values, 0.5):.1f} cm | {pct(values, 0.9):.1f} cm | {share:.0f} % | "
                     f"{best:.1f} cm ({name}) |")
    lines += ["", "## 4. Proportions", "", "| Segment | Performer, scaled | Shinobi rig | Rig vs performer |",
              "|---|---|---|---|"]
    for k, v in props.items():
        lines.append(f"| {k} | {v:.1f} cm | {rig_props[k]:.1f} cm | {100 * (rig_props[k] / v - 1):+.0f} % |")
    out = REPO / "docs/tech/model-body-gap-measurements.md"
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return out


# --- Main -----------------------------------------------------------------------------------

def main(poses):
    global BODY
    started = time.time()
    rig_module = _load("rig_and_animate", SHINOBI / "rig_and_animate.py")
    retarget = _load("retarget", HERE / "retarget.py")
    extract = _load("extract_joints", HERE / "extract_joints.py")
    BODY = body = Body(rig_module)
    for row in rig_module.MOCAP_CLIPS:
        name, duration, joints_file = row[:3]
        n = overlay_reference(body, retarget, name, duration, joints_file, row[3] if len(row) > 3 else {})
        print(f"T-045: overlay {name}: {n} frames")
    files = sorted(p for g in GROUPS for p in (poses / g).glob("*.c3d") if "cal" not in p.stem.lower())
    motion_rows, mesh_rows, worst_frames, props_all, skipped, seconds, scales = {}, {}, {}, [], [], 0.0, []
    for path in files:
        label = f"{path.parent.name.removeprefix('Male2MartialArts').removesuffix('_c3d')}/{path.stem}"
        try:
            clip = extract.read_c3d(str(path))
            frames = extract.joints(clip)
        except (KeyError, StopIteration, ValueError) as error:
            skipped.append(f"{label} ({error})")
            continue
        seconds += len(frames) / clip["rate"]
        scale = rig_leg(body) / leg_length(frames)
        scales.append(scale)
        motion_rows[label] = motion(frames, scale)
        props_all.append(proportions(frames, scale))
        mocap = retarget.MocapClip({"frames": frames, "rate": clip["rate"]}, body.rig, retime=False)
        worst = {}
        for f in range(0, len(frames), MESH_STEP):
            _j, _world, pose_q, loc = mocap.solve_frame(f)
            result = body.measure(*body.pose(pose_q, loc))
            for key, value in result.items():
                if isinstance(value, dict):
                    if key not in worst or value["thin"] < worst[key]["thin"]:
                        worst[key] = dict(value, frame=f)
                    worst[key]["slide"] = max(worst[key]["slide"], value["slide"])
                else:
                    worst[key] = max(worst.get(key, 0.0), value)
        mesh_rows[label] = worst
        for key, value in worst.items():
            if isinstance(value, dict):
                worst_frames[(label, key)] = value
        print(f"T-045: {label}: {len(frames)} frames, {time.time() - started:.0f} s")
    props = {k: pct([p[k] for p in props_all], 0.5) for k in props_all[0]}
    rig_props = rig_proportions(body)
    report = write_report(motion_rows, mesh_rows, worst_frames, props, rig_props,
                          pct(scales, 0.5), seconds, skipped)
    (HERE / "body_gap.json").write_text(json.dumps(
        {"attribution": "Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0",
         "captures": len(motion_rows), "seconds": round(seconds, 1), "skipped": skipped,
         "motion": motion_rows, "mesh": mesh_rows, "proportions": {"performer": props, "rig": rig_props},
         "joints": {jt["name"]: {"blend_vertices": jt["blend"], "loops": jt["loops"]} for jt in body.joints}},
        indent=1, default=lambda v: round(v, 3)) + "\n")
    print(f"T-045: {len(motion_rows)} captures, {seconds:.0f} s of motion -> {report} ({time.time() - started:.0f} s)")


BODY = None

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(Path(args[0]) if args else REPO / "poses")
