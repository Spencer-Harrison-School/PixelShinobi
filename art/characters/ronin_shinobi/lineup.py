"""T-053: render every chakra nature and compose them into one lineup image.

    blender --background --factory-startup --python art/characters/ronin_shinobi/lineup.py

Runs a draft studio build per nature in natures.json (each one recolours every slot and sets the
markings glow), then writes review/natures_lineup.png: baseline first, then Fire, Wind, Earth,
Lightning and Water, each labelled underneath.
"""
import json
import subprocess
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
REVIEW = HERE / "review"


def load(path):
    image = bpy.data.images.load(str(path))
    w, h = image.size
    px = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(image)
    return px


def main():
    natures = json.loads((HERE / "natures.json").read_text())["natures"]
    blender = bpy.app.binary_path
    for name in natures:
        subprocess.run([blender, "--background", "--factory-startup", "--python", str(HERE / "build.py"), "--",
                        "--studio", "--draft", "--nature", name], check=True, capture_output=True)
        if name == "baseline":
            (REVIEW / "draft.png").replace(REVIEW / "nature_baseline.png")
        print(f"T-053: rendered {name}", flush=True)
    tiles = [load(REVIEW / f"nature_{name}.png") for name in natures]
    h = min(t.shape[0] for t in tiles)
    sheet = np.concatenate([t[:h] for t in tiles], axis=1)
    out = bpy.data.images.new("lineup", sheet.shape[1], h, alpha=True)
    out.pixels[:] = sheet.ravel()
    out.filepath_raw = str(REVIEW / "natures_lineup.png")
    out.file_format = "PNG"
    out.save()
    print("T-053: lineup ->", REVIEW / "natures_lineup.png", "(" + ", ".join(n["label"] for n in natures.values()) + ")")


main()
sys.exit(0)
