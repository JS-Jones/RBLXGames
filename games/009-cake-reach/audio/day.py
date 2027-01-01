"""Cake Too Far (009): the lazy day's sounds (design/acts.md "New sounds"). Imported by compose.py.

All cute, soft and short, original synthesis on cute.py / dsp.py. Three groups:
- effects for the 15 scenes (line, cat, blower, castors, tray, rope, corks, candles, the clock, standing up, the door);
- the lore (design/lore.md): gentle and a little uncanny, never scary. `marigold()` is built as a hum of the main
  tune's first phrase and then reversed, so playing the file backwards hums the tune;
- music: our own birthday tune (hummed), the music box loops (the main tune losing one note per chapter) and Dawn.
Loops are built with put_wrap and circular filters, so the seam is continuous.
"""

from __future__ import annotations

import numpy as np

from cute import (HUM, boing, bloop, cvoice, kalimba, marimba, nf, rev, sine_f, slide_whistle, smooth_env,
                  soft_noise, squeak, tinkle, toy_glock, uke)
from dsp import (SR, Add, Pluck, bandpass, buf, circular, hp, lp, noise, partials, put, put_wrap, resonator,
                 shaped_noise, synth, tvec, wood)
import music
from music import A_CH, A_MEL, B_CH, B_MEL, CHORD, clarinet, third_below


def slow_wander(n: int, hz: float, seed: int) -> np.ndarray:
    r = np.random.default_rng(seed)
    k = max(2, int(n / SR * hz) + 2)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), r.uniform(-1, 1, k))


def loop_noise(n: int, seed: int) -> np.ndarray:
    return np.random.default_rng(seed).standard_normal(n)


def creak(d: float, f_a: float, f_b: float, rate_a: float, rate_b: float, seed: int = 1) -> np.ndarray:
    """A soft wooden creak: a low tone gated by smooth stick-slip pulses (no sharp edges), lowpassed."""
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    f = f_a * (f_b / f_a) ** x * 2 ** (0.3 * slow_wander(n, 8, seed) / 12)
    rate = rate_a + (rate_b - rate_a) * x
    ph = np.cumsum(rate) / SR
    pulse = (0.5 - 0.5 * np.cos(2 * np.pi * (ph % 1))) ** 3
    y = sine_f(f, [1, 0.45, 0.25, 0.12]) * (0.25 + 0.75 * pulse)
    y = resonator(y, f_a * 2.2, 2) * 0.4 + y
    return lp(y * smooth_env(n, 0.05, 0.08), 1700)


def paw(seed: int) -> np.ndarray:
    """One soft paw on a rug: a muffled pat."""
    r = np.random.default_rng(seed)
    k = int(0.05 * SR)
    t = tvec(k)
    y = lp(noise(k), r.uniform(500, 800)) * np.exp(-t * 90)
    y += 0.5 * np.sin(2 * np.pi * r.uniform(150, 200) * t) * np.exp(-t * 70)
    return y * smooth_env(k, 0.002, 0.02)


def reversed_bell(f0: float, d: float = 0.6) -> np.ndarray:
    """A glockenspiel note played backwards: a soft swell (gentle, a little uncanny)."""
    y = toy_glock(f0, d, 5)
    return y[::-1] * smooth_env(len(y), 0.01, 0.01)


# ================================================================ effects
def line_cast() -> np.ndarray:          # a rod swish, a little line "zing", the reel ticking out
    out = buf(0.8)
    d = 0.25
    put(out, shaped_noise(d, lambda t: 500 + 1800 * t / d, 0.5, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2) * 0.35, 0)
    put(out, slide_whistle(700, 1300, 0.35, 0.7) * 0.12, 0.08)
    for i in range(8):
        put(out, wood(2300, 0.03, 160, 0.05) * 0.22 * (1 - i / 9), 0.14 + i * 0.045 * (1 + i * 0.08))
    return rev(out, 0.1, 0.4, 0.2)


def line_reel(sec: float = 1.0) -> np.ndarray:   # LOOP: reel ratchet, 12 soft ticks a second, a small whirr
    out = buf(sec)
    n = len(out)
    for i in range(12):
        put_wrap(out, wood(2100 if i % 2 else 1900, 0.04, 140, 0.04) * (0.3 + 0.05 * (i % 3)), i * sec / 12)
    t = tvec(n)
    whirr = sine_f(np.full(n, 180.0), [1, 0.3]) * (0.6 + 0.4 * np.sin(2 * np.pi * 12 * t) ** 2) * 0.04
    hiss = circular(lambda z: bandpass(z, 600, 2000), loop_noise(n, 1101)) * 0.02
    return circular(lambda z: lp(z, 6000), out + whirr + hiss)


def line_snap() -> np.ndarray:          # the line gives: a soft "pyoing" and a little slide down
    out = buf(0.7)
    put(out, uke(nf("E5"), 0.35, 0.3) * 0.5, 0)
    put(out, boing(nf("A5"), 0.35, 3.0, 18) * 0.35, 0.0)
    put(out, slide_whistle(900, 380, 0.3, 0.8) * 0.25, 0.08)
    return rev(out, 0.1, 0.4, 0.2)


def hook_set() -> np.ndarray:           # the hook takes hold: a brass "tik" and a happy blip
    out = buf(0.4)
    put(out, wood(1800, 0.04, 120, 0.05) * 0.5, 0)
    put(out, tinkle(2200, 0.25, 14) * 0.2, 0.005)
    put(out, kalimba(nf("C6"), 0.3, 9) * 0.35, 0.05)
    put(out, kalimba(nf("G6"), 0.3, 9) * 0.25, 0.11)
    return out


def curtain_swish() -> np.ndarray:      # soft fabric, little brass rings sliding along the pole
    out = buf(0.9)
    d = 0.6
    put(out, shaped_noise(d, lambda t: 600 + 1100 * t / d, 0.7, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5) * 0.45, 0)
    r = np.random.default_rng(1201)
    for i in range(6):
        put(out, tinkle(r.uniform(1900, 2500), 0.2, 16) * 0.07, 0.06 + i * 0.07 + r.uniform(-0.01, 0.01))
    return lp(out, 5000)


def cat_patter(sec: float = 1.0) -> np.ndarray:   # LOOP: four soft paws per stride, four strides a second
    out = buf(sec)
    r = np.random.default_rng(1301)
    for s in range(4):   # strides 0.24 s apart from 0.02 s: the seam itself stays quiet (cleaner in Vorbis)
        for j, (dt, g) in enumerate(((0.0, 1.0), (0.055, 0.7), (0.125, 0.9), (0.18, 0.65))):
            put_wrap(out, paw(1300 + s * 4 + j), 0.02 + s * 0.24 * sec + dt + r.uniform(-0.004, 0.004), g * r.uniform(0.85, 1))
    return circular(lambda z: lp(z, 2500), out)


def cat_pounce() -> np.ndarray:         # "mrrp!" and a soft landing
    out = buf(0.6)
    y = cvoice(0.2, ["m", "a"], at=(0.35,), f0=620, fs=1.55, hop=4, hop_at=0.3, vib=0.6, vib_hz=28,
               a=0.02, r=0.05, seed=1401)
    put(out, y * 0.8, 0)
    put(out, paw(1402) * 0.9, 0.3)
    put(out, paw(1403) * 0.7, 0.33)
    return rev(out, 0.08, 0.4, 0.2)


def cat_purr(sec: float = 2.0) -> np.ndarray:     # LOOP: a purr, breathing in (soft) and out, 25 pulses a second
    n = int(sec * SR)
    t = tvec(n)
    breath = 0.55 + 0.45 * np.sin(np.pi * t / sec) ** 2        # one breath per loop, continuous at the seam
    pulse = (0.5 - 0.5 * np.cos(2 * np.pi * 25 * t)) ** 2
    rough = circular(lambda z: lp(z, 420), loop_noise(n, 1501))
    rough /= np.max(np.abs(rough))
    tone = np.sin(2 * np.pi * 50 * t) * 0.5 + np.sin(2 * np.pi * 100 * t) * 0.25
    return circular(lambda z: lp(hp(z, 40), 900), (rough * 0.7 + tone * 0.4) * pulse * breath)


def toy_in() -> np.ndarray:             # a toy drops into the box: a wooden clonk and a kalimba "ta-da"
    out = buf(0.7)
    put(out, marimba(nf("G3"), 0.3, 14) * 0.6, 0)
    put(out, wood(500, 0.1, 50, 0.1) * 0.3, 0)
    put(out, kalimba(nf("C6"), 0.35, 8) * 0.35, 0.12)
    put(out, kalimba(nf("E6"), 0.45, 6) * 0.35, 0.22)
    return rev(out, 0.1, 0.4, 0.2)


def blower(sec: float = 1.5) -> np.ndarray:       # LOOP: a fat little fan, a soft putter; pitch follows the puff
    n = int(sec * SR)
    t = tvec(n)
    air = circular(lambda z: lp(bandpass(z, 350, 1600), 2200), loop_noise(n, 1601))
    air /= np.max(np.abs(air))
    putter = 0.75 + 0.25 * np.sin(2 * np.pi * 20 * t)
    motor = sine_f(np.full(n, 120.0), [1, 0.5, 0.25, 0.1]) * (0.8 + 0.2 * np.sin(2 * np.pi * 20 * t))
    wob = 0.9 + 0.1 * np.sin(2 * np.pi * t / sec)
    return circular(lambda z: lp(z, 2600), (air * 0.6 + motor * 0.18) * putter * wob)


def castor_roll(sec: float = 1.2) -> np.ndarray:  # LOOP: brass castors on floorboards, a tick each turn
    n = int(sec * SR)
    rumble = circular(lambda z: lp(hp(z, 60), 380), loop_noise(n, 1701))
    rumble /= np.max(np.abs(rumble))
    out = rumble * 0.5
    for i in range(4):
        put_wrap(out, wood(900 + 80 * (i % 2), 0.05, 90, 0.2) * 0.35, i * sec / 4 + 0.02)
    put_wrap(out, squeak(1100, 0.12, 2, -1, seed=1702) * 0.05, 0.55)
    return circular(lambda z: lp(z, 3000), out)


def cup_rattle() -> np.ndarray:         # cups chattering on the tray: tink-tik-tink
    out = buf(0.55)
    r = np.random.default_rng(1801)
    for i in range(6):
        put(out, tinkle(r.uniform(2300, 3000), 0.18, 18) * (0.3 - i * 0.04), i * 0.055 + r.uniform(0, 0.012))
    put(out, marimba(nf("E5"), 0.2, 20) * 0.12, 0.0)
    return lp(out, 5500)


def snore(sec: float = 3.2) -> np.ndarray:        # LOOP (tiny): a small "hnk" in, a little whistle out
    out = buf(sec)
    inh = cvoice(0.7, HUM, f0=190, contour=lambda x: 2.5 * x, vib=0.5, vib_hz=22, a=0.2, r=0.2, seed=1901)
    put_wrap(out, inh * 0.5, 0.1)
    put_wrap(out, soft_noise(0.7, 300, 1200, 0.25, 0.25) * 0.08, 0.1)
    put_wrap(out, slide_whistle(1250, 950, 0.8, 1.0, 0.05) * 0.16, 1.4)
    put_wrap(out, soft_noise(1.0, 500, 2000, 0.2, 0.5) * 0.1, 1.35)
    return circular(lambda z: lp(z, 3500), out)


def rope_creak() -> np.ndarray:         # a slow, soft "eeerk" of rope on the pulley
    y = creak(0.7, 250, 215, 32, 22, seed=2001)
    y = y + 0.05 * np.max(np.abs(y)) * soft_noise(0.7, 800, 2500, 0.1, 0.2)[: len(y)]
    return rev(y, 0.12, 0.4, 0.2)


def high_note(k: int) -> np.ndarray:    # Dolores: a silly, soft opera "laaa~", three notes rising (C5, E5, G5)
    f0 = nf(["C5", "E5", "G5"][k])
    d = 1.1
    y = cvoice(d, ["a", "o"], at=(0.75,), on="y" if k == 1 else None, f0=f0, fs=1.12,
               contour=lambda x: -3 * np.exp(-x * 14) - 1.5 * np.clip((x - 0.82) / 0.18, 0, 1) ** 2,
               vib=0.7, vib_hz=5.6, a=0.06, r=0.18, seed=2101 + k)
    return rev(y, 0.22, 0.7, 0.4)


def cork_pop() -> np.ndarray:           # a round "pop!", a little fizz, a tiny ping
    out = buf(0.5)
    put(out, bloop(1200, 420, 0.07) * 0.8, 0)
    put(out, wood(600, 0.05, 80, 0.2) * 0.3, 0)
    put(out, soft_noise(0.35, 2500, 5000, 0.01, 0.3) * 0.05, 0.03)
    put(out, kalimba(nf("A6"), 0.25, 12) * 0.15, 0.05)
    return lp(out, 6000)


def book_topple() -> np.ndarray:        # one book on end tipping into the next: a soft "tok"
    out = buf(0.3)
    put(out, wood(700, 0.12, 45, 0.15) * 0.6, 0)
    put(out, marimba(nf("D5"), 0.2, 18) * 0.25, 0)
    return out


def switch_click() -> np.ndarray:       # a brass switch: "tk-chk" and a low "bmp"
    out = buf(0.25)
    put(out, wood(2400, 0.03, 200, 0.05) * 0.5, 0)
    put(out, wood(1700, 0.04, 160, 0.05) * 0.55, 0.035)
    put(out, bloop(260, 160, 0.1) * 0.25, 0.035)
    return lp(out, 6000)


def candle_puff() -> np.ndarray:        # a little "fff" and a tiny "pyu" as the flame goes
    out = buf(0.6)
    d = 0.25
    put(out, shaped_noise(d, 900, 0.8, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2) * 0.35, 0)
    put(out, slide_whistle(950, 420, 0.18, 0.8) * 0.2, 0.18)
    put(out, soft_noise(0.3, 300, 1200, 0.05, 0.2) * 0.05, 0.25)
    return out


def party_blower() -> np.ndarray:       # a party horn unrolling: "pwee-eep", then rolling back "ooo"
    d = 0.8
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    semis = 8 * np.clip(x / 0.25, 0, 1) ** 0.6 - 5 * np.clip((x - 0.7) / 0.3, 0, 1) ** 1.5
    f = 330 * 2 ** ((semis + 0.15 * np.sin(2 * np.pi * 17 * t)) / 12)
    y = sine_f(f, [1, 0.5, 0.3, 0.16, 0.08])
    y = lp(y, 2600) * smooth_env(n, 0.02, 0.1)
    y += 0.04 * soft_noise(d, 1500, 4000, 0.01, 0.1)[:n]
    return y


def clock_wind() -> np.ndarray:         # 2.5 s: the hands spin back; soft ticks speed up and settle, a chime at eight
    out = buf(2.8)
    tm, i = 0.0, 0
    while tm < 1.85:
        rate = 6 + 26 * np.sin(np.pi * min(tm / 1.85, 1)) ** 1.2
        put(out, wood(2000 if i % 2 else 1650, 0.03, 180, 0.05) * 0.22, tm)
        tm += 1 / rate
        i += 1
    # a backwards sparkle falling through F D C A (the notes the music box loses)
    for j, n in enumerate(["F6", "D6", "C6", "A5"]):
        put(out, reversed_bell(nf(n), 0.5) * 0.25, 0.2 + j * 0.36)
    put(out, soft_noise(1.8, 700, 2500, 0.3, 0.5) * 0.04, 0.05)
    put(out, toy_glock(nf("F5"), 0.6, 4.5) * 0.35, 1.9)
    y = rev(out, 0.16, 0.6, 0.0)[: int(2.5 * SR)]
    return y * smooth_env(len(y), 0.002, 0.15)


def stand_up() -> np.ndarray:           # 3 s: the chair lets him go with a slow creak, then a happy long sigh
    out = buf(3.2)
    put(out, creak(1.5, 190, 250, 16, 30, seed=2201) * 0.55, 0.0)
    put(out, creak(0.35, 260, 240, 30, 24, seed=2202) * 0.35, 1.6)
    s = cvoice(1.05, ["ah", "u"], at=(0.65,), on="h", f0=370, contour=lambda x: 2 - 7 * x ** 0.9, vib=0.12,
               a=0.08, r=0.3, air=0.07, seed=2203)
    put(out, s * 0.9, 1.95)
    return rev(out, 0.12, 0.5, 0.2)


def door_open() -> np.ndarray:          # a latch, a gentle hinge, fresh air coming in
    out = buf(1.8)
    put(out, wood(1500, 0.04, 140, 0.1) * 0.45, 0)
    put(out, wood(1200, 0.05, 120, 0.1) * 0.35, 0.05)
    put(out, creak(0.8, 330, 290, 26, 18, seed=2301) * 0.25, 0.12)
    d = 1.3
    put(out, shaped_noise(d, lambda t: 400 + 400 * np.sin(np.pi * np.clip(t / d, 0, 1)), 0.6,
                          lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2) * 0.3, 0.35)
    return rev(out, 0.12, 0.6, 0.2)


# ================================================================ lore (gentle, a little uncanny)
def old_ring() -> np.ndarray:           # 2 s: two thin old gongs (F6 and D6) struck by a slow clapper, slightly flat
    out = buf(2.0)
    for b0 in (0.0, 1.0):
        tm, i = 0.0, 0
        while tm < 0.7:
            f = nf("F6" if i % 2 == 0 else "D6") * 2 ** (-0.25 / 12)
            y = partials(f, 0.3, [1, 2.76, 5.4], [1, 0.22, 0.05], [9, 20, 40], 0.002)
            put(out, y * smooth_env(len(y), 0.002, 0.03) * 0.3 * (0.7 + 0.3 * np.sin(np.pi * tm / 0.7)), b0 + tm)
            tm += 1 / 12
            i += 1
    t = tvec(len(out))
    out *= 1 + 0.08 * np.sin(2 * np.pi * 0.7 * t)          # a little wow, like an old line
    return lp(hp(rev(out, 0.1, 0.5, 0.0), 500), 4200)


def crackle() -> np.ndarray:            # 4 s: wind on a telephone line, a wire singing, a few soft crackles
    d = 4.0
    n = int(d * SR)
    t = tvec(n)
    wind = shaped_noise(d, lambda tt: 650 + 250 * np.sin(2 * np.pi * tt / 2.7), 0.5,
                        lambda tt: 0.6 + 0.4 * np.sin(2 * np.pi * tt / 3.3 + 1) ** 2)
    f = 880 * 2 ** (0.4 * slow_wander(n, 1.5, 2401) / 12)
    wire = sine_f(f, [1, 0.1]) * (0.5 + 0.5 * slow_wander(n, 0.8, 2402) ** 2) * 0.08
    out = wind * 0.5 + wire
    r = np.random.default_rng(2403)
    tm = 0.1
    while tm < d - 0.1:
        k = int(r.uniform(0.002, 0.005) * SR)
        c = lp(bandpass(noise(k), 800, 2600), 2600) * np.hanning(k)
        put(out, c, tm, r.uniform(0.04, 0.12))
        tm += r.exponential(0.16)
    out = lp(hp(out, 300), 3400) * smooth_env(n, 0.5, 0.6)
    return out


def foghorn() -> np.ndarray:            # soft and far: a low "hooo" that sinks a little at the end
    d = 2.6
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    f = nf("F2") * 2 ** ((-1.2 * np.clip((x - 0.8) / 0.2, 0, 1) ** 2) / 12)
    y = sine_f(f, [1 / k for k in range(1, 10)])
    y = lp(y, 520) * smooth_env(n, 0.45, 0.7)
    y += 0.03 * shaped_noise(d, 400, 0.8, lambda tt: np.sin(np.pi * np.clip(tt / d, 0, 1)))[:n]
    return synth.reverb(np.concatenate([np.zeros(int(0.05 * SR)), y, np.zeros(int(1.2 * SR))]), 0.45, 1.2)


PHRASE = ["A4:1", "C5:1", "F5:1", "E5:2", "D5:1", "C5:1", "Bb4:1", "G4:1", "C5:3"]   # Mortimer's Waltz, bars 1-4
MARIGOLD_BEAT = 0.3


def marigold_hum() -> np.ndarray:
    """The hidden message, the right way round: a small puffin humming the main tune's first phrase, 'la-m' per note."""
    vowels = ["a", "o", "i", "u", "e", "a", "o", "i", "u"]
    tot = sum(float(tok.split(":")[1]) for tok in PHRASE) * MARIGOLD_BEAT
    out = buf(tot + 0.15)
    beat = 0.0
    for i, tok in enumerate(PHRASE):
        n, L = tok.split(":")
        L = float(L)
        d = L * MARIGOLD_BEAT * 0.93
        y = cvoice(d, [vowels[i], HUM], at=(0.45,), f0=nf(n), fs=1.5, hop=0.0, scoop=-0.8, vib=0.18, vib_hz=5.5,
                   a=0.03, r=0.12 if L > 1 else 0.06, seed=2500 + i)
        put(out, y, 0.1 + beat * MARIGOLD_BEAT)
        beat += L
    out = lp(hp(synth.reverb(out, 0.18, 0.4), 250), 3800)
    return out[: int(4.0 * SR)] * smooth_env(int(4.0 * SR), 0.005, 0.25)


def marigold() -> np.ndarray:           # 4 s of tender puffin babble: reversed, it hums the first phrase
    y = marigold_hum()[::-1]
    return y * smooth_env(len(y), 0.01, 0.01)


def draught_hum(sec: float = 12.0) -> np.ndarray:  # LOOP, barely there: cold air at the edges and a faint drone
    n = int(sec * SR)
    t = tvec(n)
    air = circular(lambda z: lp(bandpass(z, 250, 900), 1100), loop_noise(n, 2601))
    air /= np.max(np.abs(air))
    breathe = 0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / sec) ** 2
    # frequencies whole-numbered per 12 s so every sine closes at the seam; 174.5 vs 174.75 beats 3 times a loop
    drone = (np.sin(2 * np.pi * 174.5 * t) + np.sin(2 * np.pi * 174.75 * t)
             + 0.5 * np.sin(2 * np.pi * 261.75 * t)) * (0.6 + 0.4 * np.sin(2 * np.pi * t / sec + 0.5))
    return air * breathe * 0.7 + drone * 0.05


# ================================================================ music
def tine(f: float, dur: float = 2.2, decay: float = 1.7) -> np.ndarray:
    """A music-box comb tine: a pure note with a shimmer, a glassy second mode and the tiny pin tick."""
    y = partials(f, dur, [1, 1.0013, 4.1, 10.3], [1, 0.22, 0.09, 0.02], [decay, decay * 1.1, decay * 5, decay * 12],
                 0.0012)
    k = int(0.003 * SR)
    y[:k] += lp(bandpass(noise(k), 1500, 5000), 5000) * np.hanning(k) * 0.04
    y = y + 0.1 * resonator(y, 520, 2.5)
    return lp(y * smooth_env(len(y), 0.0012, 0.05), 7000)


MB_BPM = 90                      # 3/4: a bar is 2.0 s, 8 bars = 16.0 s
MB_BEAT = 60 / MB_BPM
MB_BAR = 3 * MB_BEAT
# the notes the music box loses, in order (bar, index in the bar): F5, D5, C5, A4 (one more per chapter)
MISSING = [(0, 2), (1, 1), (3, 0), (7, 0)]


def _mb_bar(out, b: int, t0: float, chord: str, mel: str | None, skip: set, r, vel: float = 1.0,
            mel_inst=None, extra=None) -> None:
    voicing, root, _ = CHORD[chord]
    arp = [synth.note_midi(root) + 24] + [synth.note_midi(v) + 12 for v in (voicing[0], voicing[1], voicing[2],
                                                                           voicing[1], voicing[0])]
    for j, m in enumerate(arp):
        f = 440 * 2 ** ((m - 69) / 12)
        put_wrap(out, tine(f, 1.4, 2.4), t0 + j * MB_BEAT / 2 + r.uniform(-0.004, 0.004),
                 vel * (0.34 if j == 0 else 0.2))
    if mel is None:
        return
    beat = 0.0
    for i, tok in enumerate(mel.split()):
        n, L = tok.split(":")
        L = float(L)
        jit = r.uniform(-0.005, 0.005)
        if n != "r" and (b, i) not in skip:
            put_wrap(out, tine(nf(n) * 2, 2.6, 1.5), t0 + beat * MB_BEAT + jit, vel * 0.55)
        if n != "r" and extra is not None:
            extra(b, i, n, t0 + beat * MB_BEAT, L)
        beat += L


def music_box(k: int) -> np.ndarray:
    """MusicBox k (1..5): 16.0 s seamless loop of the main tune's first 8 bars; k-1 notes of MISSING left out.
    Same seed, tempo and length for every k, so they swap in place."""
    out = buf(8 * MB_BAR)
    r = np.random.default_rng(2700)
    skip = set(MISSING[: k - 1])
    for b in range(8):
        _mb_bar(out, b, b * MB_BAR, A_CH[b], A_MEL[b], skip, r)
    out = circular(lambda z: synth.reverb(z, 0.2, 0.8), out)
    return circular(lambda z: lp(hp(z, 120), 8000), out)


def birthday_tune() -> np.ndarray:
    """12 s: our own birthday melody (F major, 4/4, 80 BPM), hummed by the friends in three voices over a soft uke.
    Scale degrees 1 3 5 6 5 3 | 4 6 8 7 | 6 5 4 3 2 5 | 3 2 7 1: not the well-known song (no repeated pickup, no 3/4)."""
    beat = 0.75
    mel = ["F4:0.5 A4:0.5 C5:1 D5:0.5 C5:0.5 A4:1", "Bb4:0.5 D5:0.5 F5:1 E5:1.5 r:0.5",
           "D5:0.5 C5:0.5 Bb4:0.5 A4:0.5 G4:1 C5:1", "A4:1 G4:0.5 E4:0.5 F4:1.6"]
    chords = [("F", "F"), ("Bb", "C7"), ("Gm", "C7"), ("F", "F")]
    out = buf(12.0)
    r = np.random.default_rng(2800)
    voices = [(0, 1.32, 1.0, 0), (-12, 1.05, 0.55, 1), ("third", 1.6, 0.4, 2)]   # (shift, formant scale, gain, id)
    for b, line in enumerate(mel):
        t0 = b * 4 * beat
        for half, ch in enumerate(chords[b]):
            for j, v in enumerate(CHORD[ch][0]):
                put(out, uke(nf(v), 0.9, 0.3) * 0.14, t0 + half * 2 * beat + 0.012 * j)
            put(out, uke(nf(CHORD[ch][1]) * 2, 0.9, 0.25) * 0.16, t0 + half * 2 * beat)
        bt = 0.0
        toks = line.split()
        for i, tok in enumerate(toks):
            n, L = tok.split(":")
            L = float(L)
            if n != "r":
                last = b == 3 and i == len(toks) - 1
                for shift, fs, g, vid in voices:
                    nn = third_below(n) if shift == "third" else n
                    f = nf(nn) * (2 ** (shift / 12) if isinstance(shift, int) else 1)
                    d = L * beat * (0.95 if last else 0.9)
                    y = cvoice(d, [HUM, "a"] if last else HUM, at=(0.35,) if last else (), f0=f, fs=fs, hop=0,
                               scoop=-1.0, vib=0.16 if L >= 1 else 0.08, vib_hz=5.2 + 0.3 * vid,
                               a=0.03, r=0.25 if last else 0.06, seed=2800 + 50 * vid + 10 * b + i)
                    put(out, y * g, t0 + bt * beat + r.uniform(-0.012, 0.012) + 0.01 * vid)
            bt += L
    out = rev(out, 0.18, 0.6, 0.0)
    return out * smooth_env(len(out), 0.005, 0.6)


def dawn() -> np.ndarray:
    """The secret ending, 40 s: the music box tune warms up and the four missing notes come back (doubled by a soft
    clarinet and glockenspiel), then a warm B section (clarinet, F major), a tag and a long F chord.
    Intro 1 bar | A 8 (music box, the notes return) | B 8 (clarinet) | tag 1 | F chord 2. 90 BPM, 3/4."""
    out = buf(40.0)
    r = np.random.default_rng(2900)
    cl = clarinet(0.28)
    pad = Add([1, 0.45, 0.25, 0.12, 0.06], a=0.7, d=0.3, s=0.85, r=1.0, detune=7, cutoff=2000, gain=0.07)
    bass = Pluck(bright=0.3, damp=0.995, gain=0.3, body=220, release=0.2)
    strum = Pluck(bright=0.45, damp=0.993, gain=0.12, body=500, release=0.05, sustain_cap=0.3)
    missing = set(MISSING)

    def chord_bed(t0, ch, bars=1.0, strums=False):
        voicing, root, fifth = CHORD[ch]
        for v in voicing:
            put(out, pad.play(nf(v), bars * MB_BAR * 0.98), t0)
        put(out, bass.play(nf(root) * 2, MB_BEAT * 1.6, 0.9), t0 + 0.01)
        if strums:
            for beat in (1, 2):
                for j, v in enumerate(voicing):
                    put(out, strum.play(nf(v) * 2, MB_BEAT * 0.5, 0.7), t0 + beat * MB_BEAT + 0.008 * j)

    def returning(b, i, n, t, L):
        if (b, i) in missing:          # the lost note comes back, warm
            put(out, cl.play(nf(n), L * MB_BEAT * 0.95, 0.75), t)
            put(out, toy_glock(nf(n) * 4, 1.2, 3.5) * 0.08, t + 0.01)

    # intro: the F chord breathes in, a rising sparkle
    chord_bed(0.0, "F")
    for j, n in enumerate(["C6", "F6", "A6"]):
        put(out, reversed_bell(nf(n), 0.5) * 0.08, 0.6 + j * 0.35)
    # A: the music box, the returning notes doubled
    for b in range(8):
        t0 = (1 + b) * MB_BAR
        chord_bed(t0, A_CH[b])
        box = buf(MB_BAR + 3.0)
        _mb_bar(box, b, 0.0, A_CH[b], A_MEL[b], set(), r, 1.0,
                extra=lambda bb, i, n, t, L, t0=t0: returning(bb, i, n, t0 + t, L))
        put(out, box[: len(box)], t0)
    # B: the warm half of B (F major), clarinet over music-box arpeggios and soft strums
    for j in range(8):
        b = 8 + j
        t0 = (9 + j) * MB_BAR
        ch = B_CH[b]
        chord_bed(t0, ch, strums=True)
        box = buf(MB_BAR + 3.0)
        _mb_bar(box, -1, 0.0, ch, None, set(), r, 0.7)
        put(out, box, t0)
        beat = 0.0
        for tok in B_MEL[b].split():
            n, L = tok.split(":")
            L = float(L)
            if n != "r":
                put(out, cl.play(nf(n), L * MB_BEAT * 0.95, 0.85), t0 + beat * MB_BEAT + r.uniform(-0.006, 0.006))
                if L >= 2:
                    put(out, tine(nf(n) * 2, 2.0, 1.6) * 0.25, t0 + beat * MB_BEAT)
            beat += L
    # tag: the hook's first three notes together, then the long F chord
    t0 = 17 * MB_BAR
    chord_bed(t0, "F")
    for i, n in enumerate(["A4", "C5", "F5"]):
        put(out, cl.play(nf(n), MB_BEAT * 0.95, 0.8), t0 + i * MB_BEAT)
        put(out, tine(nf(n) * 2, 2.0, 1.5) * 0.55, t0 + i * MB_BEAT)
        put(out, cl.play(nf(third_below(n)), MB_BEAT * 0.95, 0.45), t0 + i * MB_BEAT + 0.01)
    t0 = 18 * MB_BAR
    for v in ["A3", "C4", "F4"]:
        put(out, pad.play(nf(v), 3.0), t0)
    put(out, bass.play(nf("F2") * 2, 2.5, 0.9), t0)
    put(out, cl.play(nf("F5"), 2.6, 0.75), t0)
    put(out, cl.play(nf("A4"), 2.6, 0.45), t0 + 0.02)
    put(out, tine(nf("F6"), 3.0, 1.0) * 0.55, t0)
    for j, n in enumerate(["C6", "F6", "A6", "C7"]):
        put(out, toy_glock(nf(n), 1.5, 2.5) * 0.09, t0 + 0.5 + j * 0.18)
    out = synth.reverb(out, 0.2, 0.8)[: len(out)]
    out = lp(hp(out, 60), 8000)
    return out * smooth_env(len(out), 0.02, 1.4)


_ = music  # music.py is the main tune's home (imported for its melody, chords and clarinet)
