#!/usr/bin/env python3
"""Extract the 5 spinning-galaxy teleport frames from teleport.png.

Source: 5 framed panels on a dark grey background. The galaxy glows on near-black
space, so instead of a hard key we use BRIGHTNESS-AS-ALPHA: dark space fades to
transparent, bright/colorful stars stay opaque -> soft glowy edges that suit a
space portal. Output: assets/sprites/env/teleport_0..4.png

Run:  python3 tools/extract_teleport.py
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "teleport.png"))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "sprites", "env"))

# interior x-ranges of each panel (inside the grey borders)
FRAMES_X = [(6, 203), (214, 407), (418, 611), (622, 815), (826, 1014)]
YTOP, YBOT = 6, None  # YBOT filled from image height


def extract(a, x0, x1, ybot):
    sub = a[YTOP:ybot, x0:x1].copy()
    s = sub[:, :, :3].astype(float)
    mx = s.max(2)
    sat = mx - s.min(2)
    # The dark-grey panel bg measures ~brightness 50 / saturation <10, so a low
    # brightness floor left a faint grey SQUARE around the galaxy. Fix: ramp
    # brightness from 58 (above bg) and OR in a saturation ramp, then hard-kill
    # anything that's clearly grey bg (low brightness AND low saturation).
    a_bright = np.clip((mx - 58) / 42.0, 0, 1)
    a_sat = np.clip((sat - 15) / 40.0, 0, 1)
    alpha = np.maximum(a_bright, a_sat)
    alpha[(mx < 58) & (sat < 15)] = 0.0
    out = sub.copy()
    out[:, :, 3] = (alpha * 255).astype(np.uint8)
    op = out[:, :, 3] > 8
    ys, xs = np.where(op)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def main():
    a = np.array(Image.open(SRC).convert("RGBA"))
    ybot = a.shape[0] - 6
    for i, (x0, x1) in enumerate(FRAMES_X):
        crop = extract(a, x0, x1, ybot)
        Image.fromarray(crop).save(os.path.join(OUT, f"teleport_{i}.png"))
        print(f"  teleport_{i}.png  {crop.shape[1]}x{crop.shape[0]}")


if __name__ == "__main__":
    main()
