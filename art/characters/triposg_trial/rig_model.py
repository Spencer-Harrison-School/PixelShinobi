"""T-116: transfer skin weights, retaining original GLB skeleton/animations verbatim.

Run with Blender --background --factory-startup --python <this file>.
Only the mesh payload and untextured material definitions change in the runtime GLB.
"""
import collections
import copy
import hashlib
import json
import math
import struct
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
SOURCE = REPO / "game/actors/player/model/shinobi_mage.glb"
INPUT = HERE / "output/ronin_triposg_comparison.glb"
OUTPUT = REPO / "game/actors/player/model/triposg_trial/ronin_triposg_rigged.glb"


def read_glb(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20:20 + size])
    offset = 20 + size
    binary_size = struct.unpack_from("<I", data, offset)[0]
    return document, bytearray(data[offset + 8:offset + 8 + binary_size])


def write_glb(path, document, binary):
    while len(binary) % 4:
        binary.append(0)
    document["buffers"][0]["byteLength"] = len(binary)
    header = json.dumps(document, separators=(",", ":")).encode()
    header += b" " * ((-len(header)) % 4)
    total = 12 + 8 + len(header) + 8 + len(binary)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, total)
                     + struct.pack("<II", len(header), 0x4E4F534A) + header
                     + struct.pack("<II", len(binary), 0x004E4942) + binary)


def add_accessor(document, binary, data, component_type, value_type, target=34962):
    data = np.ascontiguousarray(data)
    while len(binary) % 4:
        binary.append(0)
    view = len(document["bufferViews"])
    document["bufferViews"].append({"buffer": 0, "byteOffset": len(binary),
                                  "byteLength": data.nbytes, "target": target})
    binary.extend(data.tobytes())
    accessor = {"bufferView": view, "componentType": component_type,
                "count": len(data), "type": value_type}
    if value_type == "VEC3":
        accessor.update(min=data.min(axis=0).tolist(), max=data.max(axis=0).tolist())
    document["accessors"].append(accessor)
    return len(document["accessors"]) - 1


def barycentric(point, a, b, c):
    u, v, w = b - a, c - a, point - a
    uu, uv, vv, wu, wv = u.dot(u), u.dot(v), v.dot(v), w.dot(u), w.dot(v)
    denominator = uu * vv - uv * uv
    if abs(denominator) < 1e-16:
        return (1.0, 0.0, 0.0)
    beta = (vv * wu - uv * wv) / denominator
    gamma = (uu * wv - uv * wu) / denominator
    weights = np.maximum([1.0 - beta - gamma, beta, gamma], 0.0)
    return weights / weights.sum()


def clean_components(obj):
    """Drop only isolated debris smaller than 32 triangles; keep substantial separate parts."""
    parents = list(range(len(obj.data.vertices)))
    def root(index):
        while parents[index] != index:
            parents[index] = parents[parents[index]]
            index = parents[index]
        return index
    for face in obj.data.polygons:
        a = root(face.vertices[0])
        for index in face.vertices[1:]:
            parents[root(index)] = a
    sizes = collections.Counter(root(face.vertices[0]) for face in obj.data.polygons)
    faces = [list(face.vertices) for face in obj.data.polygons if sizes[root(face.vertices[0])] >= 32]
    used = sorted({i for face in faces for i in face})
    remap = {old: new for new, old in enumerate(used)}
    vertices = [obj.data.vertices[i].co.copy() for i in used]
    data = bpy.data.meshes.new("TripoSG_Cleaned")
    data.from_pydata(vertices, [], [[remap[i] for i in face] for face in faces])
    data.update()
    removed = len(obj.data.polygons) - len(faces)
    obj.data = data
    return removed


def region_at(point):
    side = "L" if point.x < 0 else "R"
    if point.z > 1.59:
        return "head"
    if abs(point.x) > 0.32 and point.z > 1.06 or abs(point.x) > 0.43 and point.z > 0.76:
        return "arm_" + side
    if point.z < 0.28 and abs(point.x) < 0.36:
        return "leg_" + side
    if point.z < 0.48 and abs(point.x) < 0.24 and -0.18 < point.y < 0.17:
        return "leg_" + side
    if point.z < 1.04 and abs(point.x) < 0.24 and -0.11 < point.y < 0.12:
        return "leg_" + side
    if point.z < 1.12:
        return "cloth"
    return "body"


def split_deformation_regions(obj):
    """Cut generated welds at body/garment boundaries before transferring weights."""
    positions, faces, keys, vertex_regions = [], [], {}, []
    for face in obj.data.polygons:
        center = sum((obj.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
        region = region_at(center)
        indices = []
        for index in face.vertices:
            # Keep head, torso and limbs continuous. Only detach the fused robe shell.
            family = "cloth" if region == "cloth" else "body"
            key = (index, family)
            if key not in keys:
                keys[key] = len(positions)
                positions.append(obj.data.vertices[index].co.copy())
                vertex_regions.append(region)
            indices.append(keys[key])
        faces.append(indices)
    data = bpy.data.meshes.new("TripoSG_SeparatedDeformationRegions")
    data.from_pydata(positions, [], faces)
    data.update()
    obj.data = data
    return vertex_regions


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
    donor = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.parent == rig)
    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(INPUT))
    candidate = next(obj for obj in set(bpy.data.objects) - before if obj.type == "MESH")
    # Both GLBs are already at matching height, +Y up / +Z front in glTF.
    candidate.data.transform(candidate.matrix_world)
    candidate.matrix_world.identity()
    removed = clean_components(candidate)
    # The reference has steeper/shorter arms than the game's 45-degree rest pose.
    # Fit the mesh to the unchanged skeleton, not the skeleton to the mesh.
    hand_points = [v.co.y for v in candidate.data.vertices if abs(v.co.x) > 0.50 and 0.80 < v.co.z < 1.12]
    hand_y_shift = rig.data.bones["Hand_R"].head_local.y - float(np.median(hand_points))
    for vertex in candidate.data.vertices:
        if vertex.co.z > 0.70 and abs(vertex.co.x) > 0.25:
            blend = min(max((abs(vertex.co.x) - 0.25) / 0.33, 0.0), 1.0) * min(max((vertex.co.z - 0.70) / 0.30, 0.0), 1.0)
            vertex.co.x += math.copysign(0.11 * blend, vertex.co.x)
            vertex.co.z += 0.10 * blend
            vertex.co.y += hand_y_shift * blend
    vertex_regions = split_deformation_regions(candidate)
    donor.data.calc_loop_triangles()
    vertices = [vertex.co.copy() for vertex in donor.data.vertices]
    triangles = [tuple(triangle.vertices) for triangle in donor.data.loop_triangles]
    group_names = {group.index: group.name for group in donor.vertex_groups}
    donor_weights = [{group_names[group.group]: group.weight for group in vertex.groups
                      if group.weight > 1e-7 and group_names[group.group] in rig.data.bones}
                     for vertex in donor.data.vertices]

    triangle_groups = collections.defaultdict(list)
    for index, triangle in enumerate(triangles):
        sums = collections.defaultdict(float)
        for vertex in triangle:
            for name, weight in donor_weights[vertex].items():
                sums[name] += weight / 3
        triangle_groups["all"].append(index)
        if sum(weight for name, weight in sums.items() if name in ("Hips", "Spine", "Chest", "Neck", "Head", "Clavicle_L", "Clavicle_R")) > 0.45:
            triangle_groups["body"].append(index)
        if sum(weight for name, weight in sums.items() if name.startswith(("Over robe ", "Under robe "))) > 0.45:
            triangle_groups["cloth"].append(index)
        for side in ("L", "R"):
            if sum(weight for name, weight in sums.items() if name.endswith("_" + side)
                   and name.startswith(("Clavicle", "UpperArm", "Forearm", "Hand", "Thumb", "Index", "Middle", "Ring", "Pinky"))) > 0.45:
                triangle_groups["arm_" + side].append(index)
            if sum(weight for name, weight in sums.items() if name.endswith("_" + side)
                   and name.startswith(("Thigh", "Shin", "Foot", "Toe"))) > 0.45:
                triangle_groups["leg_" + side].append(index)
    trees = {name: BVHTree.FromPolygons(vertices, [triangles[i] for i in indices], all_triangles=True)
             for name, indices in triangle_groups.items()}
    all_weights, material_ids, distances, regions = [], [], [], collections.Counter()
    for vertex in candidate.data.vertices:
        point = vertex.co
        region = vertex_regions[vertex.index]
        donor_region = "body" if region == "head" else region
        nearest, _, local_index, distance = trees[donor_region].find_nearest(point)
        index = triangle_groups[donor_region][local_index]
        triangle = triangles[index]
        weights = collections.defaultdict(float)
        for donor_index, blend in zip(triangle, barycentric(nearest, *(vertices[i] for i in triangle))):
            for name, weight in donor_weights[donor_index].items():
                weights[name] += blend * weight
        # Exclude adjacent but unrelated appendages/layers even when donor vertices blend.
        def allowed(name):
            if region.startswith("leg_"):
                return name.endswith(region[-2:]) and name.startswith(("Thigh", "Shin", "Foot", "Toe"))
            if region.startswith("arm_"):
                return name.endswith(region[-2:]) and name.startswith(("Clavicle", "UpperArm", "Forearm", "Hand", "Thumb", "Index", "Middle", "Ring", "Pinky"))
            if region == "cloth":
                return name.startswith(("Over robe ", "Under robe ")) or name == "Hips"
            return name in ("Hips", "Spine", "Chest", "Neck", "Head", "Clavicle_L", "Clavicle_R")
        weights = {name: weight for name, weight in weights.items() if allowed(name)}
        if region == "head":
            weights = {"Head": 1.0}
        if region == "cloth":
            # The generated layers are fused. Retain chain motion with a stable hip anchor.
            total = sum(weights.values())
            weights = {name: weight / total * 0.65 for name, weight in weights.items()}
            weights["Hips"] = weights.get("Hips", 0.0) + 0.35
        strongest = sorted(weights.items(), key=lambda item: item[1], reverse=True)[:4]
        total = sum(weight for _, weight in strongest)
        assert total > 0, (vertex.index, point)
        all_weights.append({name: weight / total for name, weight in strongest if weight > 1e-7})
        # Palette mapping only; texture coordinates are not fabricated.
        material = donor.data.polygons[donor.data.loop_triangles[index].polygon_index].material_index
        material_name = donor.material_slots[material].material.name
        palette = {slot.material.name: i for i, slot in enumerate(donor.material_slots)}
        if material_name in ("scarf", "markings") and point.z < 1.38:
            material = palette["outer_robe"]
        if 1.38 < point.z < 1.55 and abs(point.x) < 0.24:
            material = palette["scarf"]
        if region == "head" and material_name == "markings":
            material = palette["mid_robe"]
        if 0.18 < point.x < 0.44 and 1.26 < point.z < 1.55 and -0.13 < point.y < 0.12:
            material = palette["armour"]
        material_ids.append(material)
        distances.append(distance)
        regions[region] += 1
    # Smooth only within a separated deformation region; never average cloth into legs.
    neighbors = [set() for _ in all_weights]
    for edge in candidate.data.edges:
        a, b = edge.vertices
        neighbors[a].add(b)
        neighbors[b].add(a)
    for iteration in range(48):
        updated = []
        for index, weights in enumerate(all_weights):
            blended = collections.defaultdict(float, {name: weight * 0.45 for name, weight in weights.items()})
            adjacent = neighbors[index]
            if not adjacent:
                updated.append(weights)
                continue
            for other in adjacent:
                for name, weight in all_weights[other].items():
                    blended[name] += weight * 0.55 / len(adjacent)
            strongest = sorted(blended.items(), key=lambda item: item[1], reverse=True)[:(4 if iteration == 47 else 8)]
            total = sum(weight for _, weight in strongest)
            updated.append({name: weight / total for name, weight in strongest if weight > 1e-7})
        all_weights = updated
    for group in donor.vertex_groups:
        if group.name in rig.data.bones:
            candidate.vertex_groups.new(name=group.name)
    for index, weights in enumerate(all_weights):
        for name, weight in weights.items():
            candidate.vertex_groups[name].add([index], weight, "REPLACE")
    for slot in donor.material_slots:
        candidate.data.materials.append(slot.material)
    for face in candidate.data.polygons:
        votes = collections.Counter(material_ids[i] for i in face.vertices)
        face.material_index = votes.most_common(1)[0][0]
        face.use_smooth = True
    candidate.name = "TripoSG_Ronin"
    candidate.parent = rig
    modifier = candidate.modifiers.new("OriginalRoninSkeleton", "ARMATURE")
    modifier.object = rig
    donor.hide_render = True
    donor.hide_set(True)

    document, binary = read_glb(SOURCE)
    original = copy.deepcopy(document)
    skin = document["skins"][0]
    joint_indices = {document["nodes"][node]["name"]: index for index, node in enumerate(skin["joints"])}
    positions = np.array([(v.co.x, v.co.z, -v.co.y) for v in candidate.data.vertices], dtype="<f4")
    normals = np.array([(v.normal.x, v.normal.z, -v.normal.y) for v in candidate.data.vertices], dtype="<f4")
    joints = np.zeros((len(positions), 4), dtype="<u2")
    weights_array = np.zeros((len(positions), 4), dtype="<f4")
    for index, weights in enumerate(all_weights):
        for influence, (name, weight) in enumerate(weights.items()):
            joints[index, influence] = joint_indices[name]
            weights_array[index, influence] = weight
    assert np.isfinite(weights_array).all() and (weights_array >= 0).all()
    assert np.allclose(weights_array.sum(axis=1), 1.0, atol=1e-6)
    attributes = {
        "POSITION": add_accessor(document, binary, positions, 5126, "VEC3"),
        "NORMAL": add_accessor(document, binary, normals, 5126, "VEC3"),
        "JOINTS_0": add_accessor(document, binary, joints, 5123, "VEC4"),
        "WEIGHTS_0": add_accessor(document, binary, weights_array, 5126, "VEC4"),
    }
    primitives = []
    by_material = collections.defaultdict(list)
    for face in candidate.data.polygons:
        assert len(face.vertices) == 3
        by_material[face.material_index].extend(face.vertices)
    for material, indices in sorted(by_material.items()):
        primitives.append({"attributes": attributes, "indices": add_accessor(document, binary,
                           np.array(indices, dtype="<u4"), 5125, "SCALAR", 34963),
                           "material": material, "mode": 4})
    mesh_index = next(node["mesh"] for node in document["nodes"] if "skin" in node and "mesh" in node)
    document["meshes"][mesh_index] = {"name": "TripoSG_RoninMesh", "primitives": primitives}
    for material in document["materials"]:
        for key in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            material.pop(key, None)
        pbr = material.get("pbrMetallicRoughness", {})
        pbr.pop("baseColorTexture", None)
        pbr.pop("metallicRoughnessTexture", None)
        material["doubleSided"] = True
    # No texture coordinates were transferred. Avoid importing unused original textures.
    for field in ("images", "textures", "samplers"):
        document.pop(field, None)
    for field in ("nodes", "skins", "animations"):
        assert document[field] == original[field], field
    write_glb(OUTPUT, document, binary)
    # This source is optional to edit further; runtime animation bytes remain original.
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "output/ronin_triposg_rigged.blend"))
    report = {
        "source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        "candidate_sha256": hashlib.sha256(INPUT.read_bytes()).hexdigest(),
        "bones": len(skin["joints"]), "animations": len(document["animations"]),
        "nodes_skins_animations_identical": True,
        "original_buffer_prefix_unchanged": bytes(binary[:len(read_glb(SOURCE)[1])]) == bytes(read_glb(SOURCE)[1]),
        "vertices": len(positions), "triangles": sum(len(indices) // 3 for indices in by_material.values()),
        "removed_debris_triangles": removed, "max_influences": 4,
        "weight_sum_max_error": float(np.max(np.abs(weights_array.sum(axis=1) - 1))),
        "transfer_distance_percentiles_m": np.percentile(distances, [50, 95, 100]).tolist(),
        "regions": dict(regions), "material_triangles": {donor.material_slots[i].material.name: len(indices) // 3 for i, indices in by_material.items()},
        "bone_influences": dict(collections.Counter(name for weights in all_weights for name in weights)),
    }
    (HERE / "output/rig_report.json").write_text(json.dumps(report, indent=2))
    print("T-116 RIGGED", json.dumps({k: v for k, v in report.items() if k != "bone_influences"}, indent=2), flush=True)


if __name__ == "__main__":
    main()
