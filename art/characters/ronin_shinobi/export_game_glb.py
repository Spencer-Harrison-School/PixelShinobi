"""Export the T-049 Ronin Shinobi with all game animations to game/actors/player/model/shinobi_mage.glb.

Run from repo root with Blender 5.x:
    blender --background --factory-startup --python art/characters/ronin_shinobi/export_game_glb.py

Pipeline:
1. Builds the Ronin Shinobi via build.build() (T-049 stretched legs, fitted cloth layers, frayed hems,
   exposed hands, 111-bone skeleton with 5-finger hands and 19 cloth chains).
2. Applies studio.surface() for wave-brocade textures on `pattern` and `armour`, cleans procedural
   nodes for glTF export, and assigns a dedicated `Eyes` material to the irises so ShinobiNatureRenderer
   can drive glowing chakra-colored eyes independently of metallic gold trim.
3. Aligns skirt panel `.01` bone rolls so local +X is tangent to the waist (clean hinge for Godot's
   ClothPanelModifier).
4. Applies non-Armature modifiers (SOLIDIFY thickness) and joins all visible skinned meshes into a
   single multi-surface mesh (`RoninShinobi`) so draw calls and material overrides stay fast.
5. Adapts and bakes the base and style clips (game/core/data/animation_catalog.gd) from art/characters/shinobi/rig_and_animate.py:
   - Hand-keyed clips: exact rest-pose retargeting from the old Shinobi's downward arm rest pose
     onto the Ronin's 45-degree A-pose arms, symmetric legs with stretched-leg vertical root scaling,
     natural finger poses per move family, and mapped secondary motion on the 4 scarf pennons and
     skirt panels.
   - Mocap clips (`mocap_light_1`, `mocap_cross_r`): solved directly against the Ronin skeleton via
     retarget.MocapClip, and refreshes game/render/mocap_reference/*.json to match the Ronin's
     hip height and leg length.
6. Exports game/actors/player/model/shinobi_mage.glb with all actions at 60 FPS.
"""
import importlib.util
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Quaternion, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
SHINOBI_DIR = REPO / "art/characters/shinobi"
OUTPUT_GLB = REPO / "game/actors/player/model/shinobi_mage.glb"
MOCAP_REF_DIR = REPO / "game/render/mocap_reference"
FPS = 60

sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import build as ronin_build  # noqa: E402
import studio as ronin_studio  # noqa: E402
import fabric as ronin_fabric  # noqa: E402
import locomotion as ronin_locomotion  # noqa: E402
import rig as ronin_rig  # noqa: E402
import weave_signs as ronin_weave_signs  # noqa: E402
import jump as ronin_jump
import dash as ronin_dash  # noqa: E402
import water_prison_cast as ronin_water_prison_cast  # noqa: E402
import tool_clips as ronin_tool_clips  # noqa: E402


# Old Shinobi arm rest bone directions (from art/characters/shinobi/rig_and_animate.py lines 96-105).
# Used to retarget hand-authored Euler poses written for downward arms onto the Ronin's 45-deg A-pose.
OLD_ARM_REST_DIRS = {
    "UpperArm_L": Vector((-0.1275, -0.015, -0.27)).normalized(),
    "UpperArm_R": Vector((0.1275, -0.015, -0.27)).normalized(),
    "Forearm_L": Vector((0.0, -0.025, -0.235)).normalized(),
    "Forearm_R": Vector((0.0, -0.025, -0.235)).normalized(),
    "ForearmTwist_L": Vector((0.0, -0.025, -0.235)).normalized(),
    "ForearmTwist_R": Vector((0.0, -0.025, -0.235)).normalized(),
    "Hand_L": Vector((0.0, -0.025, -0.235)).normalized(),
    "Hand_R": Vector((0.0, -0.025, -0.235)).normalized(),
}

# Scale vertical Root offsets from the old 0.82 m leg length to Ronin's stretched ~0.907 m leg length.
OLD_LEG_LENGTH = 0.82

# Finger curl presets (degrees per joint around local +X, which curls into the palm per rig.py).
FINGER_PRESETS = {
    "relaxed": {"Thumb": 16.0, "Index": 20.0, "Middle": 24.0, "Ring": 28.0, "Pinky": 32.0},
    "fist": {"Thumb": 34.0, "Index": 52.0, "Middle": 56.0, "Ring": 60.0, "Pinky": 62.0},
    "open_palm": {"Thumb": 10.0, "Index": 6.0, "Middle": 9.0, "Ring": 13.0, "Pinky": 16.0},
    "seal": {"Thumb": 26.0, "Index": 4.0, "Middle": 4.0, "Ring": 56.0, "Pinky": 60.0},
    "cast": {"Thumb": 8.0, "Index": 4.0, "Middle": 6.0, "Ring": 10.0, "Pinky": 12.0},
    # T-059: the run's trailing hands, open with the fingers loosely spread.
    "trail": {"Thumb": 12.0, "Index": 12.0, "Middle": 16.0, "Ring": 21.0, "Pinky": 26.0},
}

SCARF_MAPPING = {
    "Ash pennon": ("ScarfWind", 0.65),
    "Sable pennon": ("ScarfLong", 0.70),
    "Madder pennon": ("ScarfSecond", 0.65),
    "Smoke pennon": ("ScarfLong", 0.75),
}


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def prepare_materials(meshes):
    """Apply studio brocade textures, strip non-glTF procedural nodes, and isolate Eyes slot."""
    ronin_studio.surface()

    # Give the sculpted irises their own `Eyes` material so ShinobiNatureRenderer can glow them
    # independently from metallic gold buckles/clasps.
    eyes_mat = bpy.data.materials.new("Eyes")
    eyes_mat.use_nodes = True
    eyes_mat.diffuse_color = (0.78, 0.52, 0.28, 1.0)
    bsdf = eyes_mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = eyes_mat.diffuse_color
        bsdf.inputs["Roughness"].default_value = 0.25
        bsdf.inputs["Metallic"].default_value = 0.0

    for obj in meshes:
        if obj.name.startswith("Iris "):
            obj.data.materials.clear()
            obj.data.materials.append(eyes_mat)

    used_mats = {slot.material for obj in meshes for slot in obj.material_slots if slot.material}
    for mat in used_mats:
        if not mat.use_nodes or mat.node_tree is None:
            continue
        shader = mat.node_tree.nodes.get("Principled BSDF")
        if shader is None:
            continue
        base = shader.inputs["Base Color"]
        if base.links and base.links[0].from_node.type != "TEX_IMAGE":
            mat.node_tree.links.remove(base.links[0])
            base.default_value = mat.diffuse_color
        bump = shader.inputs["Normal"]
        if bump.links:
            mat.node_tree.links.remove(bump.links[0])


def align_skirt_panel_rolls(rig):
    """Align skirt panel root bones (.01) so local +Z points radially outward from the hips.

    That places local +X tangent to the waist, giving Godot's ClothPanelModifier an exact
    hinge axis for swinging front/back panels outward without intersecting the legs.
    """
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    hips_head = rig.data.edit_bones["Hips"].head.copy()
    for bone in rig.data.edit_bones:
        if bone.name.startswith(("Over robe ", "Under robe ")) and bone.name.endswith(".01"):
            outward = Vector((bone.head.x - hips_head.x, bone.head.y - hips_head.y, 0.0))
            if outward.length > 1e-5:
                bone.align_roll(outward.normalized())
    bpy.ops.object.mode_set(mode="OBJECT")


def merge_visible_meshes(rig, meshes):
    """Apply non-Armature modifiers (e.g. SOLIDIFY) and join all visible parts into one skinned mesh."""
    bpy.ops.object.select_all(action="DESELECT")
    valid = []
    for obj in meshes:
        if not obj.data.vertices:
            continue
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for mod in list(obj.modifiers):
            if mod.type != "ARMATURE":
                bpy.ops.object.modifier_apply(modifier=mod.name)
        # Normalize UV layer name so join() merges all brocade UVs into one UV channel.
        if obj.data.uv_layers:
            obj.data.uv_layers[0].name = "UVMap"
            while len(obj.data.uv_layers) > 1:
                obj.data.uv_layers.remove(obj.data.uv_layers[-1])
        else:
            obj.data.uv_layers.new(name="UVMap")
        obj.select_set(False)
        valid.append(obj)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in valid:
        obj.select_set(True)
    master = valid[0]
    bpy.context.view_layer.objects.active = master
    bpy.ops.object.join()
    master.name = "RoninShinobi"
    master.data.name = "RoninShinobiMesh"

    # Keep a single clean Armature modifier pointing at rig.
    for mod in list(master.modifiers):
        master.modifiers.remove(mod)
    arm_mod = master.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = rig
    master.parent = rig
    return master


def compute_arm_rest_alignment(rig):
    """Shortest quaternion rotating each Ronin arm bone's rest direction to the old Shinobi's rest dir."""
    align = {}
    for name, old_dir in OLD_ARM_REST_DIRS.items():
        bone = rig.data.bones.get(name)
        if bone is None:
            continue
        new_dir = (bone.tail_local - bone.head_local).normalized()
        align[name] = new_dir.rotation_difference(old_dir)
    return align


def topological_bones(rig):
    """Return rig.pose.bones ordered parent-before-child."""
    ordered = []
    visited = set()

    def visit(pb):
        if pb.name in visited:
            return
        if pb.parent is not None:
            visit(pb.parent)
        visited.add(pb.name)
        ordered.append(pb)

    for pb in rig.pose.bones:
        visit(pb)
    return ordered


def finger_preset_for_clip(clip_name, t):
    if clip_name.startswith("gp_"):
        return FINGER_PRESETS["open_palm"]
    if clip_name in ("weave", "twin_weave"):
        return FINGER_PRESETS["seal"]
    if clip_name == "cast_release":
        return FINGER_PRESETS["cast"] if t > 0.25 else FINGER_PRESETS["seal"]
    if clip_name.startswith(("light_", "mocap_")) or clip_name == "charged_heavy":
        return FINGER_PRESETS["fist"]
    if clip_name in ("run", "run_launch"):
        return FINGER_PRESETS["fist"]
    if clip_name in ("dash", "dash_land"):
        return FINGER_PRESETS["trail"]
    return FINGER_PRESETS["relaxed"]


def map_cloth_pose(pose, cloth_bones):
    """Translate old ScarfLong/ScarfSecond/ScarfWind & PonchoFront/Back signals onto Ronin's cloth chains."""
    out = {}
    # T-069: the clips author three scarf segments; spread each over PANEL_BONES bones, so the
    # total bend matches. The game's soft cloth adds the motion on top.
    n = ronin_fabric.PANEL_BONES
    for prefix, (src_prefix, scale) in SCARF_MAPPING.items():
        for seg in range(1, n + 1):
            bone_name = f"{prefix}.{seg:02d}"
            if bone_name not in cloth_bones:
                continue
            src_seg = min(3, math.ceil(seg * 3 / n))
            src = pose.get(f"{src_prefix}{src_seg}", (0.0, 0.0, 0.0))
            k = scale * 3.0 / n
            out[bone_name] = (src[0] * k, src[1] * k, src[2] * k)

    # Subtle outward skirt motion from PonchoFront / PonchoBack (clamped so panels never push inward).
    pf = pose.get("PonchoFront", (0.0, 0.0, 0.0))
    pb = pose.get("PonchoBack", (0.0, 0.0, 0.0))
    front_energy = max(0.0, -pf[0]) * 0.35
    back_energy = max(0.0, pb[0]) * 0.45
    twist_z = (pf[2] + pb[2]) * 0.25
    for bone_name, is_front in cloth_bones.items():
        if not bone_name.startswith(("Over robe ", "Under robe ")):
            continue
        seg = int(bone_name.rsplit(".", 1)[1])
        # 0.45, 0.35, 0.25 down three bones before T-069; the same taper over PANEL_BONES.
        factor = (0.45 - 0.2 * (seg - 1) / max(1, n - 1)) * 3.0 / n
        if is_front:
            # Front panels pitch outward (-X) softly without collapsing into thighs.
            out[bone_name] = (-front_energy * factor, 0.0, twist_z * factor)
        else:
            out[bone_name] = (back_energy * factor, 0.0, twist_z * factor)
    return out


def bake_all_animations(rig, rig_and_animate, only=None):
    """Bake the game clips onto the Ronin skeleton (or just the clips named in `only`)."""
    retarget = _load_module("retarget", SHINOBI_DIR / "mocap/retarget.py")

    # Build the exact clip list from rig_and_animate.py.
    clips = [
        ("idle", 2.0, True, rig_and_animate.idle, False),
        # T-059: the ninja run, IK-planted on the Ronin's own legs (locomotion.py).
        ("run", ronin_locomotion.CYCLE, True, ronin_locomotion.make_ninja_run(ronin_rig), False),
        # T-078: Ronin-native burst + lunge (stretched to dash_duration in game) and its landing.
        ("dash", ronin_dash.DASH_CLIP, False, ronin_dash.make_dash(ronin_rig), False),
        ("dash_land", ronin_dash.LAND_CLIP, False, ronin_dash.make_dash_land(ronin_rig), False),
        ("run_launch", ronin_dash.LAUNCH_CLIP, False, ronin_dash.make_run_launch(ronin_rig), False),
        ("jump_takeoff", ronin_jump.TAKEOFF, False, ronin_jump.make_takeoff(ronin_rig), False),
        ("jump_air", ronin_jump.AIR, False, ronin_jump.make_air(ronin_rig), False),
        ("jump_land", ronin_jump.LAND, False, ronin_jump.make_land(ronin_rig), False),
        ("light_1", 0.75, False, rig_and_animate.mawashi_geri("R", chain_entry=False), False),
        ("light_2", 0.75, False, rig_and_animate.mawashi_geri("L", chain_entry=True), False),
        ("light_3", 1.15, False, rig_and_animate.ushiro_mawashi_geri, False),
        ("charged_heavy", 1.2, False, rig_and_animate.charged_heavy_mae_geri, False),
        # T-071: Ronin-native prayer clap, 4 directional hand-sign seals, and twin weave.
        *ronin_weave_signs.build_clips(rig),
        # T-092: Ronin-native Water Prison cast pose.
        ronin_water_prison_cast.build_clip(rig),
        # T-096 onward: hand-keyed ninja tool clips (tool_clips.py).
        *ronin_tool_clips.build_clips(rig),
        ("hit", 0.4, False, rig_and_animate.hit, False),
        ("death", 1.0, False, rig_and_animate.death, False),
        ("gp_opening_palm", 0.8, False, rig_and_animate.opening_palm, False),
        ("gp_piercing_palm", 0.8, False, rig_and_animate.piercing_palm, False),
        ("gp_double_palm", 1.0, False, rig_and_animate.double_palm, False),
    ]

    # Mocap clips solved directly onto the Ronin rig (retarget.py reads rig.data.bones dynamically).
    mocap_instances = []
    for row in rig_and_animate.MOCAP_CLIPS:
        name, duration, joints_file = row[:3]
        options = row[3] if len(row) > 3 else {}
        path = SHINOBI_DIR / "mocap" / joints_file
        if path.exists():
            sampler, clip_obj = retarget.mocap_sampler(path, rig, **options)
            clips.append((name, duration, False, sampler, True))
            mocap_instances.append((name, duration, joints_file, options, clip_obj))

    # T-068: only the base clips and the two styles (game/core/data/animation_catalog.gd). The generated
    # Wind Step / Wing Chun library (martial_moves.json) and the old placeholder strikes are no longer baked.

    arm_align = compute_arm_rest_alignment(rig)
    bones_ordered = topological_bones(rig)
    rest_quats = {pb.name: pb.bone.matrix_local.to_quaternion() for pb in bones_ordered}
    parent_names = {pb.name: (pb.parent.name if pb.parent else None) for pb in bones_ordered}

    # Measure Ronin leg length for vertical Root location scaling on hand-keyed clips.
    b_thigh = rig.data.bones["Thigh_R"]
    b_shin = rig.data.bones["Shin_R"]
    ronin_leg_len = (b_thigh.tail_local - b_thigh.head_local).length + (b_shin.tail_local - b_shin.head_local).length
    leg_scale = ronin_leg_len / OLD_LEG_LENGTH

    # Classify Ronin cloth bones (front vs back based on rest Y: -Y is front in Blender).
    cloth_bones = {}
    for pb in bones_ordered:
        if pb.name.startswith(("Ash pennon.", "Sable pennon.", "Madder pennon.", "Smoke pennon.",
                              "Over robe ", "Under robe ")):
            cloth_bones[pb.name] = pb.bone.head_local.y < 0.0

    finger_prefixes = ("Thumb", "Index", "Middle", "Ring", "Pinky")

    rig.animation_data_create()
    manifest = []
    identity = Quaternion()

    if only is not None:
        clips = [c for c in clips if c[0] in only]
        mocap_instances = [m for m in mocap_instances if m[0] in only]

    for name, duration, loop, sampler, is_mocap in clips:
        action = bpy.data.actions.new(name + "-loop" if loop else name)
        action.use_fake_user = True
        rig.animation_data.action = action
        frames = round(duration * FPS)
        prev_quats = {}
        is_native_quats = getattr(sampler, "native_quats", False)

        for frame in range(frames + 1):
            t = frame / frames
            pose, location = sampler(t)
            if is_native_quats:
                for pb in bones_ordered:
                    bname = pb.name
                    q = pose.get(bname, identity).copy()
                    prev_q = prev_quats.get(bname)
                    if prev_q is not None and prev_q.dot(q) < 0.0:
                        q = -q
                    prev_quats[bname] = q.copy()

                    pb.rotation_mode = "QUATERNION"
                    pb.rotation_quaternion = q
                    pb.location = (0.0, 0.0, 0.0)
                    if bname == "Root":
                        pb.location = rest_quats[bname].inverted() @ Vector(location)
                        pb.keyframe_insert(data_path="location", frame=frame)
                    pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
                continue

            # Tune Mawashi Geri (light_1 / light_2) for Ronin's symmetric legs and longer tabi boots:
            # 1) Neutralize the old mesh's asymmetric left-leg boost on light_2.
            # 2) Point the kicking foot along the instep (plantarflex) when positive X is authored.
            if name in ("light_1", "light_2"):
                pose = dict(pose)
                kick_foot = "Foot_R" if name == "light_1" else "Foot_L"
                if kick_foot in pose and pose[kick_foot][0] > 0.0:
                    fx, fy, fz = pose[kick_foot]
                    pose[kick_foot] = (fx * 1.9, fy, fz)
                if name == "light_2" and "Thigh_L" in pose and pose["Thigh_L"][0] < -40.0:
                    tl = pose["Thigh_L"]
                    pose["Thigh_L"] = (tl[0] + 8.0, tl[1], tl[2])

            cloth_pose = {} if is_mocap else map_cloth_pose(pose, cloth_bones)
            curls = finger_preset_for_clip(name, t)

            # Compute world deltas parent-before-child so rest-pose alignment composes cleanly.
            d_old = {}
            d_new = {}
            for pb in bones_ordered:
                bname = pb.name
                pname = parent_names[bname]
                parent_d_old = d_old[pname] if pname else identity
                parent_d_new = d_new[pname] if pname else identity

                is_finger = bname.startswith(finger_prefixes)
                if is_finger:
                    # Curl directly around the finger's own local +X axis (rig.py convention).
                    fname = bname[:-3]  # Strip digit + _L/_R (e.g. "Index1_L" -> "Index")
                    deg = curls.get(fname, 18.0)
                    q = Euler((math.radians(deg), 0.0, 0.0), "XYZ").to_quaternion()
                    d_old[bname] = parent_d_old
                    d_new[bname] = parent_d_new
                else:
                    if bname in cloth_pose:
                        e = cloth_pose[bname]
                    else:
                        e = pose.get(bname, (0.0, 0.0, 0.0))
                    q_old = Euler(tuple(math.radians(v) for v in e), "XYZ").to_quaternion()
                    d_old[bname] = parent_d_old @ q_old
                    if is_mocap:
                        align = identity
                    else:
                        align = arm_align.get(bname, identity)
                    d_new[bname] = d_old[bname] @ align
                    q_world = parent_d_new.inverted() @ d_new[bname]
                    rest = rest_quats[bname]
                    q = rest.inverted() @ q_world @ rest

                prev_q = prev_quats.get(bname)
                if prev_q is not None and prev_q.dot(q) < 0.0:
                    q = -q
                prev_quats[bname] = q.copy()

                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = q
                pb.location = (0.0, 0.0, 0.0)
                if bname == "Root":
                    loc_vec = Vector(location)
                    if not is_mocap and not getattr(sampler, "native_root", False):
                        loc_vec.z *= leg_scale
                    pb.location = rest_quats[bname].inverted() @ loc_vec
                    pb.keyframe_insert(data_path="location", frame=frame)
                pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)

        manifest.append({"name": name, "duration": frames / FPS, "loop": loop})

    rig.animation_data.action = None
    bpy.context.scene.frame_set(0)
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)

    return manifest, mocap_instances, ronin_leg_len


def refresh_mocap_references(rig, mocap_instances, ronin_leg_len):
    """Regenerate game/render/mocap_reference/<clip>.json aligned to the Ronin's hips & leg length."""
    body_gap = _load_module("body_gap", SHINOBI_DIR / "mocap/body_gap.py")
    retarget = _load_module("retarget", SHINOBI_DIR / "mocap/retarget.py")

    hips_head = rig.data.bones["Hips"].head_local.copy()
    MOCAP_REF_DIR.mkdir(parents=True, exist_ok=True)

    for name, duration, joints_file, options, _clip in mocap_instances:
        data = json.loads((SHINOBI_DIR / "mocap" / joints_file).read_text())
        clip = retarget.MocapClip(data, rig, **options)
        scale = ronin_leg_len / body_gap.leg_length(data["frames"])
        samples = [body_gap._vectors(f) for f in data["frames"]]
        medians = {}
        for s in body_gap.SIDES:
            pos = [body_gap.shoulder_in_thorax(j, s) for j in samples]
            medians[s] = Vector(tuple(body_gap.pct([p[i] for p in pos], 0.5) for i in range(3)))
        floors = {s: body_gap.pct([j["heel_" + s].z for j in samples], 0.05) for s in body_gap.SIDES}
        toe_floors = {s: body_gap.pct([j["toe_" + s].z for j in samples], 0.05) for s in body_gap.SIDES}
        twist_mean = {}
        for s in body_gap.SIDES:
            tw = [t for t in (body_gap.forearm_twist(j, s) for j in samples) if t is not None]
            twist_mean[s] = (
                math.degrees(math.atan2(sum(math.sin(math.radians(a)) for a in tw),
                                        sum(math.cos(math.radians(a)) for a in tw)))
                if tw else 0.0
            )
        count = round(duration * FPS)
        frames = []
        for k in range(count + 1):
            j, _world, _pose, loc = clip.solve_frame(clip.capture_frame(k / count))
            hip_mid = (j["hip_L"] + j["hip_R"]) / 2
            j["hip_mid"] = hip_mid
            j["head"] = (j["head_front"] + j["head_back"]) / 2
            anchor = loc + hips_head
            points = {}
            for key in {a for line in body_gap.OVERLAY_LINES for a in line}:
                p = anchor + (j[key] - hip_mid) * scale
                points[key] = [round(p.x, 4), round(p.z, 4), round(-p.y, 4)]
            gaps = {}
            for s in body_gap.SIDES:
                gaps["girdle_" + s] = round(100 * scale * (body_gap.shoulder_in_thorax(j, s) - medians[s]).length, 1)
                t_val = body_gap.forearm_twist(j, s)
                gaps["twist_" + s] = None if t_val is None else round(body_gap._wrap(t_val - twist_mean[s]), 0)
                planted = j["toe_" + s].z < toe_floors[s] + 0.02
                gaps["heel_" + s] = round(100 * scale * max(0.0, j["heel_" + s].z - floors[s]), 1) if planted else None
            gaps["spine_twist"] = round(body_gap.spine_twist(j), 0)
            frames.append({"joints": points, "gaps": gaps})
        out = {
            "clip": name,
            "source": data.get("source", ""),
            "attribution": data.get("attribution", ""),
            "fps": FPS,
            "scale": round(scale, 4),
            "lines": [list(line) for line in body_gap.OVERLAY_LINES],
            "rig_bones": body_gap.OVERLAY_BONES,
            "frames": frames,
        }
        (MOCAP_REF_DIR / f"{name}.json").write_text(json.dumps(out, separators=(",", ":")) + "\n")
        print(f"T-056: refreshed mocap reference {name}.json ({len(frames)} frames, scale={scale:.4f})")


def main():
    ctx = ronin_build.build()
    rig = ctx.rig
    meshes = [o for o in bpy.context.scene.objects if o.parent == rig and o.type == "MESH" and not o.hide_render]

    prepare_materials(meshes)
    align_skirt_panel_rolls(rig)
    master = merge_visible_meshes(rig, meshes)

    # Remove the hidden driver body so only the clean rig + merged mesh are exported.
    if ctx.body and ctx.body.name in bpy.data.objects:
        bpy.data.objects.remove(ctx.body, do_unlink=True)

    rig_and_animate = _load_module("rig_and_animate", SHINOBI_DIR / "rig_and_animate.py")
    bpy.context.scene.render.fps = FPS
    manifest, mocap_instances, ronin_leg_len = bake_all_animations(rig, rig_and_animate)
    # Animation-only exports can leave the unrelated mocap overlay data untouched.
    if "--skip-mocap-references" not in sys.argv:
        refresh_mocap_references(rig, mocap_instances, ronin_leg_len)

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    master.select_set(True)
    bpy.context.view_layer.objects.active = rig

    OUTPUT_GLB.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT_GLB),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_frame_range=False,
        export_force_sampling=True,
        export_anim_slide_to_zero=True,
        export_def_bones=False,
        export_apply=False,
        export_all_influences=False,
        export_rest_position_armature=True,
    )

    slots = sorted({s.material.name for s in master.material_slots if s.material})
    print(f"T-056: exported {OUTPUT_GLB}")
    print(f"T-056: bones={len(rig.data.bones)}, verts={len(master.data.vertices)}, "
          f"tris={sum(len(p.vertices) - 2 for p in master.data.polygons)}, "
          f"clips={len(manifest)}, slots={slots}")


if __name__ == "__main__":
    main()
