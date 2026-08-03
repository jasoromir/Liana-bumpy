#!/usr/bin/env python3
"""Patch interior alpha 'holes' in the dog-face collectible sprites.

When the dogs were extracted, some interior colors (dark eyes/nose, dark fur on
the shepherd, pug wrinkles) happened to match the alpha-key color and were
erased, so those pixels render as see-through holes over the game background.

Fix: find TRANSPARENT pixels that are fully enclosed by the sprite (i.e. NOT
connected to the outer border background), and fill each with the color of the
nearest opaque pixel. The genuine outer silhouette is left untouched.

Run:  python3 tools/fix_dog_holes.py            # fix all dogs in place
      python3 tools/fix_dog_holes.py pug shepherd
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DOGS = os.path.normpath(os.path.join(HERE, "..", "assets", "sprites", "dogs"))
ALPHA_THRESH = 128


def outer_background(alpha):
    """Mask of transparent pixels reachable from the image border."""
    h, w = alpha.shape
    transp = alpha < ALPHA_THRESH
    vis = np.zeros((h, w), bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if transp[y, x] and not vis[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if transp[y, x] and not vis[y, x]:
                vis[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not vis[ny, nx] and transp[ny, nx]:
                vis[ny, nx] = True
                dq.append((ny, nx))
    return vis


def fill_holes(img):
    a = np.array(img.convert("RGBA"))
    h, w, _ = a.shape
    alpha = a[:, :, 3]
    outer = outer_background(alpha)
    holes = (alpha < ALPHA_THRESH) & ~outer   # enclosed transparent = holes
    if holes.sum() == 0:
        return a, 0

    # Multi-source BFS from all opaque pixels outward: each hole pixel takes the
    # color of the nearest opaque pixel (Manhattan-nearest, ties by BFS order).
    opaque = alpha >= ALPHA_THRESH
    src_y, src_x = np.where(opaque)
    nearest = np.full((h, w, 2), -1, dtype=int)
    nearest[opaque, 0] = src_y
    nearest[opaque, 1] = src_x
    dq = deque(zip(src_y.tolist(), src_x.tolist()))
    while dq:
        y, x = dq.popleft()
        sy, sx = nearest[y, x]
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and holes[ny, nx] and nearest[ny, nx, 0] < 0:
                nearest[ny, nx] = (sy, sx)
                dq.append((ny, nx))

    out = a.copy()
    hy, hx = np.where(holes)
    for y, x in zip(hy.tolist(), hx.tolist()):
        sy, sx = nearest[y, x]
        if sy >= 0:
            out[y, x, :3] = a[sy, sx, :3]
            out[y, x, 3] = 255
    return out, int(holes.sum())


def main():
    which = sys.argv[1:]
    files = sorted(f for f in os.listdir(DOGS) if f.endswith(".png"))
    if which:
        files = [f for f in files if f.rsplit(".", 1)[0] in which]
    for f in files:
        path = os.path.join(DOGS, f)
        out, n = fill_holes(Image.open(path))
        if n:
            Image.fromarray(out).save(path)
            print(f"  {f:16s} filled {n} hole px")
        else:
            print(f"  {f:16s} no holes")


if __name__ == "__main__":
    main()
