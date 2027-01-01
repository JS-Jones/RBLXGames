"""Cake Too Far (009): the cute sound set (owner, 2027-01-01: "all the noises cuter"). Imported by compose.py.

The voice is a small, soft, cuddly creature: rounded vowels, 290-380 Hz, soft attacks, a little pitch hop in each
syllable, steep harmonic roll-off (no buzz), almost no noise, no fry. Effects are toy-like: marimba, kalimba,
glockenspiel, squeaky toys, a slide whistle, soft plops. Everything is original synthesis (dsp.py + synth.py).
"""

from __future__ import annotations

import numpy as np

from dsp import (SR, VOWELS, bandpass, buf, circular, glock, hp, ks_pluck, lp, noise, partials, put, put_wrap,
                 resonator, shaped_noise, synth, tvec, wood)

R = np.random.default_rng(2027)


def nf(n: str) -> float:
    return synth.note_freq(n)


def smooth_env(n: int, a: float, r: float) -> np.ndarray:
    """Raised-cosine attack and release (soft, click-free)."""
    e = np.ones(n)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    na, nr = min(na, n // 2), min(nr, n // 2)
    e[:na] = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, na))
    e[-nr:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nr))
    return e


def rev(x: np.ndarray, amt: float = 0.14, size: float = 0.5, tail: float = 0.5) -> np.ndarray:
    return synth.reverb(np.concatenate([x, np.zeros(int(tail * SR))]), amt, size)


def sine_f(f: np.ndarray, amps=(1.0,)) -> np.ndarray:
    ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(a * np.sin((k + 1) * ph) for k, a in enumerate(amps))


# ================================================================ the voice
CV_FS = 1.32        # formant scale: a small creature
CV_F0 = 330.0       # speaking pitch (Hz)
HUM = "m"


def _vowel_filter(src: np.ndarray, v: str, fs: float) -> np.ndarray:
    if v == HUM:   # closed-mouth hum: warm, mostly the fundamental
        return resonator(src, 300 * fs, 2.5) * 1.2 + resonator(src, 1200 * fs, 6) * 0.25
    F = [x * fs for x in VOWELS[v]]
    return (resonator(src, F[0], 3.5) * 1.0 + resonator(src, F[1], 6) * 0.42
            + resonator(src, F[2], 8) * 0.12 + src * 0.35)


def cvoice(d: float, v, at=(), on: str | None = None, f0: float = CV_F0, hop: float = 2.5, hop_at: float = 0.4,
           scoop: float = -1.5, fall: float = 0.0, contour=None, vib: float = 0.12, vib_hz: float = 6.0,
           fs: float = CV_FS, air: float = 0.0, a: float = 0.014, r: float = 0.035, seed: int = 1) -> np.ndarray:
    """One soft syllable. v: vowel or list (switch points `at`, 0..1). on: b p m n w y d h (soft onsets only).
    hop: semitones of the little lift inside the syllable (centred at hop_at); scoop: semitones at the attack;
    fall: semitones over the release end; contour(x) overrides the pitch shape (semitones, x = 0..1)."""
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    if contour is not None:
        semis = contour(x)
    else:
        semis = hop / (1 + np.exp(-(x - hop_at) * 14)) + scoop * np.exp(-t / 0.022) - fall * np.clip((x - 0.7) / 0.3, 0, 1) ** 2
    rr = np.random.default_rng(seed)
    semis = semis + vib * np.sin(2 * np.pi * vib_hz * t + rr.uniform(0, 6.28)) * np.clip(t / 0.05, 0, 1)
    f = f0 * 2 ** (semis / 12)
    nh = max(3, int(4200 / float(np.max(f))))
    src = sine_f(f, [1 / k ** 1.9 for k in range(1, nh + 1)])
    vs = [v] if isinstance(v, str) else list(v)
    at = tuple(at)
    if on in ("m", "n"):
        vs, at = [HUM] + vs, (0.2,) + tuple(p * 0.8 + 0.2 for p in at)
    elif on == "w":
        vs, at = ["u"] + vs, (0.22,) + tuple(p * 0.78 + 0.22 for p in at)
    elif on == "y":
        vs, at = ["i"] + vs, (0.22,) + tuple(p * 0.78 + 0.22 for p in at)
    # crossfade the vowel-filtered versions (smooth 18 ms transitions)
    outs = [_vowel_filter(src, vv, fs) for vv in vs]
    outs = [o / (np.sqrt(np.mean(o ** 2)) + 1e-9) for o in outs]
    w = np.zeros((len(vs), n))
    w[0] = 1
    for k, p in enumerate(at):
        s = 1 / (1 + np.exp(-(x - p) * d / 0.006))
        w[: k + 1] *= (1 - s)
        w[k + 1] = s
    y = np.sum(w * np.array(outs), axis=0)
    if on == "n":  # the n is a touch brighter than the m hum
        y = y + 0.15 * resonator(src, 2000 * fs, 6) * (1 - w[-1])
    if on in ("b", "p", "d"):  # lips / tongue open: a muffled first 18 ms
        k = int(0.018 * SR)
        m = np.clip(t / (k / SR), 0, 1)
        y = lp(y, 900) * (1 - m) + y * m
    y = y * smooth_env(n, 0.006 if on in ("b", "p", "d") else a, r)
    if on in ("p", "h") or air:   # the smallest breath, lowpassed: never a hiss
        k = int((0.03 if on == "h" else 0.012) * SR)
        g = air or (0.05 if on == "h" else 0.035)
        puff = lp(bandpass(noise(k), 500, 3000), 2500) * np.sin(np.linspace(0, np.pi, k)) * g * np.max(np.abs(y))
        y = np.concatenate([puff * 0.8, y]) if on == "h" else put(y.copy(), puff, 0.0)
    return lp(hp(y, 110), 5200)


# The talking set: 20 syllables, one creature (order = AudioIds SyllableNames).
SYLLABLES = {
    "Ba": dict(d=0.085, v="a", on="b", f0=335, hop=2.0),
    "Mi": dict(d=0.095, v="i", on="m", f0=350, hop=3.0),
    "Wo": dict(d=0.11, v="o", on="w", f0=320, hop=2.5),
    "Nu": dict(d=0.09, v="u", on="n", f0=330, hop=-1.5, scoop=1.0),
    "Bwee": dict(d=0.135, v=["u", "i"], at=(0.35,), on="b", f0=325, hop=4.0, hop_at=0.45),
    "Pa": dict(d=0.08, v="ah", on="p", f0=345, hop=1.5),
    "Mo": dict(d=0.105, v="o", on="m", f0=315, hop=3.0),
    "Wi": dict(d=0.095, v="i", on="w", f0=355, hop=2.0),
    "Nya": dict(d=0.12, v=["i", "a"], at=(0.35,), on="n", f0=340, hop=2.5),
    "Bu": dict(d=0.085, v="u", on="b", f0=320, hop=2.0),
    "Me": dict(d=0.09, v="e", on="m", f0=345, hop=-2.0, scoop=1.0),
    "Wa": dict(d=0.1, v="a", on="w", f0=330, hop=3.0),
    "Nee": dict(d=0.115, v="i", on="n", f0=365, hop=2.5, hop_at=0.55),
    "Bo": dict(d=0.095, v="o", on="b", f0=310, hop=3.5),
    "Mu": dict(d=0.1, v="u", on="m", f0=325, hop=-2.0, scoop=1.5),
    "Pi": dict(d=0.075, v="i", on="p", f0=375, hop=1.5),
    "Yo": dict(d=0.11, v="o", on="y", f0=335, hop=2.5),
    "Da": dict(d=0.08, v="a", on="d", f0=340, hop=2.0),
    "Moo": dict(d=0.13, v="u", on="m", f0=300, hop=3.5, hop_at=0.5, vib=0.2),
    "Bi": dict(d=0.08, v="i", on="b", f0=370, hop=2.5),
}


def syl(name: str) -> np.ndarray:
    return cvoice(seed=sum(map(ord, name)), **SYLLABLES[name])


def seq(parts, gap: float = 0.03) -> np.ndarray:
    out = []
    for p in parts:
        out += [p, np.zeros(int(gap * SR))]
    return np.concatenate(out[:-1])


# ---- tails (ends of lines)
def hm_question() -> np.ndarray:      # "hmm?" rising
    return cvoice(0.34, "m", f0=320, contour=lambda x: -1 + 8 * x ** 1.5, vib=0.15, seed=11)


def mumble_trail() -> np.ndarray:     # a tiny sulky "nu-nu-muu"
    notes = [(0.09, "u", "n", 0), (0.09, "o", "n", -2), (0.2, "u", "m", -5)]
    return seq([cvoice(dd, v, on=o, f0=370 * 2 ** (s / 12), hop=-1.0, scoop=0.5, seed=30 + i) * (1 - 0.12 * i)
                for i, (dd, v, o, s) in enumerate(notes)], 0.035)


def mm_hm() -> np.ndarray:            # a pleased "mm-HM!"
    a = cvoice(0.15, "m", f0=330, hop=-1.0, seed=41)
    b = cvoice(0.22, "m", on="h", f0=390, contour=lambda x: 3 * np.sin(np.pi * np.minimum(x * 1.5, 1)) - 1.5 * x,
               seed=42)
    return seq([a, b], 0.06)


# ---- reactions
def grunt(k: int) -> np.ndarray:      # squeaky little "hnn!"
    f0, d = [(400, 0.15), (370, 0.17), (430, 0.13)][k]
    return cvoice(d, ["m", "u"], at=(0.55,), on="h", f0=f0, hop=3.5, hop_at=0.35, fall=1.5, seed=60 + k)


def strain(k: int) -> np.ndarray:     # "nnnnh~!" rising with a tremble
    d = [0.5, 0.42][k]
    return cvoice(d, ["m", "e"], at=(0.7,), f0=[330, 350][k], contour=lambda x: 7 * x ** 1.3,
                  vib=0.45, vib_hz=9.0, a=0.03, r=0.06, seed=70 + k)


def sigh() -> np.ndarray:             # a tiny "haah~"
    return cvoice(0.55, ["ah", "u"], at=(0.6,), on="h", f0=390, contour=lambda x: 1.5 - 6 * x ** 0.9, vib=0.1,
                  a=0.05, r=0.15, air=0.06, seed=80)


def grumble() -> np.ndarray:          # a little sulk: "mu-mu-muuu" stepping down
    notes = [(0.1, "u", "m", 0), (0.1, "o", "m", -2), (0.1, "u", "m", -3), (0.26, "u", "m", -5)]
    return seq([cvoice(dd, v, on=o, f0=370 * 2 ** (s / 12), hop=-1.0, vib=0.15 if i == 3 else 0.1, seed=90 + i)
                for i, (dd, v, o, s) in enumerate(notes)], 0.04)


def hmph() -> np.ndarray:             # "hm-PF!" a pout with a tiny puff
    a = cvoice(0.18, "m", f0=360, contour=lambda x: 2 - 4 * x, seed=100)
    k = int(0.05 * SR)
    puff = lp(bandpass(noise(k), 400, 2500), 1800) * np.sin(np.linspace(0, np.pi, k)) ** 2 * 0.25
    return np.concatenate([a, puff])


def ooh() -> np.ndarray:              # "oooh!" delighted, rising
    return cvoice(0.5, ["o", "u"], at=(0.6,), f0=320, contour=lambda x: 7 * np.sin(np.pi / 2 * np.minimum(x * 1.4, 1)),
                  vib=0.3, vib_hz=6.5, a=0.03, r=0.1, seed=110)


def giggle(k: int) -> np.ndarray:     # "hee-hee-hee-hi"
    steps = [[0, -2, -4, -2, -7], [2, 0, -3, 0]][k]
    return seq([cvoice(0.075, "i" if i % 2 == 0 else "e", on="h" if i == 0 else None, f0=440 * 2 ** (s / 12), hop=2.0,
                       air=0.03, seed=120 + 10 * k + i) for i, s in enumerate(steps)], 0.04)


def huff(k: int) -> np.ndarray:       # escalating: "hmf", "hmp!", "hnnf!"
    f0, d, amt = [(340, 0.14, 2), (380, 0.16, 3), (420, 0.2, 4.5)][k]
    a = cvoice(d, "m", f0=f0, contour=lambda x: amt * np.sin(np.pi * np.minimum(x * 1.2, 1)) - amt * 0.6 * x,
               seed=130 + k)
    n = int(0.045 * SR)
    puff = lp(bandpass(noise(n), 500, 2500), 2000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * (0.15 + 0.05 * k)
    return np.concatenate([a, puff])


def raspberry() -> np.ndarray:        # a small, soft "pfft-brr"
    d = 0.38
    n = int(d * SR)
    t = tvec(n)
    f = 230 * 2 ** (-2 * t / d / 12)
    tone = sine_f(f, [1, 0.35, 0.12])
    flap = 0.55 + 0.45 * np.sin(2 * np.pi * 26 * t)            # lips flapping, smooth (no buzz edges)
    y = lp(tone * flap, 1800) + 0.12 * lp(bandpass(noise(n), 300, 2000), 1500) * flap
    y *= smooth_env(n, 0.02, 0.12)
    k = int(0.04 * SR)
    pf = lp(bandpass(noise(k), 400, 2200), 2000) * np.sin(np.linspace(0, np.pi, k)) ** 2 * 0.5
    return np.concatenate([pf, y])


# ================================================================ toy instruments
def marimba(f0: float, dur: float = 0.6, decay: float = 7.0) -> np.ndarray:
    y = partials(f0, dur, [1, 3.93, 9.2], [1, 0.22, 0.04], [decay, decay * 3.5, decay * 8], 0.002)
    return y * smooth_env(len(y), 0.002, 0.03)


def kalimba(f0: float, dur: float = 0.7, decay: float = 5.0) -> np.ndarray:
    y = partials(f0, dur, [1, 5.8, 11.2], [1, 0.14, 0.03], [decay, decay * 5, decay * 9], 0.0015)
    y = y + 0.18 * resonator(y, f0, 4)
    return y * smooth_env(len(y), 0.0015, 0.03)


def toy_glock(f0: float, dur: float = 0.8, decay: float = 4.5) -> np.ndarray:
    y = glock(f0, dur, decay)
    return lp(y * smooth_env(len(y), 0.0015, 0.04), 7000)


def uke(f0: float, dur: float = 0.6, bright: float = 0.35) -> np.ndarray:
    y = ks_pluck(f0, dur, bright, 0.994)
    y = y + 0.35 * resonator(y, 520, 3)
    return lp(y * smooth_env(len(y), 0.001, 0.05), 5000)


def squeak(f0: float, d: float, up: float = 5.0, down: float = -3.0, seed: int = 1) -> np.ndarray:
    """Rubber squeaky toy: a bright-but-rounded tone whose pitch rises on the squeeze and drops on release."""
    n = int(d * SR)
    t = tvec(n)
    x = t / d
    semis = up * np.sin(np.pi * np.minimum(x * 1.6, 1) / 2) + down * np.clip((x - 0.6) / 0.4, 0, 1)
    semis += 0.25 * np.sin(2 * np.pi * 21 * t)
    f = f0 * 2 ** (semis / 12)
    src = sine_f(f, [1, 0.5, 0.25, 0.12, 0.06])
    y = resonator(src, f0 * 1.6, 3) + 0.6 * src + 0.25 * resonator(src, f0 * 3.1, 5)
    y += 0.04 * np.max(np.abs(y)) * lp(bandpass(noise(n), 1500, 5000), 5000)
    return lp(y * smooth_env(n, 0.012, 0.03), 6000)


def slide_whistle(f_a: float, f_b: float, d: float, curve: float = 1.0, vib: float = 0.0) -> np.ndarray:
    n = int(d * SR)
    t = tvec(n)
    x = (t / d) ** curve
    f = f_a * (f_b / f_a) ** x * 2 ** (vib * np.sin(2 * np.pi * 6 * t) / 12)
    y = sine_f(f, [1, 0.08, 0.03])
    y += 0.02 * lp(bandpass(noise(n), 1000, 4000), 4000)
    return y * smooth_env(n, 0.03, 0.08)


def boing(f0: float, d: float = 0.5, depth: float = 4.0, rate: float = 14.0) -> np.ndarray:
    n = int(d * SR)
    t = tvec(n)
    semis = depth * np.exp(-t * 6) * np.sin(2 * np.pi * rate * t) + 3 * np.exp(-t * 25)
    f = f0 * 2 ** (semis / 12)
    y = sine_f(f, [1, 0.3, 0.1]) * np.exp(-t * 5.5)
    return y * smooth_env(n, 0.003, 0.05)


def bloop(f_a: float, f_b: float, d: float = 0.09) -> np.ndarray:
    """A drop-of-water 'plop': a quick pitch glide, rounded."""
    n = int(d * SR)
    t = tvec(n)
    f = f_b + (f_a - f_b) * np.exp(-t / (d * 0.3))
    y = np.sin(2 * np.pi * np.cumsum(f) / SR)
    return y * smooth_env(n, 0.003, d * 0.6)


def soft_noise(d: float, lo: float, hi: float, a: float = 0.01, r: float = 0.05) -> np.ndarray:
    n = int(d * SR)
    return lp(bandpass(noise(n), lo, hi), hi) * smooth_env(n, a, r)


def tinkle(f0: float, d: float = 0.6, decay: float = 7.0) -> np.ndarray:
    y = partials(f0, d, [1, 2.32, 4.25], [1, 0.35, 0.1], [decay, decay * 1.6, decay * 2.4], 0.001)
    return lp(y * smooth_env(len(y), 0.001, 0.03), 7000)


# ================================================================ effects
def hook_catch(k: int) -> np.ndarray:   # a wooden "tok" with a tiny ping
    f = [820, 760, 880][k]
    out = buf(0.5)
    put(out, wood(f, 0.2, 38, 0.15), 0.0)
    put(out, marimba(f * 0.5, 0.35, 12) * 0.5, 0.0)
    put(out, toy_glock(f * 2.5, 0.35, 9) * 0.12, 0.012)
    return rev(out, 0.08, 0.4, 0.2)


def fork_tap(k: int) -> np.ndarray:     # a plink
    f = [1568, 1760, 1397][k]
    return put(kalimba(f, 0.22, 20), wood(f * 1.5, 0.05, 90, 0.05), 0.0, 0.2)


def fork_pickup() -> np.ndarray:        # kalimba up: "ting-ting-ting!"
    out = buf(0.9)
    for i, n in enumerate(["C6", "E6", "G6"]):
        put(out, kalimba(nf(n), 0.5, 6) * (0.8 + 0.1 * i), i * 0.07)
    return rev(out, 0.12, 0.5, 0.2)


def table_drag(sec: float = 2.4) -> np.ndarray:
    """LOOP: a soft toy-wood scrape: a gentle brushy rumble and little rhythmic wooden clicks."""
    n = int(sec * SR)
    t = tvec(n)
    body = circular(lambda z: lp(hp(z, 180), 900), R.standard_normal(n))
    body /= np.max(np.abs(body))
    body *= 0.35 * (0.8 + 0.2 * np.sin(2 * np.pi * 5 * t / sec))
    out = body.copy()
    r = np.random.default_rng(31)
    for i in range(int(sec * 10)):
        put_wrap(out, wood(r.uniform(380, 520), 0.05, 70, 0.05), i / 10 + r.uniform(-0.01, 0.01), r.uniform(0.2, 0.35))
    return circular(lambda z: lp(z, 3000), out)


def table_tip() -> np.ndarray:          # "whoo-oop?" a wobble and a rising slide
    out = buf(0.9)
    put(out, slide_whistle(500, 820, 0.35, 0.8, 0.3) * 0.5, 0.0)
    for i in range(5):
        put(out, wood(420 + 30 * (i % 2), 0.07, 60, 0.05) * (0.6 - 0.1 * i), 0.05 + i * 0.09)
    return rev(out, 0.1, 0.5, 0.2)


def table_thud() -> np.ndarray:         # a padded "bonk"
    n = int(0.5 * SR)
    t = tvec(n)
    f = 70 + 110 * np.exp(-t * 28)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11)
    out = y * smooth_env(n, 0.002, 0.05)
    put(out, marimba(nf("G3"), 0.4, 9) * 0.5, 0.0)
    put(out, wood(600, 0.12, 40, 0.1) * 0.35, 0.0)
    put(out, wood(560, 0.08, 50, 0.08) * 0.2, 0.09)          # one leg a touch late
    return rev(out, 0.08, 0.4, 0.2)


def china_smash(k: int) -> np.ndarray:  # a soft crack, then glassy tinkles
    r = np.random.default_rng(140 + k)
    out = buf(1.4)
    put(out, soft_noise(0.03, 1200, 4500, 0.002, 0.025) * 0.35, 0.0)
    put(out, tinkle(r.uniform(1800, 2200), 0.6, 6) * 0.8, 0.0)
    tm = 0.02
    for i in range(12):
        f = r.uniform(1700, 3600) * (0.93 ** (i * 0.3))
        put(out, tinkle(f, 0.45, r.uniform(8, 14)) * r.uniform(0.25, 0.55) * (1 - i / 16), tm)
        tm += r.uniform(0.03, 0.09)
    return rev(out, 0.18, 0.6, 0.3)


def cup_set_down(k: int) -> np.ndarray:  # "tink-tink"
    f = [2400, 2150][k]
    out = buf(0.45)
    put(out, tinkle(f, 0.3, 14) * 0.8, 0.0)
    put(out, tinkle(f * 1.02, 0.25, 18) * 0.35, 0.06)
    return out


def cake_fall() -> np.ndarray:          # NEW: a slide whistle, falling
    return rev(slide_whistle(1500, 520, 0.7, 1.4, 0.35), 0.1, 0.4, 0.2)


def cake_splat() -> np.ndarray:         # a soft "plop" and two little crumbs
    out = buf(0.55)
    put(out, bloop(520, 140, 0.13), 0.0)
    put(out, soft_noise(0.16, 150, 1100, 0.004, 0.11) * 0.45, 0.0)
    put(out, bloop(900, 600, 0.05) * 0.28, 0.16)
    put(out, bloop(1050, 700, 0.045) * 0.22, 0.24)
    return rev(out, 0.08, 0.4, 0.15)


def cake_squish(k: int) -> np.ndarray:  # a soft "shlp" with a little squee
    out = buf(0.3)
    put(out, soft_noise(0.1, 250, 1400, 0.005, 0.06) * 0.5, 0.0)
    put(out, bloop(260, 480 + 60 * k, 0.09) * 0.7, 0.01)
    put(out, squeak(1100 + 120 * k, 0.07, 3, -1, 150 + k) * 0.18, 0.03)
    return out


def book_thud() -> np.ndarray:          # a pillowy "pomf"
    n = int(0.3 * SR)
    t = tvec(n)
    f = 110 + 120 * np.exp(-t * 35)
    out = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 18) * smooth_env(n, 0.002, 0.04)
    put(out, soft_noise(0.06, 300, 1800, 0.002, 0.05) * 0.35, 0.0)
    put(out, wood(700, 0.08, 55, 0.05) * 0.3, 0.004)
    return out


def rug_slide(k: int) -> np.ndarray:    # a soft swish with a hint of whistle
    d = [0.55, 0.7][k]
    y = shaped_noise(d, lambda t: 500 + 1100 * (t / d), 0.8, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2)
    y = lp(y, 3500) * 0.5
    y += slide_whistle(700 + 80 * k, 1000 + 80 * k, d, 1.0) * 0.06
    return y


def chomp() -> np.ndarray:              # "nom-nom, mm!"
    out = buf(1.0)
    for i, tm in enumerate((0.0, 0.2)):
        put(out, bloop(330 - 30 * i, 150, 0.12) * 0.8, tm)
        put(out, soft_noise(0.07, 400, 1800, 0.004, 0.05) * 0.25, tm + 0.01)
    put(out, cvoice(0.34, "m", f0=370, contour=lambda x: 4 * np.sin(np.pi * np.minimum(x * 1.3, 1)) - 1.5 * x,
                    vib=0.25, seed=160) * 0.9, 0.45)
    return out


def win_fanfare() -> np.ndarray:        # a toy fanfare in C: slide up, kalimba run, ukulele strums, glock sparkle
    out = buf(3.6)
    put(out, slide_whistle(600, 1050, 0.25, 0.7) * 0.25, 0.0)
    run = ["G5", "C6", "E6", "G6"]
    for i, n in enumerate(run):
        put(out, kalimba(nf(n), 0.6, 5) * 0.6, 0.18 + i * 0.1)
    for j, (tm, ch) in enumerate([(0.6, ["C4", "E4", "G4", "C5"]), (0.9, ["F4", "A4", "C5", "F5"]),
                                  (1.2, ["G4", "B4", "D5", "G5"]), (1.5, ["C4", "E4", "G4", "C5"])]):
        for k, n in enumerate(ch):
            put(out, uke(nf(n), 1.8 if j == 3 else 0.5) * 0.5, tm + 0.012 * k)
    for i, n in enumerate(["E6", "G6", "C7"]):
        put(out, toy_glock(nf(n), 1.4, 2.5) * 0.35, 1.5 + i * 0.06)
    put(out, cvoice(0.4, ["a", "i"], at=(0.5,), on="y", f0=440, contour=lambda x: 5 * np.minimum(x * 2, 1) - 2 * x,
                    vib=0.3, seed=170) * 0.55, 1.55)              # a tiny "yaaay"
    return rev(out, 0.16, 0.6, 0.3)


def reset_whoosh() -> np.ndarray:       # a gentle whoosh and a sparkle up
    d = 0.5
    out = buf(0.9)
    put(out, shaped_noise(d, lambda t: 500 + 900 * np.sin(np.pi * np.clip(t / d, 0, 1)), 0.7,
                          lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2) * 0.35, 0.0)
    for i, n in enumerate(["G5", "C6", "E6"]):
        put(out, toy_glock(nf(n), 0.5, 7) * 0.3, 0.25 + i * 0.06)
    return rev(out, 0.12, 0.5, 0.2)


# ---- pokes
def belly_boing(k: int) -> np.ndarray:
    out = buf(0.7)
    put(out, boing([150, 170][k], 0.55), 0.0)
    put(out, cvoice(0.1, "u", on="h", f0=[420, 450][k], hop=3, seed=180 + k) * 0.5, 0.1)   # "hup!"
    return out


def nose_honk(k: int) -> np.ndarray:    # a squeaky-toy "hwee-onk"
    out = buf(0.4)
    put(out, squeak([700, 780][k], 0.14, 6, 0, 190 + k), 0.0)
    put(out, squeak([640, 700][k], 0.13, 2, -4, 192 + k) * 0.8, 0.15)
    return out


def hat_squeak(k: int) -> np.ndarray:   # a small squeak
    return squeak([1200, 1350][k], 0.12, 4, -2, 200 + k)


def tusk_ting(k: int) -> np.ndarray:    # a glockenspiel ting
    f = nf(["E6", "G6"][k])
    return put(toy_glock(f, 0.8, 4), toy_glock(f * 1.5, 0.5, 7), 0.05, 0.3)


def foot_giggle(k: int) -> np.ndarray:
    return giggle(k)


# ---- new for the story
def phone_ring() -> np.ndarray:         # a two-tone toy telephone trill, 0.9 s
    out = buf(0.9)
    for b0 in (0.0, 0.48):
        d = 0.38
        n = int(d * SR)
        t = tvec(n)
        sel = (np.sin(2 * np.pi * 15 * t) > 0).astype(float)
        sel = lp(np.concatenate([sel, sel]), 300)[:n]               # rounded switching: no clicks
        f = nf("E6") * sel + nf("C6") * (1 - sel)
        y = sine_f(f, [1, 0.18, 0.05])
        y *= (0.75 + 0.25 * np.sin(2 * np.pi * 15 * t)) * smooth_env(n, 0.01, 0.04)
        put(out, y, b0)
    return lp(out, 6000)


def phone_pickup() -> np.ndarray:       # "tok-bloop!" the receiver lifted
    out = buf(0.5)
    put(out, wood(900, 0.08, 60, 0.08) * 0.8, 0.0)
    put(out, wood(700, 0.08, 60, 0.08) * 0.5, 0.05)
    put(out, bloop(300, 700, 0.12) * 0.5, 0.1)
    put(out, toy_glock(nf("C6"), 0.4, 7) * 0.2, 0.18)
    return out


def cat_mew() -> np.ndarray:            # a sleepy "mi-aow"
    return cvoice(0.7, ["i", "a", "u"], at=(0.25, 0.7), on="m", f0=560, fs=1.55,
                  contour=lambda x: 3 * np.sin(np.pi * np.minimum(x * 1.6, 1)) - 5 * np.clip(x - 0.5, 0, 1) * 2,
                  vib=0.2, vib_hz=5, a=0.05, r=0.2, seed=210)


def train_toot() -> np.ndarray:         # a toy train "toot-tooot"
    out = buf(1.0)
    for b0, d in ((0.0, 0.2), (0.28, 0.5)):
        n = int(d * SR)
        t = tvec(n)
        y = sum(sine_f(np.full(n, f) * 2 ** (0.08 * np.sin(2 * np.pi * 5 * t) / 12), [1, 0.15]) for f in
                (nf("A5"), nf("C#6"), nf("E6"))) / 3
        y += 0.05 * lp(bandpass(noise(n), 1200, 4000), 4000) * np.exp(-t * 12)
        put(out, y * smooth_env(n, 0.025, 0.06), b0)
    return rev(out, 0.12, 0.5, 0.2)


def wind_whoosh() -> np.ndarray:        # a gentle gust
    d = 1.5
    y = shaped_noise(d, lambda t: 350 + 500 * np.sin(np.pi * np.clip(t / d, 0, 1)), 0.6,
                     lambda t: np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2)
    y = lp(y, 2500) * 0.6
    y += slide_whistle(600, 760, d, 1.0, 0.1) * 0.03
    return y


def card_flip() -> np.ndarray:          # "fwip" and a pluck
    out = buf(0.45)
    d = 0.06
    put(out, shaped_noise(d, lambda t: 1200 + 2000 * t / d, 0.6, lambda t: np.sin(np.pi * np.clip(t / d, 0, 1))) * 0.4, 0)
    put(out, kalimba(nf("A5"), 0.35, 9) * 0.5, 0.05)
    return out


def keepsake_chime() -> np.ndarray:     # a music-box chime: G B D G
    out = buf(1.8)
    for i, n in enumerate(["G5", "B5", "D6", "G6"]):
        put(out, toy_glock(nf(n), 1.2, 3) * 0.5, i * 0.12)
        put(out, kalimba(nf(n) / 2, 0.8, 4) * 0.25, i * 0.12)
    return rev(out, 0.18, 0.6, 0.4)
