#!/usr/bin/env python3
"""Chiptune-style audio generator for Bumpy.

Renders all SFX + music loops to bumpy-godot/assets/audio/*.wav using only
numpy + the std-lib `wave` module (no ffmpeg needed — Godot imports WAV natively).

Design goals:
- 8-bit / arcade palette: square, triangle, pulse, and noise voices.
- Every sound is defined by a small function so we can tweak ONE in isolation
  and re-run:  `python3 tools/synth.py woof`   (or no arg = render everything).

Run from anywhere; paths are resolved relative to this file.
"""
import math
import os
import struct
import sys
import wave

import numpy as np

try:
    from scipy.signal import butter, lfilter, sosfilt
    _HAS_SCIPY = True
except ImportError:
    _HAS_SCIPY = False

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "audio"))

# ----------------------------------------------------------------------------
# Core waveform + envelope helpers
# ----------------------------------------------------------------------------

def t_axis(dur):
    return np.linspace(0, dur, int(SR * dur), endpoint=False)

def _phase(freq, t):
    # supports scalar or array freq (for glides/vibrato)
    if np.isscalar(freq):
        return 2 * np.pi * freq * t
    inst = np.cumsum(freq) / SR
    return 2 * np.pi * inst

def square(freq, t, duty=0.5):
    ph = _phase(freq, t) / (2 * np.pi)
    return np.where((ph % 1.0) < duty, 1.0, -1.0)

def triangle(freq, t):
    ph = _phase(freq, t) / (2 * np.pi)
    return 2.0 * np.abs(2.0 * (ph % 1.0) - 1.0) - 1.0

def sine(freq, t):
    return np.sin(_phase(freq, t))

def saw(freq, t):
    ph = _phase(freq, t) / (2 * np.pi)
    return 2.0 * (ph % 1.0) - 1.0

def noise(t):
    # deterministic-ish noise (seeded per call site by length is fine)
    return np.random.uniform(-1.0, 1.0, size=len(t))

def adsr(t, a=0.005, d=0.03, s=0.7, r=0.05, sustain_frac=None):
    """Simple ADSR envelope shaped to the length of t."""
    n = len(t)
    dur = t[-1] if n else 0
    env = np.ones(n)
    ai = int(a * SR)
    di = int(d * SR)
    ri = int(r * SR)
    ai = min(ai, n)
    if ai > 0:
        env[:ai] = np.linspace(0, 1, ai)
    if di > 0 and ai + di <= n:
        env[ai:ai + di] = np.linspace(1, s, di)
        env[ai + di:] = s
    if ri > 0 and ri < n:
        env[-ri:] *= np.linspace(1, 0, ri)
    return env

def perc_env(t, attack=0.002, decay=0.12, curve=3.0):
    """Percussive pluck: fast attack, exponential-ish decay."""
    n = len(t)
    env = np.ones(n)
    ai = min(int(attack * SR), n)
    if ai > 0:
        env[:ai] = np.linspace(0, 1, ai)
    tail = np.linspace(0, 1, max(1, n - ai))
    env[ai:] = (1 - tail) ** curve
    return env

def bitcrush(sig, bits=8):
    levels = 2 ** bits
    return np.round(sig * (levels / 2)) / (levels / 2)

def normalize(sig, peak=0.9):
    m = np.max(np.abs(sig)) or 1.0
    return sig / m * peak

def soft_clip(sig):
    return np.tanh(sig)

def write_wav(name, sig, peak=0.9):
    sig = normalize(sig, peak)
    data = (sig * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(f"  wrote {name}.wav  ({len(sig)/SR:.2f}s)")

# musical note -> frequency
_A4 = 440.0
_NOTES = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4,
          "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}

def note(n):
    """'A4', 'C#5' -> Hz."""
    name = n[:-1]
    octave = int(n[-1])
    semis = _NOTES[name] + (octave - 4) * 12
    return _A4 * (2 ** (semis / 12.0))

def seq(notes, dur, wave_fn=square, gap=0.0, duty=0.5, vol=1.0,
        env_fn=None):
    """Render a monophonic melody. notes: list of note-name or None (rest)."""
    parts = []
    for nm in notes:
        tt = t_axis(dur)
        if nm is None:
            parts.append(np.zeros(len(tt)))
            continue
        f = note(nm)
        if wave_fn is square:
            s = wave_fn(f, tt, duty)
        else:
            s = wave_fn(f, tt)
        e = env_fn(tt) if env_fn else adsr(tt, a=0.005, d=0.02,
                                           s=0.8, r=min(0.04, dur * 0.4))
        parts.append(s * e * vol)
        if gap > 0:
            parts.append(np.zeros(int(SR * gap)))
    return np.concatenate(parts)

def mix(*sigs):
    n = max(len(s) for s in sigs)
    out = np.zeros(n)
    for s in sigs:
        out[:len(s)] += s
    return out

def layer_at(base, sig, start_s):
    """Overlay sig onto base starting at start_s seconds (extends base)."""
    start = int(start_s * SR)
    end = start + len(sig)
    if end > len(base):
        base = np.concatenate([base, np.zeros(end - len(base))])
    base[start:end] += sig
    return base

# ============================================================================
# SOUND EFFECTS
# ============================================================================

def _formant_filter(sig, formants):
    """Pass sig through parallel resonant band-passes = a vocal-tract 'vowel'.
    formants: list of (center_hz, bandwidth_hz, gain). Needs scipy."""
    out = np.zeros_like(sig)
    ny = SR / 2.0
    for fc, bw, gain in formants:
        lo = max(20.0, fc - bw / 2) / ny
        hi = min(ny - 20.0, fc + bw / 2) / ny
        sos = butter(2, [lo, hi], btype="band", output="sos")
        out += gain * sosfilt(sos, sig)
    return out

def _glottal_source(contour, rough=0.0):
    """Buzzy voiced source (glottal pulse train) at the given pitch contour.
    A saw-ish pulse is harmonically rich -> good input for formant shaping.
    `rough` adds jitter/growl for a throatier bark."""
    tt = t_axis(len(contour) / SR)
    if rough > 0:
        jitter = rough * (np.random.uniform(-1, 1, len(contour)))
        # smooth the jitter a touch so it's a growl, not hiss
        k = max(1, int(SR * 0.002))
        jitter = np.convolve(jitter, np.ones(k) / k, mode="same")
        contour = contour * (1.0 + jitter)
    ph = np.cumsum(contour) / SR
    frac = ph % 1.0
    # asymmetric glottal-ish pulse: quick rise, slower fall
    pulse = np.where(frac < 0.35, frac / 0.35, (1.0 - frac) / 0.65)
    return 2.0 * pulse - 1.0

def s_woof():
    """A real-sounding dog bark for collecting a dog-face 'coin'.

    Source-filter (vocal-tract) synthesis, NOT chiptune:
      glottal pulse source  ->  moving formant filters (vowel 'wo'->'uff')
      + a noisy plosive onset ('b') + breathy release ('f')
    A friendly medium/small dog: one clear 'woof' with a rising-then-falling
    pitch. No bitcrush (that's what made it sound 4-bit)."""
    if not _HAS_SCIPY:
        # Fallback: still better than the old chiptune version, no filtering.
        tt = t_axis(0.28)
        contour = 300 + 180 * np.sin(np.linspace(0, math.pi, len(tt)))
        body = _glottal_source(contour, rough=0.04)
        env = perc_env(tt, 0.006, 0.28, 1.8)
        return soft_clip(body * env * 1.2)

    dur = 0.34
    tt = t_axis(dur)
    n = len(tt)

    # --- pitch contour: rise fast into the bark, then fall away (the 'woof') ---
    # ~230->330->200 Hz reads as a friendly medium dog (not a tiny yappy pup).
    x = np.linspace(0, 1, n)
    base = 230.0
    contour = base + 100 * np.sin(np.pi * np.clip(x / 0.5, 0, 1)) \
        - 90 * np.clip((x - 0.4) / 0.6, 0, 1)

    # --- voiced source with a little growl ---
    src = _glottal_source(contour, rough=0.05)
    # pre-emphasis (first difference) tilts the spectrum brighter so the upper
    # formants have energy to shape -> a crisp bark, not a boomy 'woo'.
    src = np.concatenate([[0.0], np.diff(src)]) * 0.7 + src * 0.3

    # --- formants sweep from a rounded 'wo' to a brighter 'uff' then close ---
    # (center Hz, bandwidth, gain) for two key vowel targets we crossfade between.
    wo = [(500, 110, 1.0), (900, 130, 0.9), (2400, 200, 0.5)]
    uff = [(450, 110, 1.0), (1200, 150, 1.0), (2700, 220, 0.55)]
    voiced_wo = _formant_filter(src, wo)
    voiced_uff = _formant_filter(src, uff)
    # crossfade wo -> uff over the first ~45% then hold
    xf = np.clip(x / 0.45, 0, 1)
    voiced = voiced_wo * (1 - xf) + voiced_uff * xf

    # --- onset plosive 'b': a short filtered noise burst + pitch snap ---
    onset = np.zeros(n)
    ob = int(0.02 * SR)
    burst = noise(tt[:ob]) * np.exp(-np.linspace(0, 1, ob) * 6)
    sos = butter(2, [200 / (SR / 2), 1800 / (SR / 2)], btype="band", output="sos")
    onset[:ob] = sosfilt(sos, burst) * 0.6

    # --- breathy release 'f' at the tail: high-passed noise fading in then out ---
    release = np.zeros(n)
    rs = int(0.60 * n)
    rn = noise(tt[rs:])
    sos_hp = butter(2, 2500 / (SR / 2), btype="high", output="sos")
    rn = sosfilt(sos_hp, rn)
    rel_env = np.sin(np.linspace(0, np.pi, len(rn))) ** 2
    release[rs:] = rn * rel_env * 0.10

    # --- overall amplitude envelope: punchy attack, natural decay ---
    # A real bark is loudest at the onset and fades; keep the peak up front.
    amp = perc_env(tt, attack=0.006, decay=dur, curve=2.3)
    # tiny swell right after the attack so it reads as 'w-OOF', then let it fall
    amp *= (0.85 + 0.25 * np.sin(np.pi * np.clip(x / 0.22, 0, 1)))

    sig = (voiced * amp) + onset + release
    # gentle body resonance / warmth, then soft-clip for a little bite. NO bitcrush.
    sos_body = butter(2, [180 / (SR / 2), 4000 / (SR / 2)], btype="band", output="sos")
    sig = sosfilt(sos_body, sig)
    return soft_clip(sig * 1.3)

def s_bounce():
    """Soft in-place bounce blip (happens constantly — keep it gentle/short)."""
    tt = t_axis(0.07)
    f = np.linspace(420, 300, len(tt))
    sig = triangle(f, tt) * perc_env(tt, attack=0.002, decay=0.07, curve=3)
    return bitcrush(sig * 0.5, 8)

def s_hop():
    """Sideways hop — a quick rising 'bip'."""
    tt = t_axis(0.09)
    f = np.linspace(360, 560, len(tt))
    sig = square(f, tt, 0.5) * perc_env(tt, 0.002, 0.09, 3)
    return bitcrush(sig * 0.5, 8)

def s_jump():
    """Launch upward — a bright ascending zip."""
    tt = t_axis(0.16)
    f = np.linspace(300, 900, len(tt))
    sig = square(f, tt, 0.35) * perc_env(tt, 0.003, 0.16, 2)
    sig += 0.3 * triangle(f * 0.5, tt) * perc_env(tt, 0.003, 0.16, 2)
    return bitcrush(sig * 0.6, 8)

def s_bump():
    """Blocked by a wall — a dull low thud."""
    tt = t_axis(0.10)
    f = np.linspace(180, 90, len(tt))
    sig = square(f, tt, 0.5) * perc_env(tt, 0.002, 0.1, 2.5)
    sig += 0.4 * noise(tt) * np.exp(-tt * 40)
    return bitcrush(sig * 0.6, 7)

def s_brick():
    """Brick breaks — noisy crunchy burst with a pitch drop."""
    tt = t_axis(0.16)
    n = noise(tt) * np.exp(-tt * 22)
    f = np.linspace(240, 70, len(tt))
    tone = square(f, tt, 0.5) * np.exp(-tt * 18)
    sig = 0.8 * n + 0.6 * tone
    return bitcrush(soft_clip(sig * 1.1), 6)

def s_gate():
    """Gate toggles open/closed — a short two-tone 'clack-ding'."""
    tt = t_axis(0.06)
    a = square(note("E5"), tt, 0.5) * perc_env(tt, 0.002, 0.06, 3)
    b = square(note("B5"), tt, 0.5) * perc_env(tt, 0.002, 0.06, 3)
    return bitcrush(np.concatenate([a, b]) * 0.5, 8)

def s_trampoline():
    """Trampoline auto-launch — a springy 'boing' (vibrato + big up-bend)."""
    tt = t_axis(0.24)
    base = np.linspace(220, 780, len(tt))
    vib = 60 * np.sin(2 * np.pi * 18 * tt) * np.linspace(1, 0.2, len(tt))
    f = base + vib
    sig = triangle(f, tt) * perc_env(tt, 0.003, 0.24, 1.8)
    sig += 0.3 * square(f * 2, tt, 0.5) * perc_env(tt, 0.003, 0.24, 2)
    return bitcrush(sig * 0.6, 8)

def s_ice():
    """Ice glide — a short airy 'shhk' skid."""
    tt = t_axis(0.15)
    n = noise(tt)
    # crude high-pass by differencing -> hiss
    n = np.diff(n, prepend=n[0])
    env = perc_env(tt, 0.01, 0.15, 1.5)
    tone = 0.15 * sine(np.linspace(900, 1400, len(tt)), tt)
    return bitcrush((n * 0.5 + tone) * env, 8)

def s_honey():
    """Landing in honey — a comical descending 'sproing/squelch'."""
    tt = t_axis(0.30)
    f = np.linspace(500, 120, len(tt))
    sig = saw(f, tt) * perc_env(tt, 0.005, 0.3, 1.6)
    wobble = 1 + 0.3 * np.sin(2 * np.pi * 9 * tt)
    sig *= wobble
    return bitcrush(soft_clip(sig * 0.8), 7)

def s_death():
    """Bumpy dies — classic descending 'wah-wah-wah' + a low buzz."""
    notes = ["G4", "E4", "C4", "G3"]
    m = seq(notes, 0.12, wave_fn=square, duty=0.5, vol=0.7,
            env_fn=lambda t: perc_env(t, 0.003, 0.12, 2))
    tail = t_axis(0.25)
    buzz = square(np.linspace(140, 70, len(tail)), tail, 0.5) \
        * perc_env(tail, 0.005, 0.25, 2) * 0.6
    return bitcrush(np.concatenate([m, buzz]) * 0.8, 8)

def s_level_clear():
    """Short triumphant jingle when a level is cleared."""
    lead = seq(["C5", "E5", "G5", "C6"], 0.11, wave_fn=square, duty=0.5,
               vol=0.7, env_fn=lambda t: perc_env(t, 0.004, 0.11, 2))
    # final chord ring-out
    tt = t_axis(0.4)
    chord = (square(note("C5"), tt, 0.5) + square(note("E5"), tt, 0.5)
             + square(note("G5"), tt, 0.5)) / 3.0
    chord *= perc_env(tt, 0.005, 0.4, 1.5) * 0.7
    return bitcrush(np.concatenate([lead, chord]) * 0.8, 8)

def s_win_fanfare():
    """Longer victory fanfare for finishing the whole game."""
    lead = seq(["C5", "C5", "C5", "C5", "E5", "D5", "E5", "G5",
                None, "G5", "C6"],
               0.14, wave_fn=square, duty=0.5, vol=0.6,
               env_fn=lambda t: perc_env(t, 0.004, 0.14, 2))
    tt = t_axis(0.7)
    chord = (triangle(note("C5"), tt) + triangle(note("E5"), tt)
             + triangle(note("G5"), tt) + triangle(note("C6"), tt)) / 4.0
    chord *= perc_env(tt, 0.005, 0.7, 1.2) * 0.7
    return bitcrush(np.concatenate([lead, chord]) * 0.8, 8)

def s_select():
    """Menu select / start blip."""
    a = seq(["C5", "G5"], 0.07, wave_fn=square, duty=0.5, vol=0.6,
            env_fn=lambda t: perc_env(t, 0.003, 0.07, 2.5))
    return bitcrush(a, 8)

# ============================================================================
# MUSIC — looping title theme
# ============================================================================

def m_title():
    """Upbeat, bouncy title loop (~8s). Lead square + triangle bass + noise hat.
    Bright major key to match a cheerful bee/dog arcade vibe."""
    bpm = 132
    beat = 60.0 / bpm
    step = beat / 2.0  # eighth notes

    lead_notes = [
        "C5", "E5", "G5", "E5", "C5", "E5", "G5", "A5",
        "G5", "E5", "C5", "E5", "D5", "G4", "B4", "D5",
        "F5", "A5", "C6", "A5", "F5", "A5", "G5", "E5",
        "C5", "E5", "G5", "F5", "E5", "D5", "C5", "G4",
    ]
    bass_notes = [
        "C3", "C3", "G2", "G2", "A2", "A2", "E2", "E2",
        "F2", "F2", "C3", "C3", "G2", "G2", "G2", "G2",
        "F2", "F2", "A2", "A2", "F2", "F2", "C3", "C3",
        "C3", "C3", "G2", "G2", "C3", "G2", "C3", "C3",
    ]

    def render_voice(notes, wave_fn, duty, vol, env):
        return seq(notes, step, wave_fn=wave_fn, duty=duty, vol=vol,
                   env_fn=env)

    lead = render_voice(lead_notes, square, 0.5, 0.32,
                        lambda t: adsr(t, 0.004, 0.03, 0.6, step * 0.3))
    bass = render_voice(bass_notes, triangle, 0.5, 0.5,
                        lambda t: adsr(t, 0.004, 0.05, 0.8, step * 0.2))

    # noise hi-hat on the off-beats
    n = len(lead)
    hats = np.zeros(n)
    hat_len = int(SR * 0.04)
    stepn = int(SR * step)
    for i in range(len(lead_notes)):
        if i % 2 == 1:
            start = i * stepn
            tt = t_axis(0.04)
            h = noise(tt) * np.exp(-tt * 80) * 0.12
            end = min(start + hat_len, n)
            hats[start:end] += h[:end - start]

    m = mix(lead, bass, hats)
    return bitcrush(soft_clip(m * 1.1), 8)

# ============================================================================

# NOTE: "woof" is intentionally NOT in the default registry. The dog-bark
# pickup sound is a REAL recorded bark (CC0, from Wikimedia Commons —
# "Bark (avk).wav", public domain) processed by tools/import_woof.py, because
# synthesized barks sounded artificial. Re-render only if you deliberately want
# the synth version:  python3 tools/synth.py woof_synth
REGISTRY = {
    "woof_synth": s_woof,
    "bounce": s_bounce,
    "hop": s_hop,
    "jump": s_jump,
    "bump": s_bump,
    "brick": s_brick,
    "gate": s_gate,
    "trampoline": s_trampoline,
    "ice": s_ice,
    "honey": s_honey,
    "death": s_death,
    "level_clear": s_level_clear,
    "win_fanfare": s_win_fanfare,
    "select": s_select,
    "music_title": m_title,
}

def main():
    os.makedirs(OUT, exist_ok=True)
    np.random.seed(1234)  # reproducible noise
    which = sys.argv[1:] if len(sys.argv) > 1 else list(REGISTRY.keys())
    print(f"Rendering {len(which)} sound(s) to {OUT}")
    for name in which:
        if name not in REGISTRY:
            print(f"  ?? unknown '{name}' (known: {', '.join(REGISTRY)})")
            continue
        write_wav(name, REGISTRY[name]())

if __name__ == "__main__":
    main()
