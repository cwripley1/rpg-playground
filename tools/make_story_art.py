#!/usr/bin/env python3
"""Draws the story art in art/story/: the dialogue portraits of Kit (a curl of pale green
smoke with two bright, cross eyes) and Corvin (a grey-hooded man), the round Talk button,
and a small picture of Kit for the 2D view. Run it again after changing a drawing:
    python3 tools/make_story_art.py
All of these drawings are made here from scratch, so they need no credit line."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "art" / "story"
OUT.mkdir(parents=True, exist_ok=True)

INK = (20, 28, 28, 255)
SMOKE = [(214, 246, 206, 255), (178, 232, 170, 255), (138, 206, 134, 255), (96, 164, 104, 255)]
EYE, PUPIL = (255, 252, 214, 255), (24, 40, 30, 255)
PANEL, LIP, CREAM = (31, 43, 43, 255), (12, 18, 18, 255), (237, 222, 184, 255)


def new(size):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def smoke_puffs(d, cx, cy, r, seed):
    """Kit's body: overlapping puffs, darkest at the back, with a curl of a tail."""
    rnd = random.Random(seed)
    puffs = []
    for i in range(9):
        a = i / 9 * math.tau + rnd.uniform(-0.3, 0.3)
        dist = r * rnd.uniform(0.35, 0.6)
        puffs.append((cx + math.cos(a) * dist, cy + math.sin(a) * dist * 0.85, r * rnd.uniform(0.42, 0.58)))
    # a curling tail that drifts down and to the side
    for k in range(5):
        t = k / 4
        puffs.append((cx + r * (0.5 + t * 0.5) * math.cos(1.2 + t * 2.4), cy + r * (0.7 + t * 0.35), r * (0.38 - t * 0.22)))
    for layer, col in enumerate(SMOKE[::-1]):
        grow = (3 - layer) * 0.9
        for (x, y, pr) in puffs:
            q = max(0.6, pr + grow - layer * 0.6)
            d.ellipse((x - q, y - q, x + q, y + q), fill=col)
    # bright inner core
    d.ellipse((cx - r * 0.45, cy - r * 0.5, cx + r * 0.45, cy + r * 0.3), fill=SMOKE[0])


def eyes(d, cx, cy, r):
    """Two bright eyes, narrowed and cross, under slanted brows."""
    if r < 10:
        # small pictures: two bright slits with a dark dot, and a brow line over each
        for side in (-1, 1):
            ex = round(cx + side * r * 0.4)
            ey = round(cy - r * 0.05)
            d.rectangle((ex - 1, ey - 1, ex + 1, ey), fill=EYE)
            d.point((ex, ey), fill=PUPIL)
            d.line((ex - side * 1, ey - 2, ex + side * 2, ey - 3), fill=INK)
        return
    for side in (-1, 1):
        ex = cx + side * r * 0.36
        ey = cy - r * 0.08
        w, h = r * 0.22, r * 0.17
        d.ellipse((ex - w - 1, ey - h - 1, ex + w + 1, ey + h + 1), fill=INK)
        d.ellipse((ex - w, ey - h, ex + w, ey + h), fill=EYE)
        d.ellipse((ex - w * 0.4 + side, ey - h * 0.5, ex + w * 0.4 + side, ey + h * 0.7), fill=PUPIL)
        # brow: a thick line sloping down toward the middle (grumpy)
        bx0, bx1 = ex - side * w * 1.2, ex + side * w * 1.1
        d.line((bx0, ey - h * 1.2, bx1, ey - h * 2.3), fill=INK, width=max(1, int(r * 0.1)))
    # a small flat frown
    d.line((cx - r * 0.12, cy + r * 0.3, cx + r * 0.12, cy + r * 0.27), fill=INK, width=1)


def kit_portrait():
    size = 48
    img, d = new(size)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=5, fill=(26, 40, 36, 255), outline=CREAM, width=1)
    smoke_puffs(d, 24, 24, 15, 7)
    eyes(d, 24, 24, 15)
    img.save(OUT / "kit_portrait.png")


def kit_small():
    size = 20
    img, d = new(size)
    smoke_puffs(d, 10, 9, 6.5, 3)
    eyes(d, 10, 9, 6.5)
    img.save(OUT / "kit_small.png")


def talk_button():
    size = 28
    img, d = new(size)
    d.ellipse((0, 1, size - 1, size - 1), fill=LIP[:3] + (170,))
    d.ellipse((0, 0, size - 1, size - 2), fill=PANEL[:3] + (170,))
    d.ellipse((0, 0, size - 1, size - 2), outline=CREAM[:3] + (210,), width=1)
    smoke_puffs(d, 14, 13, 7.5, 5)
    eyes(d, 14, 13, 7.5)
    img.save(OUT / "talk_button.png")


def corvin_portrait():
    size = 48
    img, d = new(size)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=5, fill=(30, 30, 38, 255), outline=CREAM, width=1)
    robe, robe_dark, robe_light = (92, 96, 104, 255), (58, 60, 68, 255), (130, 134, 140, 255)
    # shoulders and robe
    d.polygon([(6, 47), (12, 33), (24, 29), (36, 33), (42, 47)], fill=robe_dark)
    d.polygon([(10, 47), (15, 35), (24, 32), (33, 35), (38, 47)], fill=robe)
    # hood
    d.ellipse((11, 7, 37, 36), fill=robe_dark)
    d.ellipse((13, 8, 35, 34), fill=robe)
    d.arc((13, 8, 35, 34), 200, 320, fill=robe_light, width=1)
    # face in shadow, pale and thin, with a grey beard
    d.ellipse((17, 15, 31, 33), fill=(40, 40, 48, 255))
    d.ellipse((18, 16, 30, 31), fill=(196, 180, 166, 255))
    d.polygon([(19, 26), (29, 26), (27, 34), (24, 37), (21, 34)], fill=(176, 176, 180, 255))
    for side in (-1, 1):
        ex = 24 + side * 3
        d.rectangle((ex - 1, 21, ex + 1, 22), fill=(30, 34, 52, 255))
        d.line((ex - 2 * side, 18, ex + 2 * side, 20), fill=(90, 86, 84, 255))
    d.line((22, 27, 26, 27), fill=(110, 92, 86, 255))
    img.save(OUT / "corvin_portrait.png")


def page_portrait():
    """Maren's journal: an open page with a lantern drawn in the corner."""
    size = 48
    img, d = new(size)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=5, fill=(40, 34, 28, 255), outline=CREAM, width=1)
    d.polygon([(8, 10), (23, 13), (23, 40), (8, 37)], fill=(236, 224, 192, 255))
    d.polygon([(25, 13), (40, 10), (40, 37), (25, 40)], fill=(226, 212, 178, 255))
    d.line((24, 13, 24, 40), fill=(150, 120, 90, 255))
    for i in range(5):
        y = 17 + i * 4
        d.line((11, y, 20, y + 1), fill=(120, 98, 80, 255))
    d.rectangle((30, 20, 35, 27), fill=(250, 210, 110, 255), outline=(90, 70, 50, 255))
    d.line((32, 17, 32, 20), fill=(90, 70, 50, 255))
    d.ellipse((28, 29, 37, 33), outline=(140, 190, 130, 255))
    img.save(OUT / "page_portrait.png")


def kit_eyes():
    """Kit's eyes for the 3D wisp: two bright, cross eyes on a clear background."""
    img, d = new(16)
    for side in (-1, 1):
        ex = 8 + side * 3
        d.ellipse((ex - 2, 6, ex + 2, 10), fill=INK)
        d.ellipse((ex - 1, 7, ex + 1, 9), fill=EYE)
        d.point((ex, 8), fill=PUPIL)
        d.line((ex - side * 2, 5, ex + side * 2, 3), fill=INK, width=1)
    img.save(OUT / "kit_eyes.png")


if __name__ == "__main__":
    kit_eyes()
    kit_portrait()
    kit_small()
    talk_button()
    corvin_portrait()
    page_portrait()
    print("drew", sorted(p.name for p in OUT.glob("*.png")))
