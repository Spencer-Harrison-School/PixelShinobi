"""Render both models in Blender with identical clay shading, height and camera.

blender --background --python art/characters/triposg_trial/render_comparison.py
"""
import math
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]


def import_meshes(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = set(bpy.data.objects) - before
    rigs = [obj for obj in imported if obj.type == "ARMATURE"]
    for rig in rigs:
        rig.animation_data_clear()
        for bone in rig.pose.bones:
            bone.matrix_basis.identity()
        bpy.context.view_layer.update()
        # A-pose approximates the supplied reference, leaving the existing rig intact.
        for side, direction in (("L", -1), ("R", 1)):
            for name in ("UpperArm_", "Forearm_"):
                bone = rig.pose.bones.get(name + side)
                if bone:
                    aim = Vector((direction * 0.68, -0.03, -0.74)).normalized()
                    rotation = (bone.tail - bone.head).normalized().rotation_difference(aim)
                    from mathutils import Matrix
                    head = bone.head.copy()
                    bone.matrix = Matrix.Translation(head) @ rotation.to_matrix().to_4x4() @ Matrix.Translation(-head) @ bone.matrix
                    bpy.context.view_layer.update()
    meshes = []
    bone_shapes = {bone.custom_shape for rig in rigs for bone in rig.pose.bones if bone.custom_shape}
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in imported:
        if obj.type == "MESH" and obj not in bone_shapes:
            evaluated = obj.evaluated_get(graph)
            mesh = bpy.data.meshes.new_from_object(evaluated, depsgraph=graph)
            mesh.transform(obj.matrix_world)
            copy = bpy.data.objects.new(obj.name + "_clay", mesh)
            bpy.context.collection.objects.link(copy)
            meshes.append(copy)
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)
    return meshes


def arrange(meshes, row):
    points = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
    low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    factor = 1.85807474 / (high.z - low.z)
    center = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
    for obj in meshes:
        for vertex in obj.data.vertices:
            vertex.co = (vertex.co - center) * factor
        obj.data.materials.clear()
    for column, angle in enumerate((0, -45, -90, -180)):
        pivot = bpy.data.objects.new("view", None)
        bpy.context.collection.objects.link(pivot)
        pivot.location = ((column - 1.5) * 2.15, 0, row * 2.6 + 0.2)
        pivot.rotation_euler.z = math.radians(angle)
        for obj in meshes:
            clone = bpy.data.objects.new(obj.name, obj.data)
            bpy.context.collection.objects.link(clone)
            clone.parent = pivot
    for obj in meshes:
        bpy.data.objects.remove(obj, do_unlink=True)


def text(label, location, size=0.13):
    curve = bpy.data.curves.new("label", "FONT")
    curve.body, curve.size, curve.align_x = label, size, "CENTER"
    obj = bpy.data.objects.new(label, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler.x = math.pi / 2


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
arrange(import_meshes(ROOT / "game/actors/player/model/shinobi_mage.glb"), 1)
arrange(import_meshes(HERE / "output/ronin_triposg_60k.glb"), 0)
text("CURRENT PLAYER - existing rig in approximate A-pose", (0, -0.5, 4.92), 0.18)
text("TRIPOSG - 60,000 triangles / unrigged / no textures", (0, -0.5, 2.32), 0.18)
for column, label in enumerate(("FRONT", "THREE-QUARTER", "SIDE", "BACK")):
    text(label, ((column - 1.5) * 2.15, -0.5, -0.08))
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.studiolight_rotate_z = 0.4
scene.display.shading.color_type = "SINGLE"
scene.display.shading.single_color = (0.62, 0.63, 0.66)
scene.display.shading.show_shadows = False  # Labels must not cast lettering onto the hoods.
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "BOTH"
scene.display.shading.show_object_outline = False
scene.display.shading.background_type = "WORLD"
scene.world.color = (0.055, 0.06, 0.075)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
bpy.context.collection.objects.link(camera)
camera.location = (0, -16, 2.45)
camera.rotation_euler = (Vector((0, 0, 2.45)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type, camera.data.ortho_scale = "ORTHO", 8.9
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1800, 1120
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = str(HERE / "output/comparison_clay.png")
bpy.ops.render.render(write_still=True)
