"""T-048: build the Ronin Shinobi from its parts, in layer order.

    blender --background --factory-startup --python art/characters/ronin_shinobi/build.py [-- --studio --proofs --motion | --no-compare]

The body and skeleton come from rig.py and body.py. Each module in parts/ builds one part of the
outfit (see docs/tech/ronin-shinobi-build-plan.md) and says how it is skinned. Once everything is
built and skinned, compare.py scores the silhouettes against the concept sheet and writes the
review images to review/.

A part module defines:
    NAME   the plan's part name
    LAYER  its place in the layer stack (0 body ... 8 hood)
    PASS   the detail pass it has reached (D0 ... D5)
    build(ctx) -> list of (object, skin), where skin is "body" (weights copied from the nearest
                  body surface), a side-specific body transfer, a rigid bone name, or a (seam parent, panel definition) pair
"""
import importlib
import sys
from pathlib import Path

import bpy
from mathutils import Vector, kdtree

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

from fabric import bind_panel
import body as body_module  # noqa: E402
import rig as rig_module  # noqa: E402

PARTS = [  # build order: inner layers first
    "inner_top", "trousers", "mid_robe", "sleeves", "chest_wraps", "obi", "outer_robe", "rope_and_knot",
    "shoulder_armour", "forearm_guards", "shin_guards", "tabi", "gloves", "scarf", "mask", "hood", "hair",
]


class Context:
    def __init__(self, joints, rig, body):
        self.j, self.rig, self.body = joints, rig, body
        self.parts = {}


def transfer_weights(obj, body, k=4, limb_side=None, allowed=None):
    """Copy skin weights to `obj` from the nearest body vertices (inverse-distance blend of `k`).
    With `allowed`, only those bones count, renormalised; a vertex whose neighbours carry none of
    them (e.g. deep in the armpit) falls back to Chest."""
    tree = kdtree.KDTree(len(body.data.vertices))
    for v in body.data.vertices:
        if limb_side is None or (v.co.x < 0) == (limb_side == "L"):
            tree.insert(v.co, v.index)
    tree.balance()
    names = {g.index: g.name for g in body.vertex_groups}
    body_weights = [{names[g.group]: g.weight for g in v.groups} for v in body.data.vertices]
    for v in obj.data.vertices:
        blend = {}
        found = tree.find_n(obj.matrix_world @ v.co, k)
        total = sum(1.0 / max(d, 1e-4) for _co, _i, d in found)
        for _co, i, d in found:
            for name, w in body_weights[i].items():
                if allowed is not None and name not in allowed:
                    continue
                if limb_side is None or not name.endswith(("_L", "_R")) or name.endswith("_" + limb_side):
                    blend[name] = blend.get(name, 0.0) + w / max(d, 1e-4) / total
        best = sorted(blend.items(), key=lambda x: -x[1])[:4] or [("Chest", 1.0)]
        kept = sum(w for _, w in best)
        for name, w in best:
            group = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
            group.add([v.index], w / kept, "REPLACE")


# T-049 (D1): garments on the torso take weights from these bones only. Copied freely, a coat's
# flanks near the armpit picked up upper-arm weights and swung into the robe beneath when the arms
# moved (fit check). The collarbones stay in, so the shoulders follow a shrug.
TORSO_BONES = {"Hips", "Spine", "Chest", "Neck", "Clavicle_L", "Clavicle_R"}


def _smooth(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)


# Where along the arm (metres from the shoulder joint) each blend happens, and over how far:
# clavicle to upper arm at the shoulder, upper arm to forearm across the elbow (at 0.295 m),
# forearm to its twist bone at mid-forearm.
ARM_BLENDS = [("Clavicle_{s}", "UpperArm_{s}", -0.05, 0.05), ("UpperArm_{s}", "Forearm_{s}", 0.245, 0.345),
              ("Forearm_{s}", "ForearmTwist_{s}", 0.38, 0.47)]


def arm_weights(obj, rig, s):
    """T-049 (D1): weight a sleeve by its position along the arm, not by the nearest body vertex.

    Each vertex is projected onto the arm chain (upper arm, forearm, forearm twist) and weighted
    by how far down the arm it lies, with smooth blends at the shoulder, across the elbow and at
    the forearm twist. Copying from the nearest body vertex could pull in torso weights near the
    armpit and gave the elbow no clean bend: the arm then poked through the sleeve."""
    bones = rig.data.bones
    chain = [bones[n + "_" + s] for n in ("UpperArm", "Forearm", "ForearmTwist")]
    starts, total = [], 0.0
    for b in chain:
        starts.append(total)
        total += (b.tail_local - b.head_local).length
    groups = {}
    for v in obj.data.vertices:
        p = obj.matrix_world @ v.co
        best = None
        for b, start in zip(chain, starts):
            a, d = b.head_local, b.tail_local - b.head_local
            t = max(0.0, min(1.0, (p - a).dot(d) / d.length_squared))
            dist = (p - (a + d * t)).length
            along = start + t * d.length if not (t == 0.0 and start == 0.0) else (p - a).dot(d.normalized())
            if best is None or dist < best[0]:
                best = (dist, along)
        along = best[1]
        weights = {}
        remaining = 1.0
        for first, second, lo, hi in ARM_BLENDS:
            first, second = first.format(s=s), second.format(s=s)
            share = 1.0 - _smooth(lo, hi, along)
            weights[first] = weights.get(first, 0.0) + remaining * share
            remaining *= 1.0 - share
        weights["ForearmTwist_" + s] = weights.get("ForearmTwist_" + s, 0.0) + remaining
        for name, w in weights.items():
            if w > 1e-4:
                group = groups.get(name) or obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
                groups[name] = group
                group.add([v.index], w, "REPLACE")


def attach(obj, rig, body, skin):
    if isinstance(skin, tuple):
        parent, spec = skin
        bind_panel(obj, rig, spec, parent)
    elif skin in ("body", "body_L", "body_R"):
        transfer_weights(obj, body, limb_side=None if skin == "body" else skin[-1])
    elif skin == "torso":
        transfer_weights(obj, body, k=6, allowed=TORSO_BONES)
    elif skin in ("arm_L", "arm_R"):
        arm_weights(obj, rig, skin[-1])
    elif skin in ("armskin_L", "armskin_R"):
        # A close-fitting sleeve bends exactly like the arm beneath it: weights from the nearest
        # arm vertices, that arm's own bones only (T-049 fit check).
        s = skin[-1]
        allowed = {f"{b}_{s}" for b in ("Clavicle", "UpperArm", "Forearm", "ForearmTwist", "Hand")}
        transfer_weights(obj, body, k=4, limb_side=s, allowed=allowed)
    else:
        group = obj.vertex_groups.new(name=skin)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig


def is_hanging(obj):
    """Pieces that hang from the hips move up rigidly with them rather than stretching with the
    legs: the robes' skirt panels (the pieces whose chain is seamed to Hips), the obi and the rope."""
    if obj.get("part") in ("obi", "rope, knot and tassels"):
        return True
    return obj.get("part") in ("mid robe", "outer robe") and obj.get("seam_parent") == "Hips"


def stretch_legs(ctx):
    """Apply rig.LEG_STRETCH to the finished rest pose: every mesh, every bone (cloth chains
    included) and the joint table. Weights are per vertex, so they carry over unchanged."""
    from mathutils import Vector

    def remap(p):
        return Vector((p.x, p.y, rig_module.stretch_z(p.z)))

    lift = Vector((0, 0, rig_module.stretch_z(rig_module.HIP_Z) - rig_module.HIP_Z))
    hanging = {o.name for o in bpy.context.scene.objects if o.type == "MESH" and is_hanging(o)}
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            m, inv = obj.matrix_world, obj.matrix_world.inverted()
            for v in obj.data.vertices:
                world = m @ v.co
                v.co = inv @ (world + lift if obj.name in hanging else remap(world))
            obj.data.update()
    rig = ctx.rig
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    original = {b.name: (b.head.copy(), b.tail.copy()) for b in rig.data.edit_bones}
    for b in rig.data.edit_bones:
        head, tail = original[b.name]
        if b.name.rsplit(".", 1)[0] in hanging:  # a hanging panel's chain moves with its panel
            b.head, b.tail = head + lift, tail + lift
        else:
            b.head, b.tail = remap(head), remap(tail)
    bpy.ops.object.mode_set(mode="OBJECT")
    for key in list(ctx.j):
        ctx.j[key] = remap(ctx.j[key])
    print(f"T-049: legs stretched x{rig_module.LEG_STRETCH}: top of head at {rig_module.stretch_z(1.775):.3f} m")


# T-105: the stance the sheet shows: chest up and open, shoulders drawn back, head carried over
# them. Degrees about world X (+ leans forward) at each bone's joint, and clavicle retraction
# (shoulder tips moved back). Baked into the rest pose after the build, like the leg stretch, so
# every garment follows through its skin weights and every clip inherits it.
POSTURE = (("Spine", 0.0), ("Chest", -3.0), ("Neck", 2.0), ("Head", 1.0))
CLAVICLE_BACK = 5.0


def apply_posture(ctx):
    """Pose the spine and clavicles into POSTURE, bake the deformation into every skinned mesh
    and make that pose the new rest pose (cloth and armour bones included)."""
    import math
    from mathutils import Matrix

    rig = ctx.rig
    bpy.context.view_layer.objects.active = rig
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()

    def turn(name, axis, degrees):
        pb = rig.pose.bones[name]
        m = pb.matrix.copy()
        head = m.translation.copy()
        r = Matrix.Rotation(math.radians(degrees), 4, Vector(axis).normalized())
        pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ m
        bpy.context.view_layer.update()

    for name, degrees in POSTURE:
        turn(name, (1, 0, 0), degrees)
    for s, x in rig_module.SIDES:
        turn("Clavicle_" + s, (0, 0, 1), x * CLAVICLE_BACK)
    # Bake: evaluate each mesh with only its Armature modifier on, and keep those positions.
    deps = bpy.context.evaluated_depsgraph_get()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
    for obj in meshes:
        saved = [(m, m.show_viewport) for m in obj.modifiers if m.type != "ARMATURE"]
        for m, _ in saved:
            m.show_viewport = False
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        ev = obj.evaluated_get(deps)
        coords = [v.co.copy() for v in ev.data.vertices]
        for m, shown in saved:
            m.show_viewport = shown
        if len(coords) == len(obj.data.vertices):
            for v, co in zip(obj.data.vertices, coords):
                v.co = co
            obj.data.update()
    # The baked meshes must not deform twice: make the pose the rest pose.
    for obj in meshes:
        for m in obj.modifiers:
            if m.type == "ARMATURE":
                m.show_viewport = False
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in meshes:
        for m in obj.modifiers:
            if m.type == "ARMATURE":
                m.show_viewport = True
    bpy.context.view_layer.update()
    print(f"T-105: posture baked into the rest pose: {POSTURE}, clavicles back {CLAVICLE_BACK} deg")


def build(parts=PARTS):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    j = rig_module.joints()
    rig = rig_module.build_armature(j)
    body = body_module.build_body(j)
    missed = body_module.skin_to(body, rig)
    body.data.materials.append(importlib.import_module("parts").mat("skin"))
    ctx = Context(j, rig, body)
    report = []
    for name in parts:
        module = importlib.import_module("parts." + name)
        built = module.build(ctx)
        for obj, skin in built:
            obj["part"], obj["layer"], obj["pass"] = module.NAME, module.LAYER, module.PASS
            attach(obj, rig, body, skin)
        ctx.parts[name] = [obj for obj, _skin in built]
        report.append((module.LAYER, module.NAME, module.PASS, len(built)))
    print(f"T-048: body {len(body.data.vertices)} vertices ({missed} weighted by nearest bone), "
          f"{len(rig.data.bones)} bones")
    for layer, name, pass_, count in sorted(report):
        print(f"T-048:   layer {layer} {name} {pass_}: {count} objects")
    stretch_legs(ctx)
    if {"trousers","mid_robe","outer_robe"}.issubset(ctx.parts):
        from fit_check import fit_panels
        fit_panels(ctx)
    import markings
    print(f"T-053: {len(markings.build(ctx))} markings laid (shared emissive material)")
    from fabric import fray_all
    print(f"T-049: {fray_all(bpy.context.scene.objects)} frayed threads and slivers on torn panel ends")
    body_module.expose_hands(body, j)
    apply_posture(ctx)
    return ctx


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    nature = args[args.index("--nature") + 1] if "--nature" in args else "baseline"
    importlib.import_module("parts").set_nature(nature)
    ctx = build()
    ctx.nature = nature
    if "--fit-rest" in args:
        import fit_corpus
        fit_corpus.apply_pose(ctx.rig, {}, __import__("mathutils").Vector((0, 0, 0)))
        sizes = fit_corpus.outer_triangles()
        for label, count in fit_corpus.crossings().items():
            print(f"T-049: rest {label}: {count} of {sizes[label]} triangles crossing")
        return
    if "--fit-corpus" in args:
        import fit_corpus
        i = args.index("--fit-corpus")
        poses = Path(args[i + 1]) if i + 1 < len(args) and not args[i + 1].startswith("--") else HERE.parents[2] / "poses"
        fit_corpus.run(ctx, poses)
        return
    if "--studio" in args:
        import studio
        studio.make(ctx, args)
        return
    if "--no-compare" not in args:
        import compare
        compare.run(ctx)


if __name__ == "__main__":
    main()
