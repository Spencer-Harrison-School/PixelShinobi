"""T-059: quick check of the ninja run on the Ronin skeleton alone (no meshes), in seconds.

    blender --background --factory-startup --python art/characters/ronin_shinobi/check_run.py

Bakes `run` through export_game_glb.bake_all_animations (the same code the GLB uses), then
measures the things the run must get right: each planted ball of the foot stays fixed in the
world while the body moves forward at RUN_SPEED (slide), how close each leg comes to locking
(reach), and how much of the cycle is spent in flight. Prints a table per frame and a summary.
"""
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import export_game_glb as exporter  # noqa: E402
import locomotion  # noqa: E402
import rig as rig_module  # noqa: E402


def build_stretched_rig():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    joints = {k: Vector((v.x, v.y, rig_module.stretch_z(v.z))) for k, v in rig_module.joints().items()}
    return rig_module.build_armature(joints)


def main():
    rig = build_stretched_rig()
    rig_and_animate = exporter._load_module("rig_and_animate", exporter.SHINOBI_DIR / "rig_and_animate.py")
    bpy.context.scene.render.fps = exporter.FPS
    exporter.bake_all_animations(rig, rig_and_animate, only={"run"})
    action = bpy.data.actions["run-loop"]
    rig.animation_data.action = action
    frames = round(locomotion.CYCLE * exporter.FPS)
    v = locomotion.RUN_SPEED
    geo = locomotion.LegGeometry(rig_module)
    leg = geo.thigh + geo.shin

    def world(name, head=True):
        pb = rig.pose.bones[name]
        return rig.matrix_world @ (pb.head if head else pb.tail)

    samples = []
    for frame in range(frames + 1):
        bpy.context.scene.frame_set(frame)
        time = frame / exporter.FPS
        row = {"frame": frame, "time": time, "hips_z": world("Hips").z}
        for s in ("L", "R"):
            ball = world("Toe_" + s)
            row["ball_" + s] = ball
            row["reach_" + s] = (world("Foot_" + s) - world("Thigh_" + s)).length / leg
            row["toe_tip_" + s] = world("Toe_" + s, head=False).z
        samples.append(row)

    ground = min(min(r["ball_L"].z, r["ball_R"].z) for r in samples)
    print(f"T-059 run: {frames} frames ({locomotion.CYCLE:.2f} s), ground ball z {ground:.3f}, leg {leg:.3f} m")
    print(" fr   hipsZ   L ball (y, z)    R ball (y, z)   reachL reachR")
    worst_slide = 0.0
    flight = 0
    for s in ("L", "R"):
        planted = [r for r in samples if r["ball_" + s].z < ground + 0.006]
        # Planted: y moves backward at v (forward is -y), so y - v*t stays constant.
        anchors = [r["ball_" + s].y - v * r["time"] for r in planted]
        # A stance can wrap past the loop end; compare within runs of consecutive frames.
        runs, current = [], []
        for r, a in zip(planted, anchors):
            if current and r["frame"] != current[-1][0] + 1:
                runs.append(current)
                current = []
            current.append((r["frame"], a))
        if current:
            runs.append(current)
        for run in runs:
            values = [a for _f, a in run]
            slide = max(values) - min(values)
            worst_slide = max(worst_slide, slide)
            print(f"  {s} planted frames {run[0][0]}-{run[-1][0]}: slide {slide * 100:.1f} cm")
    for r in samples:
        up = r["ball_L"].z > ground + 0.006 and r["ball_R"].z > ground + 0.006
        flight += up and r["frame"] < frames
        print(f"{r['frame']:3d}  {r['hips_z']:.3f}  ({r['ball_L'].y:+.2f}, {r['ball_L'].z:.2f})  "
              f"({r['ball_R'].y:+.2f}, {r['ball_R'].z:.2f})   {r['reach_L']:.3f}  {r['reach_R']:.3f}"
              f"{'  flight' if up else ''}")
    hips = [r["hips_z"] for r in samples]
    print(f"SUMMARY worst slide {worst_slide * 100:.1f} cm, max reach "
          f"{max(max(r['reach_L'], r['reach_R']) for r in samples):.3f}, flight {flight}/{frames} frames, "
          f"hips z {min(hips):.3f}-{max(hips):.3f}, toe tips below floor: "
          f"{sum(1 for r in samples for s in 'LR' if r['toe_tip_' + s] < ground - 0.02)}")


def render_strip(rig, frames, path):
    """Side-view silhouettes of a simple capsule mannequin on the baked skeleton, side by side,
    for comparing against the sheet's run row (character faces right, as on the sheet)."""
    import numpy as np

    radius = {"Hips": 0.13, "Spine": 0.12, "Chest": 0.14, "Neck": 0.05, "Head": 0.1,
              "Thigh": 0.075, "Shin": 0.055, "Foot": 0.04, "Toe": 0.03, "Clavicle": 0.04,
              "UpperArm": 0.045, "Forearm": 0.04, "ForearmTwist": 0.035, "Hand": 0.035}
    for pb in rig.pose.bones:
        key = pb.name.rsplit("_", 1)[0]
        if key not in radius:
            continue
        bone = pb.bone
        length = bone.length
        bpy.ops.mesh.primitive_cylinder_add(radius=radius[key], depth=length, vertices=12)
        cyl = bpy.context.active_object
        # Cylinder along the bone's Y axis, centred on the bone.
        cyl.rotation_euler = (1.5708, 0, 0)
        cyl.location = (0, length / 2, 0)
        bpy.ops.object.transform_apply(location=True, rotation=True)
        cyl.parent = rig
        cyl.parent_type = "BONE"
        cyl.parent_bone = pb.name
        # Bone parenting places a child at the bone tail; the mesh is in bone space from the head.
        cyl.matrix_parent_inverse = __import__("mathutils").Matrix.Translation((0, -length, 0))
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("side")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.4
    cam = bpy.data.objects.new("side", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (-6.0, 0.0, 0.85)
    cam.rotation_euler = (1.5708, 0.0, -1.5708)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0.12, 0.14, 0.2)
    scene.render.resolution_x, scene.render.resolution_y = 240, 260
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.color = (1, 1, 1)
    scene.render.image_settings.file_format = "PNG"
    tiles = []
    path = Path(path).resolve()
    tmp = path.with_suffix(".tmp.png")
    for frame in frames:
        scene.frame_set(frame)
        scene.render.filepath = str(tmp)
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(str(tmp))
        w, h = img.size
        tiles.append(np.array(img.pixels[:]).reshape(h, w, 4))
        bpy.data.images.remove(img)
    tmp.unlink()
    strip = np.concatenate(tiles, axis=1)
    out = bpy.data.images.new("strip", strip.shape[1], strip.shape[0], alpha=True)
    out.pixels = strip.ravel()
    out.filepath_raw = str(path)
    out.file_format = "PNG"
    out.save()
    print(f"T-059: wrote {path} (frames {frames})")


if __name__ == "__main__":
    main()
if __name__ == "__main__" and "--render" in sys.argv:
    target = sys.argv[sys.argv.index("--render") + 1]
    rig_obj = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    # The sheet's eight beats: GATHER, DRIVE, STRETCH, FLIGHT for each foot.
    n = round(locomotion.CYCLE * exporter.FPS)
    render_strip(rig_obj, [round(n * u) for u in (0.10, 0.21, 0.33, 0.45, 0.60, 0.71, 0.83, 0.95)], target)
