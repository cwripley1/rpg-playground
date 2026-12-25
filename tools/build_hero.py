#!/usr/bin/env python3
"""Builds the hero's sprite sheets from Universal LPC Spritesheet Character Generator parts.
    git clone https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator lpc
    python3 tools/build_hero.py lpc
Writes art/hero_green_cloak.png (walk: 9 x 8 frames of 64 px) and art/hero_slash.png
(sword slash: 6 x 8 frames of 128 px, the body centered in each frame). Rows are up,
left, down, right, then the diagonals up-left, up-right, down-left, down-right. Change a part here, rebuild both sheets, and update art/CREDITS.txt."""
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


CAP = [hx(c) for c in ("#192832", "#214437", "#0B5C2F", "#2F8136", "#64A42C")]  # dark to light
BAND = [hx(c) for c in ("#3A0E0E", "#8E1B1B", "#C9302C", "#E8564A")]  # dark to light red


def frames(sheet):
    for top in range(0, sheet.height, 64):
        for left in range(0, sheet.width, 64):
            yield left, top


def outline(im, box, color):
    """Gives every pixel of the shape drawn in box a dark edge where it meets empty space."""
    px = im.load()
    x0, y0, x1, y1 = box
    edge = []
    for y in range(max(y0 - 1, 0), min(y1 + 1, im.height)):
        for x in range(max(x0 - 1, 0), min(x1 + 1, im.width)):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if x0 <= xx < x1 and y0 <= yy < y1 and px[xx, yy][3] and px[xx, yy][:3] != color:
                    edge.append((x, y))
                    break
    for x, y in edge:
        px[x, y] = color + (255,)


def long_cap(hat, head):
    """Lifts the cap so his bangs show, darkens a stripe across it, and draws a long
    tail that droops behind him. Works frame by frame, so walk and slash both fit."""
    out = Image.new("RGBA", hat.size)
    for left, top in frames(hat):
        frame = hat.crop((left, top, left + 64, top + 64))
        box = frame.getbbox()
        if not box:
            continue
        lifted = Image.new("RGBA", (64, 64))
        lifted.paste(frame, (0, -3))
        px = lifted.load()
        x0, y0, x1, y1 = box[0], box[1] - 3, box[2], box[3] - 3
        # A darker stripe two rows high, just above the brim.
        for y in (y1 - 6, y1 - 5):
            for x in range(x0, x1):
                c = px[x, y]
                if c[3] and c[:3] in CAP[2:]:
                    px[x, y] = CAP[1] + (255,)
        # Which way the tip falls: the side the cap leans to, past the head.
        hbox = head.crop((left, top, left + 64, top + 64)).getbbox() or box
        lean = (x0 + x1) - (hbox[0] + hbox[2])
        side = 1 if lean > 1 else -1 if lean < -1 else 0
        if side:
            sx = x1 - 2 if side > 0 else x0 + 1
            col = [y for y in range(64) if px[sx, y][3]]
            sy = max(col) if col else y1 - 4
        else:
            sx, sy = (x0 + x1) // 2, y1 - 2
        length = 19
        for i in range(length):
            cx = sx + side * (i // 4)
            cy = sy + i
            half = 2 if i < 6 else 1 if i < 14 else 0
            for dx in range(-half, half + 1):
                x = cx + dx
                if 0 <= x < 64 and 0 <= cy < 64:
                    shade = 3 if dx * (side or 1) < 0 else 2
                    if i in (8, 9):
                        shade = 1  # the stripe carries down the tail
                    px[x, cy] = CAP[shade] + (255,)
        outline(lifted, (0, 0, 64, 64), CAP[0])
        out.paste(lifted, (left, top))
    return out


def armband(torso, anim):
    """A red band on his left upper arm, so the hero is easy to tell apart."""
    px = torso.load()
    for left, top in frames(torso):
        box = torso.crop((left, top, left + 64, top + 64)).getbbox()
        if not box:
            continue
        row = (top // 64) % 4  # 0 up, 1 left, 2 down, 3 right
        if row == 3:
            continue  # facing right, his left arm is on the far side
        bx0, by0, bx1, by1 = (v + o for v, o in zip(box, (left, top, left, top)))
        if row == 2:
            cols = range(bx1 - 6, bx1)
        elif row == 0:
            cols = range(bx0, bx0 + 6)
        else:
            top_run = [x for x in range(bx0, bx1) for y in range(by0, by0 + 3) if px[x, y][3]]
            arm = max(top_run) if top_run else bx1 - 4
            cols = range(arm - 3, arm + 3)
        for i, y in enumerate((by0 + 5, by0 + 6)):
            for x in cols:
                c = px[x, y]
                if c[3] and sum(c[:3]) > 60:
                    px[x, y] = BAND[2 if i == 0 else 1] + (255,)


def body(anim):
    """The hero's parts for one animation, stacked back to front."""
    torso = load(f"torso/clothes/longsleeve/laced/male/{anim}/forest.png")
    armband(torso, anim)
    layers = [
        recolor(S / f"cape/solid/bg/{anim}.png", cloth["white"], cloth["green"]),
        load(f"body/bodies/male/{anim}.png"),
        load(f"head/heads/human/male/{anim}.png"),
        recolor(S / f"legs/pants/male/{anim}.png", cloth["white"], cloth["brown"]),
        recolor(S / f"feet/boots/basic/male/{anim}.png", cloth["white"], cloth["leather"]),
        torso,
        recolor(S / f"cape/solid/fg/{anim}.png", cloth["white"], cloth["green"]),
        recolor(S / f"hair/messy1/adult/{anim}.png", hair["orange"], hair["light_brown"]),
        long_cap(load(f"hat/holiday/christmas/adult/{anim}/green.png"),
                 load(f"head/heads/human/male/{anim}.png")),
    ]
    sheet = Image.new("RGBA", layers[0].size)
    for layer in layers:
        sheet.alpha_composite(layer)
    return sheet


# Diagonal rows, after the four straight ones: up-left, up-right, down-left, down-right.
# Each is built from a straight pair: the upper body of the up or down pose, turned a
# pixel toward the side, over the striding legs of the left or right pose.
DIAGONALS = [(0, 1), (0, 3), (2, 1), (2, 3)]  # (upper body row, legs row)
WAIST = 44  # in a 64 px body frame


def add_diagonals(sheet, size, waist):
    """Returns the sheet with four diagonal rows added under the straight ones."""
    cols = sheet.width // size
    out = Image.new("RGBA", (sheet.width, size * 8))
    out.paste(sheet, (0, 0))
    for i, (upper, legs) in enumerate(DIAGONALS):
        shift = -1 if legs == 1 else 1
        for c in range(cols):
            def frame(row):
                return sheet.crop((c * size, row * size, c * size + size, row * size + size))
            cell = Image.new("RGBA", (size, size))
            cell.paste(frame(legs).crop((0, waist, size, size)), (0, waist))
            cell.alpha_composite(frame(upper).crop((0, 0, size, waist)), (max(shift, 0), 0),
                                 (max(-shift, 0), 0))
            out.paste(cell, (c * size, (4 + i) * size))
    return out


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


add_diagonals(body("walk"), 64, WAIST).save(ART / "hero_green_cloak.png")
add_diagonals(slash(), 128, 32 + WAIST).save(ART / "hero_slash.png")
print("Wrote art/hero_green_cloak.png and art/hero_slash.png")
