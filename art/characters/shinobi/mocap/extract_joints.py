"""Turn an ACCAD C3D capture into joint centres for the Shinobi rig (T-041).

    blender --background --factory-startup --python art/characters/shinobi/mocap/extract_joints.py -- \
        "<capture.c3d>" art/characters/shinobi/mocap/<name>.json

Any Python 3 works too (standard library only). Output, in metres and Blender axes (Z up):
the performer is mirrored left-right, because the rig's _L bones sit where an anatomical right
side is (feet point -Y and _L is at -X), so a capture's R leg drives the rig's _R bones. The
first frame is turned to face -Y and centred over the origin. Missing markers are filled from
the nearest frame that has them.

Source data: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0
(https://accad.osu.edu/research/motion-lab/system-data). Credit is kept in the output file.
"""
import json
import math
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from c3d_reader import read_c3d  # noqa: E402

ATTRIBUTION = ("Motion capture: ACCAD Open Motion Project, The Ohio State University, "
               "CC BY 3.0 (https://accad.osu.edu/research/motion-lab/system-data)")


def _add(a, b): return [a[i] + b[i] for i in range(3)]
def _sub(a, b): return [a[i] - b[i] for i in range(3)]
def _mul(a, s): return [a[i] * s for i in range(3)]
def _mid(*ps): return _mul([sum(p[i] for p in ps) for i in range(3)], 1.0 / len(ps))
def _len(a): return math.sqrt(sum(v * v for v in a))
def _unit(a):
    n = _len(a)
    return _mul(a, 1.0 / n) if n > 1e-9 else [0.0, 0.0, 0.0]


def _filled(clip):
    """Marker -> list of positions per frame, gaps filled from the nearest valid frame."""
    labels = [l.split(":")[-1] for l in clip["labels"]]
    tracks = {}
    for m, label in enumerate(labels):
        track = [f[m] for f in clip["frames"]]
        valid = [i for i, p in enumerate(track) if p is not None]
        if not valid:
            continue
        tracks[label] = [list(track[min(valid, key=lambda v: abs(v - i))]) for i in range(len(track))]
    return tracks


def joints(clip, aim=None):
    """Joint centres per frame (metres, mirrored, Z up). With `aim` (a joint name, e.g.
    "ankle_R"), the frame where that joint reaches furthest from the pelvis is turned to point
    -Y, so the strike goes where the game aims it; otherwise the first frame's pelvis faces -Y."""
    scale = 0.001 if clip.get("units", "mm").strip().lower() == "mm" else 1.0
    t = {k: [[-p[0] * scale, p[1] * scale, p[2] * scale] for p in v] for k, v in _filled(clip).items()}
    out = []
    for i in range(len(next(iter(t.values())))):
        m = {k: v[i] for k, v in t.items()}
        front, back = _mid(m["LFWT"], m["RFWT"]), _mid(m["LBWT"], m["RBWT"])
        pelvis = _mid(front, back)
        frame = {"pelvis": pelvis, "pelvis_front": front, "pelvis_back": back}
        for s in "LR":
            side_mid = _mid(m[s + "FWT"], m[s + "BWT"])
            # Hip centre: below and inside the waist markers (a common marker-set approximation).
            hip = _add(_add(pelvis, _mul(_sub(side_mid, pelvis), 0.72)), [0.0, 0.0, -0.085])
            frame["hip_" + s] = hip
            frame["knee_" + s] = m[s + "KNE"]
            frame["ankle_" + s] = m[s + "ANK"]
            frame["toe_" + s] = m[s + "TOE"]
            frame["heel_" + s] = m[s + "HEE"]
            frame["shoulder_" + s] = _add(m[s + "SHO"], [0.0, 0.0, -0.04])
            frame["elbow_" + s] = m[s + "ELB"]
            frame["wrist_" + s] = _mid(m[s + "WRA"], m[s + "WRB"])
            # Wrist bar ends (thumb side, little-finger side): forearm twist (T-045).
            frame["wrist_thumb_" + s] = m[s + "WRA"]
            frame["wrist_pinky_" + s] = m[s + "WRB"]
            frame["hand_" + s] = m[s + "FIN"]
        frame["chest_front"] = _mid(m["CLAV"], m["STRN"])
        frame["chest_back"] = _mid(m["C7"], m["T10"])
        frame["neck"] = _mid(m["CLAV"], m["C7"])
        frame["head_front"] = _mid(m["LFHD"], m["RFHD"])
        frame["head_back"] = _mid(m["LBHD"], m["RBHD"])
        frame["head_L"] = _mid(m["LFHD"], m["LBHD"])
        frame["head_R"] = _mid(m["RFHD"], m["RBHD"])
        out.append(frame)
    # Turn to face -Y and centre the first frame's pelvis over the origin.
    f0 = out[0]
    fwd = _sub(f0["pelvis_front"], f0["pelvis_back"])
    if aim:
        reach = lambda f: math.hypot(f[aim][0] - f0["pelvis"][0], f[aim][1] - f0["pelvis"][1])
        fwd = _sub(max(out, key=reach)[aim], f0["pelvis"])
    angle = -math.atan2(fwd[0], -fwd[1])  # undo the heading of fwd, measured from -Y
    c, s = math.cos(angle), math.sin(angle)
    origin = [f0["pelvis"][0], f0["pelvis"][1], 0.0]
    for frame in out:
        for k, p in frame.items():
            x, y = p[0] - origin[0], p[1] - origin[1]
            frame[k] = [round(c * x - s * y, 5), round(s * x + c * y, 5), round(p[2], 5)]
    return out


def main(src, dst, aim=None):
    clip = read_c3d(src)
    data = {"source": Path(src).name, "attribution": ATTRIBUTION, "rate": clip["rate"],
            "aim": aim, "frames": joints(clip, aim)}
    Path(dst).write_text(json.dumps(data, separators=(",", ":")) + "\n")
    return data


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    d = main(args[0], args[1], args[2] if len(args) > 2 else None)
    f = d["frames"]
    print("frames", len(f), "rate", d["rate"])
    for i in range(0, len(f), 6):
        fr = f[i]
        print(i, "pelvis", [round(v, 2) for v in fr["pelvis"]], "ankleR", [round(v, 2) for v in fr["ankle_R"]],
              "ankleL", [round(v, 2) for v in fr["ankle_L"]], "fwd", [round(v, 2) for v in _sub(fr["pelvis_front"], fr["pelvis_back"])])
