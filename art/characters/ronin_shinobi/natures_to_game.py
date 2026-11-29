"""T-053: copy the Ronin's nature palettes (natures.json) into the game's Nature resources.

    blender --background --factory-startup --python art/characters/ronin_shinobi/natures_to_game.py

For every nature with a game id (fire -> ember, water -> tide, lightning -> spark), the
`slot_colors` dictionary in game/data/natures/<id>.tres gets the Ronin's slot names (outer_robe,
mid_robe, pattern, markings and so on) and its eye colour. Existing keys stay (the old Shinobi's
Cloak, Hood and so on) and nothing else in the file changes. Wind and Earth have no game nature
yet (post-v1), so they stay in natures.json only.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
NATURES = HERE.parents[2] / "game" / "data" / "natures"


def color(hex_code):
    r, g, b = (int(hex_code[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.6g}, {g:.6g}, {b:.6g}, 1)"


def sync(nature, data):
    path = NATURES / f"{data['game']}.tres"
    text = path.read_text()
    match = re.search(r"slot_colors = Dictionary\[String, Color\]\(\{\n(.*?)\n\}\)", text, re.S)
    entries = dict(re.findall(r'"([^"]+)": (Color\([^)]*\))', match.group(1)))
    entries.update({slot: color(value) for slot, value in data["slots"].items()})
    entries["Eyes"] = color(data["eyes"])
    block = ",\n".join(f'"{k}": {v}' for k, v in sorted(entries.items()))
    text = text[:match.start(1)] + block + text[match.end(1):]
    path.write_text(text)
    print(f"T-053: {path.name}: {len(data['slots'])} Ronin slots from {nature}")


def main():
    natures = json.loads((HERE / "natures.json").read_text())["natures"]
    for name, data in natures.items():
        if data.get("game"):
            sync(name, data)


main()
sys.exit(0)
