#!/usr/bin/env python3
"""Refines the hero's green pointy fairy-boy / Link-style cap across every frame of
art/hero_green_cloak.png and art/hero_slash.png so it is wider, wraps cleanly around
and covers the back of his head, and tucks in stray spiky back tufts while keeping
his brown bangs, top-front hair, and front side hair clearly visible.

Usage:
    python3 tools/fix_hero_hat.py [--preview-only]
"""
import sys
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "art"

# Exact CAP palette from tools/build_hero.py (darkest outline -> brightest highlight)
CAP_OUT = (25, 40, 50, 255)    # #192832
CAP_DK  = (33, 68, 55, 255)    # #214437 (shadow / fold band)
CAP_MD  = (11, 92, 47, 255)    # #0B5C2F (deep green cloth)
CAP_LG  = (47, 129, 54, 255)   # #2F8136 (mid green cloth)
CAP_HI  = (100, 164, 44, 255)  # #64A42C (sunlit top highlight)
CAP_RGB = {c[:3] for c in (CAP_OUT, CAP_DK, CAP_MD, CAP_LG, CAP_HI)}

SKIN_RGB = {(249, 213, 186), (227, 167, 134), (198, 134, 100)}
CAP_ONLY_MASK = None


def is_brown_hair(c):
    """True for LPC light-brown hair & its dark brown outline (not green cap, not blue eye, not skin)."""
    if c[3] == 0:
        return False
    r, g, b = c[:3]
    if (r, g, b) in CAP_RGB or (r, g, b) in SKIN_RGB:
        return False
    # Exclude white/blue eyes
    if b > r + 10:
        return False
    # Brown hair has warm r >= g > b and isn't bright peach skin
    return r >= g - 4 and r > b + 6 and (r < 190 or g < 145)


def is_cap(c):
    return c[3] > 0 and c[:3] in CAP_RGB


def detect_dy(frame, default_eye_y=29):
    """Detect vertical bob offset (in pixels, usually -2..+1) by finding the eye/face or hair top."""
    px = frame.load()
    # Look for bright skin row start near top of face (y=24..34)
    skin_ys = []
    for y in range(22, 36):
        cnt = sum(1 for x in range(24, 40) if px[x, y][3] and px[x, y][:3] in SKIN_RGB)
        if cnt >= 2:
            skin_ys.append(y)
    if skin_ys:
        # Compare against frame 0 baseline passed in by caller
        return skin_ys[0]
    return default_eye_y


def cap_shade(nx, ny, band=False):
    """Smooth radial shaded green cloth color matching LPC pixel art style."""
    if band:
        if ny > 0.72 or nx > 0.70:
            return CAP_DK
        if nx < -0.25 and ny < 0.35:
            return CAP_LG
        return CAP_MD
    # Soft radial highlight centered slightly upper-left (classic cozy cloth dome)
    d = ((nx + 0.28) ** 2 * 0.85 + (ny + 0.42) ** 2 * 1.15) ** 0.5
    if d < 0.48:
        return CAP_HI
    if d < 0.88:
        return CAP_LG
    if d < 1.24:
        return CAP_MD
    return CAP_DK


def add_cap_outline(im, region_box):
    """Adds a crisp 1px CAP_OUT edge along any cap pixel touching empty space."""
    px = im.load()
    x0, y0, x1, y1 = region_box
    x0, y0 = max(1, x0), max(1, y0)
    x1, y1 = min(63, x1), min(63, y1)
    to_out = []
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = px[x, y]
            if c[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nc = px[x + dx, y + dy]
                if nc[3] and nc[:3] in CAP_RGB and nc[:3] != CAP_OUT[:3]:
                    to_out.append((x, y))
                    break
    for x, y in to_out:
        px[x, y] = CAP_OUT


def draw_wide_ellipse_cap(im, cx, cy, rx, ry, bottom_fn, top_limit=4, band_h=3, outline_bottom=True):
    """Paints a plump, softly shaded rounded cap covering (cx, cy, rx, ry) clipped at y <= bottom_fn(x)."""
    px = im.load()
    for y in range(max(top_limit, int(cy - ry) - 1), min(40, int(cy + ry) + 6)):
        for x in range(max(12, int(cx - rx) - 1), min(52, int(cx + rx) + 2)):
            by = bottom_fn(x)
            if by is None or y > by:
                continue
            nx = (x - cx) / max(1.0, rx)
            ny = (y - cy) / max(1.0, ry)
            if nx * nx + ny * ny > 1.04:
                continue
            dist_bot = by - y
            if outline_bottom and dist_bot == 0:
                px[x, y] = CAP_OUT
            elif dist_bot <= band_h:
                px[x, y] = cap_shade(nx, (dist_bot / max(1, band_h)) - 0.1, band=True)
            else:
                px[x, y] = cap_shade(nx, ny, band=False)


def patch_down(frame, dy):
    """DOWN: Wider cozy fairy-boy cap hugging temples, arching slightly over forehead so bangs
    and front side hair show nicely, removing wild spiky side tufts."""
    out = frame.copy()
    px = out.load()

    # Center of head is x=31.5. Lift/shift slightly with dy.
    cx = 31.5
    # Bottom contour of the wider brim: arches highest in center (y=22+dy) so brown bangs show,
    # dips down at the sides/temples (y=25+dy) to tuck the top/back tufts cleanly inside.
    def brim_y(x):
        dx = abs(x - cx)
        if dx > 11.8:
            return None
        if dx <= 3.5:
            return 20 + dy
        if dx <= 6.0:
            return 21 + dy
        return 22 + dy + int(round((dx - 6.0) * 0.46))

    # 1. Remove stray spiky brown hair pixels sticking wide out on left/right above y=25+dy
    for y in range(13 + dy, 26 + dy):
        for x in range(15, 48):
            by = brim_y(x)
            if (by is None or y <= by) and is_brown_hair(px[x, y]):
                # Keep pixels tucked cleanly inside head width (below brim handled later)
                if by is None or abs(x - cx) > 10.5 or y < 22 + dy:
                    px[x, y] = (0, 0, 0, 0)
    # Trim the very outer wild tuft poking left (x<21) at y=22..25
    for y in range(16 + dy, 27 + dy):
        for x in range(14, 21):
            if is_brown_hair(px[x, y]):
                px[x, y] = (0, 0, 0, 0)
        for x in range(43, 50):
            if is_brown_hair(px[x, y]):
                px[x, y] = (0, 0, 0, 0)

    # 2. Widen existing cap crown symmetrically over x=20..43, arching smoothly over the bangs
    # First keep existing drooping tail (x >= 41, y >= 18+dy) intact, repaint rounded dome + wide brim
    for y in range(5 + dy, 26 + dy):
        for x in range(19, 44):
            by = brim_y(x)
            if by is None or y > by:
                continue
            dx = (x - cx) / 11.6
            # Plump dome curve from top y=7+dy down to brim
            cy_dome = 18.5 + dy
            ry_dome = 12.2
            ny = (y - cy_dome) / ry_dome
            if ny < 0 and dx * dx + ny * ny > 1.0:
                continue
            if ny >= 0 and abs(dx) > 1.0:
                continue
            dist_bot = by - y
            if dist_bot == 0:
                px[x, y] = CAP_OUT
            elif dist_bot <= 3:
                # Subtle folded brim band slightly brighter in center, darker at edges
                if dist_bot == 3:
                    px[x, y] = CAP_DK
                elif abs(dx) > 0.72:
                    px[x, y] = CAP_DK
                elif dx < -0.15:
                    px[x, y] = CAP_LG
                else:
                    px[x, y] = CAP_MD
            else:
                # Check outer dome edge for clean outline
                nx_o = (x - cx) / 11.6
                ny_o = (y - cy_dome) / ry_dome
                if (ny_o < 0 and (nx_o * nx_o + ny_o * ny_o) > 0.84) or (abs(x - cx) >= 10.6):
                    # Draw clean outer dark line only where neighbor is empty
                    if px[x - 1 if x < cx else x + 1, y][3] == 0 or (ny_o < 0 and px[x, y - 1][3] == 0):
                        px[x, y] = CAP_OUT
                        continue
                px[x, y] = cap_shade(dx, ny, band=False)

    # Connect smoothly into the drooping tail on the right side (no gap)
    for y in range(15 + dy, 25 + dy):
        for x in range(41, 45):
            if is_cap(px[x + 1, y]) and px[x, y][3] == 0:
                px[x, y] = CAP_DK

    # Clean single dark outline along top & outer left/right edges of cap
    add_cap_outline(out, (17, max(2, 4 + dy), 46, 27 + dy))
    return out


def patch_left(frame, dy):
    """LEFT: Cap widens forward slightly over top-front hair (showing bangs & front side hair),
    and drapes all the way down over the ENTIRE back of his head to the nape of the neck!"""
    out = frame.copy()
    px = out.load()

    # In LEFT view: face/nose points left (x~24..28), eye x~28..30, ear x~33..34, back hair x~34..42.
    # Back cap bottom curve: starts higher at forehead (y=21+dy at x=23), curves down softly behind
    # the temple/front side hair (x=30 -> y=23+dy, x=32 -> y=26+dy, x=34 -> y=30+dy, x=36..44 -> y=33+dy).
    def brim_y(x):
        if x < 22 or x > 45:
            return None
        if x <= 28:
            return 21 + dy + (1 if x >= 26 else 0)
        if x == 29:
            return 22 + dy
        if x == 30:
            return 23 + dy
        if x == 31:
            return 25 + dy
        if x == 32:
            return 27 + dy
        if x == 33:
            return 29 + dy
        if x == 34:
            return 31 + dy
        if x <= 42:
            return 33 + dy
        if x == 43:
            return 32 + dy
        if x == 44:
            return 30 + dy
        return 27 + dy

    # 1. Trim stray brown tufts sticking out in front/above brow line or behind back cap
    for y in range(13 + dy, 35 + dy):
        for x in range(18, 46):
            by = brim_y(x)
            if is_brown_hair(px[x, y]):
                if x >= 34 and y <= 34 + dy:
                    px[x, y] = (0, 0, 0, 0)
                elif by is not None and y <= by and x >= 30:
                    px[x, y] = (0, 0, 0, 0)
                elif x < 22 and y < 22 + dy:
                    px[x, y] = (0, 0, 0, 0)

    # 2. Paint wide plush green cap wrapping over crown & down across the entire back of the head
    for y in range(6 + dy, 34 + dy):
        for x in range(21, 46):
            by = brim_y(x)
            if by is None or y > by:
                continue
            cx_d, cy_d = 33.5, 19.0 + dy
            rx_d, ry_d = 12.2, 13.5
            nx = (x - cx_d) / rx_d
            ny = (y - cy_d) / ry_d
            # Above crown center, keep nice rounded ellipse dome
            if ny < 0 and (nx * nx + ny * ny) > 1.0:
                continue
            # Lower back wraps solidly behind head down to collar (y=33+dy), keeping ear edge nice
            if y >= 22 + dy and x > 43:
                continue
            # Avoid painting over face/eye/front skin pixels!
            cur = px[x, y]
            if cur[3] and cur[:3] in SKIN_RGB and x <= 32:
                continue
            dist_bot = by - y
            if dist_bot == 0:
                px[x, y] = CAP_OUT
            elif dist_bot <= 3 and x <= 35:
                px[x, y] = CAP_DK if dist_bot == 3 else (CAP_LG if x < 28 else CAP_MD)
            elif x >= 39 and y > 24 + dy:
                # Deeper shadow curving around back of neck
                px[x, y] = CAP_OUT if x == 43 or y == by else CAP_DK
            else:
                px[x, y] = cap_shade(nx, ny, band=False)

    # Seamlessly blend back cap into the hanging green tail on the right (x=42..46, y=14..32)
    for y in range(14 + dy, 32 + dy):
        for x in range(42, 46):
            if is_cap(px[x + 1, y]) and px[x, y][3] == 0:
                px[x, y] = CAP_MD if y < 22 + dy else CAP_DK

    # Clean outer dark edge along the back of the head & crown
    add_cap_outline(out, (19, max(2, 4 + dy), 47, 35 + dy))
    return out


def patch_up(frame, dy):
    """UP: The entire back of his head is fully covered by the wide green pointy hat,
    flowing seamlessly down into the drooping tail on his back."""
    out = frame.copy()
    px = out.load()

    cx = 31.5

    def brim_y(x):
        dx = abs(x - cx)
        if dx > 11.8:
            return None
        if dx <= 7.0:
            return 33 + dy
        if dx <= 9.5:
            return 32 + dy
        return 30 + dy

    # 1. Clear exposed brown back hair pixels (keep ear tips/skin sides only if desired?
    # User said: "The back of his head should be covered by his pointy hat thing" — cover it cleanly!)
    for y in range(13 + dy, 35 + dy):
        for x in range(17, 47):
            c = px[x, y]
            if is_brown_hair(c) or (c[3] and c[:3] in SKIN_RGB and y < 33 + dy and 20 <= x <= 43):
                # Keep outer side silhouette clean by clearing stray spiky side hair
                if x < 20 or x > 43 or y <= 33 + dy:
                    px[x, y] = (0, 0, 0, 0)

    # 2. Paint full lush rounded green back-of-head cap dome tapering down to y=33+dy
    for y in range(6 + dy, 34 + dy):
        for x in range(20, 44):
            by = brim_y(x)
            if by is None or y > by:
                continue
            nx = (x - cx) / 11.8
            ny = (y - (20.0 + dy)) / 13.8
            if ny < 0 and (nx * nx + ny * ny) > 1.0:
                continue
            dist_bot = by - y
            if dist_bot == 0:
                px[x, y] = CAP_OUT
            elif dist_bot <= 3:
                px[x, y] = CAP_DK if (dist_bot == 3 or abs(nx) > 0.72) else CAP_MD
            else:
                # Subtle center fold highlighting the drooping tail down the back!
                tail_w = 2.0 + max(0.0, (y - (18 + dy)) * 0.14)
                if abs(x - cx) <= tail_w and y >= 19 + dy:
                    px[x, y] = CAP_HI if (x - cx) < -0.5 and y < 27 + dy else (CAP_LG if (x - cx) <= 0.8 else CAP_MD)
                else:
                    px[x, y] = cap_shade(nx, ny, band=False)

    # Keep the lower dark fold shadow along the center tail seam
    for y in range(21 + dy, 33 + dy):
        for dx in (-4, 4):
            x = int(round(cx + dx))
            if 21 <= x <= 42 and is_cap(px[x, y]) and px[x, y] != CAP_OUT:
                px[x, y] = CAP_DK

    add_cap_outline(out, (18, max(2, 4 + dy), 46, 36 + dy))
    return out


def patch_up_left(frame, dy):
    """UP-LEFT: Cover the entire back of the head while keeping a small peek of his near (left)
    cheek/ear & tiny side hair tuft."""
    out = frame.copy()
    px = out.load()

    # In UP-LEFT: left cheek/ear is at x~21..25, y~25..33. Back of head is x~26..42, y~17..33.
    def brim_y(x):
        if x < 21 or x > 43:
            return None
        if x <= 23:
            return 23 + dy
        if x <= 25:
            return 25 + dy + (x - 23)
        if x <= 27:
            return 29 + dy + (x - 25)
        if x <= 40:
            return 34 + dy
        if x <= 42:
            return 31 + dy
        return 28 + dy

    # Clear back hair & stray top/right spiky tufts
    for y in range(13 + dy, 35 + dy):
        for x in range(17, 46):
            if is_brown_hair(px[x, y]):
                by = brim_y(x)
                if x >= 26 or y < 24 + dy or x < 20 or x > 42:
                    px[x, y] = (0, 0, 0, 0)
                elif by is not None and y <= by:
                    px[x, y] = (0, 0, 0, 0)

    # Paint full rounded green cap wrapping over the back of his head
    for y in range(6 + dy, 34 + dy):
        for x in range(21, 44):
            by = brim_y(x)
            if by is None or y > by:
                continue
            cx_d = 32.5
            nx = (x - cx_d) / 11.4
            ny = (y - (20.0 + dy)) / 13.8
            if ny < 0 and (nx * nx + ny * ny) > 1.0:
                continue
            # Keep his near cheek skin intact
            cur = px[x, y]
            if cur[3] and cur[:3] in SKIN_RGB and x <= 25:
                continue
            dist_bot = by - y
            if dist_bot == 0:
                px[x, y] = CAP_OUT
            elif dist_bot <= 3:
                px[x, y] = CAP_DK if (dist_bot == 3 or x > 38) else CAP_MD
            else:
                px[x, y] = cap_shade(nx, ny, band=False)

    add_cap_outline(out, (19, max(2, 4 + dy), 46, 36 + dy))
    return out


def patch_frame(frame, row, base_dy):
    # Compute frame bob relative to row's frame 0 baseline
    cur_top = detect_dy(frame, base_dy)
    dy = max(-3, min(2, cur_top - base_dy)) if row in (1, 2, 3, 4, 5) else 0
    # For row 0 (UP), no skin face visible at top; use hair top or cap top delta
    if row == 0:
        px = frame.load()
        cap_ys = [y for y in range(2, 16) for x in range(24, 40) if is_cap(px[x, y])]
        dy = max(-3, min(2, (min(cap_ys) - base_dy))) if cap_ys else 0
    if row == 0:
        return patch_up(frame, dy)
    if row == 1:
        return patch_left(frame, dy)
    if row == 2:
        return patch_down(frame, dy)
    if row == 3:
        return ImageOps.mirror(patch_left(ImageOps.mirror(frame), dy))
    if row == 4:
        return patch_up_left(frame, dy)
    if row == 5:
        return ImageOps.mirror(patch_up_left(ImageOps.mirror(frame), dy))
    return frame


def row_base_y(sheet, row, cell_w, ox=0, oy=0):
    f0 = sheet.crop((ox, row * cell_w + oy, ox + 64, row * cell_w + oy + 64))
    if row == 0:
        px = f0.load()
        cap_ys = [y for y in range(2, 16) for x in range(24, 40) if is_cap(px[x, y])]
        return min(cap_ys) if cap_ys else 6
    return detect_dy(f0)


def process_walk(src_path, dst_path):
    sheet = Image.open(src_path).convert("RGBA")
    out = Image.new("RGBA", sheet.size)
    cols = sheet.width // 64
    rows = sheet.height // 64
    for r in range(rows):
        base = row_base_y(sheet, r, 64)
        for c in range(cols):
            f = sheet.crop((c * 64, r * 64, c * 64 + 64, r * 64 + 64))
            if not f.getbbox():
                continue
            out.paste(patch_frame(f, r, base), (c * 64, r * 64))
    out.save(dst_path)
    return out


def process_slash(src_path, dst_path):
    sheet = Image.open(src_path).convert("RGBA")
    out = sheet.copy()
    cols = sheet.width // 128
    rows = sheet.height // 128
    for r in range(rows):
        base = row_base_y(sheet, r, 128, ox=32, oy=32)
        for c in range(cols):
            box = (c * 128 + 32, r * 128 + 32, c * 128 + 96, r * 128 + 96)
            f = sheet.crop(box)
            if not f.getbbox():
                continue
            out.paste(patch_frame(f, r, base), (box[0], box[1]))
    out.save(dst_path)
    return out


def main():
    preview_only = "--preview-only" in sys.argv
    w_src = ART / "hero_green_cloak.png"
    s_src = ART / "hero_slash.png"
    w_dst = Path("/tmp/hero_walk_new.png") if preview_only else w_src
    s_dst = Path("/tmp/hero_slash_new.png") if preview_only else s_src

    w_old = Image.open(w_src).convert("RGBA")
    w_new = process_walk(w_src, w_dst)
    process_slash(s_src, s_dst)

    # Save before/after zoomed contact sheet (top row = old, bottom row = new)
    comp = Image.new("RGBA", (6 * 192, 2 * 192), (160, 175, 165, 255))
    for r in range(6):
        comp.alpha_composite(w_old.crop((0, r * 64, 64, r * 64 + 64)).resize((192, 192), Image.NEAREST), (r * 192, 0))
        comp.alpha_composite(w_new.crop((0, r * 64, 64, r * 64 + 64)).resize((192, 192), Image.NEAREST), (r * 192, 192))
    comp.save("/tmp/hero_hat_compare.png")
    print(f"Saved preview to /tmp/hero_hat_compare.png (preview_only={preview_only})")


if __name__ == "__main__":
    main()
