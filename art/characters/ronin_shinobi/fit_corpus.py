"""T-049: fit check of the cloth layers across the ACCAD martial arts captures (the plan's D1 gate).

    blender -b --factory-startup -P art/characters/ronin_shinobi/build.py -- --fit-corpus [poses folder]

Each capture drives the Ronin rig through the same retarget the game's mocap clips use
(art/characters/shinobi/mocap/retarget.py), sampled 4 times a second. At every sample the script
counts the triangles where a garment layer passes through the layer it should sit over (BVH
overlap of the evaluated meshes). Open cloth has no inside, so this counts crossings, not depth.
Each pair is compared with its count at rest. Anything present at rest is modelling to fix,
anything beyond it is motion clipping.

Cloth chains (skirt panels, scarf ends) stay at their rest pose here: they get secondary motion
at D5. Their numbers show where that motion and its colliders are needed, not final clipping.

Writes review/fit_corpus.json and prints a summary per pair.
Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0.
"""
import importlib.util
import json
import statistics
import sys
import time
from pathlib import Path

import bpy
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
MOCAP = HERE.parent / "shinobi" / "mocap"
REVIEW = HERE / "review"
GROUPS = ("Male2MartialArtsKicks_c3d", "Male2MartialArtsPunches_c3d",
          "Male2MartialArtsStances_c3d", "Male2MartialArtsExtended_c3d")
SAMPLES_PER_SECOND = 4

# (label, the layer that should be outside, the layer it should clear): object name prefixes.
PAIRS = [
    ("Trousers clear the legs", ("Hakama",), ("RoninBody",)),
    ("Mid robe clears the body", ("Mid robe bodice", "Left lapel", "Inner V"), ("RoninBody",)),
    ("Outer coat clears the mid robe", ("Open coat",), ("Mid robe bodice", "Left lapel", "Left collar")),
    ("Outer sleeves clear their arms", ("Outer sleeve",), "BODY_ARMS"),
    ("Kimono sleeves clear their arms", ("Kimono sleeve",), "BODY_ARMS"),
    ("Sleeves against the torso (arm-to-ribs contact)", ("Outer sleeve", "Kimono sleeve"), "BODY_TORSO"),
    ("Skirt panels clear the trousers (no D5 chains yet)", ("Over robe", "Under robe"), ("Hakama",)),
    ("Shoulder plates clear the outer sleeves", ("Lame ",), ("Outer sleeve", "Shoulder pad")),
    ("Bracers clear their forearms", ("Bracer",), "BODY_ARMS"),
    ("Shin guards clear the legs", ("Greave", "Shin wrap"), ("RoninBody",)),
]


def _load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _surface(obj, deps):
    ev = obj.evaluated_get(deps)
    mesh = ev.to_mesh()
    tree = BVHTree.FromPolygons([ev.matrix_world @ v.co for v in mesh.vertices], [p.vertices[:] for p in mesh.polygons])
    ev.to_mesh_clear()
    return tree


ARM_BONES = ("UpperArm", "Forearm", "Hand", "Thumb", "Index", "Middle", "Ring", "Pinky")
TORSO_BONES = ("Hips", "Spine", "Chest", "Neck", "Head", "Clavicle")


def _body_subset(deps, bones):
    """BVH of the body faces whose dominant bone starts with one of `bones` (arms or torso)."""
    body = bpy.data.objects["RoninBody"]
    names = {g.index: g.name for g in body.vertex_groups}
    keep = [p.index for p in body.data.polygons
            if (lambda v: bool(v.groups) and names[max(v.groups, key=lambda g: g.weight).group].startswith(bones))(
                body.data.vertices[p.vertices[0]])]
    ev = body.evaluated_get(deps)
    mesh = ev.to_mesh()
    tree = BVHTree.FromPolygons([ev.matrix_world @ v.co for v in mesh.vertices], [mesh.polygons[i].vertices[:] for i in keep])
    ev.to_mesh_clear()
    return tree


def _objects(prefixes):
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(prefixes)]


def outer_triangles():
    """Triangles in each pair's outer layer (as evaluated, thickness included)."""
    deps = bpy.context.evaluated_depsgraph_get()
    out = {}
    for label, outer, _inner in PAIRS:
        total = 0
        for obj in _objects(outer):
            ev = obj.evaluated_get(deps)
            mesh = ev.to_mesh()
            total += len(mesh.polygons)
            ev.to_mesh_clear()
        out[label] = total
    return out


def crossings():
    """Triangles of each outer layer that cross the layer beneath it, per pair."""
    deps = bpy.context.evaluated_depsgraph_get()
    cache, out = {}, {}

    def trees(prefixes):
        if prefixes not in cache:
            if prefixes == "BODY_ARMS":
                cache[prefixes] = [_body_subset(deps, ARM_BONES)]
            elif prefixes == "BODY_TORSO":
                cache[prefixes] = [_body_subset(deps, TORSO_BONES)]
            else:
                cache[prefixes] = [_surface(o, deps) for o in _objects(prefixes)]
        return cache[prefixes]

    for label, outer, inner in PAIRS:
        touched = 0
        for a in trees(outer):
            hit = set()
            for b in trees(inner):
                hit.update(i for i, _j in a.overlap(b))
            touched += len(hit)
        out[label] = touched
    return out


def apply_pose(rig, pose_q, loc):
    """Pose the body bones from the retarget (parent-relative world-axis rotations, as the game's
    clips are baked); every other bone (cloth chains, fingers) stays at rest."""
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        rest = pb.bone.matrix_local.to_quaternion()
        q = pose_q.get(pb.name)
        pb.rotation_quaternion = (rest.inverted() @ q @ rest) if q is not None else (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        if pb.name == "Root":
            pb.location = rest.inverted() @ loc
    bpy.context.view_layer.update()


def run(ctx, poses):
    started = time.time()
    retarget = _load("retarget", MOCAP / "retarget.py")
    extract = _load("extract_joints", MOCAP / "extract_joints.py")
    rig = ctx.rig
    apply_pose(rig, {}, __import__("mathutils").Vector((0, 0, 0)))
    rest = crossings()
    sizes = outer_triangles()
    files = sorted(p for g in GROUPS for p in (poses / g).glob("*.c3d") if "cal" not in p.stem.lower())
    takes, skipped, frames_checked = {}, [], 0
    for path in files:
        label = f"{path.parent.name.removeprefix('Male2MartialArts').removesuffix('_c3d')}/{path.stem}"
        try:
            clip = extract.read_c3d(str(path))
            frames = extract.joints(clip)
        except (KeyError, StopIteration, ValueError) as error:
            skipped.append(f"{label} ({error})")
            continue
        mocap = retarget.MocapClip({"frames": frames, "rate": clip["rate"]}, rig, retime=False)
        step = max(1, round(clip["rate"] / SAMPLES_PER_SECOND))
        counts = {pair[0]: [] for pair in PAIRS}
        for f in range(0, len(frames), step):
            _j, _world, pose_q, loc = mocap.solve_frame(f)
            apply_pose(rig, pose_q, loc)
            for key, value in crossings().items():
                counts[key].append(max(0, value - rest[key]))
            frames_checked += 1
        # A pose clips a pair when more than 1 % of the outer layer's triangles cross beyond rest.
        takes[label] = {k: {"frames_clipping": sum(1 for v in vs if v > 0.01 * sizes[k]) / max(1, len(vs)),
                            "median_share": statistics.median(vs) / sizes[k] if vs else 0,
                            "worst": max(vs, default=0)}
                        for k, vs in counts.items()}
        print(f"T-049: fit {label}: {len(range(0, len(frames), step))} samples, {time.time() - started:.0f} s")
    apply_pose(rig, {}, __import__("mathutils").Vector((0, 0, 0)))
    summary = {}
    for label, *_ in PAIRS:
        shares = [t[label]["frames_clipping"] for t in takes.values()]
        worst_take = max(takes, key=lambda t: (takes[t][label]["frames_clipping"], takes[t][label]["worst"]))
        summary[label] = {
            "outer_triangles": sizes[label],
            "crossing_triangles_at_rest": rest[label],
            "typical_take_median_share_crossing": round(statistics.median(t[label]["median_share"] for t in takes.values()), 4),
            "takes_with_any_clipping": round(sum(1 for s in shares if s > 0) / max(1, len(shares)), 3),
            "typical_take_share_of_frames": round(statistics.median(shares), 3) if shares else 0,
            "worst_take": worst_take,
            "worst_take_share_of_frames": round(takes[worst_take][label]["frames_clipping"], 3),
            "worst_take_triangles": takes[worst_take][label]["worst"],
        }
    report = {"attribution": "Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0",
              "takes": len(takes), "samples": frames_checked, "skipped": skipped, "summary": summary, "per_take": takes}
    REVIEW.mkdir(exist_ok=True)
    (REVIEW / "fit_corpus.json").write_text(json.dumps(report, indent=1) + "\n")
    for label, row in summary.items():
        print(f"T-049: {label}: {row["crossing_triangles_at_rest"]} of {row["outer_triangles"]} at rest; typical pose "
              f"{row["typical_take_median_share_crossing"] * 100:.1f} % crossing; clips (>1 %) in "
              f"{row["takes_with_any_clipping"] * 100:.0f} % of takes; typical take "
              f"{row['typical_take_share_of_frames'] * 100:.0f} % of frames; worst {row['worst_take']} "
              f"({row['worst_take_share_of_frames'] * 100:.0f} % of frames, {row['worst_take_triangles']} triangles)")
    print(f"T-049: {len(takes)} takes, {frames_checked} samples in {time.time() - started:.0f} s")
    return report


if __name__ == "__main__":
    sys.exit("Run through build.py: blender -b -P build.py -- --fit-corpus [poses folder]")
