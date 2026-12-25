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
from PIL import Image, ImageOps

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


def parts(anim):
    """The hero's parts for one animation, back to front, as (name, sheet) pairs."""
    torso = load(f"torso/clothes/longsleeve/laced/male/{anim}/forest.png")
    armband(torso, anim)
    return [
        ("cape_bg", recolor(S / f"cape/solid/bg/{anim}.png", cloth["white"], cloth["green"])),
        ("body", load(f"body/bodies/male/{anim}.png")),
        ("head", load(f"head/heads/human/male/{anim}.png")),
        ("legs", recolor(S / f"legs/pants/male/{anim}.png", cloth["white"], cloth["brown"])),
        ("feet", recolor(S / f"feet/boots/basic/male/{anim}.png", cloth["white"], cloth["leather"])),
        ("torso", torso),
        ("cape_fg", recolor(S / f"cape/solid/fg/{anim}.png", cloth["white"], cloth["green"])),
        ("hair", recolor(S / f"hair/messy1/adult/{anim}.png", hair["orange"], hair["light_brown"])),
        ("cap", long_cap(load(f"hat/holiday/christmas/adult/{anim}/green.png"),
                         load(f"head/heads/human/male/{anim}.png"))),
    ]


def body(anim):
    """The hero's parts for one animation, stacked into one sheet."""
    layers = parts(anim)
    sheet = Image.new("RGBA", layers[0][1].size)
    for _, layer in layers:
        sheet.alpha_composite(layer)
    return sheet


# --- Up-diagonal poses -------------------------------------------------------
# LPC draws four directions. For walking up at a slant we turn the back pose
# toward the side: the body below the neck is squeezed on the far side and
# stretched on the near side (one column map for every row, so the cape hangs
# straight), the hair slides over to show the near cheek, the far ear tucks
# away and the cap tail swings out behind. Up-left is the same turn done in a
# mirror, so the armband stays on his left arm.

F = 64
SKIN, SHADE, LINE = (0xF9, 0xD5, 0xBA, 255), (0xE3, 0xA7, 0x86, 255), (0x5A, 0x2E, 0x1E, 255)
OUTLINE = (0x1A, 0x1A, 0x22, 255)


def slide_inside(im, rows, dx):
    """In each row, slide the shape's inside dx pixels, keeping its outline pixels."""
    px = im.load()
    for y in rows:
        xs = [x for x in range(F) if px[x, y][3]]
        if len(xs) < 4:
            continue
        a, b = xs[0], xs[-1]
        inner = [px[x, y] for x in range(a + 1, b)]
        fill = inner[0] if dx > 0 else inner[-1]
        if sum(fill[:3]) < 200:
            fill = inner[1 if dx > 0 else -2]
        inner = [fill] * dx + inner[:-dx] if dx > 0 else inner[-dx:] + [fill] * (-dx)
        for i, c in enumerate(inner):
            px[a + 1 + i, y] = c


def turn_left(im, top, shift=9, squeeze=4):
    """Turn a back-view body toward our right (his centre line moves to our left)."""
    m = ImageOps.mirror(im)
    sp = m.copy().load()
    dp = m.load()
    rows = range(top, F)
    cols = [x for x in range(F) for y in rows if sp[x, y][3]]
    if not cols:
        return im
    a, b, c = min(cols), max(cols), 32
    e = b - squeeze
    d = min(shift, e - c - 3)

    def src_x(x):
        if x <= c + d:
            return a + (x - a) * (c - a) / max(1, c + d - a)
        return c + (x - c - d) * (b - c) / max(1, e - c - d)

    for y in rows:
        for x in range(F):
            dp[x, y] = (0, 0, 0, 0)
        for x in range(a, e + 1):
            dp[x, y] = sp[min(b, max(a, round(src_x(x)))), y]
    out = ImageOps.mirror(m)
    op = out.load()
    for y in rows:                       # a clean outline on the far edge
        xs = [x for x in range(F) if op[x, y][3]]
        if xs and xs[0] > 0 and sum(op[xs[0], y][:3]) > 150:
            op[xs[0] - 1, y] = OUTLINE
    return out


def up_right(cell):
    """One up-right frame from the back-view frame's parts (name -> 64x64 image)."""
    lower = Image.new("RGBA", (F, F))
    for name in ("cape_bg", "body", "legs", "feet", "torso", "cape_fg"):
        lower.alpha_composite(cell[name])
    lower = turn_left(lower, 35)

    head = cell["head"].copy()
    hp = head.load()
    for y in range(24, 35):              # his left ear turns away from us
        xs = [x for x in range(F) if hp[x, y][3]]
        if len(xs) < 6 or xs[0] > 26:
            continue
        for x in range(xs[0], xs[0] + 4):
            hp[x, y] = (0, 0, 0, 0)
        hp[xs[0] + 4, y] = LINE

    hair_f = cell["hair"].copy()
    slide_inside(hair_f, range(14, 36), -3)
    hpx = hair_f.load()
    hd = cell["head"].load()
    last = None
    for y in range(25, 34):              # his right cheek and ear show
        xs = [x for x in range(F) if hd[x, y][3]]
        if not xs:
            continue
        last = xs[-1]
        for x in (last - 3, last - 2, last - 1):
            hpx[x, y] = SHADE if y in (25, 33) else SKIN
        hpx[last, y] = LINE
    if last is not None:
        hpx[last - 4, 29] = SHADE
        hpx[last - 4, 30] = SHADE

    cap = Image.new("RGBA", (F, F))
    cap.paste(cell["cap"], (-2, 0))
    tail = cap.crop((0, 24, F, F))
    cap.paste(Image.new("RGBA", (F, F - 24)), (0, 24))
    cap.alpha_composite(tail, (-4, 24))

    out = Image.new("RGBA", (F, F))
    for layer in (lower, head, hair_f, cap):
        out.alpha_composite(layer)
    return out


def walk_sheet():
    """The walk sheet: up, left, down, right, then up-left and up-right."""
    layers = parts("walk")
    four = body("walk")
    sheet = Image.new("RGBA", (four.width, F * 6))
    sheet.alpha_composite(four)
    for col in range(four.width // F):
        box = (col * F, 0, col * F + F, F)
        cell = {name: layer.crop(box) for name, layer in layers}
        sheet.alpha_composite(up_right(cell), (col * F, F * 5))
        mirrored = {name: ImageOps.mirror(im) for name, im in cell.items()}
        sheet.alpha_composite(ImageOps.mirror(up_right(mirrored)), (col * F, F * 4))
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


walk_sheet().save(ART / "hero_green_cloak.png")
slash().save(ART / "hero_slash.png")
print("Wrote art/hero_green_cloak.png and art/hero_slash.png")
