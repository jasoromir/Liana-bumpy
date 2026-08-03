#!/usr/bin/env python3
"""Extract the tile sprites from tiles_sprites.png into assets/sprites/env/.

The sheet groups labeled sprites over grey backing panels on a (transparent)
white page. Naive keying would punch holes in the light interiors (ice cracks,
silver spike metal, gate posts). Instead we FLOOD-FILL the background inward from
each crop's borders through {transparent | white | panel-grey}, stopping at the
sprite's dark outline — so enclosed light pixels survive. Same idea as the bee
wing fix.

Two mechanics have TWO states each, extracted as separate frames so they can
animate on bounce:
  bumper_relaxed / bumper_extended     (double-bounce tile)
  spring_normal  / spring_extended     (single-bounce / slide tile)

Run:  python3 tools/extract_tiles.py
"""
import os
from collections import deque

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "tiles_sprites.png"))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "sprites", "env"))

# (filename, x0, y0, x1, y1) bounding boxes in the source sheet.
SPRITES = [
    ("red_bar",         44, 69, 405, 142),   # normal red tile
    ("ice_bar",         44, 162, 412, 240),  # ice (glide)
    ("shrink_1",        129, 341, 457, 378),  # shrinking, largest
    ("shrink_2",        131, 384, 372, 414),  # shrinking, medium
    ("shrink_3",        131, 421, 280, 453),  # shrinking, smallest
    ("brick",           437, 152, 780, 230),  # brick (physics TBD)
    ("slide_l",         508, 322, 637, 415),  # slope -> bounce left
    ("slide_r",         655, 323, 786, 413),  # slope -> bounce right
    ("gate_lr",         920, 133, 1015, 502),  # vertical gate, cross L->R
    ("gate_rl",         1109, 135, 1203, 503),  # vertical gate, cross R->L
    ("gate_down_up",    1308, 171, 1677, 266),  # horizontal gate, arrow up
    ("gate_up_down",    1306, 390, 1675, 484),  # horizontal gate, arrow down
    ("spikes_updown",   1844, 362, 2018, 456),  # horizontal, spikes both sides
    ("spikes_down",     2035, 397, 2210, 456),  # horizontal, spikes down only
    ("spikes_up",       2238, 374, 2412, 433),  # horizontal, spikes up only
    ("spikes_vertical", 2456, 333, 2551, 507),  # vertical bar, spikes both sides
    ("bumper_relaxed",  2610, 331, 2801, 435),  # double-bounce: default pose
    ("bumper_extended", 2809, 320, 3030, 413),  # double-bounce: fired pose
    ("spring_normal",   3189, 377, 3410, 426),  # single-bounce: rest pose
    ("spring_extended", 3465, 356, 3717, 440),  # single-bounce: fired pose
]
MARGIN = 4


def flood_clean(crop):
    """Clear background reachable from the crop border.
    Background = transparent OR pure white OR panel-grey (~207, low saturation)."""
    h, w, _ = crop.shape
    rgb = crop[:, :, :3].astype(int)
    al = crop[:, :, 3]
    mx = rgb.max(2)
    mn = rgb.min(2)
    sat = mx - mn
    white = (rgb > 248).all(2)
    grey = (sat < 14) & (mx > 150) & (mx < 238)
    bg = (al == 0) | white | grey
    vis = np.zeros((h, w), bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and bg[ny, nx]:
                vis[ny, nx] = True
                dq.append((ny, nx))
    out = crop.copy()
    out[vis, 3] = 0
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    a = np.array(Image.open(SRC).convert("RGBA"))
    H, W, _ = a.shape
    for name, x0, y0, x1, y1 in SPRITES:
        X0 = max(0, x0 - MARGIN)
        Y0 = max(0, y0 - MARGIN)
        X1 = min(W, x1 + MARGIN)
        Y1 = min(H, y1 + MARGIN)
        crop = flood_clean(a[Y0:Y1, X0:X1].copy())
        op = crop[:, :, 3] > 0
        if op.any():
            ys, xs = np.where(op)
            crop = crop[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        Image.fromarray(crop).save(os.path.join(OUT, name + ".png"))
        print(f"  {name:18s} {crop.shape[1]}x{crop.shape[0]}")


if __name__ == "__main__":
    main()
