#!/usr/bin/env python3
"""Re-extract the 6 bee frames from bees.png with wings preserved.

The naive background removal color-keyed out light grey/white, which also
erased the whitish wings (they're the same grey as the checkerboard). Instead
we FLOOD-FILL the background inward from each frame's borders, stopping at the
dark outlines. The wings are light too, but they're fully enclosed by dark
outlines, so the fill can't reach inside them -> wings are preserved.

Run:  python3 tools/extract_bees.py
Source: <repo>/bees.png   Output: <repo>/bumpy-godot/assets/sprites/bee/f{0..5}.png
"""
import os
from collections import deque

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
# Original source bees.png (raw sheet on baked checkerboard). If it's missing,
# fall back to the already-flood-processed full sheet (background removed, wings
# intact) that was saved during the first extraction.
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "bees.png"))
SRC_FALLBACK = "/tmp/bees_flood.png"
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "sprites", "bee"))

# x-ranges of the 6 bees in the source sheet (incl. the framed reference bee).
SEGMENTS = [(51, 359), (480, 730), (870, 1133),
            (1292, 1540), (1701, 2034), (2154, 2451)]
MARGIN = 6


def flood_bg(crop_rgb):
    """Mark background = light pixels reachable from the crop border."""
    h, w, _ = crop_rgb.shape
    br = crop_rgb.max(2)
    sa = br - crop_rgb.min(2)
    bg = (br > 150) & (sa < 40)          # light + low-saturation (grey/white)
    vis = np.zeros((h, w), bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bg[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1),
                       (1, 1), (1, -1), (-1, 1), (-1, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and bg[ny, nx]:
                vis[ny, nx] = True
                dq.append((ny, nx))
    return vis


def main():
    os.makedirs(OUT, exist_ok=True)
    im = Image.open(SRC).convert("RGBA")
    a = np.array(im)
    H, W, _ = a.shape
    rgb = a[:, :, :3].astype(int)
    bright = rgb.max(2)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    # "content" = bee interior markers (excludes grey wings, checker, frame),
    # used only to find each bee's tight bounding box before flood-fill.
    yellow = (r > 150) & (g > 110) & (b < 110)
    red = (r > 110) & (g < 90) & (b < 90)
    darkline = bright < 95
    content = yellow | red | darkline

    for i, (xs, xe) in enumerate(SEGMENTS):
        sc = content[:, xs:xe + 1]
        ys, xsx = np.where(sc)
        y0, y1 = ys.min(), ys.max()
        x0, x1 = xsx.min(), xsx.max()
        X0 = max(0, xs + x0 - MARGIN)
        X1 = min(W - 1, xs + x1 + MARGIN)
        Y0 = max(0, y0 - MARGIN)
        Y1 = min(H - 1, y1 + MARGIN)
        crop = a[Y0:Y1 + 1, X0:X1 + 1].copy()
        vis = flood_bg(crop[:, :, :3].astype(int))
        crop[vis, 3] = 0
        # tight re-crop to remaining opaque content
        op = crop[:, :, 3] > 0
        yy, xx = np.where(op)
        crop = crop[yy.min():yy.max() + 1, xx.min():xx.max() + 1]
        Image.fromarray(crop).save(os.path.join(OUT, f"f{i}.png"))
        print(f"  wrote f{i}.png  {crop.shape[1]}x{crop.shape[0]}")


if __name__ == "__main__":
    main()
