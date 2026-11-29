"""T-048: the Ronin Shinobi skeleton.

It is T-046's 30-bone body skeleton (docs/tech/model-body-gap.md) with five-finger hands of three
bones per finger, so hand seals work (the ninjutsu pose on the master sheet, and T-028's hand
signs): 54 bones. Cloth and armour chains are added by each part when it reaches D5.

Conventions match the Shinobi rig, so the mocap retarget and the hand-keyed clips carry over:
Blender Z-up, front -Y, and the `_L` bones sit at -X.
"""
import math

import bpy
from mathutils import Vector

SIDES = (("L", -1.0), ("R", 1.0))
HEIGHT = 1.78  # before LEG_STRETCH; the design: about 175-185 cm, 7.5-8 heads
# T-049: the human asked for slightly longer legs for a sleeker, more angular figure. Heights
# between the ankle and the hip joint stretch by this factor (the knee stays at mid-leg) and
# everything above the hips moves up by the same amount. build.py applies it to the finished rest
# pose (body, garments, every bone) so no part has to be retuned. 1.08 adds about 7 cm. Pieces that
# hang from the hips (skirt panels, obi, rope and tassels) move up rigidly instead of stretching, so
# more leg shows below the hems: that is what reads as longer legs.
LEG_STRETCH = 1.08
ANKLE_Z, HIP_Z = 0.09, 0.95


def stretch_z(z):
    if z <= ANKLE_Z:
        return z
    if z <= HIP_Z:
        return ANKLE_Z + (z - ANKLE_Z) * LEG_STRETCH
    return z + (HIP_Z - ANKLE_Z) * (LEG_STRETCH - 1)
FINGERS = {  # name: (offset across the knuckles toward the back of the hand, palm length, segment lengths)
    "Index": (-0.028, 0.088, (0.04, 0.026, 0.021)),
    "Middle": (-0.009, 0.09, (0.044, 0.029, 0.022)),
    "Ring": (0.01, 0.086, (0.041, 0.027, 0.021)),
    "Pinky": (0.027, 0.078, (0.032, 0.021, 0.019)),
}
THUMB = (0.035, 0.03, 0.026)


def arm_axes(x):
    """Unit vectors for an A-pose arm on side x: along the arm, and the palm's inward normal."""
    along = Vector((x * math.cos(math.radians(45)), 0, -math.sin(math.radians(45))))
    palm = Vector((-x * math.sin(math.radians(45)), 0, -math.cos(math.radians(45))))
    return along, palm


def joints():
    """Joint positions: human centres from T-045, a relaxed A-pose with arms 45 degrees down."""
    j = {"root": (0, 0, 0), "hips": (0, 0, 0.95), "spine": (0, 0, 1.06), "chest": (0, 0, 1.22),
         "chest_top": (0, 0, 1.43), "neck": (0, -0.005, 1.45), "head": (0, -0.012, 1.55),
         "head_top": (0, -0.012, 1.775)}
    for s, x in SIDES:
        along, palm = arm_axes(x)
        shoulder = Vector((x * 0.19, 0.0, 1.42))
        elbow = shoulder + along * 0.295
        wrist = elbow + along * 0.265
        j.update({"clavicle_" + s: (x * 0.02, -0.03, 1.41), "shoulder_" + s: tuple(shoulder),
                  "elbow_" + s: tuple(elbow), "forearm_mid_" + s: tuple((elbow + wrist) / 2),
                  "wrist_" + s: tuple(wrist), "palm_" + s: tuple(wrist + along * 0.05),
                  "hip_" + s: (x * 0.085, 0, 0.93), "knee_" + s: (x * 0.09, -0.01, 0.51),
                  "ankle_" + s: (x * 0.095, 0.01, 0.09), "ball_" + s: (x * 0.1, -0.11, 0.025),
                  "toe_" + s: (x * 0.1, -0.175, 0.02)})
        for name, (across, palm_len, segments) in FINGERS.items():
            p = wrist + along * palm_len + Vector((0, across, 0))
            j[f"{name.lower()}0_{s}"] = tuple(p)
            for k, length in enumerate(segments, 1):
                p = p + along * length
                j[f"{name.lower()}{k}_{s}"] = tuple(p)
        thumb_dir = (along * 0.55 + Vector((0, -0.75, 0)) + palm * 0.2).normalized()
        p = wrist + along * 0.022 + Vector((0, -0.022, 0)) + palm * 0.01
        j["thumb0_" + s] = tuple(p)
        for k, length in enumerate(THUMB, 1):
            p = p + thumb_dir * length
            j[f"thumb{k}_{s}"] = tuple(p)
    return {k: Vector(v) for k, v in j.items()}


def bones():
    """(name, head joint, tail joint, parent) for every bone."""
    out = [("Root", "root", None, None), ("Hips", "hips", "spine", "Root"), ("Spine", "spine", "chest", "Hips"),
           ("Chest", "chest", "chest_top", "Spine"), ("Neck", "neck", "head", "Chest"),
           ("Head", "head", "head_top", "Neck")]
    for s, _x in SIDES:
        out += [("Clavicle_" + s, "clavicle_" + s, "shoulder_" + s, "Chest"),
                ("UpperArm_" + s, "shoulder_" + s, "elbow_" + s, "Clavicle_" + s),
                ("Forearm_" + s, "elbow_" + s, "forearm_mid_" + s, "UpperArm_" + s),
                ("ForearmTwist_" + s, "forearm_mid_" + s, "wrist_" + s, "Forearm_" + s),
                ("Hand_" + s, "wrist_" + s, "palm_" + s, "ForearmTwist_" + s)]
        for finger in ("Thumb", *FINGERS):
            for k in (1, 2, 3):
                parent = "Hand_" + s if k == 1 else f"{finger}{k - 1}_{s}"
                out.append((f"{finger}{k}_{s}", f"{finger.lower()}{k - 1}_{s}", f"{finger.lower()}{k}_{s}", parent))
        out += [("Thigh_" + s, "hip_" + s, "knee_" + s, "Hips"), ("Shin_" + s, "knee_" + s, "ankle_" + s, "Thigh_" + s),
                ("Foot_" + s, "ankle_" + s, "ball_" + s, "Shin_" + s), ("Toe_" + s, "ball_" + s, "toe_" + s, "Foot_" + s)]
    return out


def build_armature(j):
    data = bpy.data.armatures.new("RoninSkeleton")
    rig = bpy.data.objects.new("RoninRig", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in bones():
        bone = data.edit_bones.new(name)
        bone.head = j[head]
        bone.tail = j[tail] if tail else j[head] + Vector((0, 0, 0.2))
        if parent:
            bone.parent = data.edit_bones[parent]
            bone.use_connect = False
        side = name[-1]
        if name.startswith(("Hand", "Thumb", "Index", "Middle", "Ring", "Pinky")):
            # Local Z on the palm's inward normal, so local X runs along the knuckles and a
            # positive turn about X curls the finger into the palm.
            bone.align_roll(arm_axes(-1.0 if side == "L" else 1.0)[1])
        bone.use_deform = name != "Root"
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig
