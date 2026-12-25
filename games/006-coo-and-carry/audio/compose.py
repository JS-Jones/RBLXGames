#!/usr/bin/env python3
"""Coo & Carry: every original music track, loop and sound effect (plan: design/audio.md).

Run from the repo root:  python3 games/006-coo-and-carry/audio/compose.py [name ...]
Writes audio/<file>.ogg and audio/manifest.json (name, file, kind, bus, loudness). With names, renders only those.
Levels are baked per bus (dsp.level): key cues loudest, then voices, reactions, sfx, soft repeats; loops by
integrated loudness. So the client's volumes stay simple (AudioIds.Mix).
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import music  # noqa: E402
from dsp import (SR, Add, Pluck, bandpass, bell, buf, coin, fade, glide_tone, glock, hp, integrated_db, level,  # noqa: E402
                 lp, noise, partials, put, put_wrap, resonator, rng, seamless, shaped_noise, short_term_db,
                 syllable, synth, thump, trim, tvec, wood, circular)


def nf(n: str) -> float:
    return synth.note_freq(n)


def env_peak(n: int, a: float, d: float) -> np.ndarray:
    t = tvec(n)
    return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) * d)


# ================================================================ flight
def flap(heavy: bool) -> np.ndarray:
    dur = 0.3 if heavy else 0.2
    c0, c1 = (1100, 330) if heavy else (2000, 650)
    y = shaped_noise(dur, lambda t: c0 * (c1 / c0) ** np.clip(t / (dur * 0.6), 0, 1), 0.9,
                     lambda t: np.minimum(t / 0.012, 1) * np.exp(-np.maximum(t - 0.012, 0) * (16 if heavy else 26)))
    # the feather flutter: a second, smaller stroke
    y2 = shaped_noise(dur, c1 * 2.2, 0.7, lambda t: np.exp(-np.maximum(t - 0.05, 0) * 40) * (t > 0.05)) * 0.35
    y = y + y2
    if heavy:
        y += thump(110, 55, dur, 18)[: len(y)] * 0.45
        put(y, wood(300, 0.12, 40, 0.8), 0.07, 0.18)    # the crate tower creaks
        put(y, wood(380, 0.1, 45, 0.8), 0.11, 0.12)
    return fade(y, 0.001, 0.03)


def wind_loop(sec: float = 8.0) -> np.ndarray:
    L = sec + 1.0

    def center(t):
        return 700 + 260 * np.sin(2 * np.pi * t / sec) + 140 * np.sin(2 * np.pi * 3 * t / sec + 1)

    def env(t):
        return 0.75 + 0.18 * np.sin(2 * np.pi * 2 * t / sec) + 0.07 * np.sin(2 * np.pi * 5 * t / sec + 2)
    y = shaped_noise(L, center, 1.1, env)
    whistle = shaped_noise(L, lambda t: 1900 + 300 * np.sin(2 * np.pi * t / sec + 2), 0.12,
                           lambda t: 0.5 + 0.5 * np.sin(2 * np.pi * 2 * t / sec + 0.5)) * 0.08
    return seamless(y + whistle, 1.0)


def ribbon_enter() -> np.ndarray:
    y = shaped_noise(0.9, lambda t: 500 * (4500 / 500) ** np.clip(t / 0.45, 0, 1), 0.8,
                     lambda t: np.sin(np.pi * np.clip(t / 0.9, 0, 1)) ** 1.5)
    for k, n in enumerate(["F5", "G5", "A5", "C6", "D6", "F6", "A6"]):
        put(y, glock(nf(n), 0.6, 7), 0.05 + 0.045 * k, 0.16)
    return fade(y, 0.002, 0.08)


def ribbon_loop(sec: float = 6.0) -> np.ndarray:
    L = sec + 1.0
    rush = shaped_noise(L, lambda t: 2300 + 400 * np.sin(2 * np.pi * 2 * t / sec), 0.9,
                        lambda t: 0.85 + 0.15 * np.sin(2 * np.pi * 12 * t / sec))
    t = tvec(int(L * SR))
    shimmer = np.zeros_like(t)
    for k, n in enumerate(["F6", "A6", "C7"]):
        shimmer += np.sin(2 * np.pi * nf(n) * t) * (0.5 + 0.5 * np.sin(2 * np.pi * (3 + k) * t / sec + k))
    return seamless(rush + 0.06 * shimmer[: len(rush)], 1.0)


def dash() -> np.ndarray:
    y = shaped_noise(0.4, lambda t: 800 * (3800 / 800) ** np.clip(t / 0.14, 0, 1), 0.8,
                     lambda t: np.minimum(t / 0.006, 1) * np.exp(-np.maximum(t - 0.006, 0) * 11))
    y += shaped_noise(0.4, 6000, 0.5, lambda t: np.exp(-t * 30)) * 0.3
    return fade(y, 0.0005, 0.06)


def coo(scale: float = 1.0, tired: bool = False) -> np.ndarray:
    """A pigeon's 'hoo-RROO-oo' with the throaty roll."""
    segs = [(430, 470, 0.14, 0.0, 0.05), (470, 520, 0.36, 0.55, 0.06), (480, 400, 0.24, 0.3, 0.0)]
    if tired:
        segs = [(380, 340, 0.3, 0.4, 0.08), (360, 300, 0.45, 0.6, 0.0)]
    out = []
    for a, b, d, roll, gap in segs:
        n = int(d * SR)
        t = tvec(n)
        f = a * scale * ((b / a) ** (t / d)) * (1 + 0.04 * np.sin(np.pi * t / d))
        y = additive_coo(f, n)
        y *= 1 - roll * (0.5 + 0.5 * np.sin(2 * np.pi * 27 * t))
        y *= np.minimum(t / 0.03, 1) * np.clip((d - t) / 0.05, 0, 1)
        out += [y, np.zeros(int(gap * SR))]
    y = np.concatenate(out)
    y = resonator(y, 700 * scale, 2.5) * 0.6 + y * 0.6
    if tired:
        pant = buf(1.0)
        for k in range(3):
            put(pant, shaped_noise(0.13, 1600, 0.8, lambda t: np.sin(np.pi * np.clip(t / 0.13, 0, 1))), k * 0.2, 0.3)
        y = np.concatenate([pant[: int(0.62 * SR)], y])
    return fade(lp(y, 5000), 0.003, 0.04)


def additive_coo(f, n):
    from dsp import additive
    return additive(f, n, [1, 0.35, 0.12, 0.05])


def home_whoosh() -> np.ndarray:
    y = shaped_noise(1.3, lambda t: 400 * (3200 / 400) ** np.clip(t / 0.9, 0, 1), 0.9,
                     lambda t: np.sin(np.pi * np.clip(t / 1.3, 0, 1)) ** 1.2) * 0.8
    for k, n in enumerate(["C5", "F5", "A5", "C6", "F6"]):
        put(y, glock(nf(n), 0.9, 4), 0.1 + 0.13 * k, 0.22)
    put(y, coo(1.05), 0.75, 0.35)
    return fade(y, 0.002, 0.1)


def splash() -> np.ndarray:
    y = shaped_noise(1.0, lambda t: 700 + 600 * np.exp(-t * 6), 1.4,
                     lambda t: np.minimum(t / 0.008, 1) * np.exp(-t * 4.5))
    y += shaped_noise(1.0, 5000, 0.8, lambda t: np.exp(-t * 7)) * 0.4
    y += thump(140, 50, 1.0, 9) * 0.6
    for k in range(6):
        b = glide_tone(rng.uniform(250, 450), rng.uniform(700, 1200), 0.07, (1, 0.2), a=0.005, r=0.02)
        put(y, b, 0.15 + 0.08 * k + rng.uniform(0, 0.04), 0.18)
    return fade(y, 0.001, 0.15)


# ================================================================ trade
def sell_crate() -> np.ndarray:
    """One crate down the chute: a wooden knock + an F6 coin tink. The client raises the pitch crate by crate."""
    y = buf(0.32)
    put(y, wood(240, 0.16, 32, 0.7), 0, 0.55)
    put(y, coin(nf("F6"), 0.3), 0.025, 0.5)
    return fade(y, 0.0005, 0.05)


def sell_stamp() -> np.ndarray:
    """The best sound in the game: STAMP + ka-ching + coins + a bright F major sparkle."""
    y = buf(1.6)
    put(y, thump(170, 60, 0.4, 17), 0, 1.0)
    put(y, shaped_noise(0.12, 2200, 1.2, lambda t: np.exp(-t * 45)), 0, 0.6)       # rubber on paper
    put(y, wood(180, 0.2, 25, 1.0), 0.002, 0.35)
    put(y, partials(nf("C7"), 1.0, [1, 2.01, 2.76, 3.9], [1, 0.4, 0.3, 0.12], [5, 8, 10, 14], 0.001), 0.07, 0.35)
    put(y, partials(nf("A6"), 1.0, [1, 2.01, 2.76], [1, 0.4, 0.3], [5, 8, 10], 0.001), 0.07, 0.25)  # "ka-CHING"
    for k in range(14):
        put(y, coin(rng.uniform(2200, 3400), 0.35), 0.1 + rng.uniform(0, 0.45) * (k / 14) ** 0.7, 0.12)
    for k, n in enumerate(["F6", "A6", "C7", "F7"]):
        put(y, glock(nf(n), 0.9, 4.5), 0.14 + 0.05 * k, 0.16)
    return fade(y, 0.0005, 0.25)


def crate_stack() -> np.ndarray:
    y = buf(0.5)
    for k, f in enumerate((440, 523, 622)):
        put(y, wood(f, 0.16, 30, 1.3), 0.085 * k, 0.6)
        put(y, wood(f / 2, 0.12, 30, 0.2), 0.085 * k, 0.3)
    put(y, coin(nf("C7"), 0.25), 0.26, 0.15)
    return fade(y, 0.0005, 0.05)


def coins() -> np.ndarray:
    y = buf(0.85)
    pent = ["F6", "G6", "A6", "C7", "D7", "F7"]
    for k in range(9):
        put(y, coin(nf(pent[rng.integers(0, len(pent))]) * rng.uniform(0.99, 1.01), 0.35), 0.05 * k + rng.uniform(0, 0.02),
            0.35 * (1 - k / 14))
    return fade(y, 0.0005, 0.1)


# ================================================================ mail
def tube_click() -> np.ndarray:
    y = buf(0.45)
    put(y, shaped_noise(0.13, 4200, 0.35, lambda t: np.clip(t / 0.13, 0, 1) ** 2 * 0.6), 0, 0.5)   # paper slides in
    met = partials(3100, 0.25, [1, 1.71, 2.93, 4.1], [1, 0.6, 0.35, 0.15], [40, 55, 70, 90], 0.0003)
    put(y, met, 0.13, 0.7)
    put(y, met * 0.6, 0.165, 0.6)
    put(y, wood(1700, 0.08, 60), 0.2, 0.35)            # the red cap snaps on
    return fade(y, 0.0005, 0.05)


def paper() -> np.ndarray:
    y = buf(0.5)
    put(y, shaped_noise(0.35, lambda t: 1200 + 1500 * t, 1.2, lambda t: np.sin(np.pi * np.clip(t / 0.35, 0, 1))), 0, 0.25)
    for k in range(9):
        d = rng.uniform(0.015, 0.04)
        c = shaped_noise(d, rng.uniform(2200, 5500), 0.7, lambda t, d=d: np.sin(np.pi * np.clip(t / d, 0, 1)))
        put(y, c, rng.uniform(0, 0.38), rng.uniform(0.4, 0.8))
    return fade(y, 0.001, 0.05)


def shutters() -> np.ndarray:
    y = buf(0.6)
    n = int(0.26 * SR)
    t = tvec(n)
    f = 170 + 70 * t / 0.26 + 25 * np.sin(2 * np.pi * 11 * t)
    ph = np.cumsum(f) / SR
    stick = (ph % 1.0) ** 6                               # stick-slip friction pulses
    creak = bandpass(stick - stick.mean(), 250, 2200) * np.sin(np.pi * t / 0.26)
    put(y, creak / (np.max(np.abs(creak)) or 1), 0, 0.5)
    put(y, wood(620, 0.18, 26, 1.3), 0.27, 0.6)
    put(y, wood(540, 0.18, 26, 1.3), 0.33, 0.5)
    return fade(y, 0.001, 0.05)


def delivered() -> np.ndarray:
    y = buf(0.9)
    put(y, thump(180, 60, 0.4, 13), 0, 0.9)
    put(y, shaped_noise(0.1, 2400, 1.2, lambda t: np.exp(-t * 50)), 0, 0.5)
    put(y, glock(nf("C7"), 0.8, 4), 0.05, 0.4)
    put(y, glock(nf("F7"), 0.8, 4), 0.13, 0.32)
    return fade(y, 0.0005, 0.1)


# ================================================================ voices: gibberish by personality
VOICE = {  # base f0, syllables, (min, max) syllable s, gap s, vowels, formant scale, consonants, extras
    "deadpan":   dict(f0=165, n=5, d=(0.19, 0.24), gap=0.07, vow=["u", "o", "e"], fs=1.08, cons=["m", "t", "p"], drift=-3, jump=0.4),
    "boaster":   dict(f0=132, n=7, d=(0.12, 0.2), gap=0.04, vow=["a", "o", "ah"], fs=1.0, cons=["b", "t", "k"], drift=2, jump=3.5, growl=0.06, arch=5),
    "worrier":   dict(f0=240, n=9, d=(0.08, 0.13), gap=0.03, vow=["e", "i", "u"], fs=1.22, cons=["t", "p", "m"], drift=1, jump=2, vib=0.5, end_up=5, breath=0.07),
    "excitable": dict(f0=290, n=11, d=(0.065, 0.1), gap=0.02, vow=["i", "a", "e"], fs=1.32, cons=["t", "p", "k"], drift=5, jump=5, end_up=12),
    "grumpy":    dict(f0=112, n=6, d=(0.1, 0.18), gap=0.06, vow=["u", "o", "ah"], fs=0.95, cons=["b", "m", "k"], drift=-4, jump=2, growl=0.25, fall=4),
    "gossip":    dict(f0=255, n=10, d=(0.07, 0.12), gap=0.025, vow=["i", "e", "a"], fs=1.28, cons=["s", "t", "s"], drift=0, jump=0, singsong=3.5, giggle=True),
    "fussy":     dict(f0=232, n=8, d=(0.07, 0.11), gap=0.055, vow=["e", "i"], fs=1.2, cons=["t", "k", "p"], drift=-2, jump=1.5, nasal=0.35, tsk=True),
}


def voice(pid: str) -> np.ndarray:
    p = VOICE[pid]
    r = np.random.default_rng(hash(pid) % 2 ** 31)
    parts = []
    n = p["n"]
    for i in range(n):
        x = i / max(n - 1, 1)
        semis = p["drift"] * x + r.uniform(-p["jump"], p["jump"])
        if "arch" in p:
            semis += p["arch"] * np.sin(np.pi * x)
        if "singsong" in p:
            semis += p["singsong"] * (1 if i % 2 == 0 else -0.6)
        f0 = p["f0"] * 2 ** (semis / 12)
        bend = -p.get("fall", 1.0)
        d = r.uniform(*p["d"])
        if i == n - 1:
            d *= 1.6
            bend = p.get("end_up", -2)
        syl = syllable(f0, f0 * 2 ** (bend / 12), d, r.choice(p["vow"]), p["fs"], r.choice(p["cons"]),
                       p.get("breath", 0.04), p.get("vib", 0.0), p.get("growl", 0.0), p.get("nasal", 0.0))
        parts += [syl, np.zeros(int(p["gap"] * r.uniform(0.6, 1.6) * SR))]
    if p.get("giggle"):
        for k in range(3):
            f0 = p["f0"] * 1.5 * 2 ** (-k / 12)
            parts += [syllable(f0, f0 * 1.1, 0.07, "i", 1.35, "s" if k == 0 else None, 0.15), np.zeros(int(0.03 * SR))]
    if p.get("tsk"):
        for k in range(2):
            parts += [np.zeros(int(0.08 * SR)), partials(2600, 0.04, [1, 1.6], [1, 0.5], [120, 160], 0.0002) * 0.6]
    y = np.concatenate(parts)
    return fade(hp(lp(y, 7000), 90), 0.002, 0.04)


# ================================================================ reaction stingers (one per Theme.Reactions key)
def react_cheer() -> np.ndarray:
    y = buf(1.4)
    horn = Add([1 / k for k in range(1, 12)], a=0.01, d=0.1, s=0.9, r=0.1, scoop=3, cutoff=3000, gain=0.6)
    put(y, horn.play(nf("C5"), 0.12), 0, 0.5)
    put(y, horn.play(nf("F5"), 0.35), 0.13, 0.55)
    pl = Pluck(bright=0.8, damp=0.99, gain=0.6)
    for k, n in enumerate(["F5", "A5", "C6", "F6"]):
        put(y, pl.play(nf(n), 0.2), 0.05 + 0.06 * k, 0.5)
    put(y, music.crowd_cheer(0.8), 0.1, 0.35)
    put(y, music.tamb(), 0.15, 0.25)
    put(y, music.tamb(), 0.3, 0.2)
    return fade(y, 0.001, 0.2)


def react_gasp() -> np.ndarray:
    y = buf(0.9)
    put(y, shaped_noise(0.28, lambda t: 1300 + 2500 * t / 0.28, 0.8, lambda t: np.clip(t / 0.28, 0, 1) ** 1.5), 0, 0.5)
    pz = Pluck(bright=0.7, damp=0.985, gain=0.5, sustain_cap=0.1)
    for n in ["B5", "D6", "F6"]:                               # a startled diminished stab
        put(y, pz.play(nf(n), 0.1), 0.28, 0.45)
    put(y, glock(nf("B6"), 0.5, 6), 0.28, 0.2)
    return fade(y, 0.001, 0.15)


def react_stomp() -> np.ndarray:
    y = buf(1.2)
    for k in range(3):
        put(y, thump(120, 45, 0.3, 14), 0.22 * k, 0.9)
        put(y, wood(520, 0.12, 30, 1.6), 0.22 * k + 0.003, 0.7)
        put(y, shaped_noise(0.09, 1400, 0.9, lambda t: np.exp(-t * 40)), 0.22 * k, 0.5)
    grr = Add([1 / k for k in range(1, 16)], a=0.01, d=0.1, s=0.8, r=0.08, cutoff=2500, gain=0.5, scoop=-2)
    put(y, grr.play(nf("F3"), 0.3), 0.7, 0.8)
    return fade(y, 0.001, 0.15)


def react_faint() -> np.ndarray:
    y = buf(1.45)
    put(y, glide_tone(1700, 260, 0.95, (1, 0.1), vib=(9, 0.6), a=0.02, r=0.1), 0, 0.55)
    put(y, thump(100, 45, 0.4, 10), 1.0, 0.8)
    put(y, shaped_noise(0.3, 900, 1.0, lambda t: np.exp(-t * 14)), 1.0, 0.25)
    return fade(y, 0.001, 0.1)


def react_laugh() -> np.ndarray:
    y = buf(0.9)
    pz = Pluck(bright=0.6, damp=0.985, gain=0.6, sustain_cap=0.08)
    for k, n in enumerate(["C6", "A5", "C6", "A5", "F5"]):
        put(y, pz.play(nf(n), 0.08), 0.105 * k, 0.55)
        put(y, partials(nf(n), 0.25, [1, 3.93], [1, 0.25], [14, 50], 0.002), 0.105 * k, 0.3)
    return fade(y, 0.001, 0.12)


def react_happycry() -> np.ndarray:
    y = buf(1.6)
    vio = Add([1 / k for k in range(1, 12)], a=0.09, d=0.2, s=0.85, r=0.25, vibrato=(5.8, 0.35), cutoff=3200, gain=0.4)
    put(y, vio.play(nf("A5"), 0.45), 0, 0.6)
    put(y, vio.play(nf("G5"), 0.12), 0.5, 0.5)          # the sob hiccup
    put(y, vio.play(nf("F5"), 0.6), 0.64, 0.6)
    put(y, Add([1, 0.3], a=0.15, d=0.3, s=0.8, r=0.3, gain=0.4).play(nf("C5"), 1.0), 0.0, 0.3)
    for k in range(2):
        put(y, shaped_noise(0.1, 2000, 0.7, lambda t: np.sin(np.pi * np.clip(t / 0.1, 0, 1))), 1.25 + 0.13 * k, 0.15)
    return fade(y, 0.001, 0.15)


def react_deadpan() -> np.ndarray:
    """One lonely clock tick, then nothing (the silence is the joke)."""
    y = buf(0.7)
    put(y, wood(1350, 0.15, 70, 0.3), 0.0, 1.0)
    return synth.reverb(y, 0.12, 0.6)[: int(0.7 * SR)]


def react_sniff() -> np.ndarray:
    y = buf(0.9)
    for k in range(2):
        put(y, shaped_noise(0.11, 2600, 0.6, lambda t: np.clip(t / 0.11, 0, 1) ** 2 * (t < 0.11)), 0.17 * k, 0.6)
    q = Add([1, 0.3, 0.1], a=0.01, d=0.1, s=0.8, r=0.08, gain=0.5)
    put(y, q.play(nf("C5"), 0.1), 0.42, 0.4)
    put(y, glide_tone(nf("E5"), nf("A5"), 0.2, (1, 0.3, 0.1), a=0.01, r=0.06), 0.54, 0.4)   # "hm?"
    return fade(y, 0.001, 0.1)


# ================================================================ danger
def hawk_screech() -> np.ndarray:
    """A cartoon 'KEEE-arrr': fundamental 2-3 kHz (phone speakers carry it), rough, falling. Family friendly."""
    y = buf(1.15)
    n = int(1.0 * SR)
    t = tvec(n)
    f = np.where(t < 0.07, 2300 + 800 * t / 0.07, 3100 * (1900 / 3100) ** ((t - 0.07) / 0.93))
    f = f * (1 + 0.012 * np.sin(2 * np.pi * 23 * t))
    from dsp import additive
    tone = additive(f, n, [1, 0.45, 0.22, 0.08])
    rough = 1 - 0.45 * (0.5 + 0.5 * np.sin(2 * np.pi * 55 * t))
    breath = shaped_noise(1.0, lambda tt: np.interp(tt, t[::100], f[::100]), 0.25) * 0.35
    s = (tone * rough + breath) * np.minimum(t / 0.03, 1) * np.clip((1.0 - t) / 0.35, 0, 1) ** 1.3
    put(y, s, 0.0, 1.0)
    pre = additive(np.full(int(0.09 * SR), 2600.0), int(0.09 * SR), [1, 0.4]) * env_peak(int(0.09 * SR), 0.01, 20)
    out = np.concatenate([pre * 0.5, np.zeros(int(0.04 * SR)), y])
    return fade(synth.reverb(lp(out, 9000), 0.12)[: len(out) + int(0.25 * SR)], 0.001, 0.15)


def hawk_dive() -> np.ndarray:
    """1.0 s whistling dive that builds to the impact moment (play it 1.0 s before impactAt)."""
    n = int(1.05 * SR)
    t = tvec(n)
    env = np.clip(t / 1.0, 0, 1) ** 2.2 * np.clip((1.05 - t) / 0.05, 0, 1)
    y = shaped_noise(1.05, lambda tt: 2600 * (900 / 2600) ** np.clip(tt / 1.0, 0, 1), 0.45) * env
    y += glide_tone(2200, 900, 1.05, (1, 0.15), a=0.3, r=0.05) * env * 0.25
    y += shaped_noise(1.05, 500, 1.2) * env * 0.5
    return y


def dodge() -> np.ndarray:
    y = shaped_noise(0.55, lambda t: 3200 * (700 / 3200) ** np.clip(t / 0.3, 0, 1), 0.8,
                     lambda t: np.minimum(t / 0.05, 1) * np.exp(-np.maximum(t - 0.05, 0) * 9))
    for k, n in enumerate(["C7", "G7"]):
        put(y, glock(nf(n), 0.4, 8), 0.06 + 0.06 * k, 0.25)
    return fade(y, 0.001, 0.08)


def bonk() -> np.ndarray:
    y = buf(0.8)
    n = int(0.35 * SR)
    t = tvec(n)
    f = 430 + 520 * np.exp(-t * 40)
    b = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11)
    b += 0.4 * np.sin(2 * np.pi * np.cumsum(f * 2.6) / SR) * np.exp(-t * 20)
    put(y, b, 0, 0.9)
    put(y, wood(1250, 0.08, 50, 1.0), 0, 0.6)
    put(y, thump(160, 60, 0.25, 16), 0, 0.4)
    spring = glide_tone(330, 220, 0.42, (1, 0.2), vib=(17, 1.5), a=0.005, r=0.15) * np.exp(-tvec(int(0.42 * SR)) * 4)
    put(y, spring, 0.05, 0.35)
    put(y, shaped_noise(0.3, 1400, 1.0, lambda t: np.exp(-t * 12)), 0.02, 0.25)   # feather poof
    return fade(y, 0.0005, 0.12)


def crate_tumble() -> np.ndarray:
    y = buf(0.95)
    times = [0, 0.15, 0.27, 0.36, 0.43, 0.48, 0.52]
    for k, tm in enumerate(times):
        put(y, wood(rng.uniform(380, 820), 0.14, 28, 1.4), tm, 0.7 * (1 - k / 9))
        put(y, wood(rng.uniform(170, 260), 0.1, 30, 0.3), tm, 0.3 * (1 - k / 9))
    put(y, shaped_noise(0.6, 2000, 1.0, lambda t: np.exp(-t * 6)), 0.0, 0.1)
    return fade(y, 0.0005, 0.12)


def catch() -> np.ndarray:
    y = buf(0.6)
    put(y, shaped_noise(0.12, 900, 0.8, lambda t: np.exp(-t * 35)), 0, 0.6)
    put(y, wood(260, 0.12, 30, 0.6), 0.0, 0.5)
    put(y, glock(nf("F6"), 0.5, 6), 0.03, 0.4)
    put(y, glock(nf("C7"), 0.5, 6), 0.11, 0.4)
    return fade(y, 0.0005, 0.08)


def shatter() -> np.ndarray:
    y = buf(1.2)
    put(y, shaped_noise(1.0, 4500, 1.0, lambda t: np.minimum(t / 0.002, 1) * np.exp(-t * 7)), 0, 0.5)
    put(y, wood(210, 0.15, 30, 0.7), 0, 0.4)
    for k in range(28):
        f0 = rng.uniform(2500, 7500)
        g = partials(f0, 0.35, [1, 1.51, 2.37], [1, 0.4, 0.2], [rng.uniform(18, 40), 50, 70], 0.0002)
        put(y, g, rng.uniform(0, 0.3) ** 1.3, rng.uniform(0.08, 0.2))
    return fade(lp(y, 10500), 0.0005, 0.12)


def ting() -> np.ndarray:
    """The snatch glint: sharp, bright, 2-6 kHz so it cuts through on a phone."""
    y = partials(nf("C7"), 0.7, [1, 1.003, 2.76, 2.761, 5.4], [1, 0.8, 0.45, 0.3, 0.12], [6, 6.5, 11, 12, 22], 0.0003)
    y += partials(nf("G7"), 0.7, [1, 2.76], [0.5, 0.15], [9, 18], 0.0003)
    return fade(lp(y, 11000), 0.0002, 0.08)


def dizzy() -> np.ndarray:
    y = buf(1.4)
    for k in range(8):
        up = k % 2 == 0
        c = glide_tone(2600 if up else 4300, 3500 if up else 3300, 0.07, (1, 0.1), a=0.004, r=0.02)
        put(y, c, 0.15 * k, 0.4 * (1 - k / 12))
    put(y, glide_tone(620, 560, 1.2, (1, 0.2), vib=(6, 0.9), a=0.05, r=0.3), 0, 0.12)
    return fade(y, 0.001, 0.1)


def yoink() -> np.ndarray:
    y = buf(0.5)
    put(y, glide_tone(380, 1500, 0.13, (1, 0.35, 0.1), a=0.004, r=0.02), 0, 0.5)
    put(y, wood(900, 0.08, 50, 0.6), 0.13, 0.5)
    put(y, coin(nf("C7"), 0.3), 0.15, 0.3)
    return fade(y, 0.0005, 0.06)


# ================================================================ events and UI
def flash_bell() -> np.ndarray:
    y = buf(2.4)
    for k, tm in enumerate((0, 0.32, 0.64)):
        put(y, bell(nf("F5"), 1.8, 1.4), tm, 0.7 - 0.12 * k)
    for k, n in enumerate(["C6", "F6", "A6", "C7"]):
        put(y, glock(nf(n), 0.6, 6), 0.9 + 0.05 * k, 0.12)
    return fade(y, 0.001, 0.3)


def big_order_bell() -> np.ndarray:
    y = buf(2.8)
    put(y, bell(nf("C5"), 2.6, 0.9), 0, 0.8)
    put(y, bell(nf("C5"), 2.2, 0.9), 0.55, 0.65)
    horn = music.lead_horn()
    for k, (n, d) in enumerate([("C5", 0.1), ("C5", 0.1), ("F5", 0.12), ("A5", 0.5)]):
        put(y, horn.play(nf(n), d, 1.2), 1.0 + [0, 0.14, 0.28, 0.44][k], 1.0)
    put(y, music.tuba().play(nf("F2"), 0.5), 1.44, 0.8)
    return fade(y, 0.001, 0.3)


def fanfare() -> np.ndarray:
    y = buf(2.4)
    brass = Add([1 / k ** 0.8 for k in range(1, 14)], a=0.015, d=0.1, s=0.8, r=0.2, vibrato=(5, 0.12),
                cutoff=3400, gain=0.3, bright_attack=1.8)
    seq = [("C5", 0.0, 0.1), ("F5", 0.12, 0.1), ("A5", 0.24, 0.1), ("C6", 0.36, 0.9)]
    for n, tm, d in seq:
        put(y, brass.play(nf(n), d), tm, 1.0)
    for n in ("F4", "A4", "C5"):
        put(y, brass.play(nf(n), 0.9), 0.36, 0.45)
    put(y, music.tuba().play(nf("F2"), 0.9), 0.36, 0.9)
    put(y, shaped_noise(1.8, 7000, 0.9, lambda t: np.exp(-t * 2.2)), 0.36, 0.25)
    put(y, music.crowd_cheer(1.2), 0.4, 0.3)
    return fade(y, 0.001, 0.4)


def order_tick() -> np.ndarray:
    return trim(wood(1550, 0.12, 65, 0.4))


def order_fizzle() -> np.ndarray:
    y = buf(2.2)
    tb = Add([1 / k for k in range(1, 12)], a=0.03, d=0.1, s=0.85, r=0.12, vibrato=(5.5, 0.25), cutoff=2800, gain=0.5)
    for k, (n, d) in enumerate([("C4", 0.32), ("B3", 0.32), ("Bb3", 0.32), ("A3", 0.9)]):
        note = tb.play(nf(n), d)
        tt = tvec(len(note))
        wah = lp(note, 600) + (note - lp(note, 600)) * (0.3 + 0.7 * np.sin(np.pi * np.clip(tt / (d + 0.1), 0, 1)))
        put(y, wah, 0.36 * k, 1.0)
    return fade(y, 0.001, 0.3)


def upgrade() -> np.ndarray:
    y = buf(1.5)
    put(y, shaped_noise(0.6, lambda t: 400 * (3000 / 400) ** np.clip(t / 0.5, 0, 1), 0.8,
                        lambda t: np.sin(np.pi * np.clip(t / 0.6, 0, 1))), 0, 0.35)
    for k, n in enumerate(["F5", "A5", "C6", "F6", "A6", "C7"]):
        put(y, glock(nf(n), 0.6, 6), 0.05 * k, 0.3)
    for n in ("F5", "A5", "C6", "F6"):
        put(y, bell(nf(n), 1.2, 2.2, 0.6), 0.36, 0.14)
    put(y, thump(150, 60, 0.3, 14), 0.36, 0.4)
    return fade(y, 0.001, 0.25)


def click() -> np.ndarray:
    y = buf(0.06)
    put(y, wood(1900, 0.05, 90, 0.5), 0, 1.0)
    return fade(y, 0.0002, 0.01)


def deny() -> np.ndarray:
    y = buf(0.36)
    i = Add([1, 0.5, 0.35, 0.2, 0.1], a=0.005, d=0.08, s=0.5, r=0.06, gain=0.6, cutoff=3000)
    put(y, i.play(nf("A4"), 0.08), 0, 1)
    put(y, i.play(nf("F4"), 0.14), 0.12, 1)
    return fade(y, 0.0005, 0.05)


# ================================================================ ambience (seamless loops)
def bird_phrase() -> np.ndarray:
    k = rng.integers(0, 3)
    parts = []
    for i in range(rng.integers(3, 7)):
        f0 = rng.uniform(2800, 4600)
        f1 = f0 * rng.uniform(0.7, 1.35)
        parts += [glide_tone(f0, f1, rng.uniform(0.035, 0.09), (1, 0.08), a=0.004, r=0.015, vib=(30, 0.8) if k == 1 else None),
                  np.zeros(int(rng.uniform(0.02, 0.09) * SR))]
    return np.concatenate(parts)


def amb_country(sec: float = 30.0) -> np.ndarray:
    L = sec + 2
    y = shaped_noise(L, lambda t: 420 + 120 * np.sin(2 * np.pi * t / 15), 1.0,
                     lambda t: 0.55 + 0.3 * np.sin(2 * np.pi * t / 10) + 0.15 * np.sin(2 * np.pi * t / 6 + 1))
    out = seamless(y, 2.0) * 0.6
    for k in range(16):
        put_wrap(out, bird_phrase(), rng.uniform(0, sec), rng.uniform(0.05, 0.16))
    put_wrap(out, lp(np.concatenate([coo(1.0), np.zeros(int(0.3 * SR)), coo(0.97)]), 3000), 21.0, 0.12)  # a far pigeon
    return out


def amb_high(sec: float = 20.0) -> np.ndarray:
    L = sec + 2
    y = shaped_noise(L, lambda t: 650 + 300 * np.sin(2 * np.pi * t / 10) + 150 * np.sin(2 * np.pi * t / 4 + 2), 1.3,
                     lambda t: 0.5 + 0.35 * np.sin(2 * np.pi * t / 5) ** 2 + 0.15 * np.sin(2 * np.pi * t / 2.5 + 1))
    y += shaped_noise(L, lambda t: 2400 + 500 * np.sin(2 * np.pi * t / 5), 0.2,
                      lambda t: 0.5 + 0.5 * np.sin(2 * np.pi * t / 5 + 2)) * 0.05
    return seamless(y, 2.0)


def amb_town(sec: float = 24.0) -> np.ndarray:
    out = buf(sec)
    names = list(VOICE)
    for k in range(70):                                     # a far murmur of townsfolk
        p = VOICE[names[k % len(names)]]
        f0 = p["f0"] * rng.uniform(0.85, 1.2)
        syl = syllable(f0, f0 * rng.uniform(0.85, 1.15), rng.uniform(0.08, 0.2), rng.choice(p["vow"]), p["fs"],
                       None, 0.05)
        put_wrap(out, syl, rng.uniform(0, sec), rng.uniform(0.03, 0.08))
    out = circular(lambda v: lp(v, 1600), out)
    for k in range(10):
        put_wrap(out, wood(rng.uniform(250, 600), 0.12, 30, 0.7), rng.uniform(0, sec), rng.uniform(0.02, 0.05))
    for k in range(4):
        put_wrap(out, glock(nf(rng.choice(["F5", "A5", "C6"])), 0.6, 6), rng.uniform(0, sec), 0.02)
    bed = seamless(shaped_noise(sec + 1, 350, 1.0) * 0.08, 1.0)
    return _wrap_reverb(out + bed, 0.25)


def _wrap_reverb(x: np.ndarray, amt: float) -> np.ndarray:
    y = synth.reverb(x, amt)
    out = y[: len(x)].copy()
    spill = y[len(x):]
    out[: len(spill)] += spill[: len(out)]
    return out


def gull() -> np.ndarray:
    n = int(0.5 * SR)
    t = tvec(n)
    f = 1500 * (1100 / 1500) ** (t / 0.5) * (1 + 0.08 * np.sin(np.pi * t / 0.5))
    from dsp import additive
    y = additive(f, n, [1, 0.5, 0.25, 0.1]) * (1 - 0.5 * (0.5 + 0.5 * np.sin(2 * np.pi * 70 * t)))
    return y * np.minimum(t / 0.02, 1) * np.clip((0.5 - t) / 0.2, 0, 1)


def amb_sea(sec: float = 24.0) -> np.ndarray:
    out = buf(sec)
    period = sec / 4
    for k in range(4):
        w = shaped_noise(period * 1.6, lambda t: 300 + 500 * np.sin(np.pi * np.clip(t / (period * 1.6), 0, 1)), 1.4,
                         lambda t: np.sin(np.pi * np.clip(t / (period * 1.6), 0, 1)) ** 2)
        w += shaped_noise(period * 1.6, 3500, 1.0, lambda t: np.clip(np.sin(np.pi * np.clip(t / (period * 1.6) * 1.4 - 0.3, 0, 1)), 0, 1) ** 3) * 0.3
        put_wrap(out, w, k * period + rng.uniform(-0.4, 0.4), rng.uniform(0.75, 1.0))
    for tm in (3.0, 4.1, 13.5, 19.2):
        put_wrap(out, gull(), tm, rng.uniform(0.06, 0.11))
    put_wrap(out, bell(nf("A4"), 2.5, 1.2), 9.0, 0.05)
    return _wrap_reverb(out, 0.15)


# ================================================================ the list
# name: (file, kind, bus, build). kind: sfx (one-shot) | loop | music. bus decides the baked loudness.
TARGET = {"key": -11.0, "voice": -13.0, "react": -14.5, "sfx": -15.0, "soft": -19.0,
          "music": -19.5, "wind": -24.0, "amb": -28.0}

SOUNDS = {
    # music (Lib.Sfx.PlayMusic)
    "LowSky": ("music_low_sky.ogg", "music", "music", music.low_sky),
    "HighSky": ("music_high_sky.ogg", "music", "music", music.high_sky),
    "BigOrder": ("music_big_order.ogg", "music", "music", music.big_order),
    "Town_Crumbsby": ("music_town_crumbsby.ogg", "music", "music", lambda: music.town("Crumbsby")),
    "Town_Millwhistle": ("music_town_millwhistle.ogg", "music", "music", lambda: music.town("Millwhistle")),
    "Town_Gullhaven": ("music_town_gullhaven.ogg", "music", "music", lambda: music.town("Gullhaven")),
    "Town_Saucerton": ("music_town_saucerton.ogg", "music", "music", lambda: music.town("Saucerton")),
    "Town_Rindleford": ("music_town_rindleford.ogg", "music", "music", lambda: music.town("Rindleford")),
    # flight
    "FlapLight": ("flap_light.ogg", "sfx", "soft", lambda: flap(False)),
    "FlapHeavy": ("flap_heavy.ogg", "sfx", "soft", lambda: flap(True)),
    "Dash": ("dash.ogg", "sfx", "sfx", dash),
    "RibbonEnter": ("ribbon_enter.ogg", "sfx", "sfx", ribbon_enter),
    "Coo": ("coo.ogg", "sfx", "sfx", coo),
    "Puffed": ("puffed.ogg", "sfx", "sfx", lambda: coo(0.9, tired=True)),
    "HomeWhoosh": ("home_whoosh.ogg", "sfx", "sfx", home_whoosh),
    "Splash": ("splash.ogg", "sfx", "sfx", splash),
    # trade
    "SellCrate": ("sell_crate.ogg", "sfx", "soft", sell_crate),
    "SellStamp": ("sell_stamp.ogg", "sfx", "key", sell_stamp),
    "CrateStack": ("crate_stack.ogg", "sfx", "sfx", crate_stack),
    "Coins": ("coins.ogg", "sfx", "sfx", coins),
    # mail
    "TubeClick": ("tube_click.ogg", "sfx", "sfx", tube_click),
    "Paper": ("paper.ogg", "sfx", "soft", paper),
    "Shutters": ("shutters.ogg", "sfx", "sfx", shutters),
    "Delivered": ("delivered.ogg", "sfx", "key", delivered),
    # voices (one per personality)
    **{f"Voice_{p}": (f"voice_{p}.ogg", "sfx", "voice", (lambda p=p: voice(p))) for p in VOICE},
    # reactions (Theme.Reactions keys)
    "React_Cheer": ("react_cheer.ogg", "sfx", "react", react_cheer),
    "React_Gasp": ("react_gasp.ogg", "sfx", "react", react_gasp),
    "React_Stomp": ("react_stomp.ogg", "sfx", "react", react_stomp),
    "React_Faint": ("react_faint.ogg", "sfx", "react", react_faint),
    "React_Laugh": ("react_laugh.ogg", "sfx", "react", react_laugh),
    "React_HappyCry": ("react_happycry.ogg", "sfx", "react", react_happycry),
    "React_Deadpan": ("react_deadpan.ogg", "sfx", "soft", react_deadpan),
    "React_Sniff": ("react_sniff.ogg", "sfx", "react", react_sniff),
    # danger
    "HawkScreech": ("hawk_screech.ogg", "sfx", "key", hawk_screech),
    "HawkDive": ("hawk_dive.ogg", "sfx", "sfx", hawk_dive),
    "Dodge": ("dodge.ogg", "sfx", "key", dodge),
    "Bonk": ("bonk.ogg", "sfx", "key", bonk),
    "CrateTumble": ("crate_tumble.ogg", "sfx", "sfx", crate_tumble),
    "Catch": ("catch.ogg", "sfx", "sfx", catch),
    "Shatter": ("shatter.ogg", "sfx", "sfx", shatter),
    "Ting": ("ting.ogg", "sfx", "key", ting),
    "Dizzy": ("dizzy.ogg", "sfx", "sfx", dizzy),
    "Yoink": ("yoink.ogg", "sfx", "sfx", yoink),
    # events and UI
    "FlashBell": ("flash_bell.ogg", "sfx", "key", flash_bell),
    "Bell": ("big_order_bell.ogg", "sfx", "key", big_order_bell),
    "Fanfare": ("fanfare.ogg", "sfx", "key", fanfare),
    "OrderTick": ("order_tick.ogg", "sfx", "soft", order_tick),
    "OrderFizzle": ("order_fizzle.ogg", "sfx", "sfx", order_fizzle),
    "StoryFinale": ("story_finale.ogg", "sfx", "key", music.story_finale),
    "Upgrade": ("upgrade.ogg", "sfx", "sfx", upgrade),
    "Click": ("click.ogg", "sfx", "soft", click),
    "Deny": ("deny.ogg", "sfx", "soft", deny),
    # loops (the client makes Looped Sounds)
    "Wind": ("loop_wind.ogg", "loop", "wind", wind_loop),
    "Ribbon": ("loop_ribbon.ogg", "loop", "wind", ribbon_loop),
    "AmbCountry": ("amb_country.ogg", "loop", "amb", amb_country),
    "AmbHigh": ("amb_high.ogg", "loop", "amb", amb_high),
    "AmbTown": ("amb_town.ogg", "loop", "amb", amb_town),
    "AmbSea": ("amb_sea.ogg", "loop", "amb", amb_sea),
}


def render(name: str) -> dict:
    file, kind, bus, build = SOUNDS[name]
    x = np.asarray(build(), dtype=float)
    looped = kind in ("music", "loop")
    if not looped:
        x = trim(x, -62)
    y, info = level(x, TARGET[bus], "integrated" if looped else "short",
                    max_limit_db=2.0 if looped else 4.0)
    peak = float(np.max(np.abs(y)))
    synth.export(y, HERE / file, peak_db=20 * np.log10(peak))
    return {"name": name, "file": file, "kind": kind, "bus": bus, "seconds": round(len(y) / SR, 3), **info}


def main(argv: list[str]) -> None:
    names = argv or list(SOUNDS)
    man_path = HERE / "manifest.json"
    man = json.loads(man_path.read_text()) if man_path.exists() else {}
    for n in names:
        man[n] = render(n)
        r = man[n]
        print(f"  {n:18s} {r['bus']:6s} {r['seconds']:6.2f}s  loud {r['got']:6.1f} (target {r['target']})  "
              f"peak {r['peak']:5.1f}  limited {r['limited_pct']}%")
    man_path.write_text(json.dumps({k: man[k] for k in SOUNDS if k in man}, indent=1))


if __name__ == "__main__":
    main(sys.argv[1:])
