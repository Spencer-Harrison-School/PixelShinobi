"""Blender visual QA of generated mesh using the original game's animation clips."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(REPO / "game/actors/player/model/triposg_trial/ronin_triposg_rigged.glb"))
rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
mesh = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.parent == rig)
for track in rig.animation_data.nla_tracks:
    track.mute = True
samples = [("idle-loop", 0.0), ("run-loop", 0.2), ("light_1", 0.40),
           ("dash", 0.5), ("weave_up", 0.75), ("tool_sword_strike", 0.5)]
copies = []
for index, (clip, phase) in enumerate(samples):
    action = bpy.data.actions[clip]
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    frame = action.frame_range[0] + phase * (action.frame_range[1] - action.frame_range[0])
    bpy.context.scene.frame_set(int(frame), subframe=frame % 1)
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    evaluated = mesh.evaluated_get(graph)
    data = bpy.data.meshes.new_from_object(evaluated, depsgraph=graph)
    data.transform(mesh.matrix_world)
    data.materials.clear()
    obj = bpy.data.objects.new(clip, data)
    bpy.context.collection.objects.link(obj)
    obj.location = ((index % 3 - 1) * 2.3, 0, (1 - index // 3) * 2.7)
    obj.rotation_euler.z = math.radians(-20)
    copies.append(obj)
    text = bpy.data.curves.new("label", "FONT")
    text.body, text.align_x, text.size = clip.replace("-loop", ""), "CENTER", 0.17
    label = bpy.data.objects.new(clip + " label", text)
    bpy.context.collection.objects.link(label)
    label.location = ((index % 3 - 1) * 2.3, -1, (1 - index // 3) * 2.7 - 0.2)
    label.rotation_euler.x = math.pi / 2
for obj in list(bpy.data.objects):
    if obj not in copies and obj.type != "FONT":
        bpy.data.objects.remove(obj, do_unlink=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "SINGLE"
scene.display.shading.single_color = (0.6, 0.62, 0.65)
scene.display.shading.show_shadows = False
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "BOTH"
scene.display.shading.show_object_outline = False
scene.display.shading.background_type = "WORLD"
scene.world = bpy.data.worlds.new("RigReviewWorld")
scene.world.color = (0.05, 0.055, 0.065)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
bpy.context.collection.objects.link(camera)
camera.location = (0, -16, 2.3)
camera.rotation_euler = (Vector((0, 0, 2.3)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type, camera.data.ortho_scale = "ORTHO", 7.6
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1600, 1200
scene.render.resolution_percentage = 100
scene.render.filepath = str(HERE / "output/rig_pose_review.png")
bpy.ops.render.render(write_still=True)
