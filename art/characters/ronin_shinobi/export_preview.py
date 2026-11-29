"""Create a portable Phase 0 GLB from the saved Blender study.
    blender -b art/characters/ronin_shinobi/ronin_phase0.blend -P art/characters/ronin_shinobi/export_preview.py
The Blender scene keeps its procedural textile shading. The GLB uses the shared base dyes and
packed brocade textures supported by glTF, with the same rig and palm-strike action.
"""
from pathlib import Path
import bpy


def export():
    directory = Path(bpy.data.filepath).parent
    rig = bpy.data.objects["RoninRig"]
    meshes = [o for o in bpy.context.scene.objects if o.parent == rig and o.type == "MESH" and not o.hide_render]
    for mat in {slot.material for o in meshes for slot in o.material_slots if slot.material}:
        shader = mat.node_tree.nodes.get("Principled BSDF")
        base = shader.inputs["Base Color"]
        if base.links and base.links[0].from_node.type != "TEX_IMAGE":
            mat.node_tree.links.remove(base.links[0])
            base.default_value = mat.diffuse_color
        bump = shader.inputs["Normal"]
        if bump.links:
            mat.node_tree.links.remove(bump.links[0])
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig, *meshes]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(directory / "ronin_phase0.glb"),
        use_selection=True,
        export_apply=True,
        export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="Palm_Strike",
        export_rest_position_armature=True,
        export_extras=True,
    )


if __name__ == "__main__":
    export()
