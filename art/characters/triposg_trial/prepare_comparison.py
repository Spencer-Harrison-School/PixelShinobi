"""Normalize the generated static mesh to current-player height, retaining raw output."""
import json
from pathlib import Path

import numpy as np
import trimesh
import pymeshlab

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
current = trimesh.load(ROOT / "game/actors/player/model/shinobi_mage.glb", force="scene")
source = trimesh.load(HERE / "output/ronin_triposg_source.glb", force="mesh")
# Explicit normals are necessary for Godot's runtime GLTFDocument loader.
source.export(HERE / "output/ronin_triposg_source.glb", include_normals=True)
low = trimesh.load(HERE / "output/ronin_triposg_20k.glb", force="mesh")
low.export(HERE / "output/ronin_triposg_20k.glb", include_normals=True)
ms = pymeshlab.MeshSet()
ms.add_mesh(pymeshlab.Mesh(vertex_matrix=source.vertices, face_matrix=source.faces))
ms.meshing_decimation_quadric_edge_collapse(targetfacenum=60000, preservenormal=True)
reduced = ms.current_mesh()
candidate = trimesh.Trimesh(reduced.vertex_matrix(), reduced.face_matrix())
candidate.fix_normals()
candidate.export(HERE / "output/ronin_triposg_60k.glb", include_normals=True)
source_bounds = candidate.bounds.copy()
factor = np.ptp(current.bounds[:, 1]) / np.ptp(source_bounds[:, 1])
candidate.apply_translation(-np.array([source_bounds[:, 0].mean(), source_bounds[0, 1], source_bounds[:, 2].mean()]))
candidate.apply_scale(factor)
candidate.apply_translation([0, current.bounds[0, 1], 0])
candidate.export(HERE / "output/ronin_triposg_comparison.glb", include_normals=True)
metadata = {
    "current_height": float(np.ptp(current.bounds[:, 1])), "scale_factor": float(factor),
    "comparison_bounds": candidate.bounds.tolist(), "current_bounds": current.bounds.tolist(),
    "candidate_faces": len(candidate.faces), "candidate_watertight": candidate.is_watertight,
    "candidate_components": len(candidate.split(only_watertight=False)),
    "current_meshes": len(current.geometry),
    "current_triangles": sum(len(mesh.faces) for mesh in current.geometry.values()),
    "front_direction": "+Z (Godot), -Y (Blender)",
    "note": "Static geometry comparison only; no rigging, material segmentation or gameplay replacement.",
}
(HERE / "output/comparison.json").write_text(json.dumps(metadata, indent=2))
print(json.dumps(metadata, indent=2))
