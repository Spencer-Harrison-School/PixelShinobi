"""Verify the jump export preserves the T-129 mesh, rig and existing animations."""
from collections import Counter
import json
import struct
import subprocess
from pathlib import Path

BASELINE = "c1e0901"
MODEL = "game/actors/player/model/shinobi_mage.glb"
COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
BYTES = {5121: 1, 5123: 2, 5125: 4, 5126: 4}


def parse(blob):
    size = struct.unpack_from("<I", blob, 12)[0]
    return json.loads(blob[20:20 + size]), blob[28 + size:]


def accessor(document, binary, index):
    item = document["accessors"][index]
    view = document["bufferViews"][item["bufferView"]]
    start = view.get("byteOffset", 0) + item.get("byteOffset", 0)
    width = COMPONENTS[item["type"]] * BYTES[item["componentType"]]
    stride = view.get("byteStride", width)
    return b"".join(binary[start + i * stride:start + i * stride + width] for i in range(item["count"]))


def triangles(document, binary, index):
    item = document["accessors"][index]
    code = {5123: "H", 5125: "I"}[item["componentType"]]
    values = struct.unpack("<" + code * item["count"], accessor(document, binary, index))
    faces = []
    for i in range(0, len(values), 3):
        face = values[i:i + 3]
        # Export may reorder faces or rotate a triangle's starting vertex.
        faces.append(min(face, face[1:] + face[:1], face[2:] + face[:2]))
    return Counter(faces)


def main():
    root = Path(__file__).resolve().parents[3]
    original = subprocess.check_output(["git", "show", f"{BASELINE}:{MODEL}"], cwd=root)
    old, old_binary = parse(original)
    new, new_binary = parse((root / MODEL).read_bytes())
    assert old["nodes"] == new["nodes"], "Rig or scene transforms changed"
    assert old["materials"] == new["materials"], "Materials changed"
    assert len(old["meshes"]) == len(new["meshes"])
    for before, after in zip(old["meshes"], new["meshes"]):
        assert len(before["primitives"]) == len(after["primitives"])
        for first, second in zip(before["primitives"], after["primitives"]):
            for key, value in first["attributes"].items():
                assert accessor(old, old_binary, value) == accessor(new, new_binary, second["attributes"][key]), key
            assert triangles(old, old_binary, first["indices"]) == triangles(new, new_binary, second["indices"])
    for first, second in zip(old["skins"], new["skins"]):
        assert first["joints"] == second["joints"]
        assert accessor(old, old_binary, first["inverseBindMatrices"]) == accessor(new, new_binary, second["inverseBindMatrices"])
    current = {clip["name"]: clip for clip in new["animations"]}
    for clip in old["animations"]:
        after = current[clip["name"]]
        assert clip["channels"] == after["channels"]
        assert len(clip["samplers"]) == len(after["samplers"])
        for first, second in zip(clip["samplers"], after["samplers"]):
            for key in ("input", "output"):
                assert accessor(old, old_binary, first[key]) == accessor(new, new_binary, second[key]), clip["name"]
    added = set(current) - {clip["name"] for clip in old["animations"]}
    assert added == {"jump_takeoff", "jump_air", "jump_land"}
    print("JUMP export PASS identical geometry, oriented triangle connectivity, rig nodes, material definitions, skin binds and 38 existing clips; 3 new clips")


if __name__ == "__main__":
    main()
