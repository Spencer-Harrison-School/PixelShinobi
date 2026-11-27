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
        ("light_1", 0.4, False, make_strike("light_1")),
        ("light_2", 0.43, False, make_strike("light_2")),
        ("light_3", 0.6, False, make_strike("light_3")),
        ("launcher", 0.6, False, make_strike("launcher")),
        ("guard_break", 0.55, False, make_strike("guard_break")),
        ("charged_heavy", 1.0, False, make_strike("charged_heavy")),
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
        for frame in range(frames + 1):
            t = frame / frames
            pose, location = sampler(t)
            for bone in rig.pose.bones:
                bone.rotation_mode = "QUATERNION"
                world_rotation = Euler(tuple(radians(v) for v in pose.get(bone.name, (0, 0, 0))), "XYZ").to_quaternion()
                rest = bone.bone.matrix_local.to_quaternion()
                bone.rotation_quaternion = rest.inverted() @ world_rotation @ rest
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
