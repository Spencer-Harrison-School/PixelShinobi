"""Build the T-018 humanoid rig and in-place placeholder animation set.

Run from any directory with Blender 5.x:
  blender --background --factory-startup --python art/characters/shinobi/rig_and_animate.py

The clean source retains named part groups until deterministic skinning is complete.
No automatic heat weights, hand-edited blend file, external packages, or random values.
"""
from pathlib import Path
import importlib.util
import json
import sys
from math import cos, pi, radians, sin

import bpy
from mathutils import Euler, Vector

HERE = Path(__file__).resolve().parent
FPS = 60
OUTPUT = HERE.parents[2] / "game/actors/player/model/shinobi_mage.glb"
EXPECTED_SLOTS = {
    "Cloak", "Trim", "Scarf", "ScarfShadeA", "ScarfShadeB", "ScarfShadeC",
    "Trousers", "Hood", "Wraps", "Leather", "Ink", "Eyes",
}
sys.dont_write_bytecode = True


def smooth(value):
    t = max(0.0, min(1.0, value))
    return t * t * (3.0 - 2.0 * t)


def blend(lower, upper, amount):
    return {lower: 1.0 - amount, upper: amount}


def _load_mocap_module():
    spec = importlib.util.spec_from_file_location("retarget", HERE / "mocap" / "retarget.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


# Clips solved from motion capture (T-041): (clip name, duration s, joints file from
# mocap/extract_joints.py). The capture gives the body mechanics; retarget.py retimes it to
# anime beats. Source: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0.
MOCAP_CLIPS = [
    ("mocap_light_1", 0.75, "roundhouse_right.json"),
    # Review-only (T-045): a rear-hand cross at the performer's own pace, to judge the arms and
    # shoulders against the capture. Not in any style. Options go to retarget.MocapClip.
    ("mocap_cross_r", 1.25, "cross_right.json", {"retime": False, "span": (48, 198)}),
]


def mocap_clips(rig):
    module = _load_mocap_module()
    clips = []
    for name, duration, joints_file, *options in MOCAP_CLIPS:
        path = HERE / "mocap" / joints_file
        if path.exists():
            sampler, _clip = module.mocap_sampler(path, rig, **(options[0] if options else {}))
            clips.append((name, duration, False, sampler))
    return clips


def clean_mesh():
    spec = importlib.util.spec_from_file_location("clean_export", HERE / "clean_export.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.main(export=False, preserve_parts=True)


def create_armature():
    data = bpy.data.armatures.new("ShinobiSkeleton")
    rig = bpy.data.objects.new("ShinobiRig", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        item = data.edit_bones.new(name)
        item.head, item.tail = head, tail
        if parent:
            item.parent = data.edit_bones[parent]
        return item

    # The source's asymmetrical stance is retained. Blender is Z-up, front is -Y.
    cx = 0.0725
    bone("Root", (cx, 0, 0), (cx, 0, 0.2))
    bone("Hips", (cx, 0, 0.94), (cx, 0, 1.08), "Root")
    bone("Spine", (cx, 0, 1.08), (cx, 0, 1.25), "Hips")
    bone("Chest", (cx, 0, 1.25), (cx, 0, 1.43), "Spine")
    bone("Neck", (cx, 0, 1.43), (cx, -0.025, 1.52), "Chest")
    bone("Head", (cx, -0.025, 1.52), (cx, -0.025, 1.76), "Neck")
    for side, ankle_x, ankle_y, hand_x in [
        ("L", -0.065, 0.087, -0.20), ("R", 0.210, -0.093, 0.345)
    ]:
        sign = -1 if side == "L" else 1
        shoulder = (cx + sign * 0.145, 0, 1.32)
        elbow = (hand_x, -0.015, 1.05)
        wrist = (hand_x, -0.04, 0.815)
        bone("UpperArm_" + side, shoulder, elbow, "Chest")
        bone("Forearm_" + side, elbow, wrist, "UpperArm_" + side)
        bone("Hand_" + side, wrist, (hand_x, -0.05, 0.73), "Forearm_" + side)
        hip = (cx + sign * 0.105, ankle_y * 0.5, 0.95)
        knee = (ankle_x, ankle_y, 0.46)
        ankle = (ankle_x, ankle_y, 0.13)
        bone("Thigh_" + side, hip, knee, "Hips")
        bone("Shin_" + side, knee, ankle, "Thigh_" + side)
        bone("Foot_" + side, ankle, (ankle_x, ankle_y - 0.17, 0.06), "Shin_" + side)
    bone("PonchoFront", (cx, -0.04, 1.43), (cx, -0.16, 0.9), "Chest")
    bone("PonchoBack", (cx, 0.04, 1.43), (cx, 0.16, 0.9), "Chest")
    chains = {
        "ScarfLong": [(0.03, -0.14, 1.49), (0.015, -0.22, 1.17),
                      (-0.03, -0.24, 0.9), (-0.06, -0.24, 0.64)],
        "ScarfSecond": [(0.08, -0.16, 1.49), (0.1, -0.23, 1.16),
                        (0.11, -0.24, 0.89), (0.09, -0.24, 0.65)],
        "ScarfWind": [(0.0, 0.04, 1.48), (-0.18, 0.1, 1.35),
                      (-0.34, 0.15, 1.06), (-0.44, 0.18, 0.84)],
    }
    for name, points in chains.items():
        for i in range(3):
            bone(f"{name}{i + 1}", points[i], points[i + 1],
                 "Neck" if i == 0 else f"{name}{i}")
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, chains


def scarf_weights(point, name, points):
    lengths = [(Vector(b) - Vector(a)).length for a, b in zip(points, points[1:])]
    best = (float("inf"), 0.0)
    elapsed = 0.0
    for a, b, length in zip(points, points[1:], lengths):
        start, end = Vector(a), Vector(b)
        direction = end - start
        t = max(0.0, min(1.0, (point - start).dot(direction) / direction.length_squared))
        distance = (point - start - t * direction).length_squared
        if distance < best[0]:
            best = distance, elapsed + t * length
        elapsed += length
    # Blend through joints rather than introducing hard hinges in the cloth ribbons.
    progress = best[1]
    if progress < 0.08:
        return blend("Neck", name + "1", smooth(progress / 0.08))
    boundary = lengths[0]
    for i in range(2):
        if progress < boundary + 0.06:
            return blend(f"{name}{i + 1}", f"{name}{i + 2}",
                         smooth((progress - boundary + 0.06) / 0.12))
        boundary += lengths[i + 1]
    return {name + "3": 1.0}


def _segment_distance(point, head, tail):
    direction = tail - head
    t = max(0.0, min(1.0, (point - head).dot(direction) / direction.length_squared))
    return (point - head - direction * t).length


# The poncho is a cone that rests on the arms. Skinned only to the chest it stays put while
# the arms rise, so every guard and strike pushed them through it (T-038). The cloth around
# each arm now rides on that arm, fading out with distance, so a raised arm lifts the poncho
# like real fabric draped over it. The middle of the front and back stays on the chest and
# the hinged panels.
MANTLE_ARM_NEAR = 0.14
MANTLE_ARM_FAR = 0.27
MANTLE_ARM_MAX = 0.92
MANTLE_COLLAR_Z = 1.44


def mantle_weights(point, rig, base):
    bones = rig.data.bones
    best = None
    for side in ("L", "R"):
        upper, fore = bones["UpperArm_" + side], bones["Forearm_" + side]
        d_upper = _segment_distance(point, upper.head_local, upper.tail_local)
        d_fore = _segment_distance(point, fore.head_local, fore.tail_local)
        near = min(d_upper, d_fore)
        if best is None or near < best[0]:
            best = near, side, d_upper, d_fore
    _, side, d_upper, d_fore = best
    # The collar stays on the chest, so a raised arm can't tear the poncho away from the neck.
    collar = smooth((MANTLE_COLLAR_Z - point.z) / 0.1)
    arm = collar * MANTLE_ARM_MAX * (1.0 - smooth((min(d_upper, d_fore) - MANTLE_ARM_NEAR)
                                                  / (MANTLE_ARM_FAR - MANTLE_ARM_NEAR)))
    if arm <= 0.0:
        return base
    # Cloth goes with whichever arm segment it lies on, blending only across the elbow. An even
    # split would leave the hem halfway between them, and the forearm would come through it.
    fore = smooth(0.5 + (d_upper - d_fore) / 0.08)
    weights = {bone: w * (1.0 - arm) for bone, w in base.items()}
    weights["UpperArm_" + side] = arm * (1.0 - fore)
    weights["Forearm_" + side] = arm * fore
    return weights


def skin(body, rig, chains):
    part_names = {group.index: group.name.removeprefix("part:") for group in body.vertex_groups}
    membership = {
        v.index: next(part_names[g.group] for g in v.groups if g.group in part_names)
        for v in body.data.vertices
    }
    body.vertex_groups.clear()
    for bone in rig.data.bones:
        body.vertex_groups.new(name=bone.name)
    for vertex in body.data.vertices:
        name = membership[vertex.index]
        z = vertex.co.z
        if name.startswith(("L ", "R ")):
            side, part = name[0], name[2:]
            if part == "sleeve":
                weights = blend("Forearm_" + side, "UpperArm_" + side,
                                smooth((z - 0.96) / 0.18))
            elif part == "glove cuff":
                weights = blend("Hand_" + side, "Forearm_" + side,
                                smooth((z - 0.79) / 0.06))
            elif part == "mitten":
                weights = {"Hand_" + side: 1.0}
            elif part == "pleated trousers":
                if z > 0.86:
                    weights = blend("Thigh_" + side, "Hips", smooth((z - 0.86) / 0.15))
                else:
                    weights = blend("Shin_" + side, "Thigh_" + side,
                                    smooth((z - 0.36) / 0.2))
            elif part in {"split-toe boot", "sole"}:
                weights = {"Foot_" + side: 1.0}
            else:
                weights = blend("Foot_" + side, "Shin_" + side,
                                smooth((z - 0.12) / 0.12))
        elif name in {"long scarf blade", "second scarf end", "windward scarf"}:
            chain = {"long scarf blade": "ScarfLong", "second scarf end": "ScarfSecond",
                     "windward scarf": "ScarfWind"}[name]
            weights = scarf_weights(vertex.co, chain, chains[chain])
        elif name.startswith(("hood", "shadowed face", "lantern eye")):
            weights = {"Head": 1.0}
        elif name.startswith("wrapped cowl"):
            weights = {"Neck": 1.0}
        elif name.startswith("shoulder wrap"):
            weights = {"Chest": 1.0}
        elif name in {"draped mantle", "woven hem", "border field", "border top piping"} or name.startswith("hem embroidery"):
            panel = "PonchoFront" if vertex.co.y < 0 else "PonchoBack"
            weights = mantle_weights(vertex.co, rig, blend("Chest", panel, 0.8 * smooth((1.43 - z) / 0.55)))
        elif name == "woven obi":
            weights = {"Hips": 1.0}
        else:
            weights = blend("Spine", "Chest", smooth((z - 1.12) / 0.2))
        for bone_name, weight in weights.items():
            if weight > 0.00001:
                body.vertex_groups[bone_name].add([vertex.index], weight, "REPLACE")
    body.parent = rig
    modifier = body.modifiers.new("ShinobiSkin", "ARMATURE")
    modifier.object = rig
    for vertex in body.data.vertices:
        assert abs(sum(g.weight for g in vertex.groups) - 1.0) < 0.0001
        assert len(vertex.groups) <= 4


def add_secondary(pose, phase, energy=1.0):
    for i in range(1, 4):
        pose[f"ScarfLong{i}"] = (sin(phase - i * 0.65) * 6 * energy, 0, sin(phase - i * 0.5) * 4 * energy)
        pose[f"ScarfSecond{i}"] = (sin(phase - i * 0.65 + 0.8) * 5 * energy, 0, 0)
        pose[f"ScarfWind{i}"] = (sin(phase - i * 0.6) * 4 * energy, sin(phase - i * 0.8) * 5 * energy, 0)
    pose["PonchoFront"] = (-4 * energy + sin(phase) * 3 * energy, 0, 0)
    pose["PonchoBack"] = (4 * energy + sin(phase + 0.7) * 3 * energy, 0, 0)


def idle(t):
    phase = t * 2 * pi
    pose = {"Chest": (sin(phase) * 1.5, 0, 0), "Head": (0, sin(phase) * 1.0, 0),
            "Forearm_L": (-10, 0, -5), "Forearm_R": (-10, 0, 5)}
    add_secondary(pose, phase, 0.35)
    return pose, (0, 0, 0.006 * (1 - cos(phase)))


def run(t):
    phase = t * 2 * pi
    stride = sin(phase)
    pose = {"Chest": (9, 0, 5 * stride), "Head": (-5, 0, 0)}
    for side, sign in [("L", 1), ("R", -1)]:
        swing = stride * sign
        pose["Thigh_" + side] = (-36 * swing, 0, 0)
        pose["Shin_" + side] = (max(0, -swing) * 55, 0, 0)
        pose["Foot_" + side] = (-10 * swing, 0, 0)
        pose["UpperArm_" + side] = (28 * swing - 10, 0, sign * 5)
        pose["Forearm_" + side] = (-42, 0, 0)
    add_secondary(pose, phase, 1.1)
    return pose, (0, 0, 0.035 * (1 - cos(phase * 2)))


def weave(t, twin=False):
    phase = t * 2 * pi
    pose = {"Chest": (5, 0, 0), "Head": (6, 0, 0)}
    for side, sign in [("L", 1), ("R", -1)]:
        pose["UpperArm_" + side] = (-40, sign * 18, sign * 24)
        pose["Forearm_" + side] = (-78 + sin(phase * 2 + sign) * 9, 0, -sign * 20)
        pose["Hand_" + side] = (sin(phase * 2) * 12, sign * (10 if twin else 5), 0)
    if twin:
        pose["Thigh_L"], pose["Thigh_R"] = (-12, -10, 0), (-12, 10, 0)
        pose["Shin_L"], pose["Shin_R"] = (20, 0, 0), (20, 0, 0)
    add_secondary(pose, phase, 0.6)
    return pose, (0, 0, -0.035 if twin else 0)


def _lerp_vec3(a, b, alpha):
    return (
        a[0] + (b[0] - a[0]) * alpha,
        a[1] + (b[1] - a[1]) * alpha,
        a[2] + (b[2] - a[2]) * alpha,
    )


def _lerp_pose(pose_a, pose_b, alpha):
    out = {}
    keys = set(pose_a.keys()) | set(pose_b.keys())
    for k in keys:
        va = pose_a.get(k, (0.0, 0.0, 0.0))
        vb = pose_b.get(k, (0.0, 0.0, 0.0))
        out[k] = _lerp_vec3(va, vb, alpha)
    return out


def charged_heavy_mae_geri(t):
    """Sakuga-timed explosive Mae Geri front kick for charged_heavy.

    Choreography beats:
      0.00-0.12 : Low, grounded combat stance with natural breathing
      0.12-0.34 : Deep coiled anticipation compression (lowering center of gravity)
      0.34-0.45 : Rapid high knee-chamber on grounded supporting leg
      0.45-0.50 : Explosive 2-frame linear extension (minimal in-betweens)
      0.50-0.59 : Peak impact hold (readable silhouette + delayed scarf/poncho whip)
      0.59-0.67 : Crisp martial-arts re-chamber retraction
      0.67-0.78 : Heavy foot plant & momentum-absorbing knee flex
      0.78-1.00 : Smooth settle back into combat stance
    """
    stance = {
        "Hips": (6.0, 0.0, -8.0),
        "Spine": (4.0, 0.0, 3.0),
        "Chest": (6.0, 0.0, 6.0),
        "Neck": (-4.0, 0.0, 0.0),
        "Head": (-6.0, 0.0, 2.0),
        "UpperArm_L": (-36.0, 6.0, -14.0),
        "Forearm_L": (-82.0, 0.0, 12.0),
        "Hand_L": (-8.0, 0.0, 0.0),
        "UpperArm_R": (-30.0, -6.0, 16.0),
        "Forearm_R": (-88.0, 0.0, -12.0),
        "Hand_R": (-8.0, 0.0, 0.0),
        "Thigh_L": (-18.0, -4.0, -4.0),
        "Shin_L": (34.0, 0.0, 0.0),
        "Foot_L": (-14.0, 0.0, 0.0),
        "Thigh_R": (-14.0, 4.0, 4.0),
        "Shin_R": (28.0, 0.0, 0.0),
        "Foot_R": (-12.0, 0.0, 0.0),
    }
    compress = {
        "Hips": (16.0, -3.0, -18.0),
        "Spine": (10.0, 0.0, -4.0),
        "Chest": (14.0, 2.0, 8.0),
        "Neck": (-10.0, 0.0, 4.0),
        "Head": (-16.0, 0.0, 10.0),
        "UpperArm_L": (-48.0, 10.0, -18.0),
        "Forearm_L": (-96.0, 0.0, 18.0),
        "Hand_L": (-12.0, 0.0, 0.0),
        "UpperArm_R": (-14.0, -12.0, 24.0),
        "Forearm_R": (-102.0, 0.0, -16.0),
        "Hand_R": (-10.0, 0.0, 0.0),
        "Thigh_L": (-36.0, -5.0, -6.0),
        "Shin_L": (68.0, 0.0, 0.0),
        "Foot_L": (-28.0, 0.0, 0.0),
        "Thigh_R": (-28.0, 5.0, 8.0),
        "Shin_R": (58.0, 0.0, 0.0),
        "Foot_R": (-24.0, 0.0, 0.0),
    }
    chamber = {
        "Hips": (-4.0, -6.0, 4.0),
        "Spine": (2.0, -3.0, -2.0),
        "Chest": (4.0, -2.0, -4.0),
        "Neck": (-2.0, 2.0, 2.0),
        "Head": (-2.0, 4.0, 0.0),
        "UpperArm_L": (-54.0, 14.0, -22.0),
        "Forearm_L": (-104.0, 0.0, 22.0),
        "Hand_L": (-14.0, 0.0, 0.0),
        "UpperArm_R": (-26.0, -10.0, 26.0),
        "Forearm_R": (-108.0, 0.0, -18.0),
        "Hand_R": (-14.0, 0.0, 0.0),
        "Thigh_L": (-14.0, -3.0, -6.0),
        "Shin_L": (24.0, 0.0, 0.0),
        "Foot_L": (-10.0, 0.0, 0.0),
        "Thigh_R": (-112.0, 2.0, 4.0),
        "Shin_R": (118.0, 0.0, 0.0),
        "Foot_R": (-22.0, 0.0, 0.0),
    }
    impact = {
        "Hips": (-14.0, -7.0, 24.0),
        "Spine": (-10.0, -4.0, -6.0),
        "Chest": (-16.0, -3.0, -14.0),
        "Neck": (8.0, 3.0, -4.0),
        "Head": (18.0, 4.0, -4.0),
        "UpperArm_L": (-48.0, 14.0, -20.0),
        "Forearm_L": (-102.0, 0.0, 22.0),
        "Hand_L": (-12.0, 0.0, 0.0),
        "UpperArm_R": (36.0, -10.0, 28.0),
        "Forearm_R": (-30.0, 0.0, -10.0),
        "Hand_R": (10.0, 0.0, 0.0),
        "Thigh_L": (-10.0, -4.0, -10.0),
        "Shin_L": (18.0, 0.0, 0.0),
        "Foot_L": (-8.0, 0.0, 0.0),
        "Thigh_R": (-102.0, 2.0, -6.0),
        "Shin_R": (2.0, 0.0, 0.0),
        "Foot_R": (-28.0, 0.0, 0.0),
    }
    rechamber = {
        "Hips": (-6.0, -5.0, 10.0),
        "Spine": (-2.0, -2.0, -4.0),
        "Chest": (2.0, -2.0, -6.0),
        "Neck": (0.0, 2.0, 0.0),
        "Head": (2.0, 2.0, -2.0),
        "UpperArm_L": (-46.0, 10.0, -18.0),
        "Forearm_L": (-96.0, 0.0, 16.0),
        "Hand_L": (-10.0, 0.0, 0.0),
        "UpperArm_R": (8.0, -8.0, 22.0),
        "Forearm_R": (-68.0, 0.0, -14.0),
        "Hand_R": (-4.0, 0.0, 0.0),
        "Thigh_L": (-14.0, -3.0, -6.0),
        "Shin_L": (26.0, 0.0, 0.0),
        "Foot_L": (-12.0, 0.0, 0.0),
        "Thigh_R": (-86.0, 2.0, 2.0),
        "Shin_R": (102.0, 0.0, 0.0),
        "Foot_R": (-18.0, 0.0, 0.0),
    }
    plant_absorb = {
        "Hips": (12.0, 0.0, -4.0),
        "Spine": (7.0, 0.0, 2.0),
        "Chest": (11.0, 0.0, 4.0),
        "Neck": (-6.0, 0.0, 0.0),
        "Head": (-10.0, 0.0, 0.0),
        "UpperArm_L": (-34.0, 6.0, -16.0),
        "Forearm_L": (-80.0, 0.0, 12.0),
        "Hand_L": (-8.0, 0.0, 0.0),
        "UpperArm_R": (-22.0, -6.0, 20.0),
        "Forearm_R": (-84.0, 0.0, -12.0),
        "Hand_R": (-8.0, 0.0, 0.0),
        "Thigh_L": (-24.0, -4.0, -4.0),
        "Shin_L": (46.0, 0.0, 0.0),
        "Foot_L": (-20.0, 0.0, 0.0),
        "Thigh_R": (-26.0, 4.0, 4.0),
        "Shin_R": (48.0, 0.0, 0.0),
        "Foot_R": (-20.0, 0.0, 0.0),
    }

    if t < 0.12:
        u = t / 0.12
        pose = dict(stance)
        breath = sin(u * pi) * 1.6
        pose["Chest"] = (stance["Chest"][0] + breath, 0.0, stance["Chest"][2])
        loc = (0.0, 0.0, -0.048 - 0.006 * sin(u * pi))
    elif t < 0.34:
        u = (t - 0.12) / 0.22
        # Deliberate ease-out into a taut coiled anticipation hold.
        ease = 1.0 - (1.0 - min(1.0, u * 1.15)) ** 3
        pose = _lerp_pose(stance, compress, ease)
        loc = (0.0, 0.018 * ease, -0.048 - 0.098 * ease)
    elif t < 0.45:
        u = (t - 0.34) / 0.11
        ease = smooth(u)
        pose = _lerp_pose(compress, chamber, ease)
        loc = (-0.015 * ease, 0.018 * (1.0 - ease), -0.146 + 0.124 * ease)
    elif t < 0.50:
        # Explosive 2-frame sakuga snap from tight knee-chamber to full linear extension.
        u = (t - 0.45) / 0.05
        snap = pow(max(0.0, min(1.0, u)), 0.38)
        pose = _lerp_pose(chamber, impact, snap)
        loc = (-0.015 - 0.010 * snap, -0.032 * snap, -0.022 + 0.008 * snap)
    elif t < 0.59:
        # Peak impact freeze/hold with subtle physical force tremor.
        u = (t - 0.50) / 0.09
        pose = dict(impact)
        tremor = sin(u * pi * 3.0) * (1.0 - u) * 1.4
        pose["Thigh_R"] = (impact["Thigh_R"][0] - tremor, impact["Thigh_R"][1], impact["Thigh_R"][2])
        pose["Chest"] = (impact["Chest"][0] - tremor * 0.6, impact["Chest"][1], impact["Chest"][2])
        loc = (-0.025, -0.032 + 0.004 * u, -0.014)
    elif t < 0.67:
        # Rapid martial-arts re-chamber retraction.
        u = (t - 0.59) / 0.08
        ease = smooth(u)
        pose = _lerp_pose(impact, rechamber, ease)
        loc = (-0.025 + 0.012 * ease, -0.028 * (1.0 - ease), -0.014 - 0.012 * ease)
    elif t < 0.78:
        # Heavy foot plant & returning momentum absorption.
        u = (t - 0.67) / 0.11
        ease = smooth(u)
        pose = _lerp_pose(rechamber, plant_absorb, ease)
        loc = (-0.013 * (1.0 - ease), 0.012 * ease, -0.026 - 0.068 * ease)
    else:
        # Smooth recovery settle back to low combat stance.
        u = (t - 0.78) / 0.22
        ease = smooth(u)
        pose = _lerp_pose(plant_absorb, stance, ease)
        loc = (0.0, 0.012 * (1.0 - ease), -0.094 + 0.046 * ease)

    # Delayed overlapping cloth follow-through (scarf chains & poncho lag behind body impulse).
    impulse_whip = 0.0
    if 0.48 <= t <= 0.76:
        whip_u = (t - 0.48) / 0.28
        impulse_whip = sin(whip_u * pi) * (1.0 - whip_u * 0.35)
    plant_overshoot = 0.0
    if 0.70 <= t <= 0.96:
        po_u = (t - 0.70) / 0.26
        plant_overshoot = sin(po_u * pi) * (1.0 - po_u * 0.4)

    for i in range(1, 4):
        lag = i * 0.045
        t_lag = max(0.0, t - lag)
        wave = sin(t_lag * 4.0 * pi) * 4.0
        # Whip strongly backward (+X) on kick snap, then overshoot forward (-X) on foot plant.
        whip_x = (18.0 + i * 9.0) * impulse_whip - (10.0 + i * 4.0) * plant_overshoot
        whip_z = (10.0 + i * 5.0) * impulse_whip
        pose[f"ScarfLong{i}"] = (whip_x + wave, 0.0, whip_z)
        pose[f"ScarfSecond{i}"] = (whip_x * 0.9 - wave * 0.6, 0.0, whip_z * 0.8)
        pose[f"ScarfWind{i}"] = (whip_x * 0.65, (14.0 + i * 6.0) * impulse_whip + wave, 0.0)

    pose["PonchoFront"] = (-16.0 * impulse_whip + 10.0 * plant_overshoot - 4.0, 0.0, 0.0)
    pose["PonchoBack"] = (24.0 * impulse_whip - 8.0 * plant_overshoot + 4.0, 0.0, 0.0)
    return pose, loc


def mawashi_geri(side="R", chain_entry=False):
    """Refined sakuga Mawashi Geri (roundhouse kick) for light_1 (R) and light_2 (L).

    Uses clean grounded Root Z pivot so the supporting leg never suffers awkward counter-twist,
    compensates for the model's asymmetrical rest stance so Left and Right kicks match height
    and silhouette cleanly, and uses a smooth moving-hold at impact (zero jitter).
    """
    s = 1.0 if side == "R" else -1.0
    kick_leg = "R" if side == "R" else "L"
    plant_leg = "L" if side == "R" else "R"
    # Compensate slightly for the source mesh's slight rest asymmetry (L boot back, R boot forward).
    left_boost = 0.0 if side == "R" else -8.0

    def sample(t):
        stance = {
            "Root": (0.0, 0.0, (-8.0 if chain_entry else 0.0) * s),
            "Hips": (5.0, 0.0, -4.0 * s),
            "Spine": (3.0, 0.0, 2.0 * s),
            "Chest": (5.0, 0.0, 4.0 * s),
            "Neck": (-3.0, 0.0, 0.0),
            "Head": (-5.0, 0.0, 2.0 * s),
            "UpperArm_" + plant_leg: (-34.0, 6.0 * s, -14.0 * s),
            "Forearm_" + plant_leg: (-82.0, 0.0, 14.0 * s),
            "UpperArm_" + kick_leg: (-30.0, -6.0 * s, 16.0 * s),
            "Forearm_" + kick_leg: (-86.0, 0.0, -14.0 * s),
            "Thigh_" + plant_leg: (-16.0, -3.0 * s, 0.0),
            "Shin_" + plant_leg: (30.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-12.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-14.0, 3.0 * s, 0.0),
            "Shin_" + kick_leg: (26.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-10.0, 0.0, 0.0),
        }
        # Compact coiled anticipation: slight counter-rotation loads whip torque cleanly.
        compress = {
            "Root": (0.0, 0.0, 14.0 * s),
            "Hips": (12.0, 3.0 * s, 6.0 * s),
            "Spine": (7.0, 0.0, 4.0 * s),
            "Chest": (10.0, 0.0, 6.0 * s),
            "Neck": (-6.0, 0.0, -8.0 * s),
            "Head": (-10.0, 0.0, -14.0 * s),
            "UpperArm_" + plant_leg: (-44.0, 10.0 * s, -18.0 * s),
            "Forearm_" + plant_leg: (-96.0, 0.0, 18.0 * s),
            "UpperArm_" + kick_leg: (-22.0, -10.0 * s, 24.0 * s),
            "Forearm_" + kick_leg: (-98.0, 0.0, -18.0 * s),
            "Thigh_" + plant_leg: (-30.0, -3.0 * s, 0.0),
            "Shin_" + plant_leg: (58.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-24.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-24.0, 4.0 * s, 0.0),
            "Shin_" + kick_leg: (50.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-20.0, 0.0, 0.0),
        }
        # Clean sideways knee-chamber: Root pivots smoothly onto supporting leg; kicking knee snaps high & compact.
        chamber = {
            "Root": (0.0, 0.0, -48.0 * s),
            "Hips": (-4.0, -12.0 * s, -8.0 * s),
            "Spine": (-2.0, -4.0 * s, 8.0 * s),
            "Chest": (0.0, -6.0 * s, 14.0 * s),
            "Neck": (0.0, 6.0 * s, 14.0 * s),
            "Head": (2.0, 8.0 * s, 20.0 * s),
            "UpperArm_" + plant_leg: (-50.0, 12.0 * s, -20.0 * s),
            "Forearm_" + plant_leg: (-102.0, 0.0, 20.0 * s),
            "UpperArm_" + kick_leg: (-20.0, -12.0 * s, 28.0 * s),
            "Forearm_" + kick_leg: (-98.0, 0.0, -16.0 * s),
            "Thigh_" + plant_leg: (-10.0, 10.0 * s, 0.0),
            "Shin_" + plant_leg: (20.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-8.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-72.0 + left_boost, -44.0 * s, 10.0 * s),
            "Shin_" + kick_leg: (108.0, 0.0, 0.0),
            "Foot_" + kick_leg: (18.0, 0.0, 0.0),
        }
        # Peak Mawashi Geri impact: laser-straight sweeping roundhouse leg, torso counter-leant cleanly, eyes locked forward!
        impact_start_pose = {
            "Root": (0.0, 0.0, -72.0 * s),
            "Hips": (-8.0, -20.0 * s, -10.0 * s),
            "Spine": (-4.0, -8.0 * s, 12.0 * s),
            "Chest": (-6.0, -10.0 * s, 20.0 * s),
            "Neck": (3.0, 10.0 * s, 20.0 * s),
            "Head": (5.0, 14.0 * s, 28.0 * s),
            "UpperArm_" + plant_leg: (-46.0, 12.0 * s, -22.0 * s),
            "Forearm_" + plant_leg: (-100.0, 0.0, 22.0 * s),
            "UpperArm_" + kick_leg: (32.0, -14.0 * s, 32.0 * s),
            "Forearm_" + kick_leg: (-28.0, 0.0, -10.0 * s),
            "Thigh_" + plant_leg: (-8.0, 18.0 * s, 0.0),
            "Shin_" + plant_leg: (16.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-6.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-86.0 + left_boost, -42.0 * s, -8.0 * s),
            "Shin_" + kick_leg: (3.0, 0.0, 0.0),
            "Foot_" + kick_leg: (28.0, 0.0, 0.0),
        }
        # Moving-hold end pose: subtle 6-deg forward follow-through drift (clean sakuga weight, zero jitter!).
        impact_end_pose = dict(impact_start_pose)
        impact_end_pose["Root"] = (0.0, 0.0, -78.0 * s)
        impact_end_pose["Thigh_" + kick_leg] = (-90.0 + left_boost, -38.0 * s, -12.0 * s)

        # Clean controlled re-chamber retraction.
        rechamber = {
            "Root": (0.0, 0.0, -44.0 * s),
            "Hips": (-2.0, -8.0 * s, -4.0 * s),
            "Spine": (0.0, -4.0 * s, 6.0 * s),
            "Chest": (2.0, -4.0 * s, 10.0 * s),
            "Neck": (0.0, 4.0 * s, 10.0 * s),
            "Head": (2.0, 6.0 * s, 14.0 * s),
            "UpperArm_" + plant_leg: (-42.0, 8.0 * s, -18.0 * s),
            "Forearm_" + plant_leg: (-92.0, 0.0, 16.0 * s),
            "UpperArm_" + kick_leg: (6.0, -8.0 * s, 22.0 * s),
            "Forearm_" + kick_leg: (-68.0, 0.0, -14.0 * s),
            "Thigh_" + plant_leg: (-12.0, 8.0 * s, 0.0),
            "Shin_" + plant_leg: (24.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-10.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-58.0 + left_boost * 0.5, -36.0 * s, 2.0 * s),
            "Shin_" + kick_leg: (94.0, 0.0, 0.0),
            "Foot_" + kick_leg: (8.0, 0.0, 0.0),
        }
        # Grounded landing & weight absorption (Root smoothly returns to -8*s so opposite kick chains seamlessly!).
        plant_absorb = {
            "Root": (0.0, 0.0, -8.0 * s),
            "Hips": (10.0, 0.0, -4.0 * s),
            "Spine": (6.0, 0.0, 2.0 * s),
            "Chest": (9.0, 0.0, 4.0 * s),
            "Neck": (-4.0, 0.0, 2.0 * s),
            "Head": (-6.0, 0.0, 4.0 * s),
            "UpperArm_" + plant_leg: (-36.0, 6.0 * s, -16.0 * s),
            "Forearm_" + plant_leg: (-82.0, 0.0, 14.0 * s),
            "UpperArm_" + kick_leg: (-24.0, -6.0 * s, 18.0 * s),
            "Forearm_" + kick_leg: (-86.0, 0.0, -14.0 * s),
            "Thigh_" + plant_leg: (-22.0, -3.0 * s, 0.0),
            "Shin_" + plant_leg: (42.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-18.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-22.0, 3.0 * s, 0.0),
            "Shin_" + kick_leg: (42.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-18.0, 0.0, 0.0),
        }

        if t < 0.09:
            u = t / 0.09
            pose = dict(stance)
            loc = (0.0, 0.0, -0.042 - 0.004 * sin(u * pi))
        elif t < 0.25:
            u = (t - 0.09) / 0.16
            ease = 1.0 - (1.0 - min(1.0, u * 1.12)) ** 3
            pose = _lerp_pose(stance, compress, ease)
            loc = (0.012 * s * ease, 0.008 * ease, -0.042 - 0.080 * ease)
        elif t < 0.39:
            u = (t - 0.25) / 0.14
            ease = smooth(u)
            pose = _lerp_pose(compress, chamber, ease)
            loc = (-0.018 * s * ease, -0.008 * ease, -0.122 + 0.100 * ease)
        elif t < 0.45:
            # Explosive 2-frame sakuga whip snap from chamber to peak roundhouse extension!
            u = (t - 0.39) / 0.06
            snap = pow(max(0.0, min(1.0, u)), 0.40)
            pose = _lerp_pose(chamber, impact_start_pose, snap)
            loc = (-0.018 * s - 0.014 * s * snap, -0.008 - 0.016 * snap, -0.022 + 0.008 * snap)
        elif t < 0.56:
            # Crisp moving-hold at peak extension (no jitter, smooth forward momentum).
            u = (t - 0.45) / 0.11
            pose = _lerp_pose(impact_start_pose, impact_end_pose, smooth(u))
            loc = (-0.032 * s, -0.024, -0.014)
        elif t < 0.70:
            u = (t - 0.56) / 0.14
            ease = smooth(u)
            pose = _lerp_pose(impact_end_pose, rechamber, ease)
            loc = (-0.032 * s + 0.016 * s * ease, -0.024 + 0.016 * ease, -0.014 - 0.012 * ease)
        elif t < 0.84:
            u = (t - 0.70) / 0.14
            ease = smooth(u)
            pose = _lerp_pose(rechamber, plant_absorb, ease)
            loc = (-0.016 * s * (1.0 - ease), -0.008 * (1.0 - ease), -0.026 - 0.056 * ease)
        else:
            u = (t - 0.84) / 0.16
            ease = smooth(u)
            pose = _lerp_pose(plant_absorb, stance, ease)
            loc = (0.0, 0.0, -0.082 + 0.040 * ease)

        # Delayed overlapping rotational cloth follow-through.
        rot_whip = 0.0
        if 0.42 <= t <= 0.78:
            wu = (t - 0.42) / 0.36
            rot_whip = sin(wu * pi) * (1.0 - wu * 0.25)
        settle_wave = 0.0
        if 0.74 <= t <= 1.0:
            su = (t - 0.74) / 0.26
            settle_wave = sin(su * pi) * (1.0 - su * 0.5)

        for i in range(1, 4):
            lag = i * 0.04
            t_lag = max(0.0, t - lag)
            wave = sin(t_lag * 4.0 * pi) * 3.5
            trail_z = (20.0 + i * 10.0) * s * rot_whip - (7.0 + i * 3.0) * s * settle_wave
            trail_y = (8.0 + i * 5.0) * s * rot_whip
            pose[f"ScarfLong{i}"] = (9.0 * rot_whip + wave, trail_y, trail_z)
            pose[f"ScarfSecond{i}"] = (7.0 * rot_whip - wave * 0.5, trail_y * 0.85, trail_z * 0.9)
            pose[f"ScarfWind{i}"] = (5.0 * rot_whip, (14.0 + i * 6.0) * s * rot_whip + wave, trail_z * 0.6)

        pose["PonchoFront"] = (-10.0 * rot_whip - 4.0, 8.0 * s * rot_whip, 12.0 * s * rot_whip)
        pose["PonchoBack"] = (14.0 * rot_whip + 4.0, -8.0 * s * rot_whip, 16.0 * s * rot_whip)
        return pose, loc

    return sample


def ushiro_mawashi_geri(t):
    """Refined sakuga 360-degree Ushiro Mawashi Geri (spinning reverse roundhouse finisher, light_3).

    One cohesive asymmetric 360-degree clockwise spin (+Z on Root: 0 -> 360 deg):
      - Clean anticipation coil -> rapid spin into compact back-turned tuck (175 deg, spotting over right shoulder)
      - Explosive whip outward into horizontal heel-led reverse roundhouse (255 -> 280 deg moving hold)
      - Smooth deceleration & grounded landing (280 -> 360 deg) with delayed rotational cloth trail
    """
    stance = {
        "Hips": (5.0, 0.0, 4.0),
        "Spine": (3.0, 0.0, -2.0),
        "Chest": (5.0, 0.0, -4.0),
        "Neck": (-3.0, 0.0, 0.0),
        "Head": (-5.0, 0.0, -2.0),
        "UpperArm_L": (-34.0, 6.0, -14.0),
        "Forearm_L": (-82.0, 0.0, 14.0),
        "UpperArm_R": (-30.0, -6.0, 16.0),
        "Forearm_R": (-86.0, 0.0, -14.0),
        "Thigh_L": (-16.0, -3.0, 0.0),
        "Shin_L": (30.0, 0.0, 0.0),
        "Foot_L": (-12.0, 0.0, 0.0),
        "Thigh_R": (-14.0, 3.0, 0.0),
        "Shin_R": (26.0, 0.0, 0.0),
        "Foot_R": (-10.0, 0.0, 0.0),
    }
    compress = {
        "Hips": (13.0, -3.0, 0.0),
        "Spine": (8.0, 0.0, 4.0),
        "Chest": (12.0, 0.0, 10.0),
        "Neck": (-6.0, 0.0, 10.0),
        "Head": (-10.0, 0.0, 18.0),
        "UpperArm_L": (-46.0, 10.0, -16.0),
        "Forearm_L": (-96.0, 0.0, 20.0),
        "UpperArm_R": (-24.0, -10.0, 20.0),
        "Forearm_R": (-100.0, 0.0, -18.0),
        "Thigh_L": (-30.0, -3.0, 0.0),
        "Shin_L": (58.0, 0.0, 0.0),
        "Foot_L": (-24.0, 0.0, 0.0),
        "Thigh_R": (-26.0, 3.0, 0.0),
        "Shin_R": (52.0, 0.0, 0.0),
        "Foot_R": (-20.0, 0.0, 0.0),
    }
    # Compact back-turned tuck (Root Z ~ 172 deg: back turned to camera, spotting target over right shoulder).
    back_tuck = {
        "Hips": (10.0, -6.0, 4.0),
        "Spine": (8.0, -3.0, 8.0),
        "Chest": (10.0, -3.0, 14.0),
        "Neck": (-3.0, 3.0, 14.0),
        "Head": (-5.0, 5.0, 24.0),
        "UpperArm_L": (-54.0, 14.0, -10.0),
        "Forearm_L": (-106.0, 0.0, 24.0),
        "UpperArm_R": (-40.0, -14.0, 14.0),
        "Forearm_R": (-108.0, 0.0, -22.0),
        "Thigh_L": (-14.0, -2.0, 0.0),
        "Shin_L": (26.0, 0.0, 0.0),
        "Foot_L": (-10.0, 0.0, 0.0),
        "Thigh_R": (-42.0, -30.0, 0.0),
        "Shin_R": (112.0, 0.0, 0.0),
        "Foot_R": (-18.0, 0.0, 0.0),
    }
    # Expansive horizontal heel-led Ushiro Mawashi Geri impact (Root Z ~ 260 -> 276 deg moving hold!).
    impact_start_pose = {
        "Hips": (6.0, -20.0, 4.0),
        "Spine": (8.0, -10.0, 4.0),
        "Chest": (10.0, -10.0, 8.0),
        "Neck": (-4.0, 8.0, 14.0),
        "Head": (-6.0, 12.0, 22.0),
        "UpperArm_L": (-34.0, 14.0, -28.0),
        "Forearm_L": (-78.0, 0.0, 18.0),
        "UpperArm_R": (36.0, -16.0, 34.0),
        "Forearm_R": (-26.0, 0.0, -10.0),
        "Thigh_L": (-8.0, 18.0, 0.0),
        "Shin_L": (16.0, 0.0, 0.0),
        "Foot_L": (-6.0, 0.0, 0.0),
        "Thigh_R": (-56.0, -74.0, 6.0),
        "Shin_R": (2.0, 0.0, 0.0),
        "Foot_R": (-28.0, 0.0, 0.0),  # Crisp dorsiflexed heel-led strike!
    }
    impact_end_pose = dict(impact_start_pose)
    impact_end_pose["Thigh_R"] = (-64.0, -70.0, 2.0)

    # Controlled rotational follow-through contraction before grounded landing.
    follow = {
        "Hips": (8.0, -8.0, 4.0),
        "Spine": (6.0, -3.0, 2.0),
        "Chest": (8.0, -3.0, 2.0),
        "Neck": (-3.0, 3.0, 4.0),
        "Head": (-5.0, 3.0, 6.0),
        "UpperArm_L": (-38.0, 10.0, -20.0),
        "Forearm_L": (-86.0, 0.0, 16.0),
        "UpperArm_R": (12.0, -8.0, 24.0),
        "Forearm_R": (-66.0, 0.0, -14.0),
        "Thigh_L": (-14.0, 6.0, 0.0),
        "Shin_L": (28.0, 0.0, 0.0),
        "Foot_L": (-12.0, 0.0, 0.0),
        "Thigh_R": (-38.0, -44.0, 0.0),
        "Shin_R": (92.0, 0.0, 0.0),
        "Foot_R": (-12.0, 0.0, 0.0),
    }
    plant_absorb = {
        "Hips": (11.0, 0.0, 4.0),
        "Spine": (7.0, 0.0, -2.0),
        "Chest": (10.0, 0.0, -4.0),
        "Neck": (-5.0, 0.0, 0.0),
        "Head": (-8.0, 0.0, 0.0),
        "UpperArm_L": (-36.0, 6.0, -16.0),
        "Forearm_L": (-82.0, 0.0, 14.0),
        "UpperArm_R": (-24.0, -6.0, 18.0),
        "Forearm_R": (-86.0, 0.0, -14.0),
        "Thigh_L": (-22.0, -3.0, 0.0),
        "Shin_L": (42.0, 0.0, 0.0),
        "Foot_L": (-18.0, 0.0, 0.0),
        "Thigh_R": (-22.0, 3.0, 0.0),
        "Shin_R": (42.0, 0.0, 0.0),
        "Foot_R": (-18.0, 0.0, 0.0),
    }

    # Continuous-momentum 360-degree spin (Root Z: 0 -> 360 deg), T-038.
    # The spin accelerates into the tuck and never stalls: the extended leg sweeps through the
    # front (foot points forward at yaw ~312 deg, t ~0.545) at full speed. Only after the kick
    # passes does the body decelerate, overshoot a few degrees and settle. Yaw velocity is
    # continuous at every segment boundary (units: degrees per normalized t).
    spin_v = 156.0 * 1.6 / 0.20  # velocity reached at the end of the accelerating spin
    whip_end_yaw = 190.0 + spin_v * 0.06
    sweep_decel = 2.0 * (spin_v * 0.10 - (345.0 - whip_end_yaw)) / (0.10 * 0.10)
    sweep_end_v = spin_v - sweep_decel * 0.10
    if t < 0.09:
        u = t / 0.09
        pose = dict(stance)
        root_yaw = 8.0 * smooth(u)
        loc = (0.0, 0.0, -0.042 - 0.006 * sin(u * pi))
    elif t < 0.24:
        u = (t - 0.09) / 0.15
        ease = 1.0 - (1.0 - min(1.0, u * 1.12)) ** 3
        pose = _lerp_pose(stance, compress, ease)
        root_yaw = 8.0 + 26.0 * ease  # -> +34 deg
        loc = (0.0, 0.010 * ease, -0.042 - 0.078 * ease)
    elif t < 0.44:
        # Accelerating spin into the back-turned tuck.
        u = (t - 0.24) / 0.20
        pose = _lerp_pose(compress, back_tuck, smooth(u))
        root_yaw = 34.0 + 156.0 * pow(u, 1.6)  # -> +190 deg
        loc = (0.0, 0.010 * (1.0 - u), -0.120 + 0.096 * smooth(u))
    elif t < 0.50:
        # Whip the leg out while the spin keeps its full speed.
        u = (t - 0.44) / 0.06
        snap = pow(max(0.0, min(1.0, u)), 0.6)
        pose = _lerp_pose(back_tuck, impact_start_pose, snap)
        root_yaw = 190.0 + spin_v * (t - 0.44)  # -> ~265 deg
        loc = (-0.016 * snap, -0.014 * snap, -0.024 + 0.010 * snap)
    elif t < 0.60:
        # Extended heel sweeps through the target with momentum, easing only slightly.
        dt = t - 0.50
        u = dt / 0.10
        pose = _lerp_pose(impact_start_pose, impact_end_pose, smooth(u))
        root_yaw = whip_end_yaw + spin_v * dt - 0.5 * sweep_decel * dt * dt  # -> +345 deg
        loc = (-0.016, -0.014, -0.014)
    elif t < 0.86:
        # Follow-through: momentum carries a few degrees past 360, then settles (Hermite).
        u = (t - 0.60) / 0.26
        pose = _lerp_pose(impact_end_pose, follow, smooth(min(1.0, u * 0.26 / 0.18)))
        if t >= 0.78:
            pose = _lerp_pose(follow, plant_absorb, smooth((t - 0.78) / 0.11))
        m0 = sweep_end_v * 0.26
        h00 = 2 * u ** 3 - 3 * u ** 2 + 1
        h10 = u ** 3 - 2 * u ** 2 + u
        h01 = -2 * u ** 3 + 3 * u ** 2
        root_yaw = 345.0 * h00 + m0 * h10 + 360.0 * h01
        loc = (-0.016 * (1.0 - u), -0.014 * (1.0 - u), -0.014 - 0.070 * smooth(u))
    elif t < 0.89:
        u = (t - 0.78) / 0.11
        pose = _lerp_pose(follow, plant_absorb, smooth(u))
        root_yaw = 360.0
        loc = (0.0, 0.0, -0.084)
    else:
        u = (t - 0.89) / 0.11
        ease = smooth(u)
        pose = _lerp_pose(plant_absorb, stance, ease)
        root_yaw = 360.0
        loc = (0.0, 0.0, -0.084 + 0.042 * ease)

    pose["Root"] = (0.0, 0.0, root_yaw)

    # Delayed rotational cloth trail: scarf & poncho trail smoothly behind the spin and overshoot on decel.
    spin_trail = 0.0
    if 0.28 <= t <= 0.90:
        su = (t - 0.28) / 0.62
        spin_trail = sin(su * pi) * (1.0 - su * 0.22)
    overshoot = 0.0
    if 0.74 <= t <= 1.0:
        ou = (t - 0.74) / 0.26
        overshoot = sin(ou * pi) * (1.0 - ou * 0.45)

    for i in range(1, 4):
        lag = i * 0.045
        t_lag = max(0.0, t - lag)
        wave = sin(t_lag * 5.0 * pi) * 4.0
        trail_z = -(24.0 + i * 12.0) * spin_trail + (10.0 + i * 4.0) * overshoot
        lift_x = (12.0 + i * 6.0) * spin_trail
        pose[f"ScarfLong{i}"] = (lift_x + wave, -10.0 * spin_trail, trail_z)
        pose[f"ScarfSecond{i}"] = (lift_x * 0.9 - wave * 0.5, -8.0 * spin_trail, trail_z * 0.92)
        pose[f"ScarfWind{i}"] = (lift_x * 0.7, -(16.0 + i * 7.0) * spin_trail + wave, trail_z * 0.7)

    pose["PonchoFront"] = (-14.0 * spin_trail - 4.0, -8.0 * spin_trail, -18.0 * spin_trail + 8.0 * overshoot)
    pose["PonchoBack"] = (18.0 * spin_trail + 4.0, 8.0 * spin_trail, -20.0 * spin_trail + 8.0 * overshoot)
    return pose, loc


# --- Gentle Palm (Baguazhang-inspired), T-038 -------------------------------------------------
# Three hand-keyed palms that chain as one continuous circle: each clip ends in the next clip's
# opening pose, and the double palm settles back into BAGUA_STANCE so the combo repeats.
# Softness, then sudden force: long eased arcs into a short snap, then a moving hold that keeps
# drifting (never a dead stop). Blender axes: Z up, front -Y. X- raises a limb forward, X+ leans
# the trunk forward, Z+ turns counter-clockwise (brings the left shoulder forward).

BAGUA_STANCE = {
    "Root": (0.0, 0.0, -18.0),
    "Hips": (8.0, 0.0, -6.0), "Spine": (4.0, 0.0, -4.0), "Chest": (6.0, 0.0, -8.0),
    "Neck": (-4.0, 0.0, 6.0), "Head": (-6.0, 0.0, 10.0),
    # Lead right palm forward at chest height, rounded; rear left palm guards the lead elbow.
    "UpperArm_R": (-72.0, -4.0, -30.0), "Forearm_R": (-28.0, 0.0, 0.0), "Hand_R": (-55.0, 0.0, 0.0),
    "UpperArm_L": (-40.0, 6.0, 38.0), "Forearm_L": (-80.0, 0.0, 10.0), "Hand_L": (-30.0, 0.0, 0.0),
    "Thigh_R": (-24.0, 0.0, 0.0), "Shin_R": (34.0, 0.0, 0.0), "Foot_R": (-10.0, 0.0, 0.0),
    "Thigh_L": (-14.0, 4.0, 0.0), "Shin_L": (40.0, 0.0, 0.0), "Foot_L": (-22.0, 0.0, 0.0),
}
BAGUA_LOC = (0.0, 0.0, -0.07)

# End of the Opening Palm = start of the Piercing Palm: rotation carried on, right palm poised.
OPEN_TO_PIERCE = {
    "Root": (0.0, 0.0, 26.0),
    "Hips": (6.0, 0.0, 6.0), "Spine": (4.0, 0.0, 4.0), "Chest": (6.0, 0.0, 8.0),
    "Neck": (-4.0, 0.0, -6.0), "Head": (-6.0, 0.0, -12.0),
    "UpperArm_L": (-55.0, 14.0, -10.0), "Forearm_L": (-50.0, 0.0, 0.0), "Hand_L": (-20.0, 0.0, 0.0),
    "UpperArm_R": (-30.0, -6.0, -30.0), "Forearm_R": (-100.0, 0.0, -15.0), "Hand_R": (-40.0, 0.0, 0.0),
    "Thigh_R": (-20.0, 0.0, 0.0), "Shin_R": (36.0, 0.0, 0.0), "Foot_R": (-14.0, 0.0, 0.0),
    "Thigh_L": (-18.0, 6.0, 0.0), "Shin_L": (40.0, 0.0, 0.0), "Foot_L": (-20.0, 0.0, 0.0),
}
OPEN_TO_PIERCE_LOC = (0.0, -0.02, -0.08)

# End of the Piercing Palm = start of the Double Palm. The body is still turning clockwise out of
# the lunge (Root keeps going toward a full palm-change turn); palms circle in front of the chest.
PIERCE_TO_DOUBLE = {
    "Root": (0.0, 0.0, -110.0),
    "Hips": (8.0, 0.0, -6.0), "Spine": (5.0, 0.0, -6.0), "Chest": (8.0, 0.0, -10.0),
    "Neck": (-3.0, 0.0, -20.0), "Head": (-5.0, 0.0, -30.0),
    "UpperArm_R": (-55.0, -10.0, -20.0), "Forearm_R": (-60.0, 0.0, -10.0), "Hand_R": (-40.0, 0.0, 0.0),
    "UpperArm_L": (-50.0, 10.0, 30.0), "Forearm_L": (-70.0, 0.0, 15.0), "Hand_L": (-40.0, 0.0, 0.0),
    "Thigh_R": (-24.0, -10.0, 0.0), "Shin_R": (40.0, 0.0, 0.0), "Foot_R": (-14.0, 0.0, 0.0),
    "Thigh_L": (-20.0, 10.0, 0.0), "Shin_L": (44.0, 0.0, 0.0), "Foot_L": (-20.0, 0.0, 0.0),
}
PIERCE_TO_DOUBLE_LOC = (0.0, -0.03, -0.12)


def _yaw_track(points, t):
    """Monotone cubic (Fritsch-Carlson) through (t, yaw) points: C1-smooth turning with no
    overshoot or reversal, so a long palm-change turn never hitches between keys."""
    ts = [p[0] for p in points]
    ys = [p[1] for p in points]
    n = len(points)
    d = [(ys[i + 1] - ys[i]) / (ts[i + 1] - ts[i]) for i in range(n - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0.0 else (d[i - 1] + d[i]) * 0.5 for i in range(1, n - 1)] + [d[-1]]
    for i in range(n - 1):
        if d[i] == 0.0:
            m[i] = m[i + 1] = 0.0
            continue
        a, b = m[i] / d[i], m[i + 1] / d[i]
        s = a * a + b * b
        if s > 9.0:
            k = 3.0 / s ** 0.5
            m[i], m[i + 1] = k * a * d[i], k * b * d[i]
    if t <= ts[0]:
        return ys[0]
    for i in range(n - 1):
        if t <= ts[i + 1]:
            h = ts[i + 1] - ts[i]
            u = (t - ts[i]) / h
            h00, h10 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u
            h01, h11 = -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
            return h00 * ys[i] + h10 * h * m[i] + h01 * ys[i + 1] + h11 * h * m[i + 1]
    return ys[-1]


def _step_bump(t, start, end):
    """0 -> 1 -> 0 lift for a stepping leg over [start, end]."""
    if t <= start or t >= end:
        return 0.0
    return sin(pi * (t - start) / (end - start))


def _with(base, **changes):
    out = dict(base)
    out.update(changes)
    return out


def _palm_timeline(keys, t):
    """keys: [(t, pose, loc, ease)] where ease shapes the segment arriving at that key."""
    for (ta, pa, la, _), (tb, pb, lb, ease) in zip(keys, keys[1:]):
        if t <= tb:
            u = 0.0 if tb <= ta else max(0.0, min(1.0, (t - ta) / (tb - ta)))
            if ease == "snap":
                w = pow(u, 0.42)  # explosive: nearly all travel in the first frames
            elif ease == "carry":
                w = 1.0 - (1.0 - u) ** 2  # leaves with momentum, settles at the end
            elif ease == "linear":
                w = u
            else:
                w = smooth(u)
            return _lerp_pose(pa, pb, w), _lerp_vec3(la, lb, w)
    return dict(keys[-1][1]), keys[-1][2]


def _palm_cloth(pose, t, impact, turn_sign, power=1.0):
    """Sleeves/scarf/poncho trail the waist turn and keep moving after the body slows."""
    whip = 0.0
    if impact - 0.04 <= t <= impact + 0.42:
        wu = (t - impact + 0.04) / 0.46
        whip = sin(wu * pi) * (1.0 - wu * 0.3) * power
    for i in range(1, 4):
        wave = sin(max(0.0, t - i * 0.04) * 4.0 * pi) * 3.0
        trail_z = (18.0 + i * 9.0) * turn_sign * whip
        trail_x = (8.0 + i * 4.0) * whip
        pose[f"ScarfLong{i}"] = (trail_x + wave, 6.0 * turn_sign * whip, trail_z)
        pose[f"ScarfSecond{i}"] = (trail_x * 0.85 - wave * 0.5, 5.0 * turn_sign * whip, trail_z * 0.9)
        pose[f"ScarfWind{i}"] = (trail_x * 0.6, (12.0 + i * 5.0) * turn_sign * whip + wave, trail_z * 0.6)
    pose["PonchoFront"] = (-8.0 * whip - 4.0, 6.0 * turn_sign * whip, 10.0 * turn_sign * whip)
    pose["PonchoBack"] = (12.0 * whip + 4.0, -6.0 * turn_sign * whip, 12.0 * turn_sign * whip)
    return pose


def opening_palm(t):
    """Kai Zhang (Opening Palm): circular step, right hand sweeps the guard open while the waist
    coils, then the left palm fires from the hip. Rotation carries on past the strike."""
    gather = _with(BAGUA_STANCE,
                   Root=(0.0, 0.0, -30.0), Chest=(8.0, 0.0, -12.0),
                   UpperArm_R=(-62.0, -14.0, -6.0), Forearm_R=(-24.0, 0.0, 0.0), Hand_R=(-45.0, 0.0, 0.0),
                   UpperArm_L=(-10.0, 10.0, 10.0), Forearm_L=(-95.0, 0.0, 20.0), Hand_L=(-60.0, 0.0, 0.0))
    step_open = _with(gather,
                      Root=(0.0, 0.0, -34.0), Chest=(8.0, 0.0, -16.0), Hips=(10.0, 0.0, -10.0),
                      UpperArm_R=(-70.0, -30.0, 55.0), Forearm_R=(-15.0, 0.0, 0.0), Hand_R=(-40.0, 0.0, 0.0),
                      Thigh_L=(-34.0, 12.0, 0.0), Shin_L=(62.0, 0.0, 0.0), Foot_L=(-16.0, 0.0, 0.0))
    strike = _with(step_open,
                   Root=(0.0, 0.0, 2.0), Hips=(4.0, 0.0, 4.0), Spine=(2.0, 0.0, 4.0), Chest=(2.0, 0.0, 6.0),
                   Neck=(-2.0, 0.0, -4.0), Head=(-4.0, 0.0, -8.0),
                   UpperArm_L=(-88.0, 4.0, 4.0), Forearm_L=(-6.0, 0.0, 0.0), Hand_L=(-72.0, 0.0, 0.0),
                   UpperArm_R=(-60.0, -30.0, 40.0), Forearm_R=(-20.0, 0.0, 0.0),
                   Thigh_L=(-20.0, 6.0, 0.0), Shin_L=(36.0, 0.0, 0.0), Foot_L=(-20.0, 0.0, 0.0),
                   Thigh_R=(-30.0, 0.0, 0.0), Shin_R=(44.0, 0.0, 0.0), Foot_R=(-14.0, 0.0, 0.0))
    strike_end = _with(strike, Root=(0.0, 0.0, 6.0), UpperArm_L=(-90.0, 4.0, 2.0))
    keys = [
        (0.00, BAGUA_STANCE, BAGUA_LOC, None),
        (0.14, gather, (0.0, 0.0, -0.10), "smooth"),
        (0.38, step_open, (0.03, 0.0, -0.11), "smooth"),
        (0.46, strike, (0.0, -0.04, -0.09), "snap"),
        (0.56, strike_end, (0.0, -0.05, -0.09), "linear"),
        (1.00, OPEN_TO_PIERCE, OPEN_TO_PIERCE_LOC, "carry"),
    ]
    pose, loc = _palm_timeline(keys, t)
    return _palm_cloth(pose, t, 0.46, 1.0), loc


def piercing_palm(t):
    """Chuan Zhang (Piercing Palm): the right hand threads over the left forearm while the waist
    winds up, then the whole body whips clockwise into a deep side-on bow stance. The right palm
    pierces at head height as the left arm pulls hard back and down (equal and opposite). The
    turn keeps going afterwards, flowing straight into the double palm's palm change."""
    thread = _with(OPEN_TO_PIERCE,
                   Root=(0.0, 0.0, 34.0), Chest=(8.0, 0.0, 8.0), Hips=(8.0, 0.0, 6.0),
                   UpperArm_L=(-65.0, 6.0, 15.0), Forearm_L=(-25.0, 0.0, 0.0), Hand_L=(-10.0, 0.0, 0.0),
                   UpperArm_R=(-55.0, -4.0, -40.0), Forearm_R=(-55.0, 0.0, -10.0), Hand_R=(0.0, 0.0, 0.0),
                   Thigh_R=(-30.0, 0.0, 0.0), Shin_R=(55.0, 0.0, 0.0), Foot_R=(-20.0, 0.0, 0.0),
                   Thigh_L=(-20.0, 4.0, 0.0), Shin_L=(50.0, 0.0, 0.0), Foot_L=(-24.0, 0.0, 0.0))
    # Side-on lunge: right shoulder to the target, front knee driving out, rear leg long.
    pierce = {
        "Root": (0.0, 0.0, -60.0),
        "Hips": (4.0, 0.0, -10.0), "Spine": (2.0, 0.0, -8.0), "Chest": (0.0, 0.0, -10.0),
        "Neck": (-2.0, 0.0, -18.0), "Head": (-4.0, 0.0, -30.0),
        "UpperArm_R": (-98.0, 0.0, 60.0), "Forearm_R": (-2.0, 0.0, 0.0), "Hand_R": (-6.0, -70.0, 0.0),
        "UpperArm_L": (30.0, 55.0, 0.0), "Forearm_L": (-22.0, 0.0, 0.0), "Hand_L": (-40.0, 0.0, 0.0),
        "Thigh_R": (-30.0, -45.0, 0.0), "Shin_R": (58.0, 0.0, 0.0), "Foot_R": (-20.0, 0.0, 0.0),
        "Thigh_L": (25.0, 40.0, 0.0), "Shin_L": (4.0, 0.0, 0.0), "Foot_L": (16.0, 0.0, 0.0),
    }
    pierce_end = _with(pierce, Root=(0.0, 0.0, -66.0),
                       UpperArm_R=(-100.0, 0.0, 64.0), UpperArm_L=(38.0, 60.0, 0.0))
    keys = [
        (0.00, OPEN_TO_PIERCE, OPEN_TO_PIERCE_LOC, None),
        (0.28, thread, (0.0, 0.01, -0.14), "smooth"),
        (0.40, pierce, (0.0, -0.06, -0.36), "snap"),
        (0.52, pierce_end, (0.0, -0.08, -0.37), "linear"),
        (1.00, PIERCE_TO_DOUBLE, PIERCE_TO_DOUBLE_LOC, "linear"),
    ]
    pose, loc = _palm_timeline(keys, t)
    return _palm_cloth(pose, t, 0.40, -1.0, 1.2), loc


def double_palm(t):
    """Double Pushing Palm as a flowing palm change: the clockwise turn out of the piercing palm
    never stops. Stepping around (toe-in, then the other foot), the arms open wide, gather into a
    compressed coil with the back nearly to the target, and the turn's own speed releases both
    palms square to the target. Arms then separate on circles and the body settles into
    BAGUA_STANCE one full turn later (-378 deg == -18 deg), so the combo loops."""
    wide = _with(PIERCE_TO_DOUBLE,
                 Chest=(6.0, 0.0, -6.0), Neck=(-3.0, 0.0, -30.0), Head=(-5.0, 0.0, -45.0),
                 UpperArm_R=(-35.0, -45.0, 30.0), Forearm_R=(-30.0, 0.0, 0.0), Hand_R=(-30.0, 0.0, 0.0),
                 UpperArm_L=(-35.0, 45.0, -30.0), Forearm_L=(-30.0, 0.0, 0.0), Hand_L=(-30.0, 0.0, 0.0))
    coil = _with(wide,
                 Hips=(14.0, 0.0, -6.0), Spine=(8.0, 0.0, -6.0), Chest=(12.0, 0.0, -10.0),
                 Neck=(-3.0, 0.0, -35.0), Head=(-6.0, 0.0, -50.0),
                 UpperArm_R=(-15.0, -4.0, -10.0), Forearm_R=(-115.0, 0.0, -10.0), Hand_R=(-70.0, 0.0, 0.0),
                 UpperArm_L=(-15.0, 4.0, 10.0), Forearm_L=(-115.0, 0.0, 10.0), Hand_L=(-70.0, 0.0, 0.0),
                 Thigh_R=(-30.0, 0.0, 0.0), Shin_R=(56.0, 0.0, 0.0), Foot_R=(-24.0, 0.0, 0.0),
                 Thigh_L=(-28.0, 4.0, 0.0), Shin_L=(58.0, 0.0, 0.0), Foot_L=(-26.0, 0.0, 0.0))
    push = _with(coil,
                 Hips=(2.0, 0.0, 0.0), Spine=(0.0, 0.0, 0.0), Chest=(-2.0, 0.0, 0.0),
                 Neck=(-2.0, 0.0, 2.0), Head=(-4.0, 0.0, 2.0),
                 UpperArm_R=(-86.0, -2.0, -22.0), Forearm_R=(-4.0, 0.0, 0.0), Hand_R=(-75.0, 0.0, 0.0),
                 UpperArm_L=(-86.0, 2.0, 22.0), Forearm_L=(-4.0, 0.0, 0.0), Hand_L=(-75.0, 0.0, 0.0),
                 Thigh_R=(-36.0, 0.0, 0.0), Shin_R=(40.0, 0.0, 0.0), Foot_R=(-10.0, 0.0, 0.0),
                 Thigh_L=(8.0, 0.0, 0.0), Shin_L=(20.0, 0.0, 0.0), Foot_L=(-30.0, 0.0, 0.0))
    push_end = _with(push, UpperArm_R=(-88.0, -2.0, -20.0), UpperArm_L=(-88.0, 2.0, 20.0))
    separate = _with(BAGUA_STANCE,
                     UpperArm_R=(-50.0, -30.0, 40.0), Forearm_R=(-30.0, 0.0, 0.0), Hand_R=(-30.0, 0.0, 0.0),
                     UpperArm_L=(-50.0, 30.0, -40.0), Forearm_L=(-30.0, 0.0, 0.0), Hand_L=(-30.0, 0.0, 0.0))
    keys = [
        (0.00, PIERCE_TO_DOUBLE, PIERCE_TO_DOUBLE_LOC, None),
        (0.24, wide, (0.0, 0.0, -0.13), "smooth"),
        (0.42, coil, (0.02, 0.03, -0.16), "smooth"),
        (0.50, push, (0.0, -0.08, -0.10), "snap"),
        (0.62, push_end, (0.0, -0.09, -0.10), "linear"),
        (0.80, separate, (0.0, -0.04, -0.08), "carry"),
        (1.00, BAGUA_STANCE, BAGUA_LOC, "smooth"),
    ]
    pose, loc = _palm_timeline(keys, t)
    # One continuous clockwise turn drives the whole move (overrides the per-key Root).
    yaw = _yaw_track([(0.0, -110.0), (0.24, -200.0), (0.42, -300.0), (0.50, -360.0),
                      (0.62, -372.0), (0.80, -376.0), (1.0, -378.0)], t)
    pose["Root"] = (0.0, 0.0, yaw)
    # Toe-in step with the left foot, then the right foot follows round.
    for side, start, end in (("L", 0.04, 0.24), ("R", 0.22, 0.42)):
        lift = _step_bump(t, start, end)
        thigh = pose["Thigh_" + side]
        shin = pose["Shin_" + side]
        pose["Thigh_" + side] = (thigh[0] - 30.0 * lift, thigh[1], thigh[2])
        pose["Shin_" + side] = (shin[0] + 48.0 * lift, shin[1], shin[2])
    return _palm_cloth(pose, t, 0.50, -1.0, 1.3), loc


def make_strike(kind):
    # Separate anticipation/contact/recovery poses, sampled into ordinary bone tracks.
    specs = {
        "light_1": ("R", -65, 15, 18), "light_2": ("L", -80, 28, -22),
        "light_3": ("R", -100, 4, 45), "launcher": ("L", -115, 10, -18),
        "guard_break": ("R", -80, 5, 30), "charged_heavy": ("R", -125, 8, 42),
        "dash_strike": ("L", -95, 6, -20),
    }
    side, thigh, shin, twist = specs[kind]

    def sample(t):
        # Slower wind-up for the charged attack, sharper contact for ordinary strings.
        contact = 0.58 if kind == "charged_heavy" else 0.36
        anticipation = sin(pi * min(1, t / contact)) if t < contact else 0
        impact = smooth(t / contact) if t < contact else 1 - smooth((t - contact) / (1 - contact))
        opposite = "L" if side == "R" else "R"
        pose = {"Hips": (0, 0, twist * impact), "Chest": (-10 * impact, 0, -twist * 0.4 * impact),
                "UpperArm_L": (-22, 0, -22), "UpperArm_R": (-22, 0, 22),
                "Forearm_L": (-65, 0, 0), "Forearm_R": (-65, 0, 0),
                "Thigh_" + side: (thigh * impact + 18 * anticipation, 0, 0),
                "Shin_" + side: (shin * impact + 45 * anticipation, 0, 0),
                "Foot_" + side: (-15 * impact, 0, 0),
                "Thigh_" + opposite: (-10 * impact, 0, 0),
                "Shin_" + opposite: (15 * impact, 0, 0)}
        add_secondary(pose, t * 2 * pi, impact * 1.2)
        return pose, (0, 0, (0.07 if kind == "launcher" else 0.02) * impact)
    return sample


def dash(t):
    amount = sin(pi * t)
    pose = {"Hips": (14 * amount, 0, 0), "Chest": (18 * amount, 0, 0),
            "UpperArm_L": (25 * amount, 0, -10), "UpperArm_R": (25 * amount, 0, 10),
            "Forearm_L": (-35, 0, 0), "Forearm_R": (-35, 0, 0),
            "Thigh_L": (-45 * amount, 0, 0), "Shin_L": (65 * amount, 0, 0),
            "Thigh_R": (20 * amount, 0, 0), "Shin_R": (25 * amount, 0, 0)}
    add_secondary(pose, t * 2 * pi, amount * 1.5)
    return pose, (0, 0, -0.08 * amount)


def cast_release(t):
    amount = sin(pi * t)
    pose, location = weave(0)
    for side, sign in [("L", -1), ("R", 1)]:
        pose["UpperArm_" + side] = (-40 - 45 * amount, 0, sign * 20 * (1 - amount))
        pose["Forearm_" + side] = (-78 * (1 - amount), 0, 0)
    pose["Chest"] = (-10 * amount, 0, 0)
    add_secondary(pose, t * 2 * pi, amount)
    return pose, location


def hit(t):
    amount = sin(pi * t) * (1 - t)
    pose = {"Chest": (-28 * amount, 0, 12 * amount), "Head": (-15 * amount, 0, 0),
            "UpperArm_L": (25 * amount, 0, -20 * amount),
            "UpperArm_R": (25 * amount, 0, 20 * amount)}
    add_secondary(pose, t * 2 * pi, amount)
    return pose, (0, 0, -0.04 * amount)


def death(t):
    amount = smooth(min(1, t / 0.8))
    pose = {"Root": (86 * amount, 0, 8 * amount), "Head": (15 * amount, 0, 0),
            "UpperArm_L": (-20 * amount, 0, -25 * amount),
            "UpperArm_R": (-20 * amount, 0, 25 * amount)}
    add_secondary(pose, t * pi, (1 - amount) * 0.6)
    return pose, (0, 0, 0.08 * amount)



def martial_strike(move):
    """Authored five-pose vocabulary; phase landmarks agree with TaijutsuMove.

    Neutral guard -> compressed preparation -> contact -> re-chamber -> guard.
    Only vertical root motion; collision-owned travel is specified in martial_moves.json.
    """
    side = move["side"]
    other = "L" if side == "R" else "R"
    direction = 1 if side == "R" else -1
    kind = move["kind"]
    hand = move["style"] == "wing_chun"
    heavy = move["input"] == 1
    guard = {"Chest": (4, 0, direction * -5),
             "UpperArm_L": (-28, 0, -8), "UpperArm_R": (-28, 0, 8),
             "Forearm_L": (-75, 0, 5), "Forearm_R": (-75, 0, -5),
             "Thigh_L": (-6, 0, -2), "Thigh_R": (-6, 0, 2),
             "Shin_L": (9, 0, 0), "Shin_R": (9, 0, 0)}
    windup = dict(guard)
    contact = dict(guard)
    rechamber = dict(guard)
    power = 1.5 if heavy else 1.0
    windup["Chest"] = (7, 0, -direction * (16 if heavy else 7))
    if hand:
        # Centerline strike: support legs stay compressed, rotation comes from hips/chest.
        contact["Hips"] = (0, 0, direction * (12 if heavy else 5))
        contact["Chest"] = (5, 0, direction * (18 if heavy else 7))
        extension = -85 if kind != "low_palm" else -64
        contact["UpperArm_" + side] = (extension, 0, direction * -35)
        contact["Forearm_" + side] = (-8, 0, 0)
        contact["Hand_" + side] = ((-18 if "palm" in kind else 0), 0, direction * (12 if kind == "vertical_punch" else 0))
        contact["UpperArm_" + other] = (-42, 0, -direction * 8)
        contact["Forearm_" + other] = (-66, 0, 0)
        if kind == "elbow":
            contact["UpperArm_" + side] = (-75, direction * 18, direction * -65)
            contact["Forearm_" + side] = (-110, 0, 0)
        windup["UpperArm_" + side] = (-18, 0, direction * 12)
        rechamber["Forearm_" + side] = (-95, 0, 0)
    else:
        windup["Thigh_" + side] = (-50, 0, 0)
        windup["Shin_" + side] = (95, 0, 0)
        contact["Hips"] = (0, 0, direction * (35 if kind in {"roundhouse", "side_kick"} else 8))
        contact["Chest"] = (-9, 0, -direction * 12)
        contact["Thigh_" + side] = (-88, 0, direction * (20 if kind in {"roundhouse", "side_kick"} else 0))
        contact["Shin_" + side] = (8, 0, 0)
        contact["Foot_" + side] = (-12, 0, 0)
        contact["UpperArm_" + side] = (12, 0, direction * 35)
        if kind == "roundhouse":
            windup["Hips"] = (0, 0, -direction * 35)
            windup["Thigh_" + side] = (-55, 0, -direction * 40)
            contact["Hips"] = (0, 0, -direction * 8)
            contact["Thigh_" + side] = (-88, 0, -direction * 8)
        if kind == "side_kick":
            windup["Thigh_" + side] = (-75, 0, direction * 18)
            windup["Shin_" + side] = (125, 0, 0)
            contact["Hips"] = (0, 0, -direction * 15)
            contact["Thigh_" + side] = (-86, direction * 8, -direction * 8)
            contact["Chest"] = (-17, 0, direction * 10)
            contact["Foot_" + side] = (0, direction * 35, 0)
        if kind == "knee":
            contact["Thigh_" + side] = (-105, 0, 0)
            contact["Shin_" + side] = (115, 0, 0)
        if kind in {"spinning_kick", "back_kick"}:
            contact["Root"] = (0, 0, direction * 180)
            contact["Thigh_" + side] = (78, 0, direction * 12)
            contact["Chest"] = (15, 0, 0)
        rechamber["Thigh_" + side] = (-40, 0, 0)
        rechamber["Shin_" + side] = (85, 0, 0)
    keys = [(0.0, guard), (0.23, windup), (0.35, contact),
            (0.50, contact), (0.69, rechamber), (1.0, guard)]
    if kind == "spinning_kick":
        # Continue the turn, with quaternion hemisphere continuity maintained by the baker.
        rechamber["Root"] = (0, 0, direction * 270)
        keys[-1] = (1.0, dict(guard, Root=(0, 0, direction * 360)))
    def sample(t):
        for (ta, a), (tb, b) in zip(keys, keys[1:]):
            if t <= tb:
                weight = smooth((t - ta) / (tb - ta))
                pose = {bone: _lerp_vec3(a.get(bone, (0, 0, 0)), b.get(bone, (0, 0, 0)), weight)
                        for bone in set(a) | set(b)}
                energy = sin(pi * t) * power
                add_secondary(pose, t * 2 * pi, energy)
                return pose, (0, 0, -0.015 * sin(pi * t))
        return guard, (0, 0, 0)
    return sample


def animate(rig):
    clips = [
        ("idle", 2.0, True, idle), ("run", 0.8, True, run), ("dash", 0.3, False, dash),
        ("light_1", 0.75, False, mawashi_geri("R", chain_entry=False)),
        ("light_2", 0.75, False, mawashi_geri("L", chain_entry=True)),
        ("light_3", 1.15, False, ushiro_mawashi_geri),
        ("launcher", 0.6, False, make_strike("launcher")),
        ("guard_break", 0.55, False, make_strike("guard_break")),
        ("charged_heavy", 1.2, False, charged_heavy_mae_geri),
        ("dash_strike", 0.45, False, make_strike("dash_strike")),
        ("weave", 1.2, True, weave),
        ("twin_weave", 1.4, True, lambda t: weave(t, True)),
        ("cast_release", 0.5, False, cast_release), ("hit", 0.4, False, hit),
        ("death", 1.0, False, death),
        ("gp_opening_palm", 0.8, False, opening_palm),
        ("gp_piercing_palm", 0.8, False, piercing_palm),
        ("gp_double_palm", 1.0, False, double_palm),
    ]
    clips += mocap_clips(rig)
    martial = json.loads((HERE / "martial_moves.json").read_text())
    for move in martial["moves"]:
        duration = move["startup"] + move["active"] + move["recovery"]
        clips.append((move["animation"], duration, False, martial_strike(move)))
    rig.animation_data_create()
    manifest = []
    for name, duration, loop, sampler in clips:
        # Godot strips this suffix and imports a looping Animation resource.
        action = bpy.data.actions.new(name + "-loop" if loop else name)
        action.use_fake_user = True
        rig.animation_data.action = action
        frames = round(duration * FPS)
        prev_quats = {}
        for frame in range(frames + 1):
            t = frame / frames
            pose, location = sampler(t)
            for bone in rig.pose.bones:
                bone.rotation_mode = "QUATERNION"
                world_rotation = Euler(tuple(radians(v) for v in pose.get(bone.name, (0, 0, 0))), "XYZ").to_quaternion()
                rest = bone.bone.matrix_local.to_quaternion()
                q = rest.inverted() @ world_rotation @ rest
                # Enforce hemisphere continuity so 360-degree spins never flip along the shortest path.
                prev_q = prev_quats.get(bone.name)
                if prev_q is not None and prev_q.dot(q) < 0.0:
                    q = -q
                prev_quats[bone.name] = q.copy()
                bone.rotation_quaternion = q
                bone.location = (0, 0, 0)
                if bone.name == "Root":
                    bone.location = rest.inverted() @ Vector(location)
                bone.keyframe_insert(data_path="rotation_quaternion", frame=frame)
                bone.keyframe_insert(data_path="location", frame=frame)
        manifest.append({"name": name, "duration": frames / FPS, "loop": loop})
    rig.animation_data.action = None
    bpy.context.scene.frame_set(0)
    for bone in rig.pose.bones:
        bone.rotation_quaternion = (1, 0, 0, 0)
        bone.location = (0, 0, 0)
    return manifest



def export_martial_resources():
    """Runtime content exports from the same source used to author the clips."""
    content = json.loads((HERE / "martial_moves.json").read_text())
    folder = OUTPUT.parents[3] / "data/taijutsu"
    # wind_step.tres is hand-curated since T-038 (sakuga light_1/2/3 + charged_heavy); only regenerate wing_chun.
    for style in ("wing_chun",):
        moves = [move for move in content["moves"] if move["style"] == style]
        lines = ['[gd_resource type="Resource" script_class="TaijutsuStyle" load_steps=15 format=3]', '',
                 '[ext_resource type="Script" path="res://core/data/taijutsu_move.gd" id="1"]',
                 '[ext_resource type="Script" path="res://core/data/taijutsu_style.gd" id="2"]']
        fields = ["id", "display_name", "input", "animation", "entry_stances", "exit_stance", "preferred_distance",
                  "striking_bone", "contact_family", "damage", "knockback", "chakra_flow", "startup", "active",
                  "recovery", "transition_time", "lunge"]
        for move in moves:
            lines += ['', '[sub_resource type="Resource" id="%s"]' % move["id"], 'script = ExtResource("1")']
            for field in fields:
                value = move["name"] if field == "display_name" else move[field]
                if field == "input":
                    text = str(value)
                elif isinstance(value, (int, float)):
                    text = str(float(value))
                elif field == "preferred_distance":
                    text = "Vector2(%s, %s)" % tuple(float(v) for v in value)
                elif field == "entry_stances":
                    text = "Array[StringName]([%s])" % ", ".join('&"%s"' % v for v in value)
                else:
                    text = ('"%s"' if field == "display_name" else '&"%s"') % value
                lines.append(field + " = " + text)
        lines += ['', '[resource]', 'script = ExtResource("2")', 'id = &"%s"' % style,
                  'display_name = "%s"' % ("Flowing Hands" if style == "wing_chun" else "Wind Step"),
                  'description = "%s"' % ("Wing Chun-inspired compact punches, palms and elbows." if style == "wing_chun" else "Taekwondo-inspired fast kicks and powerful turns."),
                  'moves = Array[ExtResource("1")]([%s])' % ", ".join('SubResource("%s")' % m["id"] for m in moves), '']
        (folder / (style + ".tres")).write_text("\n".join(lines))


def main():
    body = clean_mesh()
    bpy.ops.object.select_all(action="DESELECT")
    rig, chains = create_armature()
    skin(body, rig, chains)
    assert {s.material.name for s in body.material_slots} == EXPECTED_SLOTS
    bpy.context.scene.render.fps = FPS
    manifest = animate(rig)
    export_martial_resources()
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT), export_format="GLB", export_yup=True,
        export_animations=True, export_animation_mode="ACTIONS", export_frame_range=False,
        export_force_sampling=True, export_anim_slide_to_zero=True, export_def_bones=True,
        export_apply=False, export_all_influences=False,
    )
    report = {"fps": FPS, "bones": len(rig.data.bones), "vertices": len(body.data.vertices),
              "material_slots": sorted(EXPECTED_SLOTS), "in_place": True, "animations": manifest}
    (HERE / "animation_manifest.json").write_text(json.dumps(report, indent=2) + "\n")
    print("T-018:", json.dumps(report))


if __name__ == "__main__":
    main()
