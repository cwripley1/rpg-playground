#!/usr/bin/env python3
"""Draws the button and item art in art/ui/. Run it again after changing a drawing:
    python3 tools/make_ui_art.py
All of these drawings are made here, so they need no credit line."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "art" / "ui"
OUT.mkdir(parents=True, exist_ok=True)

INK = (20, 28, 28, 255)          # the dark outline the rest of the art uses
STEEL, STEEL_LIGHT = (176, 190, 197, 255), (236, 242, 244, 255)
GOLD, BROWN, BROWN_DARK = (232, 184, 72, 255), (150, 92, 52, 255), (98, 58, 34, 255)
BLUE, BLUE_LIGHT = (52, 120, 200, 255), (120, 182, 240, 255)
BOMB, BOMB_LIGHT, SPARK = (46, 52, 70, 255), (110, 120, 150, 255), (255, 214, 90, 255)


def new(size):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


# The shared panel look (hud/ui_style.gd): deep teal, a cream edge, a dark lip under it.
PANEL, PANEL_LIT, LIP = (31, 43, 43), (56, 74, 72), (12, 18, 18)
CREAM, GOLD_EDGE = (237, 222, 184), (247, 201, 97)


def button(size, name, ring=CREAM + (210,), fill=PANEL + (170,), width=1):
    """A round button: a disc with a darker lower lip, so it looks raised, and a ring."""
    img, d = new(size)
    d.ellipse((0, 1, size - 1, size - 1), fill=LIP + (fill[3],))
    d.ellipse((0, 0, size - 1, size - 2), fill=fill)
    d.arc((2, 2, size - 3, size - 4), 200, 340, fill=PANEL_LIT + (fill[3],), width=1)   # a soft top highlight
    d.ellipse((0, 0, size - 1, size - 2), outline=ring, width=width)
    img.save(OUT / name)


def sword():
    img, d = new(16)
    d.line((3, 12, 12, 3), fill=INK, width=3)       # outline of the blade
    d.line((4, 11, 12, 3), fill=STEEL, width=1)
    d.line((5, 11, 12, 4), fill=STEEL_LIGHT, width=1)
    d.line((2, 9, 6, 13), fill=INK, width=3)        # crossguard
    d.line((3, 10, 6, 13), fill=GOLD, width=1)
    d.rectangle((1, 13, 3, 15), fill=INK)           # handle
    d.point((2, 14), fill=BROWN)
    img.save(OUT / "icon_sword.png")


def boots():
    img, d = new(16)
    d.polygon([(4, 3), (9, 3), (9, 10), (14, 11), (14, 14), (4, 14)], fill=BROWN, outline=INK)
    d.line((5, 13, 13, 13), fill=BROWN_DARK)        # sole
    d.line((4, 5, 9, 5), fill=GOLD)                 # cuff
    d.polygon([(1, 4), (4, 6), (4, 9), (0, 7)], fill=STEEL_LIGHT, outline=INK)  # little wing
    img.save(OUT / "icon_boots.png")


def flippers():
    img, d = new(16)
    d.polygon([(6, 2), (10, 2), (14, 13), (8, 15), (2, 13)], fill=BLUE, outline=INK)
    d.line((8, 6, 8, 14), fill=BLUE_LIGHT)
    d.line((5, 11, 6, 6), fill=BLUE_LIGHT)
    d.line((11, 11, 10, 6), fill=BLUE_LIGHT)
    d.rectangle((6, 2, 10, 4), fill=BROWN_DARK, outline=INK)  # heel strap
    img.save(OUT / "icon_flippers.png")


def bomb():
    img, d = new(16)
    d.ellipse((2, 4, 13, 15), fill=BOMB, outline=INK)
    d.point([(5, 7), (5, 8), (6, 7)], fill=BOMB_LIGHT)
    d.rectangle((6, 3, 9, 5), fill=BOMB_LIGHT, outline=INK)   # cap
    d.line((9, 3, 11, 1), fill=BROWN)                         # fuse
    d.point([(12, 0), (13, 1), (12, 2), (11, 0)], fill=SPARK)
    img.save(OUT / "icon_bombs.png")


def wheel_icon():
    """Four little dots in a ring, for the button that opens the item wheel."""
    img, d = new(16)
    for x, y in [(8, 2), (14, 8), (8, 14), (2, 8)]:
        d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=STEEL_LIGHT, outline=INK)
    d.ellipse((6, 6, 10, 10), outline=STEEL, width=1)
    img.save(OUT / "icon_wheel.png")


def map_icon():
    """A folded paper map with a path and a red spot, for the button that opens the map."""
    img, d = new(16)
    paper, fold = (232, 216, 168, 255), (200, 180, 128, 255)
    d.polygon([(1, 3), (5, 1), (10, 3), (15, 1), (15, 13), (10, 15), (5, 13), (1, 15)], fill=paper, outline=INK)
    d.line((5, 2, 5, 13), fill=fold)                 # the folds
    d.line((10, 4, 10, 14), fill=fold)
    d.point([(3, 11), (4, 9), (6, 8), (8, 8), (9, 6)], fill=BROWN)   # a dotted path
    d.line((11, 5, 13, 7), fill=(200, 40, 40, 255))  # the red X where you are
    d.line((13, 5, 11, 7), fill=(200, 40, 40, 255))
    img.save(OUT / "icon_map.png")


def blast():
    img, d = new(32)
    d.ellipse((0, 0, 31, 31), fill=(255, 214, 90, 200))
    d.ellipse((6, 6, 25, 25), fill=(255, 250, 220, 230))
    img.save(OUT / "blast.png")


button(28, "button_big.png")
button(24, "button_small.png")
button(26, "slot.png")
button(26, "slot_picked.png", ring=GOLD_EDGE + (255,), fill=PANEL + (225,), width=2)
button(26, "slot_empty.png", ring=CREAM + (70,), fill=PANEL + (90,))
def wheel_ring():
    """The round backing that the item slots sit on."""
    img, d = new(124)
    d.ellipse((0, 0, 123, 123), fill=PANEL + (190,))
    d.ellipse((5, 5, 118, 118), outline=LIP + (150,), width=3)          # a dark groove the slots sit in
    d.ellipse((0, 0, 123, 123), outline=CREAM + (200,), width=1)
    d.ellipse((34, 34, 89, 89), fill=LIP + (90,), outline=GOLD_EDGE + (110,), width=1)
    img.save(OUT / "wheel_ring.png")


GEM_COLORS = {                    # body, highlight
    "stone": ((126, 150, 84, 255), (196, 214, 140, 255)),
    "gale": ((200, 226, 232, 255), (255, 255, 255, 255)),
    "tide": ((52, 120, 200, 255), (140, 200, 250, 255)),
    "ember": ((226, 92, 44, 255), (255, 196, 96, 255)),
}


def gem(name):
    """A Spirit Gem for the HUD: a small cut stone with a highlight."""
    img, d = new(12)
    shape = [(6, 0), (11, 4), (6, 11), (1, 4)]
    if name == "empty":
        d.polygon(shape, fill=(20, 28, 28, 110), outline=(236, 242, 244, 110))
    else:
        body, light = GEM_COLORS[name]
        d.polygon(shape, fill=body, outline=INK)
        d.line((3, 4, 9, 4), fill=light)
        d.line((5, 2, 6, 1), fill=light)
    img.save(OUT / f"gem_{name}.png")


wheel_ring()
for gem_name in [*GEM_COLORS, "empty"]:
    gem(gem_name)
sword(); boots(); flippers(); bomb(); wheel_icon(); map_icon(); blast()
print("Drew", len(list(OUT.glob("*.png"))), "images in", OUT)
