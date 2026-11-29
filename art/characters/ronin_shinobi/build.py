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


def transfer_weights(obj, body, k=4, limb_side=None):
    """Copy skin weights to `obj` from the nearest body vertices (inverse-distance blend of `k`)."""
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
                if limb_side is None or not name.endswith(("_L", "_R")) or name.endswith("_" + limb_side):
                    blend[name] = blend.get(name, 0.0) + w / max(d, 1e-4) / total
        best = sorted(blend.items(), key=lambda x: -x[1])[:4]
        kept = sum(w for _, w in best)
        for name, w in best:
            group = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
            group.add([v.index], w / kept, "REPLACE")


def attach(obj, rig, body, skin):
    if isinstance(skin, tuple):
        parent, spec = skin
        bind_panel(obj, rig, spec, parent)
    elif skin in ("body", "body_L", "body_R"):
        transfer_weights(obj, body, limb_side=None if skin == "body" else skin[-1])
    else:
        group = obj.vertex_groups.new(name=skin)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Armature", "ARMATURE").object = rig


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
    if {"trousers","mid_robe","outer_robe"}.issubset(ctx.parts):
        from fit_check import fit_panels
        fit_panels(ctx)
    from fabric import fray_all
    print(f"T-049: {fray_all(bpy.context.scene.objects)} frayed threads and slivers on torn panel ends")
    body_module.expose_hands(body, j)
    return ctx


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ctx = build()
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
