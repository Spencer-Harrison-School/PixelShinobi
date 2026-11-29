"""T-048: flat toon preview, close to the game's look (StylizedMaterial's light bands plus the
edge pass's ink lines) and to the concept sheet.

Every material becomes three flat bands of its base colour (shadow, mid, lit). The light term is
a half-Lambert of the world normal against a fixed key direction, computed in the shader: scene
lights were ignored by EEVEE in background renders here, and this is how flat game toon shading
works anyway. Every mesh gets an ink outline: an inverted, back-face-culled shell.
"""
import bpy

BANDS = ((0.0, 0.42), (0.47, 0.8), (0.8, 1.35))  # (half-Lambert level where a band starts, brightness)
KEY = (-0.613, -0.494, 0.593)  # toward the key light: upper left and in front, as on the sheet
INK = (0.035, 0.03, 0.045, 1.0)
OUTLINE = 0.0015  # metres


def _toon_material(mat):
    base = tuple(mat.diffuse_color)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    geometry = nodes.new("ShaderNodeNewGeometry")
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = KEY
    half = nodes.new("ShaderNodeMath")
    half.operation = "MULTIPLY_ADD"
    half.inputs[1].default_value = 0.5
    half.inputs[2].default_value = 0.5
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    elements = ramp.color_ramp.elements
    while len(elements) < len(BANDS):
        elements.new(0.5)
    for element, (start, value) in zip(elements, BANDS):
        element.position = start
        element.color = (value, value, value, 1.0)
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs[7].default_value = base  # B
    emit = nodes.new("ShaderNodeEmission")
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(geometry.outputs["Normal"], dot.inputs[0])
    links.new(dot.outputs["Value"], half.inputs[0])
    links.new(half.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], mix.inputs[6])  # A
    links.new(mix.outputs[2], emit.inputs[0])
    links.new(emit.outputs[0], out.inputs[0])


def _ink_material():
    mat = bpy.data.materials.get("Ink") or bpy.data.materials.new("Ink")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs[0].default_value = INK
    out = nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(emit.outputs[0], out.inputs[0])
    mat.use_backface_culling = True
    return mat


def apply(scene, objects):
    """Turn every material on `objects` toon and add ink outlines."""
    done = set()
    ink = _ink_material()
    for obj in objects:
        if obj.type != "MESH":
            continue
        for slot in obj.material_slots:
            if slot.material and slot.material.name not in done and slot.material is not ink:
                _toon_material(slot.material)
                done.add(slot.material.name)
        if "Ink" not in obj.modifiers:
            obj.data.materials.append(ink)
            shell = obj.modifiers.new("Ink", "SOLIDIFY")
            shell.thickness = OUTLINE
            shell.offset = 1.0
            shell.use_flip_normals = True
            shell.use_rim = False
            shell.material_offset = len(obj.material_slots) - 1
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    if background:
        background.inputs[1].default_value = 0.0
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
