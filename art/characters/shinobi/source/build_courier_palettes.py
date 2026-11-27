"""Export color-only Dusk Courier studies and render the lineup from the resulting files."""
import json
import struct

from PIL import Image, ImageDraw

from render_lineup import BG, FG, GOLD, OUT, font, render

# Cloak, scarf, embroidery, trousers, hood, shin wraps, eyes.
PALETTES = {
    "Verdigris": ("397c72", "ad5a43", "e4be77", "2e4144", "284846", "989680", "ffdc93"),
    "Snow Heron": ("d3ceba", "35466e", "b6935c", "404c60", "777d83", "a6acb3", "c2f5ff"),
    "Red Lacquer": ("a53540", "37353e", "e1af74", "312e3c", "462b3b", "93837f", "ffba81"),
    "Night Orchid": ("5f457e", "78aaa1", "d7b8db", "363047", "3d314e", "9992a1", "d6ffee"),
    "Black Saffron": ("343841", "cf923c", "eacb8e", "494650", "2c2c36", "9e9387", "ffe397"),
}


def write_variant(original, path, palette):
    json_length = struct.unpack_from("<I", original, 12)[0]
    document = json.loads(original[20:20+json_length])
    binary = original[20+json_length:]
    cloak, scarf, edge, pants, hood, wraps, eyes = palette
    replacements = dict(zip(
        ("314968","783e44","bd9861","333951","29364a","958782","ffe397"), palette))
    for name, brightness in [("713a40",.92),("81434a",1.09),("68373e",.84)]:
        replacements[name] = bytes(min(255,round(c*brightness)) for c in bytes.fromhex(scarf)).hex()
    for material in document["materials"]:
        color = replacements.get(material["name"])
        if color:
            rgb = bytes.fromhex(color)
            material["pbrMetallicRoughness"]["baseColorFactor"] = [c/255 for c in rgb]+[1.]
            if "emissiveFactor" in material:
                material["emissiveFactor"] = [c/400 for c in rgb]
            material["name"] = color
    header = json.dumps(document,separators=(",",":")).encode()
    header += b" "*(-len(header)%4)
    path.write_bytes(struct.pack("<4sIII4s",b"glTF",2,20+len(header)+len(binary),len(header),b"JSON")
                     +header+binary)


def main():
    folder = OUT/"courier_palettes"
    folder.mkdir(exist_ok=True)
    original = (OUT/"dusk_courier.glb").read_bytes()
    board = Image.new("RGB",(1400,684),BG)
    draw = ImageDraw.Draw(board)
    draw.text((40,22),"PIXEL MAGES    /    COLOR STUDIES",font=font("consola.ttf",16),fill=GOLD)
    draw.text((38,48),"Dusk Courier",font=font("georgia.ttf",44),fill=FG)
    draw.line((40,114,1360,114),fill=(76,83,96))
    for i,(title,palette) in enumerate(PALETTES.items()):
        path = folder/(title.lower().replace(" ","_")+".glb")
        write_variant(original,path,palette)
        center = 156+i*272
        hero = render(path,9,-23,252,68)
        left = (hero.width-162)//2
        hero = hero.crop((left,0,left+162,252)).resize((243,378),Image.Resampling.NEAREST)
        board.paste(hero,(center-121,124))
        draw.text((center,517),title,font=font("georgia.ttf",25),fill=FG,anchor="mt")
        for j,color in enumerate(palette[:4]):
            x = center-65+j*33
            draw.rectangle((x,556,x+29,565),fill="#"+color)
        tiny = render(path,35,16,46,13).resize((96,92),Image.Resampling.NEAREST)
        board.paste(tiny,(center-48,584))
    board.save(folder/"palette_lineup.png")


if __name__ == "__main__":
    main()
