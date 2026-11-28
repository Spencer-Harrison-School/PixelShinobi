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
FPS = 30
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
            weights = blend("Chest", panel, 0.8 * smooth((1.43 - z) / 0.55))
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
    """Sakuga-timed explosive Mawashi Geri (roundhouse kick) for light_1 (R) and light_2 (L).

    s = +1.0 for Right leg (hips turn -Z / left, leg lifts -Y / right, sweeps right-to-left).
    s = -1.0 for Left leg  (hips turn +Z / right, leg lifts +Y / left, sweeps left-to-right).
    When chain_entry=True (light_2), the initial coil aligns with light_1's rotational follow-through
    for seamless intelligent combo interpolation.
    """
    s = 1.0 if side == "R" else -1.0
    kick_leg = "R" if side == "R" else "L"
    plant_leg = "L" if side == "R" else "R"

    def sample(t):
        stance = {
            "Hips": (6.0, 0.0, (-12.0 if chain_entry else -6.0) * s),
            "Spine": (4.0, 0.0, 3.0 * s),
            "Chest": (6.0, 0.0, 6.0 * s),
            "Neck": (-4.0, 0.0, 0.0),
            "Head": (-6.0, 0.0, 4.0 * s),
            "UpperArm_" + plant_leg: (-36.0, 6.0 * s, -14.0 * s),
            "Forearm_" + plant_leg: (-84.0, 0.0, 14.0 * s),
            "UpperArm_" + kick_leg: (-30.0, -6.0 * s, 16.0 * s),
            "Forearm_" + kick_leg: (-88.0, 0.0, -14.0 * s),
            "Thigh_" + plant_leg: (-18.0, -4.0 * s, -4.0 * s),
            "Shin_" + plant_leg: (34.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-14.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-14.0, 4.0 * s, 4.0 * s),
            "Shin_" + kick_leg: (28.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-12.0, 0.0, 0.0),
        }
        # Compact rotational anticipation: wind hips slightly opposite to load whip torque.
        compress = {
            "Hips": (14.0, 4.0 * s, 16.0 * s),
            "Spine": (8.0, 2.0 * s, 6.0 * s),
            "Chest": (12.0, 2.0 * s, 10.0 * s),
            "Neck": (-8.0, -2.0 * s, -10.0 * s),
            "Head": (-12.0, -2.0 * s, -18.0 * s),
            "UpperArm_" + plant_leg: (-46.0, 10.0 * s, -18.0 * s),
            "Forearm_" + plant_leg: (-98.0, 0.0, 18.0 * s),
            "UpperArm_" + kick_leg: (-20.0, -10.0 * s, 26.0 * s),
            "Forearm_" + kick_leg: (-102.0, 0.0, -18.0 * s),
            "Thigh_" + plant_leg: (-34.0, -4.0 * s, -10.0 * s),
            "Shin_" + plant_leg: (64.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-26.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-26.0, 6.0 * s, 10.0 * s),
            "Shin_" + kick_leg: (54.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-22.0, 0.0, 0.0),
        }
        # Compact sideways knee-chamber: hips turn sideways, kicking thigh lifted horizontally, shin tucked tight.
        chamber = {
            "Hips": (-4.0, -14.0 * s, -54.0 * s),
            "Spine": (-2.0, -6.0 * s, 6.0 * s),
            "Chest": (2.0, -8.0 * s, 14.0 * s),
            "Neck": (0.0, 6.0 * s, 14.0 * s),
            "Head": (2.0, 10.0 * s, 22.0 * s),
            "UpperArm_" + plant_leg: (-52.0, 12.0 * s, -22.0 * s),
            "Forearm_" + plant_leg: (-104.0, 0.0, 20.0 * s),
            "UpperArm_" + kick_leg: (-18.0, -14.0 * s, 32.0 * s),
            "Forearm_" + kick_leg: (-100.0, 0.0, -16.0 * s),
            "Thigh_" + plant_leg: (-10.0, 12.0 * s, 44.0 * s),
            "Shin_" + plant_leg: (22.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-10.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-26.0, -82.0 * s, 18.0 * s),
            "Shin_" + kick_leg: (114.0, 0.0, 0.0),
            "Foot_" + kick_leg: (22.0, 0.0, 0.0),
        }
        # Explosive peak Mawashi Geri: broad horizontal whip extension, hips fully turned over, torso leaned away.
        impact = {
            "Hips": (-10.0, -22.0 * s, -80.0 * s),
            "Spine": (-6.0, -10.0 * s, 10.0 * s),
            "Chest": (-8.0, -12.0 * s, 18.0 * s),
            "Neck": (4.0, 10.0 * s, 22.0 * s),
            "Head": (8.0, 16.0 * s, 32.0 * s),
            "UpperArm_" + plant_leg: (-46.0, 14.0 * s, -22.0 * s),
            "Forearm_" + plant_leg: (-102.0, 0.0, 22.0 * s),
            "UpperArm_" + kick_leg: (36.0, -18.0 * s, 36.0 * s),
            "Forearm_" + kick_leg: (-28.0, 0.0, -12.0 * s),
            "Thigh_" + plant_leg: (-8.0, 18.0 * s, 66.0 * s),
            "Shin_" + plant_leg: (16.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-8.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-64.0, -72.0 * s, -14.0 * s),
            "Shin_" + kick_leg: (2.0, 0.0, 0.0),
            "Foot_" + kick_leg: (30.0, 0.0, 0.0),
        }
        # Controlled rotational follow-through & fast re-chamber.
        follow = {
            "Hips": (-6.0, -12.0 * s, -64.0 * s),
            "Spine": (-2.0, -6.0 * s, 10.0 * s),
            "Chest": (2.0, -6.0 * s, 16.0 * s),
            "Neck": (2.0, 6.0 * s, 16.0 * s),
            "Head": (4.0, 8.0 * s, 22.0 * s),
            "UpperArm_" + plant_leg: (-44.0, 10.0 * s, -18.0 * s),
            "Forearm_" + plant_leg: (-94.0, 0.0, 16.0 * s),
            "UpperArm_" + kick_leg: (10.0, -10.0 * s, 24.0 * s),
            "Forearm_" + kick_leg: (-68.0, 0.0, -14.0 * s),
            "Thigh_" + plant_leg: (-12.0, 10.0 * s, 50.0 * s),
            "Shin_" + plant_leg: (24.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-10.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-48.0, -66.0 * s, -6.0 * s),
            "Shin_" + kick_leg: (98.0, 0.0, 0.0),
            "Foot_" + kick_leg: (10.0, 0.0, 0.0),
        }
        # Heavy grounded landing pre-coiled slightly into the next opposite-side combo step.
        plant_absorb = {
            "Hips": (11.0, 0.0, -18.0 * s),
            "Spine": (6.0, 0.0, 4.0 * s),
            "Chest": (10.0, 0.0, 8.0 * s),
            "Neck": (-5.0, 0.0, 4.0 * s),
            "Head": (-8.0, 0.0, 6.0 * s),
            "UpperArm_" + plant_leg: (-36.0, 6.0 * s, -16.0 * s),
            "Forearm_" + plant_leg: (-82.0, 0.0, 12.0 * s),
            "UpperArm_" + kick_leg: (-24.0, -6.0 * s, 18.0 * s),
            "Forearm_" + kick_leg: (-86.0, 0.0, -12.0 * s),
            "Thigh_" + plant_leg: (-22.0, -4.0 * s, -4.0 * s),
            "Shin_" + plant_leg: (42.0, 0.0, 0.0),
            "Foot_" + plant_leg: (-18.0, 0.0, 0.0),
            "Thigh_" + kick_leg: (-24.0, 4.0 * s, 6.0 * s),
            "Shin_" + kick_leg: (46.0, 0.0, 0.0),
            "Foot_" + kick_leg: (-20.0, 0.0, 0.0),
        }

        if t < 0.10:
            u = t / 0.10
            pose = dict(stance)
            loc = (0.0, 0.0, -0.048 - 0.006 * sin(u * pi))
        elif t < 0.28:
            u = (t - 0.10) / 0.18
            ease = 1.0 - (1.0 - min(1.0, u * 1.15)) ** 3
            pose = _lerp_pose(stance, compress, ease)
            loc = (0.015 * s * ease, 0.012 * ease, -0.048 - 0.088 * ease)
        elif t < 0.42:
            u = (t - 0.28) / 0.14
            ease = smooth(u)
            pose = _lerp_pose(compress, chamber, ease)
            loc = (-0.025 * s * ease, -0.010 * ease, -0.136 + 0.112 * ease)
        elif t < 0.48:
            # Explosive 2-frame whip snap from sideways chamber to full horizontal roundhouse extension.
            u = (t - 0.42) / 0.06
            snap = pow(max(0.0, min(1.0, u)), 0.36)
            pose = _lerp_pose(chamber, impact, snap)
            loc = (-0.025 * s - 0.018 * s * snap, -0.010 - 0.024 * snap, -0.024 + 0.010 * snap)
        elif t < 0.58:
            # Crisp 2-frame peak impact hold with rotational force tremor.
            u = (t - 0.48) / 0.10
            pose = dict(impact)
            tremor = sin(u * pi * 3.0) * (1.0 - u) * 1.6
            pose["Thigh_" + kick_leg] = (
                impact["Thigh_" + kick_leg][0] - tremor,
                impact["Thigh_" + kick_leg][1],
                impact["Thigh_" + kick_leg][2] - tremor * 0.8 * s,
            )
            loc = (-0.043 * s, -0.034, -0.014)
        elif t < 0.70:
            u = (t - 0.58) / 0.12
            ease = smooth(u)
            pose = _lerp_pose(impact, follow, ease)
            loc = (-0.043 * s + 0.020 * s * ease, -0.034 + 0.020 * ease, -0.014 - 0.014 * ease)
        elif t < 0.82:
            u = (t - 0.70) / 0.12
            ease = smooth(u)
            pose = _lerp_pose(follow, plant_absorb, ease)
            loc = (-0.023 * s * (1.0 - ease), -0.014 * (1.0 - ease), -0.028 - 0.060 * ease)
        else:
            u = (t - 0.82) / 0.18
            ease = smooth(u)
            pose = _lerp_pose(plant_absorb, stance, ease)
            loc = (0.0, 0.0, -0.088 + 0.040 * ease)

        # Delayed overlapping rotational cloth trail (scarf & poncho lag behind the horizontal whip).
        rot_whip = 0.0
        if 0.45 <= t <= 0.80:
            wu = (t - 0.45) / 0.35
            rot_whip = sin(wu * pi) * (1.0 - wu * 0.25)
        settle_wave = 0.0
        if 0.74 <= t <= 1.0:
            su = (t - 0.74) / 0.26
            settle_wave = sin(su * pi) * (1.0 - su * 0.5)

        for i in range(1, 4):
            lag = i * 0.04
            t_lag = max(0.0, t - lag)
            wave = sin(t_lag * 4.0 * pi) * 4.0
            # Trail opposite to hip rotation (+Z trails behind -Z right-kick whip).
            trail_z = (22.0 + i * 11.0) * s * rot_whip - (8.0 + i * 3.0) * s * settle_wave
            trail_y = (10.0 + i * 6.0) * s * rot_whip
            pose[f"ScarfLong{i}"] = (10.0 * rot_whip + wave, trail_y, trail_z)
            pose[f"ScarfSecond{i}"] = (8.0 * rot_whip - wave * 0.6, trail_y * 0.85, trail_z * 0.9)
            pose[f"ScarfWind{i}"] = (6.0 * rot_whip, (16.0 + i * 7.0) * s * rot_whip + wave, trail_z * 0.6)

        pose["PonchoFront"] = (-12.0 * rot_whip - 4.0, 10.0 * s * rot_whip, 14.0 * s * rot_whip)
        pose["PonchoBack"] = (16.0 * rot_whip + 4.0, -10.0 * s * rot_whip, 18.0 * s * rot_whip)
        return pose, loc

    return sample


def ushiro_mawashi_geri(t):
    """Sakuga-timed 360-degree Ushiro Mawashi Geri (spinning reverse roundhouse finisher, light_3).

    Spins clockwise from above (+Z: 0 -> 360 deg) with asymmetric sakuga angular timing:
      0.00-0.11 : Grounded combat stance / coiled entry (blends cleanly out of light_2's +Z momentum)
      0.11-0.26 : Rotational anticipation compression (-14 -> +28 deg)
      0.26-0.43 : Explosive backward rotation into compact back-turned tuck (+28 -> +178 deg, back to camera!)
      0.43-0.50 : Minimal in-between whip outward into heel-led reverse sweep (+178 -> +264 deg)
      0.50-0.59 : Crisp 2-frame heel-led impact hold (+264 -> +278 deg, expansive striking silhouette)
      0.59-0.78 : Controlled follow-through & rotational deceleration (+278 -> +354 deg, trailing cloth!)
      0.78-1.00 : Grounded two-foot plant, momentum absorption & settle (+354 -> +360 deg)
    """
    stance = {
        "Hips": (6.0, 0.0, 8.0),
        "Spine": (4.0, 0.0, -2.0),
        "Chest": (6.0, 0.0, -6.0),
        "Neck": (-4.0, 0.0, 0.0),
        "Head": (-6.0, 0.0, -4.0),
        "UpperArm_L": (-36.0, 6.0, -14.0),
        "Forearm_L": (-84.0, 0.0, 14.0),
        "UpperArm_R": (-30.0, -6.0, 16.0),
        "Forearm_R": (-88.0, 0.0, -14.0),
        "Thigh_L": (-18.0, -4.0, -4.0),
        "Shin_L": (34.0, 0.0, 0.0),
        "Foot_L": (-14.0, 0.0, 0.0),
        "Thigh_R": (-14.0, 4.0, 4.0),
        "Shin_R": (28.0, 0.0, 0.0),
        "Foot_R": (-12.0, 0.0, 0.0),
    }
    compress = {
        "Hips": (16.0, -4.0, -8.0),
        "Spine": (10.0, 0.0, 6.0),
        "Chest": (14.0, 0.0, 14.0),
        "Neck": (-8.0, 0.0, 12.0),
        "Head": (-12.0, 0.0, 22.0),
        "UpperArm_L": (-48.0, 12.0, -16.0),
        "Forearm_L": (-98.0, 0.0, 22.0),
        "UpperArm_R": (-24.0, -12.0, 22.0),
        "Forearm_R": (-104.0, 0.0, -20.0),
        "Thigh_L": (-34.0, -4.0, -6.0),
        "Shin_L": (64.0, 0.0, 0.0),
        "Foot_L": (-26.0, 0.0, 0.0),
        "Thigh_R": (-28.0, 4.0, 8.0),
        "Shin_R": (56.0, 0.0, 0.0),
        "Foot_R": (-22.0, 0.0, 0.0),
    }
    # Compact back-turned tuck (Root Z ~ 178 deg: back clearly faces camera/target, limbs pulled tight to core).
    back_tuck = {
        "Hips": (12.0, -8.0, 6.0),
        "Spine": (10.0, -4.0, 10.0),
        "Chest": (14.0, -4.0, 18.0),
        "Neck": (-4.0, 4.0, 18.0),
        "Head": (-6.0, 6.0, 28.0),  # Spotting target over right shoulder!
        "UpperArm_L": (-56.0, 16.0, -10.0),
        "Forearm_L": (-110.0, 0.0, 26.0),
        "UpperArm_R": (-42.0, -16.0, 14.0),
        "Forearm_R": (-112.0, 0.0, -24.0),
        "Thigh_L": (-16.0, -4.0, 0.0),
        "Shin_L": (28.0, 0.0, 0.0),
        "Foot_L": (-12.0, 0.0, 0.0),
        "Thigh_R": (-46.0, -24.0, -8.0),
        "Shin_R": (118.0, 0.0, 0.0),
        "Foot_R": (-22.0, 0.0, 0.0),
    }
    # Expansive heel-led Ushiro Mawashi Geri impact (Root Z ~ 266 deg: right leg sweeping straight across front!).
    impact = {
        "Hips": (10.0, -24.0, -6.0),
        "Spine": (14.0, -12.0, -8.0),
        "Chest": (18.0, -14.0, -16.0),
        "Neck": (-8.0, 10.0, 18.0),
        "Head": (-10.0, 14.0, 28.0),
        "UpperArm_L": (-36.0, 18.0, -34.0),
        "Forearm_L": (-76.0, 0.0, 18.0),
        "UpperArm_R": (42.0, -18.0, 38.0),
        "Forearm_R": (-24.0, 0.0, -10.0),
        "Thigh_L": (-10.0, 14.0, 0.0),
        "Shin_L": (18.0, 0.0, 0.0),
        "Foot_L": (-8.0, 0.0, 0.0),
        # Sweeping straight horizontal heel-led reverse roundhouse leg (high, unmistakable silhouette!).
        "Thigh_R": (-26.0, -90.0, 6.0),
        "Shin_R": (2.0, 0.0, 0.0),
        "Foot_R": (-30.0, 0.0, 0.0),  # Dorsiflexed heel-led strike!
    }
    # Controlled rotational follow-through contraction before landing.
    follow = {
        "Hips": (10.0, -10.0, 4.0),
        "Spine": (8.0, -4.0, -6.0),
        "Chest": (10.0, -4.0, -12.0),
        "Neck": (-4.0, 4.0, 6.0),
        "Head": (-6.0, 4.0, 10.0),
        "UpperArm_L": (-38.0, 12.0, -24.0),
        "Forearm_L": (-86.0, 0.0, 16.0),
        "UpperArm_R": (16.0, -10.0, 28.0),
        "Forearm_R": (-64.0, 0.0, -14.0),
        "Thigh_L": (-16.0, 6.0, 0.0),
        "Shin_L": (30.0, 0.0, 0.0),
        "Foot_L": (-14.0, 0.0, 0.0),
        "Thigh_R": (-32.0, -52.0, 4.0),
        "Shin_R": (96.0, 0.0, 0.0),
        "Foot_R": (-14.0, 0.0, 0.0),
    }
    plant_absorb = {
        "Hips": (13.0, 0.0, 6.0),
        "Spine": (8.0, 0.0, -2.0),
        "Chest": (12.0, 0.0, -6.0),
        "Neck": (-6.0, 0.0, 0.0),
        "Head": (-10.0, 0.0, 0.0),
        "UpperArm_L": (-36.0, 6.0, -16.0),
        "Forearm_L": (-82.0, 0.0, 14.0),
        "UpperArm_R": (-24.0, -6.0, 20.0),
        "Forearm_R": (-86.0, 0.0, -14.0),
        "Thigh_L": (-24.0, -4.0, -4.0),
        "Shin_L": (46.0, 0.0, 0.0),
        "Foot_L": (-20.0, 0.0, 0.0),
        "Thigh_R": (-26.0, 4.0, 4.0),
        "Shin_R": (48.0, 0.0, 0.0),
        "Foot_R": (-20.0, 0.0, 0.0),
    }

    # Asymmetric sakuga angular trajectory across the full 360-degree spin (Root Z: 0 -> 360 deg).
    if t < 0.11:
        u = t / 0.11
        pose = dict(stance)
        root_yaw = -10.0 * smooth(u)
        loc = (0.0, 0.0, -0.048 - 0.008 * sin(u * pi))
    elif t < 0.26:
        u = (t - 0.11) / 0.15
        ease = 1.0 - (1.0 - min(1.0, u * 1.15)) ** 3
        pose = _lerp_pose(stance, compress, ease)
        root_yaw = -10.0 + 38.0 * ease  # -> +28 deg
        loc = (0.0, 0.015 * ease, -0.048 - 0.088 * ease)
    elif t < 0.43:
        # Explosive acceleration into back-turned compact tuck (back clearly revealed at ~178 deg!).
        u = (t - 0.26) / 0.17
        accel = pow(u, 1.35)
        pose = _lerp_pose(compress, back_tuck, smooth(u))
        root_yaw = 28.0 + 150.0 * accel  # -> +178 deg
        loc = (0.0, 0.015 * (1.0 - u), -0.136 + 0.110 * smooth(u))
    elif t < 0.50:
        # Ultra-fast explosive whip outward (minimal in-betweens!) across the reverse sweep arc.
        u = (t - 0.43) / 0.07
        snap = pow(max(0.0, min(1.0, u)), 0.42)
        pose = _lerp_pose(back_tuck, impact, snap)
        root_yaw = 178.0 + 88.0 * snap  # -> +266 deg
        loc = (-0.020 * snap, -0.020 * snap, -0.026 + 0.012 * snap)
    elif t < 0.59:
        # Crisp 1-2 frame heel-led peak impact hold with subtle recoil tremor.
        u = (t - 0.50) / 0.09
        pose = dict(impact)
        tremor = sin(u * pi * 3.0) * (1.0 - u) * 1.5
        pose["Thigh_R"] = (impact["Thigh_R"][0], impact["Thigh_R"][1] - tremor, impact["Thigh_R"][2])
        root_yaw = 266.0 + 14.0 * u  # -> +280 deg
        loc = (-0.020, -0.020, -0.014)
    elif t < 0.78:
        # Controlled follow-through rotation & smooth deceleration.
        u = (t - 0.59) / 0.19
        decel = 1.0 - (1.0 - u) ** 2.2
        pose = _lerp_pose(impact, follow, smooth(u))
        root_yaw = 280.0 + 72.0 * decel  # -> +352 deg
        loc = (-0.020 * (1.0 - u), -0.020 * (1.0 - u), -0.014 - 0.022 * decel)
    elif t < 0.88:
        # Both feet plant solidly & absorb remaining rotational momentum.
        u = (t - 0.78) / 0.10
        ease = smooth(u)
        pose = _lerp_pose(follow, plant_absorb, ease)
        root_yaw = 352.0 + 8.0 * ease  # -> +360 deg
        loc = (0.0, 0.0, -0.036 - 0.056 * ease)
    else:
        # Smooth recovery settle back into balanced combat stance.
        u = (t - 0.88) / 0.12
        ease = smooth(u)
        pose = _lerp_pose(plant_absorb, stance, ease)
        root_yaw = 360.0
        loc = (0.0, 0.0, -0.092 + 0.044 * ease)

    pose["Root"] = (0.0, 0.0, root_yaw)

    # Exaggerated delayed rotational cloth trail: scarf & poncho continue spinning briefly past body decel!
    spin_trail = 0.0
    if 0.30 <= t <= 0.90:
        su = (t - 0.30) / 0.60
        spin_trail = sin(su * pi) * (1.0 - su * 0.22)
    overshoot = 0.0
    if 0.72 <= t <= 1.0:
        ou = (t - 0.72) / 0.28
        overshoot = sin(ou * pi) * (1.0 - ou * 0.45)

    for i in range(1, 4):
        lag = i * 0.045
        t_lag = max(0.0, t - lag)
        wave = sin(t_lag * 5.0 * pi) * 4.5
        # Negative Z lags behind the positive +Z clockwise 360 spin, flaring outward with centrifugal lift!
        trail_z = -(26.0 + i * 13.0) * spin_trail + (12.0 + i * 5.0) * overshoot
        lift_x = (14.0 + i * 7.0) * spin_trail
        pose[f"ScarfLong{i}"] = (lift_x + wave, -12.0 * spin_trail, trail_z)
        pose[f"ScarfSecond{i}"] = (lift_x * 0.9 - wave * 0.6, -10.0 * spin_trail, trail_z * 0.92)
        pose[f"ScarfWind{i}"] = (lift_x * 0.7, -(18.0 + i * 8.0) * spin_trail + wave, trail_z * 0.7)

    pose["PonchoFront"] = (-18.0 * spin_trail - 4.0, -10.0 * spin_trail, -22.0 * spin_trail + 10.0 * overshoot)
    pose["PonchoBack"] = (22.0 * spin_trail + 4.0, 10.0 * spin_trail, -24.0 * spin_trail + 10.0 * overshoot)
    return pose, loc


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
    ]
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


def main():
    body = clean_mesh()
    bpy.ops.object.select_all(action="DESELECT")
    rig, chains = create_armature()
    skin(body, rig, chains)
    assert {s.material.name for s in body.material_slots} == EXPECTED_SLOTS
    bpy.context.scene.render.fps = FPS
    manifest = animate(rig)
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
