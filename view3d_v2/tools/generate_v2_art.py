#!/usr/bin/env python3
"""Generate cohesive HD-2D pixel-art textures for view3d_v2/.

All textures are deterministic (fixed seed) and seamless where tiled, matching
the warm retro-RPG pixel art of the hero, guards, and UI while giving the 3D
world rich surface craft on Android GL Compatibility.
"""

from __future__ import annotations

import math
import os
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "textures"


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else hi if v > hi else v


def rgb(c: tuple[float, float, float]) -> tuple[int, int, int]:
    return (int(clamp(c[0]) * 255), int(clamp(c[1]) * 255), int(clamp(c[2]) * 255))


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_c(c1, c2, t: float):
    t = clamp(t)
    return tuple(lerp(c1[i], c2[i], t) for i in range(len(c1)))


def periodic_noise(w: int, h: int, freq: int, rng: random.Random) -> list[list[float]]:
    grid = [[rng.random() for _ in range(freq)] for _ in range(freq)]
    out = [[0.0] * w for _ in range(h)]
    for y in range(h):
        fy = (y / h) * freq
        y0 = int(fy) % freq
        y1 = (y0 + 1) % freq
        ty = fy - int(fy)
        sy = ty * ty * (3.0 - 2.0 * ty)
        for x in range(w):
            fx = (x / w) * freq
            x0 = int(fx) % freq
            x1 = (x0 + 1) % freq
            tx = fx - int(fx)
            sx = tx * tx * (3.0 - 2.0 * tx)
            top = lerp(grid[y0][x0], grid[y0][x1], sx)
            bot = lerp(grid[y1][x0], grid[y1][x1], sx)
            out[y][x] = lerp(top, bot, sy)
    return out


def fbm_periodic(w: int, h: int, seed: int, octaves=((4, 0.5), (8, 0.3), (16, 0.2))):
    rng = random.Random(seed)
    acc = [[0.0] * w for _ in range(h)]
    total = 0.0
    for freq, amp in octaves:
        n = periodic_noise(w, h, freq, rng)
        for y in range(h):
            for x in range(w):
                acc[y][x] += n[y][x] * amp
        total += amp
    for y in range(h):
        for x in range(w):
            acc[y][x] /= total
    return acc


def save_rgb(name: str, pixels: list[list[tuple[int, int, int]]]) -> None:
    h = len(pixels)
    w = len(pixels[0])
    img = Image.new("RGB", (w, h))
    img.putdata([px for row in pixels for px in row])
    img.save(OUT / name)


def make_grass(name: str, palette, seed: int, flowers: bool = True) -> None:
    w = h = 64
    rng = random.Random(seed)
    n1 = fbm_periodic(w, h, seed, ((4, 0.45), (8, 0.35), (16, 0.2)))
    n2 = fbm_periodic(w, h, seed + 17, ((8, 0.6), (16, 0.4)))
    dark, mid, light, tip = palette
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = n1[y][x]
            if v < 0.35:
                c = lerp_c(dark, mid, v / 0.35)
            elif v < 0.72:
                c = lerp_c(mid, light, (v - 0.35) / 0.37)
            else:
                c = lerp_c(light, tip, (v - 0.72) / 0.28)
            # Subtle pixel grain
            grain = (n2[y][x] - 0.5) * 0.08
            c = (c[0] + grain, c[1] + grain * 1.1, c[2] + grain * 0.6)
            px[y][x] = rgb(c)
    # Paint little pixel-art grass blade ticks and dapple
    for _ in range(65):
        bx = rng.randrange(w)
        by = rng.randrange(h)
        is_hi = rng.random() > 0.42
        col = rgb(tip if is_hi else dark)
        px[by][bx] = col
        if rng.random() < 0.65:
            px[(by - 1) % h][bx] = rgb(light if is_hi else mid)
        if rng.random() < 0.35:
            px[(by - 1) % h][(bx + 1) % w] = col
    # Tiny clover dots
    if flowers:
        for _ in range(10):
            fx, fy = rng.randrange(w), rng.randrange(h)
            col = rng.choice([(246, 232, 164), (242, 240, 224), (235, 178, 178)])
            px[fy][fx] = col
            px[(fy + 1) % h][fx] = rgb(dark)
    save_rgb(name, px)


def make_dirt() -> None:
    w = h = 64
    rng = random.Random(303)
    n1 = fbm_periodic(w, h, 303, ((4, 0.5), (8, 0.3), (16, 0.2)))
    dark = (0.46, 0.31, 0.19)
    mid = (0.64, 0.46, 0.29)
    light = (0.76, 0.58, 0.38)
    pebble_hi = (0.82, 0.72, 0.56)
    pebble_lo = (0.39, 0.27, 0.17)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = n1[y][x]
            c = lerp_c(dark, mid, v / 0.55) if v < 0.55 else lerp_c(mid, light, (v - 0.55) / 0.45)
            d = rng.uniform(-0.025, 0.025)
            px[y][x] = rgb((c[0] + d, c[1] + d * 0.9, c[2] + d * 0.7))
    # Subtle pebbles for cozy tactile look
    for _ in range(28):
        cx, cy = rng.randrange(w), rng.randrange(h)
        px[cy][cx] = rgb(pebble_hi)
        px[cy][(cx + 1) % w] = rgb(lerp_c(mid, pebble_hi, 0.5))
        px[(cy + 1) % h][cx] = rgb(pebble_lo)
        px[(cy + 1) % h][(cx + 1) % w] = rgb(pebble_lo)
    save_rgb("dirt_tile.png", px)


def make_sand() -> None:
    w = h = 64
    rng = random.Random(404)
    n1 = fbm_periodic(w, h, 404, ((4, 0.5), (8, 0.3), (16, 0.2)))
    dark = (0.74, 0.58, 0.38)
    mid = (0.86, 0.72, 0.49)
    light = (0.94, 0.83, 0.61)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            ripple = math.sin((y / h) * math.tau * 3.0 + (n1[y][x] - 0.5) * 2.4 + math.sin((x / w) * math.tau) * 0.6)
            v = clamp(n1[y][x] * 0.55 + (ripple * 0.5 + 0.5) * 0.45)
            c = lerp_c(dark, mid, v / 0.52) if v < 0.52 else lerp_c(mid, light, (v - 0.52) / 0.48)
            d = rng.uniform(-0.02, 0.02)
            px[y][x] = rgb((c[0] + d, c[1] + d * 0.9, c[2] + d * 0.7))
    for _ in range(22):
        sx, sy = rng.randrange(w), rng.randrange(h)
        px[sy][sx] = rgb((0.97, 0.90, 0.72) if rng.random() > 0.4 else (0.64, 0.47, 0.30))
    save_rgb("sand_tile.png", px)


def make_cave() -> None:
    w = h = 64
    rng = random.Random(505)
    n1 = fbm_periodic(w, h, 505, ((4, 0.5), (8, 0.3), (16, 0.2)))
    dark = (0.19, 0.16, 0.18)
    mid = (0.29, 0.24, 0.25)
    light = (0.39, 0.32, 0.30)
    ember = (0.68, 0.33, 0.16)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = n1[y][x]
            c = lerp_c(dark, mid, v / 0.5) if v < 0.5 else lerp_c(mid, light, (v - 0.5) / 0.5)
            d = rng.uniform(-0.025, 0.025)
            px[y][x] = rgb((c[0] + d, c[1] + d * 0.85, c[2] + d * 0.9))
    # Subtle warm ash/ember speckles and cracked lines
    for _ in range(20):
        cx, cy = rng.randrange(w), rng.randrange(h)
        px[cy][cx] = rgb(dark)
        if rng.random() < 0.6:
            px[cy][(cx + 1) % w] = rgb(dark)
        if rng.random() < 0.25:
            px[cy][cx] = rgb(ember)
    for _ in range(16):
        rx, ry = rng.randrange(w), rng.randrange(h)
        for step in range(rng.randint(3, 6)):
            px[ry][rx] = rgb(dark)
            rx = (rx + rng.choice([-1, 0, 1])) % w
            ry = (ry + rng.choice([0, 1])) % h
    save_rgb("cave_tile.png", px)


def make_stone_flagstones() -> None:
    """Warm carved shrine flagstones with beveled rims, subtle mortar, and tiny moss."""
    w = h = 64
    rng = random.Random(606)
    n1 = fbm_periodic(w, h, 606, ((4, 0.5), (8, 0.3), (16, 0.2)))
    mortar = (0.40, 0.35, 0.30)
    moss = (0.34, 0.49, 0.27)
    base_hi = (0.86, 0.79, 0.66)
    base_mid = (0.76, 0.68, 0.55)
    base_lo = (0.61, 0.53, 0.42)
    px = [[rgb(mortar)] * w for _ in range(h)]
    # 2x4 running bond flagstones across 64x64
    rows = [0, 16, 32, 48]
    for ri, ry in enumerate(rows):
        offset = 16 if (ri % 2 == 1) else 0
        for ci in range(2):
            x0 = (ci * 32 + offset) % w
            bw, bh = 30, 14
            tone = rng.uniform(-0.045, 0.045)
            for dy in range(bh):
                for dx in range(bw):
                    x = (x0 + 1 + dx) % w
                    y = (ry + 1 + dy) % h
                    # Rounded corners
                    if (dx in (0, bw - 1)) and (dy in (0, bh - 1)):
                        continue
                    nv = (n1[y][x] - 0.5) * 0.08
                    if dy == 0 or dx == 0:
                        c = base_hi
                    elif dy == bh - 1 or dx == bw - 1:
                        c = base_lo
                    else:
                        c = lerp_c(base_mid, base_hi, 0.35 + nv)
                    c = (c[0] + tone + nv * 0.5, c[1] + tone + nv * 0.5, c[2] + tone * 0.8 + nv * 0.4)
                    px[y][x] = rgb(c)
            # Occasional subtle chisel chip or corner moss
            if rng.random() < 0.38:
                mx = (x0 + rng.choice([1, bw - 1])) % w
                my = (ry + rng.choice([0, bh])) % h
                px[my][mx] = rgb(moss)
                px[(my + 1) % h][mx] = rgb(lerp_c(moss, mortar, 0.4))
    save_rgb("stone_tile.png", px)


def make_cliff_side(name: str, strata_colors, seed: int, ember_veins: bool = False) -> None:
    w = h = 64
    rng = random.Random(seed)
    n1 = fbm_periodic(w, h, seed, ((4, 0.55), (8, 0.3), (16, 0.15)))
    px = [[(0, 0, 0)] * w for _ in range(h)]
    bands = [0, 10, 22, 33, 45, 55, 64]
    for y in range(h):
        # Find stratum band with wavy seam
        for x in range(w):
            wy = (y + int((n1[y][x] - 0.5) * 4.5)) % h
            bi = 0
            for i in range(len(bands) - 1):
                if bands[i] <= wy < bands[i + 1]:
                    bi = i
                    break
            c = strata_colors[bi % len(strata_colors)]
            seam_dist = min(abs(wy - bands[bi]), abs(wy - bands[bi + 1]))
            if seam_dist == 0:
                c = (c[0] * 0.55, c[1] * 0.55, c[2] * 0.58)
            elif seam_dist == 1:
                c = (c[0] * 1.12, c[1] * 1.10, c[2] * 1.06)
            nv = (n1[y][x] - 0.5) * 0.14
            # Slight AO darkening toward the bottom
            ao = lerp(1.04, 0.72, y / float(h - 1))
            px[y][x] = rgb(((c[0] + nv) * ao, (c[1] + nv) * ao, (c[2] + nv) * ao))
    # Vertical fissures
    for _ in range(10):
        vx = rng.randrange(w)
        vy = rng.randrange(h // 2)
        for _s in range(rng.randint(8, 22)):
            px[vy][vx] = rgb((strata_colors[0][0] * 0.42, strata_colors[0][1] * 0.42, strata_colors[0][2] * 0.45))
            vx = (vx + rng.choice([-1, 0, 0, 1])) % w
            vy = (vy + 1) % h
    if ember_veins:
        for _ in range(3):
            vx = rng.randrange(w)
            vy = rng.randint(18, 52)
            for _s in range(rng.randint(10, 20)):
                px[vy][vx] = (255, 130, 42)
                px[vy][(vx + 1) % w] = (180, 62, 24)
                vx = (vx + rng.choice([-1, 1, 1])) % w
                vy = (vy + rng.choice([-1, 0, 1])) % h
    save_rgb(name, px)


def make_rock_tex() -> None:
    w = h = 64
    rng = random.Random(808)
    n1 = fbm_periodic(w, h, 808, ((4, 0.45), (8, 0.35), (16, 0.2)))
    dark = (0.34, 0.35, 0.38)
    mid = (0.50, 0.50, 0.52)
    light = (0.68, 0.67, 0.66)
    moss = (0.35, 0.50, 0.26)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = n1[y][x]
            c = lerp_c(dark, mid, v / 0.5) if v < 0.5 else lerp_c(mid, light, (v - 0.5) / 0.5)
            d = rng.uniform(-0.03, 0.03)
            px[y][x] = rgb((c[0] + d, c[1] + d, c[2] + d))
    for _ in range(18):
        cx, cy = rng.randrange(w), rng.randrange(h)
        px[cy][cx] = rgb(dark)
        px[(cy + 1) % h][cx] = rgb(dark)
    for _ in range(22):
        mx, my = rng.randrange(w), rng.randrange(h)
        if n1[my][mx] > 0.55:
            px[my][mx] = rgb(moss)
    save_rgb("rock_tex.png", px)


def make_wood_planks() -> None:
    w = h = 64
    rng = random.Random(909)
    n1 = fbm_periodic(w, h, 909, ((4, 0.4), (16, 0.6)))
    px = [[(0, 0, 0)] * w for _ in range(h)]
    plank_h = 16
    for y in range(h):
        pi = y // plank_h
        py = y % plank_h
        tone = ((pi * 37) % 11 - 5) * 0.015
        for x in range(w):
            grain = math.sin((y * 1.4) + n1[y][x] * 4.5) * 0.03
            base = (0.56 + tone + grain, 0.37 + tone * 0.8 + grain * 0.7, 0.21 + tone * 0.6 + grain * 0.5)
            if py == 0:
                base = (base[0] * 0.48, base[1] * 0.45, base[2] * 0.45)
            elif py == 1:
                base = (base[0] * 1.15, base[1] * 1.12, base[2] * 1.08)
            elif py == plank_h - 1:
                base = (base[0] * 0.82, base[1] * 0.80, base[2] * 0.78)
            px[y][x] = rgb(base)
        # Plank cross joint & nail heads
        jx = (pi * 23 + 12) % w
        if 0 < py < plank_h:
            px[y][jx] = rgb((0.24, 0.14, 0.09))
            if py in (4, plank_h - 4):
                px[y][(jx - 3) % w] = (58, 52, 50)
                px[y][(jx + 3) % w] = (58, 52, 50)
    save_rgb("wood_planks.png", px)


def make_bark() -> None:
    w = h = 32
    rng = random.Random(910)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for x in range(w):
        groove = math.sin(x * 0.9) * 0.5 + 0.5
        t = rng.uniform(-0.04, 0.04)
        for y in range(h):
            v = groove * 0.65 + rng.random() * 0.35
            c = lerp_c((0.24, 0.15, 0.10), (0.46, 0.30, 0.19), v)
            px[y][x] = rgb((c[0] + t, c[1] + t * 0.8, c[2] + t * 0.6))
    save_rgb("bark_tex.png", px)


def make_roof_shingles() -> None:
    w = h = 64
    rng = random.Random(912)
    px = [[(0, 0, 0)] * w for _ in range(h)]
    tw, th = 16, 12
    for y in range(h):
        row = y // th
        ry = y % th
        off = 8 if row % 2 else 0
        for x in range(w):
            col = ((x + off) // tw)
            rx = (x + off) % tw
            tone = (((row * 7 + col * 13) % 9) - 4) * 0.02
            c = (0.64 + tone, 0.25 + tone * 0.5, 0.18 + tone * 0.4)
            dx = (rx - tw / 2.0) / (tw / 2.0)
            scallop = th - 2 - (dx * dx) * 2.5
            if ry > scallop:
                c = (c[0] * 0.45, c[1] * 0.42, c[2] * 0.42)
            elif ry == 0 or rx == 0:
                c = (c[0] * 0.72, c[1] * 0.72, c[2] * 0.72)
            elif ry == 1:
                c = (c[0] * 1.18, c[1] * 1.15, c[2] * 1.10)
            px[y][x] = rgb(c)
    save_rgb("roof_shingles.png", px)


def make_plaster() -> None:
    w = h = 64
    n1 = fbm_periodic(w, h, 913, ((4, 0.5), (8, 0.3), (16, 0.2)))
    px = [[(0, 0, 0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            v = n1[y][x]
            c = lerp_c((0.83, 0.76, 0.63), (0.94, 0.89, 0.78), v)
            px[y][x] = rgb(c)
    save_rgb("plaster_wall.png", px)


def make_leaf_cluster(name: str, colors, seed: int, berry: bool = False) -> None:
    """Crisp illustrated pixel-art foliage cluster card with rounded organic silhouette."""
    size = 64
    rng = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx = cy = size / 2.0
    # Base silhouette blobs (dark outline rim)
    blobs = []
    for i in range(18):
        ang = rng.uniform(0, math.tau)
        dist = rng.uniform(4, 19)
        rx = cx + math.cos(ang) * dist
        ry = cy + math.sin(ang) * dist * 0.88
        rad = rng.uniform(8, 13)
        blobs.append((rx, ry, rad))
    outline, dark, mid, light, hi = colors
    for rx, ry, rad in blobs:
        draw.ellipse((rx - rad - 1.5, ry - rad - 1.5, rx + rad + 1.5, ry + rad + 1.5), fill=outline)
    for rx, ry, rad in blobs:
        draw.ellipse((rx - rad, ry - rad, rx + rad, ry + rad), fill=dark)
    # Mid & sunlit leaf puffs biased upward
    for rx, ry, rad in sorted(blobs, key=lambda b: b[1]):
        off_y = -rad * 0.22
        r2 = rad * 0.78
        col = light if ry < cy else mid
        draw.ellipse((rx - r2, ry + off_y - r2, rx + r2, ry + off_y + r2), fill=col)
    for rx, ry, rad in blobs:
        if ry < cy + 4:
            r3 = rad * 0.42
            draw.ellipse((rx - r3, ry - rad * 0.45 - r3, rx + r3, ry - rad * 0.45 + r3), fill=hi)
    # Crisp little leaf notches/texture dots
    px = img.load()
    for _ in range(90):
        lx, ly = rng.randrange(size), rng.randrange(size)
        if px[lx, ly][3] > 128:
            px[lx, ly] = rng.choice([dark, light, hi])
    if berry:
        for _ in range(9):
            bx, by = rng.randint(16, 48), rng.randint(16, 48)
            if px[bx, by][3] > 128:
                draw.ellipse((bx - 2, by - 2, bx + 2, by + 2), fill=(215, 58, 66, 255))
                px[bx - 1, by - 1] = (255, 195, 190, 255)
    img.save(OUT / name)


def make_pine_bough() -> None:
    """Scalloped layered conifer silhouette card."""
    size = 64
    rng = random.Random(1010)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    outline = (18, 38, 28, 255)
    dark = (28, 68, 44, 255)
    mid = (42, 98, 56, 255)
    light = (72, 134, 68, 255)
    hi = (108, 166, 86, 255)
    tiers = [(32, 6, 12, 24), (32, 18, 20, 42), (32, 32, 28, 58)]
    for tx, ty, hw, by in tiers:
        pts = [(tx, ty), (tx + hw, by), (tx + hw * 0.45, by - 5), (tx, by + 2), (tx - hw * 0.45, by - 5), (tx - hw, by)]
        draw.polygon([(p[0], p[1] + 2) for p in pts], fill=outline)
        draw.polygon(pts, fill=dark)
        inner = [(tx, ty + 2), (tx + hw * 0.8, by - 4), (tx, by - 1), (tx - hw * 0.8, by - 4)]
        draw.polygon(inner, fill=mid)
        top_lit = [(tx, ty + 2), (tx + hw * 0.45, by - 10), (tx - hw * 0.45, by - 10)]
        draw.polygon(top_lit, fill=light)
    px = img.load()
    for _ in range(70):
        lx, ly = rng.randrange(size), rng.randrange(size)
        if px[lx, ly][3] > 128 and ly < 42:
            px[lx, ly] = hi if rng.random() > 0.5 else light
    img.save(OUT / "pine_bough.png")


def make_grass_tuft() -> None:
    """Soft, clean, rounded meadow grass tuft (NOT harsh spiky needles!)."""
    size = 32
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    blades = [
        # (base_x, top_x, top_y, width, col)
        (10, 4, 14, 3, (46, 108, 42, 255)),
        (13, 10, 8, 3, (74, 148, 56, 255)),
        (16, 16, 5, 4, (112, 184, 68, 255)),
        (19, 22, 9, 3, (74, 148, 56, 255)),
        (22, 28, 15, 3, (46, 108, 42, 255)),
    ]
    for bx, tx, ty, bw, col in blades:
        pts = [(bx - bw // 2, 31), (bx + bw // 2, 31), (tx + 1, ty + 2), (tx, ty), (tx - 1, ty + 2)]
        draw.polygon(pts, fill=col)
    # Bright sunlit tips
    px = img.load()
    for tx, ty in [(10, 8), (16, 5), (16, 6), (22, 9)]:
        px[tx, ty] = (162, 218, 96, 255)
    img.save(OUT / "grass_tuft.png")


def make_reed_tuft() -> None:
    size = 32
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    stalks = [(9, 6, 4), (15, 2, 2), (22, 8, 5), (12, 13, 7)]
    for bx, ty, tip_h in stalks:
        draw.line([(bx, 31), (bx + (bx - 16) // 5, ty)], fill=(64, 118, 52, 255), width=2)
        if tip_h < 6:
            # Cattail head
            cx = bx + (bx - 16) // 5
            draw.rectangle((cx - 1, ty + 2, cx + 2, ty + 8), fill=(112, 68, 40, 255))
            draw.point((cx - 1, ty + 3), fill=(158, 108, 66, 255))
    img.save(OUT / "reed_tuft.png")


def make_caustics() -> None:
    """Seamless Voronoi-edge caustic web for HD-2D water (NO polka dots!)."""
    size = 64
    rng = random.Random(1212)
    pts = [(rng.random() * size, rng.random() * size) for _ in range(18)]
    img = Image.new("RGB", (size, size))
    data = []
    for y in range(size):
        for x in range(size):
            d1 = 1e9
            d2 = 1e9
            for px, py in pts:
                dx = abs(x - px)
                dx = min(dx, size - dx)
                dy = abs(y - py)
                dy = min(dy, size - dy)
                d = math.hypot(dx, dy)
                if d < d1:
                    d2 = d1
                    d1 = d
                elif d < d2:
                    d2 = d
            # Bright glowing ridges where cell borders meet
            edge = clamp(1.0 - (d2 - d1) / 3.8)
            val = int((edge ** 2.2) * 255)
            data.append((val, val, val))
    img.putdata(data)
    img.save(OUT / "water_caustics.png")


def make_radial_textures() -> None:
    # Soft contact shadow
    size = 64
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    data = []
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / c
            a = clamp(1.0 - r * r) ** 1.7
            data.append((12, 16, 22, int(a * 175)))
    img.putdata(data)
    img.save(OUT / "blob_shadow.png")

    # Warm glow halo
    data = []
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / c
            a = (clamp(1.0 - r) ** 2.4)
            data.append((255, 240, 200, int(a * 255)))
    img.putdata(data)
    img.save(OUT / "glow_halo.png")

    # Water ripple ring for swimming
    data = []
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / c
            ring = math.exp(-((r - 0.72) / 0.11) ** 2)
            ring2 = math.exp(-((r - 0.42) / 0.08) ** 2) * 0.45
            a = clamp(ring + ring2)
            data.append((225, 248, 255, int(a * 220)))
    img.putdata(data)
    img.save(OUT / "water_ripple.png")


def make_lantern_flare() -> None:
    """Warm golden 4-point starburst flare halo for lanterns, crystal, and cottage windows."""
    size = 64
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    data = []
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            dx = (x - c) / c
            dy = (y - c) / c
            r = math.hypot(dx, dy)
            # Soft warm core glow
            core = clamp(1.0 - r) ** 2.6
            # Crisp horizontal + vertical star rays
            ray_h = math.exp(-abs(dy) * 14.0) * (clamp(1.0 - abs(dx)) ** 1.7)
            ray_v = math.exp(-abs(dx) * 14.0) * (clamp(1.0 - abs(dy)) ** 1.7)
            # Delicate shorter diagonal glints
            da = abs(dx + dy) * 0.707
            db = abs(dx - dy) * 0.707
            diag = (math.exp(-da * 18.0) + math.exp(-db * 18.0)) * (clamp(1.0 - r * 1.45) ** 2.2) * 0.45
            a = clamp(core * 0.85 + (ray_h + ray_v) * 0.75 + diag)
            g = int(lerp(185, 252, core))
            b = int(lerp(80, 220, core ** 1.6))
            data.append((255, g, b, int(a * 255)))
    img.putdata(data)
    img.save(OUT / "lantern_flare.png")


def make_lily_pad() -> None:
    size = 32
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse((2, 2, 29, 29), fill=(26, 66, 36, 255))
    draw.ellipse((4, 4, 27, 27), fill=(62, 134, 64, 255))
    draw.ellipse((6, 5, 22, 19), fill=(96, 174, 82, 255))
    # Notch wedge
    draw.polygon([(16, 16), (31, 10), (31, 21)], fill=(0, 0, 0, 0))
    img.save(OUT / "lily_pad.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    make_grass(
        "grass_tile.png",
        ((0.23, 0.42, 0.18), (0.34, 0.56, 0.24), (0.44, 0.66, 0.29), (0.55, 0.74, 0.35)),
        101,
        flowers=True,
    )
    make_grass(
        "dark_grass_tile.png",
        ((0.15, 0.31, 0.16), (0.22, 0.43, 0.22), (0.30, 0.52, 0.27), (0.40, 0.61, 0.32)),
        202,
        flowers=False,
    )
    make_dirt()
    make_sand()
    make_cave()
    make_stone_flagstones()
    make_cliff_side(
        "cliff_side.png",
        [(0.58, 0.41, 0.28), (0.69, 0.50, 0.34), (0.51, 0.36, 0.25), (0.63, 0.45, 0.31), (0.46, 0.32, 0.23)],
        701,
        ember_veins=False,
    )
    make_cliff_side(
        "cave_side.png",
        [(0.22, 0.19, 0.22), (0.30, 0.25, 0.26), (0.18, 0.15, 0.18), (0.27, 0.22, 0.24), (0.21, 0.17, 0.20)],
        702,
        ember_veins=True,
    )
    make_cliff_side(
        "pit_wall.png",
        [(0.32, 0.24, 0.18), (0.26, 0.19, 0.15), (0.20, 0.15, 0.12), (0.14, 0.11, 0.10), (0.09, 0.08, 0.08)],
        703,
        ember_veins=False,
    )
    make_rock_tex()
    make_wood_planks()
    make_bark()
    make_roof_shingles()
    make_plaster()
    make_leaf_cluster(
        "leaf_cluster.png",
        ((24, 46, 22, 255), (38, 78, 34, 255), (62, 118, 46, 255), (96, 158, 62, 255), (144, 198, 86, 255)),
        1001,
    )
    make_leaf_cluster(
        "leaf_autumn.png",
        ((62, 34, 18, 255), (108, 58, 28, 255), (156, 94, 34, 255), (196, 136, 44, 255), (232, 178, 72, 255)),
        1002,
    )
    make_leaf_cluster(
        "bush_cluster.png",
        ((20, 42, 20, 255), (32, 70, 32, 255), (52, 108, 44, 255), (84, 146, 56, 255), (124, 184, 76, 255)),
        1003,
        berry=True,
    )
    make_pine_bough()
    make_grass_tuft()
    make_reed_tuft()
    make_caustics()
    make_radial_textures()
    make_lantern_flare()
    make_lily_pad()
    print(f"Generated {len(list(OUT.glob('*.png')))} textures in {OUT}")


if __name__ == "__main__":
    main()
