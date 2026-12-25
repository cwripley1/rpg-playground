#!/usr/bin/env python3
"""Builds the hero's sprite sheets from Universal LPC Spritesheet Character Generator parts.
    git clone https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator lpc
    python3 tools/build_hero.py lpc
Writes art/hero_green_cloak.png (walk: 9 x 4 frames of 64 px) and art/hero_slash.png
(sword slash: 6 x 4 frames of 128 px, the body centered in each frame). Rows are up,
left, down, right. Change a part here, rebuild both sheets, and update art/CREDITS.txt."""
import json
import sys
from pathlib import Path
from PIL import Image

LPC = Path(sys.argv[1])
ART = Path(__file__).resolve().parent.parent / "art"
S = LPC / "spritesheets"
hair = json.load(open(LPC / "palette_definitions/hair/hair_ulpc.json"))
cloth = json.load(open(LPC / "palette_definitions/cloth/cloth_ulpc.json"))


def hx(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def recolor(path, src, dst):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    swap = {hx(a): hx(b) for a, b in zip(src, dst)}
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[:3] in swap:
                px[x, y] = swap[c[:3]] + (c[3],)
    return im


def load(path):
    return Image.open(S / path).convert("RGBA")


def body(anim):
    """The hero's parts for one animation, stacked back to front."""
    layers = [
        recolor(S / f"cape/solid/bg/{anim}.png", cloth["white"], cloth["green"]),
        load(f"body/bodies/male/{anim}.png"),
        load(f"head/heads/human/male/{anim}.png"),
        recolor(S / f"legs/pants/male/{anim}.png", cloth["white"], cloth["brown"]),
        recolor(S / f"feet/boots/basic/male/{anim}.png", cloth["white"], cloth["leather"]),
        load(f"torso/clothes/longsleeve/laced/male/{anim}/forest.png"),
        recolor(S / f"cape/solid/fg/{anim}.png", cloth["white"], cloth["green"]),
        recolor(S / f"hair/messy1/adult/{anim}.png", hair["orange"], hair["light_brown"]),
        load(f"hat/holiday/christmas/adult/{anim}/maroon.png"),
    ]
    sheet = Image.new("RGBA", layers[0].size)
    for layer in layers:
        sheet.alpha_composite(layer)
    return sheet


def slash():
    """The slash body with the arming sword behind and in front of it."""
    sword = "weapon/sword/arming/attack_slash/"
    back, front = load(sword + "bg/steel.png"), load(sword + "fg/steel.png")
    hero = body("slash")
    sheet = Image.new("RGBA", back.size)
    sheet.alpha_composite(back)
    for row in range(4):
        for col in range(6):
            frame = hero.crop((col * 64, row * 64, col * 64 + 64, row * 64 + 64))
            sheet.alpha_composite(frame, (col * 128 + 32, row * 128 + 32))
    sheet.alpha_composite(front)
    return sheet


body("walk").save(ART / "hero_green_cloak.png")
slash().save(ART / "hero_slash.png")
print("Wrote art/hero_green_cloak.png and art/hero_slash.png")
