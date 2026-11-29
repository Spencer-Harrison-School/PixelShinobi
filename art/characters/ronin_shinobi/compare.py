"""T-048: compare the built Ronin against the concept sheet.

Called by build.py after a build. It poses the rig into the turnaround's stance (arms hanging
about 20 degrees out, feet a little apart). It then renders front, side and back silhouettes with
an orthographic camera and aligns each to the traced masks in reference/crops/. Alignment scales
the figure to the same height and lines up the centre of the legs, then the script scores the
overlap (intersection over union). Writes:

- review/<pass>_<view>.png: the sheet's view | the model in the same framing | the overlap
  (grey both, red only on the sheet, cyan only on the model).
- review/<pass>_three_quarter.png: the main render beside a three-quarter view of the model.
- review/scores.json: the overlap per view, per pass.
"""
import json
import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

import toon

HERE = Path(__file__).resolve().parent
CROPS = HERE / "reference" / "crops"
REVIEW = HERE / "review"
PARCHMENT = np.array([0.93, 0.87, 0.78, 1.0], dtype=np.float32)
# Camera direction from the figure for each view. The sheet's side view faces image-left, which
# a camera on +X gives (the figure's front, -Y, lands on the left).
VIEWS = {"front": Vector((0, -1, 0)), "side": Vector((1, 0, 0)), "back": Vector((0, 1, 0))}


# --- Pose ----------------------------------------------------------------------------------

def _turn(rig, name, axis, degrees):
    pb = rig.pose.bones[name]
    m = pb.matrix.copy()
    head = m.translation.copy()
    r = Matrix.Rotation(math.radians(degrees), 4, Vector(axis).normalized())
    pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ m
    bpy.context.view_layer.update()


def _aim(rig, name, direction):
    pb = rig.pose.bones[name]
    q = (pb.tail - pb.head).normalized().rotation_difference(Vector(direction).normalized())
    if q.angle > 1e-5:
        _turn(rig, name, q.axis, math.degrees(q.angle))


def reference_stance(rig):
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # The turnaround's grounded stance: a slight forward lean from the hips, head carried forward.
    for bone, degrees in (("Spine", 4), ("Chest", 4), ("Neck", 6)):
        _turn(rig, bone, (1, 0, 0), degrees)
    for s, x in (("L", -1), ("R", 1)):
        _aim(rig, "UpperArm_" + s, (x * 0.3, -0.16, -0.94))
        _aim(rig, "Forearm_" + s, (x * 0.22, -0.3, -0.93))
        _aim(rig, "Thigh_" + s, (x * 0.2, -0.01, -1))
        _aim(rig, "Shin_" + s, (x * 0.1, 0.02, -1))
        _aim(rig, "Foot_" + s, (x * 0.35, -1, -0.15))


# --- Render --------------------------------------------------------------------------------

def _setup(scene):
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.show_cavity = True
    scene.display.shading.show_object_outline = False
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = 1100, 1400
    cam = bpy.data.objects.get("CompareCam")
    if cam is None:
        cam = bpy.data.objects.new("CompareCam", bpy.data.cameras.new("CompareCam"))
        scene.collection.objects.link(cam)
    scene.camera = cam
    return cam


def _render(scene, path):
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    return _load(path)


def _load(path):
    image = bpy.data.images.load(str(path))
    w, h = image.size
    px = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(image)
    return np.ascontiguousarray(px)


def _save(px, path):
    h, w = px.shape[:2]
    image = bpy.data.images.new(path.stem, w, h, alpha=True)
    image.pixels[:] = np.ascontiguousarray(px[::-1]).ravel()
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def _ortho_shot(scene, cam, direction, tmp, shaded):
    target = Vector((0, 0, 0.95))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.3
    cam.location = target + direction * 10
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = "BLENDER_EEVEE" if shaded else "BLENDER_WORKBENCH"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0, 0, 0)
    return _render(scene, tmp)


# --- Align and score -----------------------------------------------------------------------

def _anchor(mask):
    rows = np.nonzero(mask.any(axis=1))[0]
    top, bottom = rows[0], rows[-1]
    legs = mask[int(top + 0.6 * (bottom - top)):bottom + 1]
    xs = np.nonzero(legs)[1]
    return top, bottom, float(np.median(xs))


def align(model_px, model_mask, ref_mask):
    """Resample the model render into the reference crop's frame: same height, legs centred."""
    rt, rb, rx = _anchor(ref_mask)
    mt, mb, mx = _anchor(model_mask)
    s = (mb - mt) / max(1, rb - rt)  # model pixels per reference pixel
    h, w = ref_mask.shape
    ys = np.clip(np.round(mt + (np.arange(h) - rt) * s).astype(int), 0, model_mask.shape[0] - 1)
    xs = np.round(mx + (np.arange(w) - rx) * s).astype(int)
    inside_x = (xs >= 0) & (xs < model_mask.shape[1])
    xs = np.clip(xs, 0, model_mask.shape[1] - 1)
    mask = model_mask[ys][:, xs] & inside_x[None, :]
    px = model_px[ys][:, xs]
    return mask, px


def iou(a, b):
    return float((a & b).sum() / max(1, (a | b).sum()))


def _over_parchment(px):
    alpha = px[..., 3:4]
    return px * alpha + PARCHMENT * (1 - alpha)


def _scale_to_height(px, height):
    h, w = px.shape[:2]
    new_w = max(1, int(w * height / h))
    return px[(np.arange(height) * h / height).astype(int)][:, (np.arange(new_w) * w / new_w).astype(int)]


def run(ctx, pass_name=None):
    if not (CROPS / "mask_front.png").exists():
        import runpy
        runpy.run_path(str(HERE / "crop_references.py"))  # crops are regenerated, not committed
    scene = bpy.context.scene
    pass_name = pass_name or min(o.get("pass", "D0") for o in scene.objects if "pass" in o)
    REVIEW.mkdir(exist_ok=True)
    tmp = REVIEW / "_tmp.png"
    bpy.context.view_layer.objects.active = ctx.rig
    bpy.ops.object.mode_set(mode="POSE")
    reference_stance(ctx.rig)
    cam = _setup(scene)
    toon.apply(scene, list(scene.objects))
    scene.render.engine = "BLENDER_WORKBENCH"
    scores_path = REVIEW / "scores.json"
    scores = json.loads(scores_path.read_text()) if scores_path.exists() else {}
    scores[pass_name] = {}
    for view, direction in VIEWS.items():
        ref = _load(CROPS / f"turn_{view}.png")
        ref_mask = _load(CROPS / f"mask_{view}.png")[..., 0] > 0.5
        # The new wind-blown tails extend beyond the sheet's narrow crops. Count that area.
        pad = ref.shape[1] // 2
        ref = np.pad(ref, ((0,0),(pad,pad),(0,0)), mode="edge")
        ref_mask = np.pad(ref_mask, ((0,0),(pad,pad)))
        silhouette = _ortho_shot(scene, cam, direction, tmp, shaded=False)[..., 3] > 0.5
        shaded = _ortho_shot(scene, cam, direction, tmp, shaded=True)
        mask, px = align(shaded, silhouette, ref_mask)
        score = iou(mask, ref_mask)
        scores[pass_name][view] = round(score, 3)
        overlap = np.zeros(ref.shape, np.float32)
        overlap[..., 3] = 1
        overlap[ref_mask & mask] = (0.55, 0.55, 0.55, 1)
        overlap[ref_mask & ~mask] = (0.85, 0.2, 0.2, 1)
        overlap[~ref_mask & mask] = (0.2, 0.75, 0.85, 1)
        sheet = np.concatenate([ref, _over_parchment(px), overlap], axis=1)
        _save(_scale_to_height(sheet, 900), REVIEW / f"{pass_name}_{view}.png")
        print(f"T-048: {pass_name} {view}: silhouette overlap {score:.3f}")
    # Three-quarter view next to the main render.
    cam.data.type = "PERSP"
    cam.data.lens = 85
    eye = Vector((-2.2, -5.2, 1.35))
    cam.location = eye
    cam.rotation_euler = (Vector((0, 0, 0.93)) - eye).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 900, 1400
    three = _over_parchment(_render(scene, tmp))
    main = _load(CROPS / "full_three_quarter.png")
    sheet = np.concatenate([_scale_to_height(main, 1000), _scale_to_height(three, 1000)], axis=1)
    _save(sheet, REVIEW / f"{pass_name}_three_quarter.png")
    tmp.unlink(missing_ok=True)
    scores_path.write_text(json.dumps(scores, indent=2) + "\n")
    return scores[pass_name]
