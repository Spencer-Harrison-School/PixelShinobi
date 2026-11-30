"""T-078: quick check of `dash` and `dash_land` on the Ronin skeleton alone (no meshes).

    blender --background --factory-startup --python art/characters/ronin_shinobi/check_dash.py [-- --render review/dash_strip.png]

Bakes both clips through export_game_glb.bake_all_animations (the same code the GLB uses), then
measures: how close each leg comes to locking (reach), the hips height (the lunge must be low),
and, for `dash_land`, that every planted ball of the foot stays put (slide). Also checks that the
last dash frame matches run(RUN_ENTRY), the phase the game hands over to. `--render` writes a
side-view capsule strip of both clips beside the run's REACH beat.
"""
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import check_run  # noqa: E402
import dash as ronin_dash  # noqa: E402
import export_game_glb as exporter  # noqa: E402
import locomotion  # noqa: E402
import rig as rig_module  # noqa: E402


def sample(rig, action_name, leg):
    rig.animation_data.action = bpy.data.actions[action_name]
    frames = int(bpy.data.actions[action_name].frame_range[1])
    rows = []
    for frame in range(frames + 1):
        bpy.context.scene.frame_set(frame)
        row = {"frame": frame, "hips_z": (rig.matrix_world @ rig.pose.bones["Hips"].head).z}
        for s in ("L", "R"):
            pb = rig.pose.bones
            row["ball_" + s] = rig.matrix_world @ pb["Toe_" + s].head
            row["reach_" + s] = ((rig.matrix_world @ pb["Foot_" + s].head) - (rig.matrix_world @ pb["Thigh_" + s].head)).length / leg
        rows.append(row)
    return rows


def main():
    rig = check_run.build_stretched_rig()
    rig_and_animate = exporter._load_module("rig_and_animate", exporter.SHINOBI_DIR / "rig_and_animate.py")
    bpy.context.scene.render.fps = exporter.FPS
    exporter.bake_all_animations(rig, rig_and_animate, only={"dash", "dash_land", "run", "idle", "run_launch"})
    geo = locomotion.LegGeometry(rig_module)
    leg = geo.thigh + geo.shin

    dash_rows = sample(rig, "dash", leg)
    land_rows = sample(rig, "dash_land", leg)
    run_rows = sample(rig, "run-loop", leg)
    ground = min(min(r["ball_L"].z, r["ball_R"].z) for r in run_rows)

    launch_rows = sample(rig, "run_launch", leg)
    for name, rows in (("dash", dash_rows), ("dash_land", land_rows), ("run_launch", launch_rows)):
        print(f"T-078 {name}: {len(rows) - 1} frames")
        print(" fr   hipsZ   L ball (y, z)    R ball (y, z)   reachL reachR")
        for r in rows:
            print(f"{r['frame']:3d}  {r['hips_z']:.3f}  ({r['ball_L'].y:+.2f}, {r['ball_L'].z - ground:.3f})  "
                  f"({r['ball_R'].y:+.2f}, {r['ball_R'].z - ground:.3f})   {r['reach_L']:.3f}  {r['reach_R']:.3f}")

    # Hand-over: last dash frame vs run(RUN_ENTRY) (nearest baked run frame).
    run_frames = len(run_rows) - 1
    entry = run_rows[round(ronin_dash.RUN_ENTRY * run_frames)]
    last = dash_rows[-1]
    handover = max((last["ball_" + s] - entry["ball_" + s]).length for s in "LR")

    # Slide while planted in dash_land (the character stands still, so planted balls must not move).
    worst = 0.0
    n = len(land_rows) - 1
    for s, (a, b) in ronin_dash.make_dash_land(rig_module).plant_windows.items():
        planted = [r["ball_" + s] for r in land_rows if a <= r["frame"] / n and (r["frame"] / n < b or b >= 1.0)]
        if planted:
            slide = max((p - planted[0]).length for p in planted)
            worst = max(worst, slide)
            print(f"  dash_land {s} planted {a:.2f}-{b:.2f}: slide {slide * 100:.2f} cm")
    lunge_hips = min(r["hips_z"] for r in dash_rows)
    idle_hips = sample(rig, "idle-loop", leg)[0]["hips_z"]
    max_reach = max(max(r["reach_L"], r["reach_R"]) for r in dash_rows + land_rows)
    below = sum(1 for r in dash_rows + land_rows for s in "LR" if r["ball_" + s].z < ground - 0.01)
    print(f"SUMMARY land slide {worst * 100:.2f} cm, dash→run hand-over {handover * 100:.1f} cm, "
          f"lunge hips {lunge_hips:.3f} (idle {idle_hips:.3f}), max reach {max_reach:.3f}, balls below floor {below}")


main()
if "--render" in sys.argv:
    target = sys.argv[sys.argv.index("--render") + 1]
    rig_obj = next(o for o in bpy.data.objects if o.type == "ARMATURE" and o.animation_data)
    tiles = []
    for action, us in (("dash", (0.0, 0.22, 0.5, 0.85, 1.0)), ("dash_land", (0.1, 0.16, 0.36, 0.62, 1.0)), ("run_launch", (0.0, 0.25, 0.45, 0.7, 1.0))):
        rig_obj.animation_data.action = bpy.data.actions[action]
        n = int(bpy.data.actions[action].frame_range[1])
        check_run.render_strip(rig_obj, [round(n * u) for u in us], str(Path(target).with_name(Path(target).stem + f"_{action}.png")))
