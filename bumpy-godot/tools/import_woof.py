#!/usr/bin/env python3
"""Produce the dog-bark pickup sound from the user-provided recording.

Synthesized barks sounded artificial, and an earlier CC0 file turned out to be
human speech ("back"/"beh"). The user supplied their own real bark at the repo
root: woof.mp3. This script converts it to game-ready woof.wav (mono, 44.1kHz to
match the other SFX, edges faded to avoid clicks, normalized).

Run:  python3 tools/import_woof.py
"""
import os
import wave

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "woof.mp3"))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "audio", "woof.wav"))


def main():
    a, sr = sf.read(SRC)
    if a.ndim > 1:
        a = a.mean(1)               # stereo -> mono
    a = a.astype(float)

    # trim leading/trailing silence
    peak = np.abs(a).max()
    idx = np.where(np.abs(a) > 0.02 * peak)[0]
    if len(idx):
        a = a[max(0, idx[0] - int(0.005 * sr)):min(len(a), idx[-1] + int(0.02 * sr))]

    # resample to 44.1kHz to match the other SFX
    if sr != 44100:
        a = resample_poly(a, 44100, sr)
        sr = 44100

    # de-click fades + normalize
    fi, fo = int(0.003 * sr), int(0.01 * sr)
    a[:fi] *= np.linspace(0, 1, fi)
    a[-fo:] *= np.linspace(1, 0, fo)
    a = a / np.max(np.abs(a)) * 0.9

    data = (a * 32767).astype(np.int16)
    with wave.open(OUT, "w") as o:
        o.setnchannels(1)
        o.setsampwidth(2)
        o.setframerate(sr)
        o.writeframes(data.tobytes())
    print(f"wrote {OUT}  ({len(a)/sr:.2f}s @ {sr}Hz mono)")


if __name__ == "__main__":
    main()
