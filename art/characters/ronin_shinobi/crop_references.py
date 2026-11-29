"""T-048: cut the concept sheets into named crops and trace the turnaround silhouettes.

    blender --background --factory-startup --python art/characters/ronin_shinobi/crop_references.py

Reads reference/index.json. Writes reference/crops/<name>.png and a check montage
(reference/crops/_montage.png). For each turnaround view it also writes a silhouette mask
(reference/crops/mask_<view>.png). The figure is dark and the parchment is light, so a colour
distance threshold plus the largest connected region traces it.
"""
import json
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
REF = HERE / "reference"
OUT = REF / "crops"


def load(path):
    image = bpy.data.images.load(str(path))
    w, h = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]  # top row first
    bpy.data.images.remove(image)
    return np.ascontiguousarray(pixels)


def save(pixels, path):
    if pixels.ndim == 2:
        pixels = np.dstack([pixels, pixels, pixels, np.ones_like(pixels)])
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(path.stem, w, h, alpha=True)
    image.pixels[:] = np.ascontiguousarray(pixels[::-1]).ravel()
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def _flood(mask, seeds):
    """Cells of `mask` 4-connected to any seed."""
    h, w = mask.shape
    seen = np.zeros(mask.shape, dtype=bool)
    stack = [s for s in seeds if mask[s]]
    for s in stack:
        seen[s] = True
    while stack:
        y, x = stack.pop()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                stack.append((ny, nx))
    return seen


def largest_region(mask):
    remaining, best = mask.copy(), np.zeros(mask.shape, dtype=bool)
    while remaining.any():
        seed = tuple(np.argwhere(remaining)[0])
        region = _flood(remaining, [seed])
        remaining &= ~region
        if region.sum() > best.sum():
            best = region
    return best


def fill_holes(mask, largest=0.004):
    """Fill small enclosed holes (shading inside the figure). Big enclosed pockets of parchment,
    such as the gap between the legs or between an arm and the body, stay empty."""
    h, w = mask.shape
    border = [(y, x) for y in range(h) for x in (0, w - 1)] + [(y, x) for x in range(w) for y in (0, h - 1)]
    holes = ~mask & ~_flood(~mask, border)
    out = mask.copy()
    while holes.any():
        region = _flood(holes, [tuple(np.argwhere(holes)[0])])
        holes &= ~region
        if region.sum() < largest * mask.size:
            out |= region
    return out


def silhouette(crop):
    """Figure mask: pixels far in colour from the parchment around the crop's border."""
    rgb = crop[..., :3]
    edge = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    background = np.median(edge, axis=0)
    mask = np.linalg.norm(rgb - background, axis=2) > 0.18
    mask = fill_holes(largest_region(mask))
    # The cast shadow on the floor: bottom rows that span most of the crop's width are shadow,
    # not feet.
    for y in range(mask.shape[0] - 1, mask.shape[0] // 2, -1):
        if mask[y].mean() < 0.55:
            break
        mask[y] = False
    return mask


def montage(tiles, height=220, width=1820):
    rows, row, used = [], [], 0
    for tile in tiles:
        h, w = tile.shape[:2]
        scale = min(height / h, (width - 12) / w)
        new_h, new_w = max(1, int(h * scale)), max(1, int(w * scale))
        scaled = tile[(np.arange(new_h) * h / new_h).astype(int)][:, (np.arange(new_w) * w / new_w).astype(int)]
        scaled = np.pad(scaled, ((0, height - new_h), (0, 0), (0, 0)), constant_values=0.2)
        if used + new_w + 6 > width and row:
            rows.append(row)
            row, used = [], 0
        row.append(scaled)
        used += new_w + 6
    rows.append(row)
    gap = np.full((height, 6, 4), 0.2, np.float32)
    lines = []
    for r in rows:
        line = np.concatenate([x for t in r for x in (t, gap)], axis=1)
        lines.append(np.pad(line, ((0, 6), (0, width - line.shape[1]), (0, 0)), constant_values=0.2))
    return np.concatenate(lines, axis=0)


def main():
    index = json.loads((REF / "index.json").read_text())
    sheets = {k: load(REF / v) for k, v in index["sheets"].items()}
    OUT.mkdir(exist_ok=True)
    tiles = []
    for name, spec in index["crops"].items():
        x0, y0, x1, y1 = spec["rect"]
        crop = sheets[spec["sheet"]][y0:y1, x0:x1]
        save(crop, OUT / f"{name}.png")
        tiles.append(crop)
        if "view" in spec:
            mask = silhouette(crop)
            save(mask.astype(np.float32), OUT / f"mask_{spec['view']}.png")
            tiles.append(np.dstack([mask, mask, mask, np.ones_like(mask)]).astype(np.float32))
            print(f"T-048: mask {spec['view']}: {mask.mean() * 100:.0f} % of the crop")
    save(montage(tiles), OUT / "_montage.png")
    print("T-048: crops in", OUT)


main()
