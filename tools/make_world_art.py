#!/usr/bin/env python3
"""Draws the blocker art in art/world/ for the Spirit Gems map. Run it again after
changing a drawing:
    python3 tools/make_world_art.py
The cracked rock is the boulder from art/tileset_village_abandoned.png (CC0) with
cracks drawn on; the hole, the bush, the chests and the gem stands are drawn here. Neither needs a credit line."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "world"
OUT.mkdir(parents=True, exist_ok=True)
INK = (20, 28, 28, 255)


def hole():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 1, 15, 15), fill=(92, 64, 44, 255))         # the dirt rim
    d.rectangle((1, 3, 14, 15), fill=(40, 28, 22, 255))
    d.rectangle((2, 6, 13, 15), fill=(12, 10, 10, 255))         # the dark drop
    d.line((1, 2, 14, 2), fill=(150, 104, 66, 255))
    img.save(OUT / "hole.png")


def cracked_rock():
    sheet = Image.open(ROOT / "art" / "tileset_village_abandoned.png").convert("RGBA")
    img = sheet.crop((7 * 16, 4 * 16, 8 * 16, 5 * 16))
    d = ImageDraw.Draw(img)
    d.line([(8, 2), (7, 6), (9, 9), (7, 13)], fill=INK)
    d.line([(7, 6), (4, 8)], fill=INK)
    d.line([(9, 9), (12, 10)], fill=INK)
    img.save(OUT / "cracked_rock.png")


def bush():
    """A small round bush, a quarter of a big tree, for gaps too small for a whole tree.
    It has the trees' dark outline and orange base, so it doesn't look like the
    outline-free shrub that the sword cuts."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    dark, mid, light, base = (84, 102, 38, 255), (116, 163, 52, 255), (173, 188, 58, 255), (228, 109, 58, 255)
    d.ellipse((2, 11, 13, 15), fill=(20, 27, 27, 90))              # shadow on the ground
    d.rectangle((5, 10, 10, 13), fill=base, outline=INK)           # orange base, as on the trees
    d.ellipse((1, 1, 14, 12), fill=mid, outline=INK)
    d.ellipse((3, 2, 9, 7), fill=light)
    d.ellipse((8, 4, 12, 8), fill=light)
    d.line((3, 10, 12, 10), fill=dark)
    img.save(OUT / "bush.png")


def chest(opened):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood, wood_dark, gold = (170, 104, 52, 255), (112, 64, 34, 255), (232, 184, 72, 255)
    if opened:
        d.rectangle((1, 2, 14, 6), fill=wood_dark, outline=INK)        # lid, tipped back
        d.rectangle((1, 7, 14, 14), fill=wood, outline=INK)
        d.rectangle((3, 8, 12, 10), fill=(30, 20, 16, 255))            # empty inside
        d.line((1, 11, 14, 11), fill=wood_dark)
    else:
        d.rectangle((1, 3, 14, 14), fill=wood, outline=INK)
        d.line((1, 8, 14, 8), fill=INK)                                # where the lid meets the box
        d.line((2, 5, 13, 5), fill=(198, 132, 72, 255))
        d.rectangle((7, 7, 8, 10), fill=gold, outline=INK)             # the lock
    img.save(OUT / ("chest_open.png" if opened else "chest_closed.png"))


def gem_stand():
    """A small stone stand in the inner shrine where a Spirit Gem goes."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((3, 12, 12, 15), fill=(120, 116, 112, 255), outline=INK)   # base
    d.rectangle((5, 6, 10, 12), fill=(168, 162, 154, 255), outline=INK)    # column
    d.rectangle((3, 4, 12, 6), fill=(196, 190, 182, 255), outline=INK)     # top
    img.save(OUT / "gem_stand.png")


hole()
cracked_rock()
gem_stand()
bush()
chest(False)
chest(True)
print("Drew", len(list(OUT.glob("*.png"))), "images in", OUT)
