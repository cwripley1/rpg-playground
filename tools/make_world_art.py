#!/usr/bin/env python3
"""Draws the blocker art in art/world/ for the Spirit Gems map. Run it again after
changing a drawing:
    python3 tools/make_world_art.py
The cracked rock is the boulder from art/tileset_village_abandoned.png (CC0) with
cracks drawn on; the hole is drawn here. Neither needs a credit line."""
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


hole()
cracked_rock()
print("Drew", len(list(OUT.glob("*.png"))), "images in", OUT)
