#!/usr/bin/env python3
"""Cake Too Far (009): every original sound, voice, room loop and the music (plan: design/audio.md).

Run from the repo root:  python3 games/009-cake-reach/audio/compose.py [name ...]
Writes audio/<file>.ogg and audio/manifest.json (name, file, kind, bus, loudness, seam). With names, renders only those.
Everything is synthesised here (scripts/audio/synth.py + audio/dsp.py, adapted from 006). Levels are baked per bus
(dsp.level) so the client's volumes stay simple (AudioIds.Volume). `--test` renders the offline gibberish test
sentence to audio/test/ (not uploaded).
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from dsp import (SR, Add, additive, bandpass, bell, buf, circular, fade, glide_tone, glock, hp, level, lp,  # noqa: E402
                 noise, partials, put, put_wrap, resonator, rng, shaped_noise, synth, thump, trim, tvec, wood,
                 VOWELS)


def nf(n: str) -> float:
    return synth.note_freq(n)


def env_peak(n: int, a: float, d: float) -> np.ndarray:
    t = tvec(n)
    return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) * d)


def slow_noise(n: int, hz: float, seed: int) -> np.ndarray:
    """Smooth random wander in -1..1 (for pitch jitter and wobble)."""
    r = np.random.default_rng(seed)
    k = max(2, int(n / SR * hz) + 2)
    pts = r.uniform(-1, 1, k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def rev(x: np.ndarray, amt: float = 0.15, size: float = 0.6) -> np.ndarray:
    """Small cottage room: pad the tail, reverb it."""
    return synth.reverb(np.concatenate([x, np.zeros(int(0.6 * SR))]), amt, size)


# ================================================================ Mortimer's voice (a big, nasal, wobbly walrus)
VT = dict(VOWELS)
WAL_FS = 0.8          # formant scale: a big walrus throat
WAL_F0 = 96.0         # his speaking pitch (Hz)


def vsource(f: np.ndarray, n: int, breath: float = 0.03, press: float = 1.0, fry: float = 0.0) -> np.ndarray:
    nh = max(4, int(5200 / float(np.max(f))))
    y = additive(f, n, [1 / k ** (1.15 / press) for k in range(1, nh + 1)])
    if fry:  # a subharmonic: gravel in the voice
        y += fry * additive(f / 2, n, [1, 0.4, 0.2])
    return y + breath * noise(n)


def vtract(src: np.ndarray, v: str, fs: float = WAL_FS, nasal: float = 0.3) -> np.ndarray:
    if v == "m":  # closed-mouth hum
        return (resonator(src, 250, 3) * 1.0 + resonator(src, 1050 * fs, 6) * 0.9
                + resonator(src, 2300 * fs, 9) * 0.3)
    F = [x * fs for x in VT[v]]
    y = resonator(src, F[0], 5) + resonator(src, F[1], 8) * 0.85 + resonator(src, F[2], 10) * 0.45
    return y * (1 - nasal) + nasal * resonator(src, 1000 * fs, 4) * 1.2


def wsyl(d: float, v, at=(), on: str | None = None, co: str | None = None, f0: float = WAL_F0, bend: float = -1.5,
         scoop: float = 0.0, wet: float = 0.15, breath: float = 0.03, press: float = 1.0, fry: float = 0.0,
         vib: float = 0.3, vib_hz: float = 5.2, nasal: float = 0.3, seed: int = 1, fs: float = WAL_FS,
         contour=None) -> np.ndarray:
    """One walrus syllable. v: vowel or list of vowels with `at` = switch points (0..1). on/co: onset/coda consonant.
    bend: semitones over the syllable; scoop: semitones below at the attack (b, m, w rise into the vowel)."""
    vs = [v] if isinstance(v, str) else list(v)
    if on in ("n",):
        vs, at = ["m"] + vs, (0.22,) + tuple(a * 0.78 + 0.22 for a in at)
    if on == "w":
        vs, at = ["u"] + vs, (0.3,) + tuple(a * 0.7 + 0.3 for a in at)
    n = int(d * SR)
    t = tvec(n)
    f = f0 * 2 ** ((bend * (t / d) if contour is None else contour(t / d)) / 12)
    if scoop:
        f = f * 2 ** (-scoop * np.exp(-t / 0.03) / 12)
    f = f * 2 ** ((vib * np.sin(2 * np.pi * vib_hz * t + seed) + 0.25 * slow_noise(n, 18, seed)) / 12)
    src = vsource(f, n, breath, press, fry)
    outs = [vtract(src, x, fs, nasal) for x in vs]
    if len(outs) == 1:
        y = outs[0]
    else:
        y = np.zeros(n)
        bounds = [0.0, *at, 1.0]
        xf = 0.035
        for i, o in enumerate(outs):
            lo, hi = bounds[i] * d, bounds[i + 1] * d
            w = np.clip((t - lo) / xf + 0.5, 0, 1) if i > 0 else np.ones(n)
            if i < len(outs) - 1:
                w = w * np.clip((hi - t) / xf + 0.5, 0, 1)
            y += o * w
    # wet, blubbery lips at the start of each syllable
    y *= 1 + wet * np.sin(2 * np.pi * 27 * t) * np.exp(-t * 9)
    att = {"b": 0.005, "p": 0.005, "d": 0.005, "g": 0.006, "m": 0.014, "n": 0.012, "w": 0.016,
           "h": 0.03, "f": 0.03}.get(on or "", 0.012)
    rel = 0.007 if co in ("p", "b", "t") else 0.025
    y *= np.minimum(t / att, 1) * np.clip((d - t) / rel, 0, 1)
    y = y + 1.2 * bandpass(y, 900, 3200)   # presence, so he still talks on a phone speaker
    y /= np.max(np.abs(y)) + 1e-9
    pre = None
    if on == "b":
        k = int(0.012 * SR)
        y[:k] += lp(noise(k), 900) * np.linspace(0.5, 0, k)
    elif on == "p":
        pre = bandpass(noise(int(0.012 * SR)), 500, 3000) * np.linspace(0.45, 0, int(0.012 * SR))
    elif on == "d":
        k = int(0.008 * SR)
        y[:k] += bandpass(noise(k), 1800, 5000) * np.linspace(0.35, 0, k)
    elif on == "g":
        pre = bandpass(noise(int(0.014 * SR)), 900, 2800) * np.linspace(0.4, 0, int(0.014 * SR))
    elif on == "h":
        k = int(0.04 * SR)
        h = vtract(noise(k), vs[0], fs, 0.1)
        pre = h / (np.max(np.abs(h)) + 1e-9) * np.linspace(0.05, 0.3, k)
    elif on == "f":
        k = int(0.045 * SR)
        pre = bandpass(noise(k), 1400, 6500) * np.sin(np.linspace(0, np.pi, k)) * 0.22
    if pre is not None:
        y = np.concatenate([pre, y])
    if co in ("p", "b"):
        k = int(0.018 * SR)
        y = np.concatenate([y, np.zeros(int(0.012 * SR)),
                            lp(noise(k), 1400 if co == "b" else 3000) * np.linspace(0.3, 0, k) ** 2])
    elif co == "f":
        k = int(0.05 * SR)
        y = np.concatenate([y[:-int(0.01 * SR)], bandpass(noise(k), 1500, 6500) * np.linspace(0.25, 0, k)])
    elif co == "t":
        k = int(0.01 * SR)
        y = np.concatenate([y, np.zeros(int(0.015 * SR)), bandpass(noise(k), 2500, 7000) * np.linspace(0.3, 0, k)])
    return fade(lp(hp(y, 70), 6500), 0.002, 0.008)


# The talking set: ~20 syllables, one voice. Played in a row with PlaybackSpeed changes for subtitles (design/audio.md).
SYLLABLES = {
    "Buh": dict(d=0.09, v="ah", on="b", scoop=2.5, bend=-1.0),
    "Muh": dict(d=0.10, v="ah", on="m", scoop=2, bend=-1.5, v_pre="m"),
    "Hrm": dict(d=0.14, v=["ah", "m"], at=(0.45,), on="h", bend=-2, fry=0.25),
    "Woh": dict(d=0.12, v="o", on="w", bend=-1.0),
    "Nuh": dict(d=0.09, v="ah", on="n", bend=-1.2),
    "Blub": dict(d=0.14, v=["u", "ah"], at=(0.4,), on="b", co="b", scoop=3, wet=0.35, bend=0.5),
    "Wup": dict(d=0.10, v="ah", on="w", co="p", bend=1.0),
    "Fweh": dict(d=0.13, v=["u", "e"], at=(0.35,), on="f", bend=-2.5),
    "Bah": dict(d=0.08, v="a", on="b", scoop=2, bend=-0.5),
    "Mop": dict(d=0.11, v="o", on="m", co="p", scoop=1.5, bend=-1),
    "Hub": dict(d=0.10, v="ah", on="h", co="b", bend=-1),
    "Nnh": dict(d=0.12, v=["m", "ah", "m"], at=(0.3, 0.7), bend=-2, nasal=0.45),
    "Gluh": dict(d=0.11, v=["u", "ah"], at=(0.35,), on="g", bend=-1.5, wet=0.3),
    "Pff": dict(d=0.07, v="ah", on="p", co="f", bend=-1, breath=0.08),
    "Wom": dict(d=0.15, v=["o", "m"], at=(0.55,), on="w", bend=-2),
    "Dah": dict(d=0.08, v="a", on="d", bend=-0.8),
    "Bwa": dict(d=0.12, v=["u", "a"], at=(0.4,), on="b", scoop=2, bend=1.5, wet=0.25),
    "Mumf": dict(d=0.14, v=["ah", "m"], at=(0.5,), on="m", co="f", bend=-1.5),
    "Oof": dict(d=0.12, v=["o", "u"], at=(0.5,), co="f", bend=-2.5),
    "Hnn": dict(d=0.10, v=["e", "m"], at=(0.45,), on="h", bend=1.5, nasal=0.45),
}


def syl(name: str) -> np.ndarray:
    p = dict(SYLLABLES[name])
    p.pop("v_pre", None)
    seed = sum(map(ord, name))
    return wsyl(seed=seed, **p)


# ---- mood pieces
def hm_question() -> np.ndarray:
    return wsyl(0.38, ["m"], f0=92, contour=lambda x: 7 * x ** 1.6, vib=0.2, on="h", nasal=0.5, seed=11)


def grumble_trail() -> np.ndarray:
    parts = []
    for i, (v, d) in enumerate([("ah", 0.11), ("o", 0.09), ("m", 0.13), ("ah", 0.08), ("m", 0.18)]):
        y = wsyl(d, v, on=["m", "b", None, "n", None][i], f0=100 * 2 ** (-i * 0.9 / 12), bend=-1.5, fry=0.35,
                 seed=30 + i)
        parts += [y * (1 - i * 0.13), np.zeros(int(0.025 * SR))]
    return np.concatenate(parts)


def mm_hm() -> np.ndarray:
    a = wsyl(0.17, "m", f0=98, bend=-1.5, nasal=0.5, seed=41)
    b = wsyl(0.26, "m", on="h", f0=112, contour=lambda x: 3 * np.sin(np.pi * np.minimum(x * 1.4, 1)) - 3 * x,
             nasal=0.5, seed=42)
    return np.concatenate([a, np.zeros(int(0.07 * SR)), b])


# ---- reactions (the brief's list)
def grunt(k: int) -> np.ndarray:
    f0, d, v = [(92, 0.2, ["ah", "m"]), (84, 0.24, ["u", "m"]), (100, 0.17, "ah")][k]
    return wsyl(d, v, at=(0.5,) if isinstance(v, list) else (), on="h", f0=f0, bend=-3, press=1.6, fry=0.45,
                vib=0.15, seed=50 + k)


def strain(k: int) -> np.ndarray:
    d = [0.95, 1.2][k]
    y = wsyl(d, ["m", "e", "m"], at=(0.12, 0.85), f0=[96, 88][k], contour=lambda x: 5 * x + 0.6 * np.sin(x * 40),
             press=1.8, fry=0.3, vib=0.7, vib_hz=7.5, nasal=0.45, wet=0.05, seed=60 + k)
    puff = bandpass(noise(int(0.2 * SR)), 300, 2500) * np.linspace(0.5, 0, int(0.2 * SR)) ** 1.5
    return np.concatenate([y * np.linspace(0.6, 1, len(y)), puff])


def sigh() -> np.ndarray:
    d = 1.3
    n = int(d * SR)
    t = tvec(n)
    br = vtract(noise(n), "ah", WAL_FS, 0.2)
    br = br / np.max(np.abs(br)) * np.sin(np.pi * np.minimum(t / d, 1)) ** 0.8
    v = wsyl(d, ["ah", "m"], at=(0.7,), f0=112, contour=lambda x: -9 * x, breath=0.15, vib=0.15, seed=70)
    return br * 0.45 + v[:n] * np.linspace(0.8, 0.25, n)


def grumble() -> np.ndarray:
    parts = []
    r = np.random.default_rng(71)
    for i in range(8):
        y = wsyl(r.uniform(0.09, 0.16), r.choice(["ah", "o", "m", "u"]), on=r.choice(["m", "b", "n", None, "g"]),
                 f0=82 * 2 ** (r.uniform(-2, 2) / 12), bend=r.uniform(-2, 1), fry=0.5, press=1.3, seed=80 + i)
        parts += [y, np.zeros(int(r.uniform(0.0, 0.03) * SR))]
    y = np.concatenate(parts)
    return y * (0.75 + 0.25 * np.sin(np.linspace(0, np.pi, len(y))))


def hmph() -> np.ndarray:
    a = wsyl(0.16, "m", f0=118, bend=-4, nasal=0.55, press=1.4, seed=90)
    k = int(0.13 * SR)
    snort = resonator(noise(k), 900, 3) + 0.4 * bandpass(noise(k), 2000, 5000)
    snort = snort / np.max(np.abs(snort)) * env_peak(k, 0.006, 30) * 0.55
    return np.concatenate([a[:-int(0.02 * SR)], snort])


def ooh() -> np.ndarray:
    return wsyl(0.85, ["o", "u"], at=(0.6,), on="h", f0=108,
                contour=lambda x: 9 * np.sin(np.pi * np.minimum(x * 1.6, 1) / 2) - 2 * np.maximum(x - 0.6, 0),
                vib=0.45, vib_hz=5.8, nasal=0.35, seed=95)


# ---- pokes (decision 11b)
def belly_boing(k: int) -> np.ndarray:
    d = 0.5
    n = int(d * SR)
    t = tvec(n)
    base = [230, 260][k]
    f = base * (1 + 0.9 * (1 - np.exp(-t * 14))) * (1 + 0.18 * np.sin(2 * np.pi * (13 + 3 * k) * t) * np.exp(-t * 5))
    y = additive(f, n, [1, 0.5, 0.3, 0.15, 0.08]) * env_peak(n, 0.004, 6)
    y = y + 0.8 * bandpass(y, 700, 3000)
    th = thump(120, 60, 0.18, 20)
    y[: len(th)] += 0.5 * th
    hup = wsyl(0.09, "u", on="h", co="p", f0=150 + 10 * k, bend=2, seed=100 + k)
    out = buf(0.75)
    put(out, y, 0.0)
    put(out, hup, 0.16, 0.8)
    return out


def nose_honk(k: int) -> np.ndarray:
    d = [0.24, 0.3][k]
    n = int(d * SR)
    t = tvec(n)
    f = [240, 205][k] * 2 ** ((-1.5 * t / d + 0.3 * np.sin(2 * np.pi * 9 * t)) / 12)
    src = additive(f, n, [1 / k2 ** 0.6 for k2 in range(1, 20)])
    y = resonator(src, 950, 4) + 0.8 * resonator(src, 1500, 6) + 0.3 * resonator(src, 2600, 8)
    y *= np.minimum(t / 0.01, 1) * np.clip((d - t) / 0.04, 0, 1)
    if k == 1:  # a double honk
        y = np.concatenate([y[: int(0.1 * SR)] * np.clip((0.1 - tvec(int(0.1 * SR))) / 0.015, 0, 1),
                            np.zeros(int(0.05 * SR)), y])
    return y


def hat_squeak(k: int) -> np.ndarray:
    d = [0.17, 0.24][k]
    n = int(d * SR)
    t = tvec(n)
    f = (1500 + 700 * np.sin(np.pi * t / d) + (0 if k == 0 else -300 * t / d)) * (1 + 0.03 * slow_noise(n, 120, k))
    y = additive(f, n, [1, 0.25, 0.08]) * (1 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * 55 * t)))
    return y * np.minimum(t / 0.015, 1) * np.clip((d - t) / 0.04, 0, 1)


def tusk_ting(k: int) -> np.ndarray:
    f0 = [2350, 2640][k]
    y = glock(f0, 1.1, 4.5) + 0.35 * bell(f0 / 2, 1.1, 2.0, 0.6)
    return y


def foot_giggle(k: int) -> np.ndarray:
    parts = []
    seq = [(0.07, "i", "h"), (0.06, "e", "h"), (0.07, "i", "h"), (0.11, "u", "h")] + ([(0.06, "i", "h")] if k else [])
    for i, (d, v, on) in enumerate(seq):
        f0 = (175 + 18 * k) * 2 ** (-i * 1.2 / 12)
        parts += [wsyl(d, v, on=on, f0=f0, bend=2, breath=0.12, vib=0.2, nasal=0.3, seed=120 + i + 10 * k),
                  np.zeros(int(0.03 * SR))]
    return np.concatenate(parts)


def huff(k: int) -> np.ndarray:
    """k = 0, 1, 2: three huffs, each bigger."""
    out = []
    for j in range(k + 1):
        d = 0.16 + 0.07 * k
        n = int(d * SR)
        h = resonator(noise(n), 800, 2.5) + 0.5 * resonator(noise(n), 1700, 4)
        h = h / np.max(np.abs(h)) * env_peak(n, 0.01, 14 - 3 * k)
        v = wsyl(d * 0.7, "m", f0=105 - 6 * k, bend=-3, press=1.2 + 0.3 * k, fry=0.2 * k, nasal=0.6, seed=130 + j)
        h[: len(v)] += 0.55 * v
        out += [h * (0.75 + 0.25 * j / max(k, 1)), np.zeros(int(0.06 * SR))]
    if k == 2:
        out.append(grunt(0) * 0.8)
    return np.concatenate(out)


def raspberry() -> np.ndarray:
    d = 2.4
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    # a silly up-and-down tune under the lip trill
    f = 118 * 2 ** ((4 * np.sin(2 * np.pi * x * 1.5) + 3 * x) / 12)
    src = vsource(f, n, 0.1, 1.3)
    flut = 34 + 6 * np.sin(2 * np.pi * 0.9 * t)
    trill = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(flut) / SR))
    trill = lp(trill, 400)
    y = (resonator(src, 600, 4) + 0.9 * resonator(src, 1150, 6) + 0.35 * resonator(src, 2400, 8)) * (0.25 + trill)
    y += 0.25 * bandpass(noise(n), 700, 3500) * trill
    y *= np.minimum(t / 0.03, 1) * np.clip((d - t) / 0.15, 0, 1) * (0.8 + 0.2 * np.sin(np.pi * x))
    end = wsyl(0.2, "ah", on="p", co="t", f0=150, bend=-4, seed=140)
    return np.concatenate([y / np.max(np.abs(y)), np.zeros(int(0.05 * SR)), end])


# ================================================================ fork, table and props
def silver(f0: float, dur: float = 0.7, amt: float = 1.0) -> np.ndarray:
    return partials(f0, dur, [1, 2.74, 4.13, 5.9], [1, 0.45, 0.22, 0.1], [7, 12, 20, 30], 0.0006) * amt


def hook_catch(k: int) -> np.ndarray:
    f0 = [560, 610, 520][k]
    out = buf(0.8)
    put(out, wood(f0, 0.3, 26, 0.5), 0.0)
    put(out, thump(200, 110, 0.15, 30), 0.0, 0.5)
    put(out, silver([2880, 3150, 2700][k], 0.75), 0.002, 0.22)
    return lp(out, 9000)


def fork_tap(k: int) -> np.ndarray:
    out = buf(0.3)
    put(out, wood([1350, 1500, 1200][k], 0.15, 60, 0.35), 0.0)
    put(out, silver([3300, 3600, 3000][k], 0.25, 0.12), 0.0)
    return lp(out, 9000)


def fork_pickup() -> np.ndarray:
    out = buf(0.7)
    n = int(0.16 * SR)
    put(out, bandpass(noise(n), 1500, 5000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.25, 0.0)
    put(out, wood(900, 0.12, 50, 0.3), 0.0, 0.5)
    put(out, silver(2950, 0.6, 0.35), 0.11)
    put(out, silver(3520, 0.4, 0.15), 0.13)
    return lp(out, 9000)


def table_drag(sec: float = 2.4) -> np.ndarray:
    """Seamless wood-on-rug/floor scrape with stick-slip grain. Pitch/volume it by speed."""
    out = buf(sec)
    r = np.random.default_rng(201)
    tm = 0.0
    while tm < sec:
        g = wood(r.uniform(380, 650), 0.08, r.uniform(60, 110), 0.8) * r.uniform(0.2, 0.6)
        put_wrap(out, g, tm)
        tm += r.exponential(1 / 28)
    n = len(out)
    t = tvec(n)
    bed = circular(lambda z: bandpass(z, 250, 1800), rng.standard_normal(n))
    mod = 0.7 + 0.3 * np.sin(2 * np.pi * t * 3 / sec) * np.sin(2 * np.pi * t * 5 / sec)
    out = out + 0.12 * bed / np.max(np.abs(bed)) * mod
    return circular(lambda z: lp(hp(z, 90), 5000), out)


def creak(d: float, f_a: float, f_b: float, seed: int) -> np.ndarray:
    n = int(d * SR)
    t = tvec(n)
    f = f_a * (f_b / f_a) ** (t / d) * (1 + 0.15 * slow_noise(n, 25, seed))
    ph = np.cumsum(f) / SR
    pulses = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    y = resonator(pulses, 650, 8) + 0.7 * resonator(pulses, 1350, 10) + 0.4 * resonator(pulses, 2300, 12)
    return y * np.sin(np.pi * t / d) ** 0.5


def table_tip() -> np.ndarray:
    out = buf(1.0)
    put(out, creak(0.55, 55, 30, 3), 0.0, 0.9)
    put(out, hp(creak(0.55, 70, 38, 4), 900), 0.02, 0.5)
    put(out, wood(330, 0.2, 30, 0.5), 0.5, 0.5)
    put(out, wood(300, 0.2, 35, 0.5), 0.62, 0.35)
    return out


def table_thud() -> np.ndarray:
    out = buf(1.0)
    put(out, thump(130, 48, 0.6, 7), 0.0)
    put(out, wood(240, 0.4, 16, 0.7), 0.0, 0.7)
    put(out, wood(410, 0.2, 30, 0.5), 0.09, 0.3)   # one leg lands a beat late
    put(out, thump(110, 55, 0.3, 14), 0.09, 0.4)
    put(out, wood(720, 0.25, 22, 0.9), 0.0, 0.55)   # the tabletop's knock carries on small speakers
    put(out, wood(860, 0.2, 28, 0.9), 0.09, 0.3)
    k = int(0.06 * SR)
    put(out, bandpass(noise(k), 600, 2500) * env_peak(k, 0.001, 50), 0.0, 0.35)
    return lp(rev(out, 0.12), 7000)


def porcelain(f0: float, dur: float = 0.5, amt: float = 1.0) -> np.ndarray:
    return partials(f0, dur, [1, 2.32, 4.25, 6.1], [1, 0.5, 0.25, 0.1], [14, 22, 34, 50], 0.0004) * amt


def china_smash(k: int) -> np.ndarray:
    r = np.random.default_rng(300 + k)
    out = buf(1.3)
    n = int(0.05 * SR)
    put(out, bandpass(noise(n), 1200, 6500) * env_peak(n, 0.002, 70), 0.0, 0.6)
    put(out, wood(700, 0.15, 40, 0.4), 0.0, 0.5)
    tm = 0.005
    for i in range(34):
        put(out, porcelain(r.uniform(1800, 4800), 0.35, r.uniform(0.15, 0.55) * np.exp(-tm * 4.5)), tm)
        tm += r.exponential(0.022) * (1 + i * 0.06)
    return lp(rev(out, 0.1), 8000)


def cup_set_down(k: int) -> np.ndarray:
    out = buf(0.6)
    put(out, wood(420, 0.1, 45, 0.2), 0.0, 0.5)
    put(out, porcelain([2150, 2380][k], 0.5, 0.45), 0.0)
    put(out, porcelain([2150, 2380][k] * 1.01, 0.4, 0.2), [0.045, 0.06][k])
    return lp(out, 9000)


def squelch(d: float, f_a: float, f_b: float, seed: int, bubbles: int = 5) -> np.ndarray:
    r = np.random.default_rng(seed)
    y = shaped_noise(d, lambda t: f_a * (f_b / f_a) ** np.clip(t / d, 0, 1), 0.6,
                     lambda t: np.minimum(t / 0.008, 1) * np.exp(-t * 5 / d))
    for _ in range(bubbles):
        tm = r.uniform(0.02, d * 0.8)
        put(y, glide_tone(r.uniform(300, 600), r.uniform(700, 1100), 0.03, (1, 0.3)) * 0.25, tm)
    return y


def cake_splat() -> np.ndarray:
    out = buf(0.9)
    put(out, thump(160, 55, 0.35, 14), 0.0, 0.8)
    put(out, squelch(0.45, 1400, 280, 401, 7), 0.0, 0.9)
    r = np.random.default_rng(402)
    for i in range(4):  # little crumbs and blobs landing
        put(out, squelch(0.06, 1200, 500, 410 + i, 0) * 0.3, 0.2 + i * r.uniform(0.05, 0.1))
    return lp(out, 7000)


def cake_squish(k: int) -> np.ndarray:
    out = buf(0.45)
    put(out, silver(3300 + 200 * k, 0.15, 0.08), 0.0)
    put(out, squelch([0.22, 0.28][k], 950, 450, 420 + k, 3), 0.01, 0.8)
    return lp(out, 7000)


def book_thud() -> np.ndarray:
    out = buf(0.7)
    put(out, thump(150, 65, 0.35, 16), 0.0)
    put(out, wood(280, 0.2, 35, 0.6), 0.0, 0.5)
    n = int(0.12 * SR)
    t = tvec(n)
    flap = bandpass(noise(n), 900, 4500) * np.exp(-t * 25) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 60 * t)))
    put(out, flap * 0.6, 0.0)
    put(out, wood(650, 0.18, 30, 0.9), 0.0, 0.5)
    return lp(rev(out, 0.08), 8000)


def rug_slide(k: int) -> np.ndarray:
    d = [0.6, 0.8][k]
    y = shaped_noise(d, lambda t: 900 + 900 * np.sin(np.pi * np.clip(t / d, 0, 1)), 0.9,
                     lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5)
    r = np.random.default_rng(500 + k)
    for _ in range(18):  # fibres catching
        put(y, bandpass(noise(200), 1500, 5000) * r.uniform(0.05, 0.15), r.uniform(0.05, d - 0.05))
    return lp(y, 6500)


def chomp() -> np.ndarray:
    out = buf(1.0)
    for i, tm in enumerate((0.0, 0.26)):
        put(out, thump(120, 60, 0.15, 25), tm, 0.5)
        put(out, wood(600, 0.1, 45, 0.6), tm, 0.35)
        put(out, squelch(0.16, 1500, 700, 600 + i, 3), tm + 0.01, 0.9)
    put(out, wsyl(0.3, "m", f0=110, contour=lambda x: 3 * np.sin(np.pi * x), nasal=0.5, seed=610), 0.5, 0.8)
    return out


def accordion() -> Add:
    return Add([1, 0.75, 0.55, 0.5, 0.32, 0.26, 0.2, 0.14, 0.1, 0.07], a=0.035, d=0.1, s=0.85, r=0.09,
               detune=9, trem=(4.6, 0.1), breath=0.02, cutoff=4200, gain=0.32)


def tuba() -> Add:
    return Add([1, 0.55, 0.3, 0.16, 0.08], a=0.035, d=0.12, s=0.75, r=0.1, scoop=0.7, breath=0.015,
               cutoff=900, gain=0.55)


def win_fanfare() -> np.ndarray:
    """A short, slightly weary sea-dog flourish, then the ship's bell."""
    acc, tb = accordion(), tuba()
    beat = 60 / 104
    out = buf(4.4)
    mel = [("C5", 0, 0.5), ("F5", 0.5, 0.5), ("A5", 1, 0.5), ("G5", 1.5, 0.25), ("A5", 1.75, 0.25),
           ("Bb5", 2, 0.75), ("A5", 2.75, 0.25), ("F5", 3, 2.0)]
    for nm, b, L in mel:
        put(out, acc.play(nf(nm), L * beat * 0.95, 0.9), b * beat)
    for nm, b, L in [("F3", 0, 0.9), ("C3", 1, 0.9), ("Bb2", 2, 0.9), ("C3", 2.75, 0.2), ("F2", 3, 2.0)]:
        put(out, tb.play(nf(nm), L * beat, 0.9), b * beat + 0.02)
    for nm in ("A4", "C5"):
        put(out, acc.play(nf(nm), 2.0 * beat, 0.55), 3 * beat)
    # the bellows run out of air: a little wheeze
    k = int(0.5 * SR)
    put(out, bandpass(noise(k), 600, 3000) * np.sin(np.linspace(0, np.pi, k)) * 0.05, 5 * beat * 0.98)
    put(out, bell(nf("F5"), 1.8, 1.3, 0.8) * 0.3, 3 * beat)
    return rev(out, 0.18, 0.7)


def reset_whoosh() -> np.ndarray:
    d = 0.6
    y = shaped_noise(d, lambda t: 350 * (2600 / 350) ** np.sin(np.pi * 0.5 * np.clip(t / d * 1.3, 0, 1)), 0.7,
                     lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2)
    out = buf(0.8)
    put(out, y, 0.0)
    put(out, glock(nf("C6"), 0.5, 7) * 0.12, 0.42)
    return lp(out, 7000)


# ================================================================ the room
def fire_loop(sec: float = 12.0) -> np.ndarray:
    n = int(sec * SR)
    t = tvec(n)
    roar = circular(lambda z: lp(hp(z, 60), 380), rng.standard_normal(n))
    roar /= np.max(np.abs(roar))
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * 2 * t / sec) * np.sin(2 * np.pi * 3 * t / sec + 1)
    out = roar * swell * 0.5
    r = np.random.default_rng(700)
    tm = 0.0
    while tm < sec:
        k = int(r.uniform(0.002, 0.007) * SR)
        c = bandpass(noise(k), r.uniform(1200, 2500), r.uniform(4000, 7500)) * env_peak(k, 0.0003, 600)
        put_wrap(out, c, tm, r.uniform(0.15, 0.6) * (1.6 if r.random() < 0.1 else 1))
        tm += r.exponential(0.11)
    for tm in r.uniform(0, sec, 6):   # a log settling, a soft pop
        put_wrap(out, wood(r.uniform(180, 260), 0.12, 40, 0.6), tm, 0.35)
    hiss = circular(lambda z: bandpass(z, 2500, 7000), rng.standard_normal(n))
    out += hiss / np.max(np.abs(hiss)) * 0.025
    return circular(lambda z: lp(z, 7500), out)


def clock_loop() -> np.ndarray:
    """A slow pendulum clock: tick, tock, once a second. 4 s loop."""
    out = buf(4.0)
    for i in range(4):
        f = 2100 if i % 2 == 0 else 1700
        put_wrap(out, wood(f, 0.12, 90, 0.3) + 0.3 * partials(f * 1.9, 0.12, [1, 1.5], [1, 0.4], [80, 120]), i * 1.0)
        put_wrap(out, wood(f * 0.5, 0.08, 80, 0.1) * 0.25, i * 1.0 + 0.012)
    return circular(lambda z: synth.reverb(z, 0.12, 0.5), out)


def sea_loop(sec: float = 20.0) -> np.ndarray:
    """Distant surf heard through the cottage wall."""
    out = buf(sec)
    period = sec / 4
    r = np.random.default_rng(800)
    for k in range(4):
        L = period * 1.7
        w = shaped_noise(L, lambda t: 260 + 380 * np.sin(np.pi * np.clip(t / L, 0, 1)), 1.3,
                         lambda t: np.sin(np.pi * np.clip(t / L, 0, 1)) ** 2)
        w += 0.25 * shaped_noise(L, 1400, 0.9, lambda t: np.clip(np.sin(np.pi * np.clip(t / L * 1.4 - 0.35, 0, 1)), 0, 1) ** 3)
        put_wrap(out, w, k * period + r.uniform(-0.5, 0.5), r.uniform(0.75, 1.0))
    return circular(lambda z: lp(hp(z, 50), 1600), out)


def gull(k: int) -> np.ndarray:
    out = buf(1.6)
    r = np.random.default_rng(900 + k)
    calls = 3 if k == 0 else 2
    for i in range(calls):
        f0 = r.uniform(1350, 1600)
        c = glide_tone(f0, f0 * 0.72, r.uniform(0.22, 0.32), (1, 0.55, 0.3, 0.12), a=0.01, r=0.08, vib=(18, 0.35))
        put(out, c, i * r.uniform(0.3, 0.38))
    return lp(rev(out, 0.3, 1.0), 3200)


# ================================================================ the list
# name: (file, kind, bus, build). kind: sfx | loop | music.
TARGET = {"key": -12.0, "voice": -14.0, "syll": -15.0, "sfx": -15.0, "soft": -19.0,
          "music": -22.0, "amb": -27.0, "far": -31.0}

SOUNDS = {
    # fork, table, props
    **{f"HookCatch{k + 1}": (f"hook_catch_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: hook_catch(k))) for k in range(3)},
    "TableDrag": ("table_drag_loop.ogg", "loop", "soft", table_drag),
    "TableTip": ("table_tip.ogg", "sfx", "sfx", table_tip),
    "TableThud": ("table_thud.ogg", "sfx", "key", table_thud),
    **{f"ForkTap{k + 1}": (f"fork_tap_{k + 1}.ogg", "sfx", "soft", (lambda k=k: fork_tap(k))) for k in range(3)},
    "ForkPickup": ("fork_pickup.ogg", "sfx", "sfx", fork_pickup),
    **{f"ChinaSmash{k + 1}": (f"china_smash_{k + 1}.ogg", "sfx", "key", (lambda k=k: china_smash(k))) for k in range(2)},
    **{f"CupSetDown{k + 1}": (f"cup_set_down_{k + 1}.ogg", "sfx", "soft", (lambda k=k: cup_set_down(k))) for k in range(2)},
    "CakeSplat": ("cake_splat.ogg", "sfx", "key", cake_splat),
    **{f"CakeSquish{k + 1}": (f"cake_squish_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: cake_squish(k))) for k in range(2)},
    "BookThud": ("book_thud.ogg", "sfx", "sfx", book_thud),
    **{f"RugSlide{k + 1}": (f"rug_slide_{k + 1}.ogg", "sfx", "soft", (lambda k=k: rug_slide(k))) for k in range(2)},
    "Chomp": ("chomp.ogg", "sfx", "key", chomp),
    "WinFanfare": ("win_fanfare.ogg", "sfx", "key", win_fanfare),
    "ResetWhoosh": ("reset_whoosh.ogg", "sfx", "sfx", reset_whoosh),
    # Mortimer's reactions
    **{f"Grunt{k + 1}": (f"mort_grunt_{k + 1}.ogg", "sfx", "voice", (lambda k=k: grunt(k))) for k in range(3)},
    **{f"Strain{k + 1}": (f"mort_strain_{k + 1}.ogg", "sfx", "voice", (lambda k=k: strain(k))) for k in range(2)},
    "Sigh": ("mort_sigh.ogg", "sfx", "voice", sigh),
    "Grumble": ("mort_grumble.ogg", "sfx", "voice", grumble),
    "Hmph": ("mort_hmph.ogg", "sfx", "voice", hmph),
    "Ooh": ("mort_ooh.ogg", "sfx", "voice", ooh),
    # Mortimer's talking set (gibberish syllables + mood pieces)
    **{f"Syl_{s}": (f"mort_syl_{s.lower()}.ogg", "sfx", "syll", (lambda s=s: syl(s))) for s in SYLLABLES},
    "HmQuestion": ("mort_hm_question.ogg", "sfx", "voice", hm_question),
    "MumbleTrail": ("mort_mumble_trail.ogg", "sfx", "voice", grumble_trail),
    "MmHm": ("mort_mm_hm.ogg", "sfx", "voice", mm_hm),
    # pokes
    **{f"BellyBoing{k + 1}": (f"poke_belly_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: belly_boing(k))) for k in range(2)},
    **{f"NoseHonk{k + 1}": (f"poke_nose_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: nose_honk(k))) for k in range(2)},
    **{f"HatSqueak{k + 1}": (f"poke_hat_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: hat_squeak(k))) for k in range(2)},
    **{f"TuskTing{k + 1}": (f"poke_tusk_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: tusk_ting(k))) for k in range(2)},
    **{f"FootGiggle{k + 1}": (f"poke_foot_{k + 1}.ogg", "sfx", "voice", (lambda k=k: foot_giggle(k))) for k in range(2)},
    **{f"Huff{k + 1}": (f"poke_huff_{k + 1}.ogg", "sfx", "voice", (lambda k=k: huff(k))) for k in range(3)},
    "Raspberry": ("poke_raspberry.ogg", "sfx", "voice", raspberry),
    # the room
    "Fire": ("room_fire_loop.ogg", "loop", "amb", fire_loop),
    "Clock": ("room_clock_loop.ogg", "loop", "far", clock_loop),
    "Sea": ("room_sea_loop.ogg", "loop", "amb", sea_loop),
    **{f"Gull{k + 1}": (f"room_gull_{k + 1}.ogg", "sfx", "far", (lambda k=k: gull(k))) for k in range(2)},
}

try:  # the music lives in music.py (composed last)
    import music  # noqa: E402
    SOUNDS["Main"] = ("music_main.ogg", "music", "music", music.main)
except ImportError:
    pass


def seam_db(y: np.ndarray) -> float:
    """Loop seam jump vs the signal's typical sample step (dB; <= ~6 dB is inaudible)."""
    typ = np.median(np.abs(np.diff(y))) + 1e-12
    return round(20 * np.log10(abs(y[0] - y[-1]) / typ + 1e-12), 1)


def render(name: str, arr: dict | None = None) -> dict:
    file, kind, bus, build = SOUNDS[name]
    x = np.asarray(build(), dtype=float)
    looped = kind in ("music", "loop")
    if not looped:
        x = trim(x, -60)
    y, info = level(x, TARGET[bus], "integrated" if (looped or bus == "syll") else "short",
                    max_limit_db=2.0 if looped else 4.0)
    if not looped:
        y = fade(y, 0.001, 0.005)
    if arr is not None:
        arr[name] = y
    peak = float(np.max(np.abs(y)))
    synth.export(y, HERE / file, peak_db=20 * np.log10(peak))
    hf = float(np.sum(np.abs(np.fft.rfft(y)[int(len(y) * 6000 / SR):]) ** 2) / (np.sum(np.abs(np.fft.rfft(y)) ** 2) + 1e-12))
    out = {"name": name, "file": file, "kind": kind, "bus": bus, "seconds": round(len(y) / SR, 3), **info,
           "hf6k_pct": round(100 * hf, 1)}
    if looped:
        out["seam_db"] = seam_db(y)
    return out


# ================================================================ offline talking test (not uploaded)
def speak(text: str, mood: str = "grumpy", seed: int = 7) -> np.ndarray:
    """The recipe in design/audio.md: one syllable per ~2 letters, picked by letter; PlaybackSpeed per mood."""
    moods = {"grumpy": (0.92, 2.0, 0.045, 1.5), "happy": (1.12, 3.5, 0.03, -1.0), "puzzled": (1.0, 2.5, 0.04, -2.5),
             "smug": (0.96, 1.5, 0.05, 0.5)}                  # = AudioIds.Voice.Mortimer.Talk.Moods
    base, spread, gap, endfall = moods[mood]
    names = list(SYLLABLES)
    r = np.random.default_rng(seed)
    letters = [c for c in text.lower() if c.isalpha()]
    count = max(2, round(len(letters) / 2))
    out = []
    for i in range(count):
        c = letters[min(len(letters) - 1, i * 2)]
        nm = names[(ord(c) * 7 + i) % len(names)]
        x = syl(nm)
        x, _ = level(trim(x, -60), TARGET["syll"], "integrated")
        decl = -1.5 * i / count                        # his pitch drifts down through a line
        semis = decl + r.uniform(-spread, spread) / 2
        if i == count - 1:
            semis -= endfall                           # last syllable falls (or rises for a question)
        speed = base * 2 ** (semis / 12)
        idx = np.arange(0, len(x) - 1, speed)
        y = np.interp(idx, np.arange(len(x)), x)       # PlaybackSpeed: pitch and length together
        out += [y, np.zeros(int(r.uniform(gap * 0.5, gap * 1.5) * SR))]
        if i == count // 2 - 1 and len(letters) > 14:
            out.append(np.zeros(int(0.1 * SR)))        # a breath mid-line
    return np.concatenate(out)


def main(argv: list[str]) -> None:
    if "--test" in argv:
        tdir = HERE / "test"
        tdir.mkdir(exist_ok=True)
        for mood in ("grumpy", "happy", "puzzled", "smug"):
            synth.export(speak("The table panicked.", mood), tdir / f"say_the_table_panicked_{mood}.wav")
        return
    names = argv or list(SOUNDS)
    man_path = HERE / "manifest.json"
    man = json.loads(man_path.read_text()) if man_path.exists() else {}
    for n in names:
        man[n] = render(n)
        r = man[n]
        print(f"  {n:16s} {r['bus']:5s} {r['seconds']:6.2f}s loud {r['got']:6.1f} (target {r['target']}) "
              f"peak {r['peak']:5.1f} lim {r['limited_pct']}% hf {r['hf6k_pct']}% seam {r.get('seam_db', '-')}")
    man_path.write_text(json.dumps({k: man[k] for k in SOUNDS if k in man}, indent=1))


if __name__ == "__main__":
    main(sys.argv[1:])
