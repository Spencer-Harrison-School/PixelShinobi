"""T-046: a plain human base body rigged with the skeleton from T-045's spec.

    blender --background --factory-startup --python art/characters/base_body/build_base_body.py

Deliberately light: a rigged mannequin to build the redesigned character on, not a finished
model. The mesh is a Skin-modifier body grown from a joint graph, with a vertex ring every few
centimetres so every joint can bend. It is weighted automatically to a 30-bone skeleton (the
29-bone Shinobi rig minus poncho and scarf bones, plus collarbones, forearm twist, thumb, finger
chain and toes), with human joint centres. See docs/tech/model-body-gap.md.

Conventions match the Shinobi rig, so the mocap retarget works unchanged: Blender Z-up, front
-Y, and the `_L` bones sit at -X.

Writes base_body.glb (rest pose, no clips) and previews/*.png (test poses) next to this script.
"""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
SIDES = (("L", -1.0), ("R", 1.0))
RING_SPACING = 0.025  # metres between generated rings along each limb


# --- Skeleton -------------------------------------------------------------------------------

def joints():
    """Joint positions, from T-045: knee at mid-leg, hip joints 17 cm apart, shoulder joints at
    the ribcage edge (37 cm apart). A relaxed A-pose with the arms 45 degrees down."""
    j = {"root": (0, 0, 0), "hips": (0, 0, 0.95), "spine": (0, 0, 1.05), "chest": (0, 0, 1.2),
         "chest_top": (0, 0, 1.42), "neck": (0, -0.005, 1.44), "head": (0, -0.01, 1.54),
         "head_top": (0, -0.01, 1.76)}
    arm = Vector((math.cos(math.radians(45)), 0, -math.sin(math.radians(45))))
    for s, x in SIDES:
        a = Vector((x * arm.x, 0, arm.z))
        shoulder = Vector((x * 0.185, 0.0, 1.41))
        elbow = shoulder + a * 0.29
        wrist = elbow + a * 0.26
        knuckles = wrist + a * 0.09
        j.update({
            "clavicle_" + s: (x * 0.02, -0.03, 1.40), "shoulder_" + s: tuple(shoulder),
            "elbow_" + s: tuple(elbow), "forearm_mid_" + s: tuple((elbow + wrist) / 2),
            "wrist_" + s: tuple(wrist), "knuckles_" + s: tuple(knuckles),
            "finger_mid_" + s: tuple(knuckles + a * 0.045), "finger_tip_" + s: tuple(knuckles + a * 0.085),
            "thumb_" + s: tuple(wrist + a * 0.025 + Vector((0, -0.025, 0))),
            "thumb_tip_" + s: tuple(wrist + a * 0.06 + Vector((0, -0.065, 0))),
            "hip_" + s: (x * 0.085, 0, 0.93), "knee_" + s: (x * 0.09, -0.01, 0.51),
            "ankle_" + s: (x * 0.095, 0.01, 0.09), "ball_" + s: (x * 0.1, -0.11, 0.025),
            "toe_" + s: (x * 0.1, -0.175, 0.02),
        })
    return {k: Vector(v) for k, v in j.items()}


BONES = [  # name, head joint, tail joint, parent
    ("Root", "root", None, None), ("Hips", "hips", "spine", "Root"), ("Spine", "spine", "chest", "Hips"),
    ("Chest", "chest", "chest_top", "Spine"), ("Neck", "neck", "head", "Chest"), ("Head", "head", "head_top", "Neck"),
]
for _s, _x in SIDES:
    BONES += [
        ("Clavicle_" + _s, "clavicle_" + _s, "shoulder_" + _s, "Chest"),
        ("UpperArm_" + _s, "shoulder_" + _s, "elbow_" + _s, "Clavicle_" + _s),
        ("Forearm_" + _s, "elbow_" + _s, "forearm_mid_" + _s, "UpperArm_" + _s),
        ("ForearmTwist_" + _s, "forearm_mid_" + _s, "wrist_" + _s, "Forearm_" + _s),
        ("Hand_" + _s, "wrist_" + _s, "knuckles_" + _s, "ForearmTwist_" + _s),
        ("Fingers1_" + _s, "knuckles_" + _s, "finger_mid_" + _s, "Hand_" + _s),
        ("Fingers2_" + _s, "finger_mid_" + _s, "finger_tip_" + _s, "Fingers1_" + _s),
        ("Thumb_" + _s, "thumb_" + _s, "thumb_tip_" + _s, "Hand_" + _s),
        ("Thigh_" + _s, "hip_" + _s, "knee_" + _s, "Hips"),
        ("Shin_" + _s, "knee_" + _s, "ankle_" + _s, "Thigh_" + _s),
        ("Foot_" + _s, "ankle_" + _s, "ball_" + _s, "Shin_" + _s),
        ("Toe_" + _s, "ball_" + _s, "toe_" + _s, "Foot_" + _s),
    ]


def build_armature(j):
    data = bpy.data.armatures.new("BaseBodySkeleton")
    rig = bpy.data.objects.new("BaseBodyRig", data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in BONES:
        bone = data.edit_bones.new(name)
        bone.head = j[head]
        bone.tail = j[tail] if tail else j[head] + Vector((0, 0, 0.2))
        if parent:
            bone.parent = data.edit_bones[parent]
        # Fingers and thumb curl about their local X: keep X across the palm.
        if name.startswith(("Hand", "Fingers", "Thumb")):
            bone.align_roll(Vector((0, -1, 0)))
        if name in ("Root",):
            bone.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


# --- Mesh -----------------------------------------------------------------------------------

def body_graph(j):
    """(points, edges, radii): the body as a graph of skin nodes. Radii are (side, front)."""
    nodes, edges = [], []

    def node(p, r):
        nodes.append((Vector(p), r))
        return len(nodes) - 1

    def chain(points, start=None):
        """Nodes along a polyline of (position, radius), with rings every RING_SPACING."""
        prev = start
        for (a, ra), (b, rb) in zip(points, points[1:]):
            a, b = Vector(a), Vector(b)
            steps = max(1, round((b - a).length / RING_SPACING))
            for k in range(0 if prev is None else 1, steps + 1):
                t = k / steps
                i = node(a.lerp(b, t), (ra[0] + (rb[0] - ra[0]) * t, ra[1] + (rb[1] - ra[1]) * t))
                if prev is not None:
                    edges.append((prev, i))
                prev = i
        return prev

    # Branches only at two narrow nodes, so the Skin modifier's junction hulls stay small: the
    # pelvis (legs and torso) and the top of the chest (neck and arms).
    pelvis, top = (0, 0, 0.9), (0, -0.005, 1.43)
    torso = [(pelvis, (0.14, 0.1)), ((0, 0, 0.98), (0.14, 0.098)), ((0, 0, 1.06), (0.128, 0.09)),
             ((0, 0, 1.16), (0.14, 0.098)), ((0, 0, 1.27), (0.155, 0.105)), ((0, -0.005, 1.36), (0.145, 0.095)),
             (top, (0.085, 0.07))]
    neck_head = [(top, (0.085, 0.07)), ((0, -0.005, 1.47), (0.055, 0.055)), ((0, -0.01, 1.53), (0.05, 0.05)),
                 ((0, -0.015, 1.58), (0.075, 0.085)), ((0, -0.02, 1.66), (0.085, 0.1)), ((0, -0.01, 1.74), (0.07, 0.085)),
                 ((0, -0.005, 1.78), (0.02, 0.02))]
    chest_node = chain(torso)
    hips_node = 0
    chain(neck_head, chest_node)
    for s, x in SIDES:
        sh, el, fm, wr = j["shoulder_" + s], j["elbow_" + s], j["forearm_mid_" + s], j["wrist_" + s]
        kn, fmid, tip = j["knuckles_" + s], j["finger_mid_" + s], j["finger_tip_" + s]
        arm = [(top, (0.085, 0.07)), ((x * 0.1, -0.005, 1.415), (0.07, 0.065)), (tuple(sh), (0.062, 0.062)),
               (tuple(sh.lerp(el, 0.5)), (0.05, 0.05)), (tuple(el), (0.043, 0.043)), (tuple(fm), (0.04, 0.038)),
               (tuple(wr), (0.03, 0.025)), (tuple(kn), (0.045, 0.017)), (tuple(fmid), (0.042, 0.014)),
               (tuple(tip), (0.035, 0.011))]
        end = chain(arm, chest_node)
        wrist_id = min(range(len(nodes)), key=lambda i: (nodes[i][0] - wr).length)
        chain([(tuple(wr), (0.02, 0.02)), (tuple(j["thumb_" + s]), (0.016, 0.016)),
               (tuple(j["thumb_tip_" + s]), (0.011, 0.011))], wrist_id)
        hp, kn_, an, ball, toe = j["hip_" + s], j["knee_" + s], j["ankle_" + s], j["ball_" + s], j["toe_" + s]
        leg = [(pelvis, (0.14, 0.1)), (tuple(hp), (0.088, 0.09)), (tuple(hp.lerp(kn_, 0.5)), (0.07, 0.072)),
               (tuple(kn_), (0.055, 0.055)), (tuple(kn_.lerp(an, 0.4)), (0.052, 0.055)), (tuple(an), (0.037, 0.037)),
               (tuple(ball), (0.045, 0.025)), (tuple(toe), (0.04, 0.02))]
        chain(leg, hips_node)
        ankle_id = min(range(len(nodes)), key=lambda i: (nodes[i][0] - an).length)
        chain([(tuple(an), (0.035, 0.035)), (tuple(an + Vector((0, 0.05, -0.055))), (0.032, 0.03))], ankle_id)
        del end
    return nodes, edges


def build_body(j):
    nodes, edges = body_graph(j)
    mesh = bpy.data.meshes.new("BaseBody")
    mesh.from_pydata([tuple(p) for p, _r in nodes], edges, [])
    body = bpy.data.objects.new("BaseBody", mesh)
    bpy.context.collection.objects.link(body)
    skin = body.modifiers.new("Skin", "SKIN")
    skin.use_smooth_shade = True
    for i, (_p, r) in enumerate(nodes):
        mesh.skin_vertices[0].data[i].radius = r
    mesh.skin_vertices[0].data[0].use_root = True
    body.modifiers.new("Smooth", "SUBSURF").levels = 1
    bpy.context.view_layer.objects.active = body
    for m in list(body.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return body


def skin_to(body, rig):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = {g.index: g.name for g in body.vertex_groups}
    missing = [v.index for v in body.data.vertices if not any(g.weight > 0 for g in v.groups)]
    # Heat weighting can miss a few vertices in tight corners: give them their nearest bone.
    for i in missing:
        p = body.data.vertices[i].co
        best = min(rig.data.bones, key=lambda b: _seg_dist(p, b.head_local, b.tail_local) if b.use_deform else 9)
        body.vertex_groups[best.name].add([i], 1.0, "REPLACE")
    del names
    return len(missing)


def _seg_dist(p, a, b):
    d = b - a
    t = max(0.0, min(1.0, (p - a).dot(d) / max(1e-9, d.length_squared)))
    return (p - (a + d * t)).length


# --- Test poses -----------------------------------------------------------------------------

def _pb(rig, name):
    return rig.pose.bones[name]


def turn(rig, name, axis, degrees):
    """Rotate a bone about a world axis through its head; its children follow."""
    pb = _pb(rig, name)
    m = pb.matrix.copy()
    head = m.translation.copy()
    r = Matrix.Rotation(math.radians(degrees), 4, Vector(axis).normalized())
    pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ m
    bpy.context.view_layer.update()


def aim(rig, name, direction):
    """Swing a bone so it points along a world direction."""
    pb = _pb(rig, name)
    current = (pb.tail - pb.head).normalized()
    q = current.rotation_difference(Vector(direction).normalized())
    turn(rig, name, q.axis, math.degrees(q.angle))


def curl(rig, name, degrees):
    """Bend a finger, thumb or toe bone about its own X axis (across the palm or sole)."""
    pb = _pb(rig, name)
    turn(rig, name, pb.matrix.to_3x3() @ Vector((1, 0, 0)), degrees)


def fist(rig, s):
    for bone in ("Fingers1_", "Fingers2_"):
        curl(rig, bone + s, 95)
    curl(rig, "Thumb_" + s, 60)


def reset(rig):
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


def pose_cross(rig):
    """A rear-hand cross: hips and ribs turn, the collarbone pushes the shoulder forward."""
    turn(rig, "Hips", (0, 0, 1), -20)
    turn(rig, "Chest", (0, 0, 1), -20)
    turn(rig, "Clavicle_R", (0, 0, 1), -22)
    for bone in ("UpperArm_R", "Forearm_R", "ForearmTwist_R", "Hand_R"):
        aim(rig, bone, (0.05, -1, 0.06))
    turn(rig, "ForearmTwist_R", (0, -1, 0), -45)
    fist(rig, "R")
    aim(rig, "UpperArm_L", (-0.35, -0.35, -0.87))
    aim(rig, "Forearm_L", (0.25, -0.45, 0.86))
    for bone in ("ForearmTwist_L", "Hand_L"):
        aim(rig, bone, (0.25, -0.45, 0.86))
    fist(rig, "L")
    aim(rig, "Thigh_L", (-0.1, -0.3, -0.95))
    aim(rig, "Shin_L", (-0.05, 0.05, -1))
    aim(rig, "Thigh_R", (0.1, 0.35, -0.93))
    aim(rig, "Shin_R", (0.05, 0.35, -0.93))
    aim(rig, "Foot_R", (0.0, -0.45, -0.89))  # rear heel up, on the ball
    aim(rig, "Toe_R", (0.0, -1, 0))


def pose_chamber(rig):
    """A roundhouse chamber: deep knee bend, and the support foot up on its ball."""
    turn(rig, "Chest", (1, 0, 0), -10)
    aim(rig, "Thigh_R", (0.15, -0.8, 0.58))
    aim(rig, "Shin_R", (0.1, 0.35, -0.93))
    aim(rig, "Foot_R", (0.05, -0.2, -0.98))
    aim(rig, "Toe_R", (0.05, -0.3, -0.95))
    aim(rig, "Thigh_L", (-0.08, -0.12, -0.99))
    aim(rig, "Shin_L", (-0.04, 0.15, -0.99))
    aim(rig, "Foot_L", (0, -0.55, -0.83))
    aim(rig, "Toe_L", (0, -1, 0))
    for s, x in SIDES:
        aim(rig, "UpperArm_" + s, (x * 0.3, -0.35, -0.89))
        for bone in ("Forearm_", "ForearmTwist_", "Hand_"):
            aim(rig, bone + s, (-x * 0.2, -0.5, 0.84))
        fist(rig, s)
    turn(rig, "Clavicle_L", (0, 1, 0), 8)
    turn(rig, "Clavicle_R", (0, 1, 0), -8)


def pose_reach(rig):
    """Arms overhead and wide: the shoulder cap and collarbones under stress."""
    for s, x in SIDES:
        turn(rig, "Clavicle_" + s, (0, 1, 0), -x * 18)
        aim(rig, "UpperArm_" + s, (x * 0.5, -0.1, 0.86))
        for bone in ("Forearm_", "ForearmTwist_", "Hand_"):
            aim(rig, bone + s, (x * 0.3, -0.1, 0.95))
    curl(rig, "Fingers1_R", 20)
    aim(rig, "Thigh_R", (0.05, 0.1, -1))
    aim(rig, "Thigh_L", (-0.05, -0.1, -1))


# --- Render ---------------------------------------------------------------------------------

def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0.72, 0.66, 0.6)
    scene.display.shading.show_cavity = True
    scene.display.shading.show_object_outline = True
    scene.render.resolution_x, scene.render.resolution_y = 700, 900
    scene.render.film_transparent = False
    scene.world = bpy.data.worlds.new("World") if scene.world is None else scene.world
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.lens = 55
    scene.collection.objects.link(cam)
    scene.camera = cam
    floor = bpy.data.meshes.new("Floor")
    floor.from_pydata([(-1, -1, 0), (1, -1, 0), (1, 1, 0), (-1, 1, 0)], [], [(0, 1, 2, 3)])
    scene.collection.objects.link(bpy.data.objects.new("Floor", floor))
    return cam


def shoot(cam, path, eye, target=(0, 0, 0.92)):
    cam.location = eye
    direction = Vector(target) - Vector(eye)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    j = joints()
    rig = build_armature(j)
    body = build_body(j)
    fixed = skin_to(body, rig)
    print(f"T-046: {len(body.data.vertices)} vertices, {len(body.data.polygons)} faces, "
          f"{sum(1 for b in rig.data.bones if b.use_deform)} deform bones, {fixed} vertices given nearest-bone weights")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(HERE / "base_body.glb"), export_format="GLB", export_yup=True,
                              export_animations=False, export_def_bones=True)
    previews = HERE / "previews"
    previews.mkdir(exist_ok=True)
    cam = setup_render()
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    shots = [("rest", None), ("cross", pose_cross), ("chamber", pose_chamber), ("reach", pose_reach)]
    for name, pose in shots:
        reset(rig)
        if pose:
            pose(rig)
        shoot(cam, previews / f"{name}_front.png", (0.0, -4.0, 1.05), (0, 0, 0.98))
        shoot(cam, previews / f"{name}_three_quarter.png", (2.7, -2.95, 1.2), (0, 0, 0.98))
    print("T-046: previews in", previews)


if __name__ == "__main__":
    main()
