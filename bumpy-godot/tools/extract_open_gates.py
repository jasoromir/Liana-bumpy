#!/usr/bin/env python3
"""Extract the OPEN-gate sprites from gates_open.png into assets/sprites/env/.

Source has a BLACK background and white text labels. We flood-fill the
background inward from the borders through {near-black | white-text}, stopping at
each gate's dark-but-not-black outline, so the metallic interiors survive.

One vertical + one horizontal open sprite (they serve both directions each):
  gate_v_open  -> used for WALL_GATE_LR and WALL_GATE_RL (open frame)
  gate_h_open  -> used for GATE_UP and GATE_DOWN (open frame)

Run:  python3 tools/extract_open_gates.py
"""
import os
from collections import deque

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "gates_open.png"))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "sprites", "env"))

# (name, x0, y0, x1, y1) — the FULL open gate is BOTH end-caps with the gap
# between them (the ball passes through the gap). The source shows the two caps
# as separate blobs, so each bbox spans both. One vertical + one horizontal
# (each serves both directions).
SPRITES = [
    ("gate_v_open", 182, 115, 283, 568),   # top + bottom caps, gap in the middle
    ("gate_h_open", 372, 287, 824, 388),   # left + right caps, gap in the middle
]
MARGIN = 4


def flood_clean(crop):
    h, w, _ = crop.shape
    rgb = crop[:, :, :3].astype(int)
    mx = rgb.max(2)
    mn = rgb.min(2)
    sat = mx - mn
    dark = mx < 45
    white_text = (rgb > 175).all(2) & (sat < 30)
    bg = dark | white_text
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
    a = np.array(Image.open(SRC).convert("RGBA"))
    H, W, _ = a.shape
    for name, x0, y0, x1, y1 in SPRITES:
        crop = flood_clean(a[y0 - MARGIN:y1 + MARGIN, x0 - MARGIN:x1 + MARGIN].copy())
        op = crop[:, :, 3] > 0
        ys, xs = np.where(op)
        crop = crop[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        Image.fromarray(crop).save(os.path.join(OUT, name + ".png"))
        print(f"  {name:14s} {crop.shape[1]}x{crop.shape[0]}")


if __name__ == "__main__":
    main()
