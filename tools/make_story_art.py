#!/usr/bin/env python3
"""Draws the story art in art/story/: the dialogue portraits of Kit (a curl of pale green
smoke with two bright, slightly grumpy eyes), Corvin (a grey-hooded elder) and Maren's
journal, the glossy Talk button, Kit's 3D eyes, and a small picture of Kit for the 2D view.
Run it again after changing a drawing:
    python3 tools/make_story_art.py
All of these drawings are made here from scratch, so they need no credit line."""
import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "art" / "story"
OUT.mkdir(parents=True, exist_ok=True)

INK = (16, 26, 24, 255)
GOLD = (247, 201, 97, 255)
GOLD_DIM = (186, 146, 72, 255)
CREAM = (237, 222, 184, 255)
PANEL_DARK = (18, 30, 34, 255)
PANEL_MID = (28, 44, 46, 255)
LIP = (10, 16, 18, 255)

# Kit's luminous pale-green smoke palette (darkest rim -> radiant cream-mint core)
SMOKE_RIM = (54, 118, 82, 255)
SMOKE_DEEP = (92, 174, 114, 255)
SMOKE_MID = (152, 224, 158, 255)
SMOKE_LIGHT = (206, 246, 198, 255)
SMOKE_CORE = (240, 255, 228, 255)
EYE_GLOW = (255, 248, 196, 255)
EYE_BRIGHT = (255, 255, 240, 255)
EYE_RIM = (28, 62, 46, 255)
PUPIL = (22, 46, 36, 255)


def new(size):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def blend_pixel(img, x, y, col):
    w, h = img.size
    if not (0 <= x < w and 0 <= y < h):
        return
    br, bg, bb, ba = img.getpixel((x, y))
    sr, sg, sb, sa = col
    a = sa / 255.0
    out_a = a + (ba / 255.0) * (1.0 - a)
    if out_a <= 0:
        return
    r = int((sr * a + br * (ba / 255.0) * (1.0 - a)) / out_a)
    g = int((sg * a + bg * (ba / 255.0) * (1.0 - a)) / out_a)
    b = int((sb * a + bb * (ba / 255.0) * (1.0 - a)) / out_a)
    img.putpixel((x, y), (r, g, b, int(out_a * 255)))


def draw_frame(img, d, bg_top, bg_bot, glow_center=None, glow_col=None):
    """Shared RPG portrait frame with subtle vertical gradient, optional aura, and gold trim."""
    size = img.size[0]
    for y in range(2, size - 2):
        t = (y - 2) / max(1, size - 5)
        c = tuple(int(bg_top[i] * (1 - t) + bg_bot[i] * t) for i in range(3)) + (255,)
        d.line((2, y, size - 3, y), fill=c)
    if glow_center and glow_col:
        gx, gy, gr = glow_center
        for y in range(2, size - 2):
            for x in range(2, size - 2):
                dist = math.hypot(x - gx, y - gy)
                if dist < gr:
                    f = (1.0 - dist / gr) ** 1.8
                    blend_pixel(img, x, y, glow_col[:3] + (int(glow_col[3] * f),))
    # Crisp outer dark lip, cream-gold rim, and subtle corner highlights
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=5, outline=INK, width=1)
    d.rounded_rectangle((1, 1, size - 2, size - 2), radius=4, outline=CREAM, width=1)
    d.rounded_rectangle((2, 2, size - 3, size - 3), radius=3, outline=INK[:3] + (140,), width=1)
    for cx, cy in [(3, 3), (size - 4, 3), (3, size - 4), (size - 4, size - 4)]:
        d.point((cx, cy), fill=GOLD)


def draw_kit_wisp(img, d, cx, cy, scale, with_sparkles=True):
    """Graceful curling pale-green lantern wisp with layered translucent smoke & luminous eyes."""
    # Layered billowing wisp silhouette: main head, upper tuft curl, and S-curved tail
    blobs = [
        # (dx, dy, rx, ry) in unit scale
        (0.0, -0.05, 0.92, 0.86),       # main wisp body
        (-0.34, -0.32, 0.56, 0.52),     # upper-left plume
        (0.38, -0.22, 0.54, 0.50),      # upper-right plume
        (0.05, -0.78, 0.42, 0.48),      # rising top curl
        (0.32, -1.06, 0.24, 0.28),      # tip of top wisp curl
        (-0.32, 0.48, 0.54, 0.44),      # lower swirl
        (-0.62, 0.82, 0.36, 0.30),      # tail curve left
        (-0.34, 1.05, 0.22, 0.20),      # tail curl tip
        (0.34, 0.42, 0.44, 0.38),       # lower-right cheek puff
    ]

    layers = [
        (1.12, SMOKE_RIM),
        (1.00, SMOKE_DEEP),
        (0.84, SMOKE_MID),
        (0.65, SMOKE_LIGHT),
    ]
    for grow, col in layers:
        for dx, dy, rx, ry in blobs:
            x0 = cx + dx * scale - rx * scale * grow
            y0 = cy + dy * scale - ry * scale * grow
            x1 = cx + dx * scale + rx * scale * grow
            y1 = cy + dy * scale + ry * scale * grow
            d.ellipse((x0, y0, x1, y1), fill=col)

    # Radiant warm-mint inner lantern glow core
    d.ellipse(
        (cx - 0.55 * scale, cy - 0.48 * scale, cx + 0.55 * scale, cy + 0.38 * scale),
        fill=SMOKE_CORE,
    )

    # Floating tiny pale-green wisp motes
    if with_sparkles and scale >= 10:
        for sx, sy, sr, col in [
            (-1.12, -0.78, 1.4, SMOKE_LIGHT),
            (1.15, -0.62, 1.2, EYE_GLOW),
            (1.02, 0.72, 1.1, SMOKE_MID),
            (-1.05, 0.32, 1.0, SMOKE_LIGHT),
        ]:
            px, py = cx + sx * scale, cy + sy * scale
            d.ellipse((px - sr, py - sr, px + sr, py + sr), fill=col)

    # Expressive luminous eyes: bright warm lantern-gold under gently slanted half-lids
    if scale >= 11:
        for side in (-1, 1):
            ex = cx + side * 0.38 * scale
            ey = cy - 0.02 * scale
            ew = 0.23 * scale
            eh = 0.21 * scale
            # Soft dark-emerald eye socket rim
            d.ellipse((ex - ew - 1, ey - eh - 1, ex + ew + 1, ey + eh + 1), fill=EYE_RIM)
            # Bright luminous warm-gold eye
            d.ellipse((ex - ew, ey - eh, ex + ew, ey + eh), fill=EYE_GLOW)
            # Crisp inner pupil looking slightly forward
            px = ex - side * 0.03 * scale
            py = ey + 0.04 * scale
            d.ellipse((px - ew * 0.34, py - eh * 0.42, px + ew * 0.34, py + eh * 0.50), fill=PUPIL)
            # Bright specular gleam
            d.point((round(ex - ew * 0.32), round(ey - eh * 0.06)), fill=EYE_BRIGHT)
            d.point((round(ex - ew * 0.32 + 1), round(ey - eh * 0.06)), fill=EYE_BRIGHT)
            # Subtle slanted half-lid only across the top slice of the eye (no rectangular forehead box)
            lx_in = ex - side * (ew + 0.8)
            lx_out = ex + side * (ew + 0.8)
            ly_in = ey - eh * 0.22
            ly_out = ey - eh * 0.85
            d.polygon(
                [(lx_in, ly_in), (lx_out, ly_out), (lx_out, ey - eh - 1.2), (lx_in, ey - eh - 1.2)],
                fill=SMOKE_CORE,
            )
            d.line((lx_in, ly_in, lx_out, ly_out), fill=EYE_RIM, width=1)
        # Tiny dry/unimpressed mouth line
        d.line((cx - 0.11 * scale, cy + 0.32 * scale, cx + 0.11 * scale, cy + 0.30 * scale), fill=EYE_RIM, width=1)
    else:
        # Compact icon / 2D sprite: two bright glowing eyes with subtle slanted top lid
        for side in (-1, 1):
            ex = round(cx + side * 0.36 * scale)
            ey = round(cy - 0.02 * scale)
            d.rectangle((ex - 1, ey - 1, ex + 1, ey + 1), fill=EYE_RIM)
            d.rectangle((ex - 1, ey, ex + 1, ey + 1), fill=EYE_GLOW)
            d.point((ex, ey + 1), fill=PUPIL)
            d.point((ex + side, ey - 1), fill=SMOKE_LIGHT)


def kit_portrait():
    size = 48
    img, d = new(size)
    draw_frame(
        img, d,
        bg_top=(18, 34, 34), bg_bot=(12, 22, 24),
        glow_center=(24, 24, 21), glow_col=(110, 210, 140, 82),
    )
    draw_kit_wisp(img, d, 24.5, 25.0, 12.2, with_sparkles=True)
    img.save(OUT / "kit_portrait.png")


def kit_small():
    size = 20
    img, d = new(size)
    draw_kit_wisp(img, d, 10.5, 10.0, 5.8, with_sparkles=False)
    img.save(OUT / "kit_small.png")


def talk_button():
    """Round glossy dark-glass HUD medallion matching Cog and MapButton, with Kit inside."""
    size = 28
    img, d = new(size)
    # Soft drop shadow + dark teal glass disc + warm gold bevel rim
    d.ellipse((1, 2, size - 2, size - 1), fill=LIP[:3] + (190,))
    d.ellipse((1, 1, size - 2, size - 2), fill=PANEL_DARK[:3] + (220,))
    # Subtle inner emerald lantern glow
    for y in range(3, size - 3):
        for x in range(3, size - 3):
            dist = math.hypot(x - 14, y - 14)
            if dist < 11:
                f = (1.0 - dist / 11.0) ** 1.6
                blend_pixel(img, x, y, (92, 196, 128, int(74 * f)))
    # Subtle soft glass highlight along upper rim (alpha-blended)
    for deg in range(215, 326, 4):
        rad = math.radians(deg)
        sx = int(round(14 + math.cos(rad) * 10.5))
        sy = int(round(14 + math.sin(rad) * 10.5))
        blend_pixel(img, sx, sy, (255, 250, 224, 58))
    # Warm gold ring matching HUD buttons
    d.ellipse((1, 1, size - 2, size - 2), outline=GOLD[:3] + (215,), width=1)
    draw_kit_wisp(img, d, 14.5, 14.2, 6.4, with_sparkles=False)
    img.save(OUT / "talk_button.png")


def corvin_portrait():
    size = 48
    img, d = new(size)
    draw_frame(
        img, d,
        bg_top=(24, 26, 36), bg_bot=(14, 15, 22),
        glow_center=(24, 22, 20), glow_col=(130, 142, 168, 52),
    )
    # Swirling pale ash-grey mist wisps behind him
    for mx, my, mr in [(9, 14, 5), (39, 16, 4), (10, 34, 4), (38, 32, 5)]:
        for y in range(max(3, my - mr), min(45, my + mr + 1)):
            for x in range(max(3, mx - mr), min(45, mx + mr + 1)):
                dist = math.hypot(x - mx, y - my)
                if dist < mr:
                    blend_pixel(img, x, y, (168, 176, 194, int(52 * (1 - dist / mr))))

    robe_ink = (30, 32, 40, 255)
    robe_dark = (58, 62, 74, 255)
    robe_mid = (88, 94, 108, 255)
    robe_lit = (132, 140, 156, 255)

    # Draped cloak shoulders & folds
    d.polygon([(5, 45), (10, 32), (24, 27), (38, 32), (43, 45)], fill=robe_ink)
    d.polygon([(7, 45), (12, 33), (24, 28), (36, 33), (41, 45)], fill=robe_dark)
    d.polygon([(11, 45), (15, 34), (24, 30), (33, 34), (37, 45)], fill=robe_mid)
    d.line((13, 34, 10, 44), fill=robe_lit, width=1)
    d.line((35, 34, 38, 44), fill=robe_ink, width=1)
    # Aged bronze Keeper's clasp at throat
    d.ellipse((21, 35, 27, 39), fill=(154, 136, 98, 255), outline=robe_ink)
    d.point((24, 37), fill=CREAM)

    # Deep pointed hood with folded cowl rim
    d.polygon([(24, 5), (37, 15), (38, 32), (24, 35), (10, 32), (11, 15)], fill=robe_ink)
    d.polygon([(24, 6), (36, 16), (36, 31), (24, 34), (12, 31), (12, 16)], fill=robe_dark)
    d.polygon([(24, 8), (34, 17), (34, 30), (24, 33), (14, 30), (14, 17)], fill=robe_mid)
    d.line((14, 17, 24, 7), fill=robe_lit, width=1)
    d.line((13, 21, 14, 28), fill=robe_lit, width=1)

    # Deep shadow cavity inside hood
    d.ellipse((15, 12, 33, 33), fill=(26, 28, 36, 255))
    # Pale weathered face tucked beneath the curved cowl shadow
    d.ellipse((17, 16, 31, 30), fill=(180, 164, 152, 255))
    d.ellipse((18, 17, 30, 27), fill=(202, 186, 172, 255))
    # Curved cowl shadow arching softly across the upper brow
    d.chord((16, 12, 32, 22), 180, 360, fill=(38, 40, 50, 255))
    d.arc((16, 14, 32, 23), 195, 345, fill=(132, 122, 118, 255), width=1)
    # Tired shadowed eyes & heavy silver brows
    for side in (-1, 1):
        ex = 24 + side * 3
        d.line((ex - 2, 19, ex + 2, 19), fill=(116, 118, 128, 255))
        d.rectangle((ex - 1, 21, ex + 1, 22), fill=(36, 40, 56, 255))
        d.point((ex, 21), fill=(196, 212, 232, 255))
    # Nose shadow
    d.line((24, 21, 24, 24), fill=(148, 132, 124, 255))
    # Flowing silver-grey beard and mustache
    d.polygon([(17, 25), (31, 25), (29, 34), (24, 39), (19, 34)], fill=(154, 158, 168, 255))
    d.polygon([(19, 26), (29, 26), (27, 34), (24, 37), (21, 34)], fill=(194, 198, 206, 255))
    d.line((21, 26, 27, 26), fill=(116, 108, 110, 255))
    d.line((24, 29, 24, 36), fill=(224, 226, 232, 255))

    img.save(OUT / "corvin_portrait.png")


def page_portrait():
    """Maren's journal: leather-bound open book with ink script, ribbon, and glowing lantern sketch."""
    size = 48
    img, d = new(size)
    draw_frame(
        img, d,
        bg_top=(46, 34, 26), bg_bot=(28, 20, 16),
        glow_center=(32, 24, 15), glow_col=(246, 202, 108, 64),
    )
    leather = (96, 56, 36, 255)
    leather_dark = (58, 32, 20, 255)
    paper_l = (242, 230, 198, 255)
    paper_r = (232, 218, 184, 255)
    crease = (170, 144, 110, 255)
    script = (106, 82, 62, 255)

    # Leather cover backing
    d.polygon([(5, 11), (24, 14), (43, 11), (43, 39), (24, 42), (5, 39)], fill=leather_dark)
    d.polygon([(6, 10), (24, 13), (42, 10), (42, 37), (24, 40), (6, 37)], fill=leather)
    # Left & right aged parchment pages
    d.polygon([(8, 9), (23, 12), (23, 38), (8, 35)], fill=paper_l)
    d.polygon([(25, 12), (40, 9), (40, 35), (25, 38)], fill=paper_r)
    # Spine crease & soft center shading
    d.line((24, 12, 24, 38), fill=crease, width=2)
    # Crimson ribbon bookmark hanging at bottom
    d.polygon([(22, 37), (26, 37), (26, 43), (24, 41), (22, 43)], fill=(184, 54, 52, 255))
    # Neat journal handwriting lines on left page
    for i, w_end in enumerate([19, 21, 18, 20, 16]):
        y = 14 + i * 4
        d.line((10, y, w_end, y + 1), fill=script, width=1)
    # Illustrated Keeper's lantern & emerald leaf sprig on right page
    d.line((32, 14, 32, 17), fill=(84, 62, 44, 255))
    d.polygon([(29, 17), (35, 17), (34, 19), (30, 19)], fill=(84, 62, 44, 255))
    d.rectangle((29, 19, 35, 27), fill=(255, 224, 122, 255), outline=(84, 62, 44, 255))
    d.rectangle((31, 21, 33, 25), fill=(255, 250, 212, 255))
    d.rectangle((28, 27, 36, 28), fill=(84, 62, 44, 255))
    # Small green Life Tree leaf sketch under lantern
    d.ellipse((28, 30, 33, 33), fill=(110, 174, 102, 255))
    d.ellipse((32, 29, 37, 32), fill=(142, 202, 122, 255))
    img.save(OUT / "page_portrait.png")


def kit_eyes():
    """Kit's luminous eyes for the 3D wisp: bright warm lantern-gold with gentle grumpy half-lids."""
    img, d = new(16)
    for side in (-1, 1):
        ex = 8 + side * 3
        # Crisp dark-emerald eye outline
        d.rectangle((ex - 2, 6, ex + 2, 10), fill=EYE_RIM)
        # Luminous warm-gold glowing eye interior
        d.rectangle((ex - 1, 7, ex + 1, 9), fill=EYE_GLOW)
        # Bright specular dot & dark pupil center
        d.point((ex, 8), fill=PUPIL)
        d.point((ex - 1, 7), fill=EYE_BRIGHT)
        # Soft grumpy slanted top eyelid (trimmed on outer corner so it reads as slanted, not thick bars)
        d.point((ex + side * 2, 6), fill=(0, 0, 0, 0))
        d.point((ex + side * 2, 10), fill=(0, 0, 0, 0))
        d.point((ex - side * 2, 10), fill=(0, 0, 0, 0))
    img.save(OUT / "kit_eyes.png")


if __name__ == "__main__":
    kit_eyes()
    kit_portrait()
    kit_small()
    talk_button()
    corvin_portrait()
    page_portrait()
    print("drew", sorted(p.name for p in OUT.glob("*.png")))
