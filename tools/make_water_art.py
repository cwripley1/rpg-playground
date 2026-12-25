#!/usr/bin/env python3
"""Draws the animated deep water tiles in art/world/water.png. Run it again after
changing the drawing:
    python3 tools/make_water_art.py
Then run tools/build_water_tiles.gd and tools/build_map.gd (see README.md).

Everything here is drawn from scratch, so it needs no credit line.

The sheet has one row per tile and one column per animation frame (FRAMES columns).
A water tile's look depends on which of its 8 neighbors are water too, so the shore
gets foam and rounded corners wherever land is. The 256 neighbor patterns shrink to
the usual 47 (a corner neighbor only counts when both sides next to it are water too),
in the order of MASKS below; tools/build_map.gd works out the same list.
The ripples repeat every 2 tiles each way, so each of those 47 comes in 4 copies,
one for each spot in a 2x2 block: row = phase * 47 + index, phase = (x % 2) + 2 * (y % 2).
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "world" / "water.png"

TILE = 16
FRAMES = 8
PERIOD = 32                         # the ripples repeat every 2 tiles

# Neighbor bits, clockwise from north. A set bit means that neighbor is water.
N, NE, E, SE, S, SW, W, NW = 1, 2, 4, 8, 16, 32, 64, 128
OFFSETS = {N: (0, -1), NE: (1, -1), E: (1, 0), SE: (1, 1), S: (0, 1), SW: (-1, 1), W: (-1, 0), NW: (-1, -1)}

# Colors, from the shore inwards.
FOAM = (236, 250, 255)
FOAM_SOFT = (176, 226, 246)
SHALLOW = (104, 194, 232)
SHALLOW_DARK = (86, 172, 222)
BASE = (62, 142, 210)
DEEP = (48, 116, 190)
DEEPEST = (40, 98, 172)
GLINT = (150, 214, 245)
SPARKLE = (255, 255, 255)
BANK_SHADOW = (40, 92, 150)


def reduce(mask: int) -> int:
    """Drops corner bits that don't change the look: a corner only counts when both sides next to it are water."""
    for corner, a, b in ((NE, N, E), (SE, S, E), (SW, S, W), (NW, N, W)):
        if mask & corner and not (mask & a and mask & b):
            mask &= ~corner
    return mask


MASKS = sorted({reduce(m) for m in range(256)})
assert len(MASKS) == 47


def noise(x, y):
    """A small wobble for the shore line, repeating every PERIOD pixels."""
    k = 2 * math.pi / PERIOD
    return 0.35 * np.sin(k * (2 * x + y) + 1.3) + 0.25 * np.sin(k * (x - 3 * y) + 0.4)


def water_shape(mask: int, phase_x: int, phase_y: int):
    """The water and its distance to the shore over the 3x3 tiles around this one, 1 pixel per cell."""
    size = 3 * TILE
    cells = np.zeros((3, 3), bool)
    cells[1, 1] = True
    for bit, (dx, dy) in OFFSETS.items():
        if mask & bit:
            cells[1 + dy, 1 + dx] = True
    ys, xs = np.mgrid[0:size, 0:size]
    px, py = xs + 0.5, ys + 0.5
    # Distance from each pixel to the nearest land tile.
    land = np.full((size, size), 99.0)
    for cy in range(3):
        for cx in range(3):
            if not cells[cy, cx]:
                dx = np.maximum(np.maximum(cx * TILE - px, px - (cx + 1) * TILE), 0)
                dy = np.maximum(np.maximum(cy * TILE - py, py - (cy + 1) * TILE), 0)
                land = np.minimum(land, np.hypot(dx, dy))
    ax = (xs - TILE + phase_x * TILE) % PERIOD
    ay = (ys - TILE + phase_y * TILE) % PERIOD
    wet = land + noise(ax, ay) > 0.9
    # Round off the outside corners: shrink the water by R, then grow it back by R.
    radius = 5.0
    dry = np.argwhere(~wet)
    pts = np.argwhere(np.ones((size, size), bool))
    if len(dry):
        to_dry = distances(pts, dry).reshape(size, size)
    else:
        to_dry = np.full((size, size), 99.0)
    core = np.argwhere(to_dry > radius)
    if len(core):
        to_core = distances(pts, core).reshape(size, size)
        wet = to_core <= radius
    else:
        wet = np.zeros((size, size), bool)
    dry = np.argwhere(~wet)
    shore = distances(pts, dry).reshape(size, size) if len(dry) else np.full((size, size), 99.0)
    # How far the shore is straight above (for the shadow under the bank).
    above = np.full((size, size), 99.0)
    for y in range(size):
        for k in range(1, 4):
            if y - k >= 0:
                hit = ~wet[y - k] & (above[y] == 99.0)
                above[y][hit] = k
    sl = slice(TILE, 2 * TILE)
    return wet[sl, sl], shore[sl, sl], above[sl, sl]


def distances(points, targets):
    """For each point, the distance to the nearest target point."""
    best = np.full(len(points), 1e9)
    for chunk in range(0, len(targets), 512):
        t = targets[chunk:chunk + 512].astype(float)
        d = np.hypot(points[:, None, 0] - t[None, :, 0], points[:, None, 1] - t[None, :, 1])
        best = np.minimum(best, d.min(axis=1))
    return best


RIPPLES = [(3, 4, 0), (19, 9, 3), (10, 15, 5), (25, 21, 1), (4, 26, 6), (15, 29, 2), (27, 2, 4)]


def sparkles():
    """A few spots in each 32x32 block that twinkle, each in its own pair of frames."""
    return [(8, 8, 0), (23, 14, 3), (13, 23, 5), (29, 28, 6)]


def draw_tile(mask: int, phase_x: int, phase_y: int, frame: int, shape):
    wet, shore, above = shape
    t = 2 * math.pi * frame / FRAMES
    k = 2 * math.pi / PERIOD
    img = np.zeros((TILE, TILE, 4), np.uint8)
    for j in range(TILE):
        for i in range(TILE):
            if not wet[j, i]:
                continue
            x = phase_x * TILE + i
            y = phase_y * TILE + j
            s = shore[j, i]
            # Deeper toward the middle, with a soft dither between the bands.
            checker = (x + y) % 2 == 0
            color = BASE
            if s > 7.5 or (s > 6.5 and checker):
                color = DEEP
            # Slow swells that darken the deep water a little and drift by.
            swell = math.sin(k * (x + 2 * y) - t) + 0.6 * math.sin(k * (3 * x - y) + 2 * t)
            if s > 6.5 and swell < -1.1 and checker:
                color = DEEPEST
            # The shore: a foam line that laps in and out, then shallow water.
            lap = 1.7 + 0.55 * math.sin(t + k * 2 * (x + y))
            if s < lap:
                color = FOAM
            elif s < lap + 1.0:
                color = FOAM_SOFT
            elif s < 4.0 or (s < 5.0 and checker):
                color = SHALLOW
            # A darker line under the bank where land is just to the north.
            if above[j, i] <= 3 and s >= lap + 1.0:
                color = SHALLOW_DARK
            img[j, i] = (*color, 255)
    # Little ripple marks that sway from side to side and come and go.
    for rx, ry, f in RIPPLES:
        if (frame - f) % FRAMES >= 6:
            continue                # each mark rests for 2 of the 8 frames
        sway = round(1.2 * math.sin(t + f))
        for dx, dy in ((0, 0), (1, 0), (2, 0), (-1, 1), (3, 1)):
            gx = (rx + sway + dx) % PERIOD - phase_x * TILE
            gy = (ry + dy) % PERIOD - phase_y * TILE
            if 0 <= gx < TILE and 0 <= gy < TILE and wet[gy, gx] and shore[gy, gx] > 2.6:
                img[gy, gx] = (*(FOAM_SOFT if shore[gy, gx] < 5 else GLINT), 255)
    # Sparkles out in open water.
    for sx, sy, f in sparkles():
        if frame not in (f, (f + 1) % FRAMES):
            continue
        for dx, dy, c in ((0, 0, SPARKLE), (1, 0, GLINT), (-1, 0, GLINT), (0, 1, GLINT), (0, -1, GLINT)):
            if frame != f and (dx or dy):
                continue            # the second frame is just the dot, fading out
            gx, gy = sx + dx - phase_x * TILE, sy + dy - phase_y * TILE
            if 0 <= gx < TILE and 0 <= gy < TILE and wet[gy, gx] and shore[gy, gx] > 4.5:
                img[gy, gx] = (*c, 255)
    return img


def main():
    rows = 4 * len(MASKS)
    sheet = np.zeros((rows * TILE, FRAMES * TILE, 4), np.uint8)
    for phase in range(4):
        px, py = phase % 2, phase // 2
        for index, mask in enumerate(MASKS):
            shape = water_shape(mask, px, py)
            row = phase * len(MASKS) + index
            for frame in range(FRAMES):
                sheet[row * TILE:(row + 1) * TILE, frame * TILE:(frame + 1) * TILE] = draw_tile(mask, px, py, frame, shape)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT)
    print(f"wrote {OUT.relative_to(ROOT)}: {len(MASKS)} shapes x 4 phases, {FRAMES} frames")


if __name__ == "__main__":
    main()
