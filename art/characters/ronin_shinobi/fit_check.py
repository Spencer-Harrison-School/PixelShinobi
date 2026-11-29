"""Inspect the Phase 0 cloth rig and sample contacts in the saved combat study.
    blender -b art/characters/ronin_shinobi/ronin_phase0.blend -P art/characters/ronin_shinobi/fit_check.py
Intersections count triangles touching the trousers, not penetration depth. Open garment
surfaces have no unambiguous inside. The full production mocap corpus is checked at integration.
"""

import json
from mathutils import Matrix, Vector
import numpy as np
import bpy
from mathutils.bvhtree import BVHTree


def surface(obj, deps):
    ev = obj.evaluated_get(deps)
    return BVHTree.FromPolygons(
        [ev.matrix_world @ v.co for v in ev.data.vertices], [p.vertices[:] for p in ev.data.polygons]
    )


def fit_panels(ctx):
    """Ease gores around the evaluated hakama in the spread stance, preserving their cut edges.

    Measure extra fabric required along radial rays. Relax offsets across adjacent UV rows and
    columns so an isolated pleat produces a smooth drape. Bones stay on the original pattern
    centreline and the pinned waist seam stays sewn into the sash.
    """
    from compare import reference_stance

    reference_stance(ctx.rig)
    deps = bpy.context.evaluated_depsgraph_get()
    from fabric import pose_cloth

    panels = [o for o in ctx.parts["mid_robe"] + ctx.parts["outer_robe"] if o.get("seam_parent") == "Hips"]
    legs = [surface(o, deps) for o in ctx.parts["trousers"]]
    allowances = {o: np.zeros(len(o.data.vertices)) for o in panels}
    for drive, follow in ((0, 0), (-1, -0.37), (1, -0.54), (0.37, 1), (0, 0.5), (0, -0.75)):
        pose_cloth(ctx.rig, panels, drive, follow)
        bpy.context.view_layer.update()
        for obj in panels:
            ev = obj.evaluated_get(deps)
            extra = allowances[obj]
            # Only the pattern surface: the thickness modifier appends its offset copy after it.
            for v in list(ev.data.vertices)[: len(extra)]:
                p = ev.matrix_world @ v.co
                direction = Vector((p.x, p.y, 0)).normalized()
                clearance = 0.025 if obj["layer"] == 5 else 0.015
                for leg in legs:
                    hit, _, _, _ = leg.ray_cast(p + direction * 0.8, -direction, 0.95)
                    if hit is not None:
                        extra[v.index] = max(extra[v.index], 1.32 * ((hit - p).dot(direction) + clearance))
    for obj in panels:
        columns = obj["pattern_columns"]
        extra = allowances[obj].reshape(-1, columns)
        for _ in range(4):
            pad = np.pad(extra, 1, mode="edge")
            extra = np.maximum.reduce(
                [
                    extra,
                    pad[1:-1, :-2] * 0.85,
                    pad[1:-1, 2:] * 0.85,
                    pad[:-2, 1:-1] * 0.77,
                    pad[2:, 1:-1] * 0.77,
                ]
            )
        extra[0, :] = 0
        for v, amount in zip(obj.data.vertices, extra.ravel()):
            direction = Vector((v.co.x, v.co.y, 0)).normalized()
            v.co += direction * float(amount)
        obj.data.update()
    for pb in ctx.rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


def check():
    scene = bpy.context.scene
    rig = bpy.data.objects["RoninRig"]
    panels = [o for o in scene.objects if "seam_parent" in o]
    seams = 0
    for obj in panels:
        parent = obj["seam_parent"]
        row = [
            v
            for v in obj.data.vertices
            if any(obj.vertex_groups[g.group].name == parent and g.weight > 0.9999 for g in v.groups)
        ]
        assert row, obj.name + " has no pinned seam"
        seams += len(row)
        assert all(abs(sum(g.weight for g in v.groups) - 1) < 0.0001 for v in obj.data.vertices), obj.name
        assert rig.data.bones[obj.name + ".01"].parent.name == parent
        assert obj.modifiers["Armature"].object == rig
    contacts = {}
    scarf_contacts = {}
    for frame in range(scene.frame_start, scene.frame_end + 1):
        scene.frame_set(frame)
        deps = bpy.context.evaluated_depsgraph_get()
        trousers = [surface(o, deps) for o in scene.objects if o.name.startswith("Hakama ")]
        hands_and_bracers = [
            surface(o, deps)
            for o in scene.objects
            if o.name == "Hands" or o.name.startswith(("Bracer base", "Fingerless palm"))
        ]
        for obj in panels:
            if obj["seam_parent"] == "Chest":
                scarf = surface(obj, deps)
                if any(scarf.overlap(limb) for limb in hands_and_bracers):
                    scarf_contacts.setdefault(frame, []).append(obj.name)
        hits = {}
        for obj in panels:
            if obj["seam_parent"] != "Hips":
                continue
            mesh = surface(obj, deps)
            touched = set(a for leg in trousers for a, b in mesh.overlap(leg))
            if touched:
                hits[obj.name] = len(touched)
        if hits:
            contacts[frame] = hits
    meshes = [
        o.evaluated_get(deps)
        for o in scene.objects
        if o.type == "MESH" and o.parent == rig and not o.hide_render
    ]
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    report = {
        "bones": len(rig.data.bones),
        "visible_triangles": tris,
        "cloth_pieces": len(panels),
        "fully_pinned_vertices": seams,
        "sampled_frames": scene.frame_end - scene.frame_start + 1,
        "robe_faces_touching_trousers": contacts,
        "scarf_contacts_with_hands_or_bracers": scarf_contacts,
    }
    print(json.dumps(report, indent=2))
    return report


if __name__ == "__main__":
    check()
