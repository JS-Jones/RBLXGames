"""DSP helpers for Cake Too Far's compose.py, on top of scripts/audio/synth.py (adapted from 006 Coo & Carry's dsp.py).

Instruments here have the same .play(freq, dur, velocity) as synth.Instrument, so synth.Song can sequence them.
Everything is original synthesis (additive, Karplus-Strong, formant voices, STFT-shaped noise).
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from scipy import signal

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "scripts" / "audio"))
import synth  # noqa: E402
from synth import SR, adsr, highpass, lowpass, note_freq, note_midi  # noqa: E402,F401

rng = np.random.default_rng(9009)


# ---------------------------------------------------------------- buffers
def buf(sec: float) -> np.ndarray:
    return np.zeros(int(round(sec * SR)))


def tvec(n: int) -> np.ndarray:
    return np.arange(n) / SR


def put(out: np.ndarray, sig: np.ndarray, t: float, gain: float = 1.0) -> np.ndarray:
    s = int(round(t * SR))
    if s >= len(out):
        return out
    e = min(len(out), s + len(sig))
    out[s:e] += sig[: e - s] * gain
    return out


def put_wrap(out: np.ndarray, sig: np.ndarray, t: float, gain: float = 1.0) -> np.ndarray:
    """Place with wrap-around (for loops: an event near the end spills into the start)."""
    s = int(round(t * SR)) % len(out)
    n = len(sig)
    idx = (np.arange(n) + s) % len(out)
    np.add.at(out, idx, sig * gain)
    return out


def fade(x: np.ndarray, fin: float = 0.002, fout: float = 0.02) -> np.ndarray:
    y = x.copy()
    a, b = int(fin * SR), int(fout * SR)
    if a > 0:
        y[:a] *= np.linspace(0, 1, a)
    if b > 0:
        y[-b:] *= np.linspace(1, 0, b) ** 2
    return y


def trim(x: np.ndarray, floor_db: float = -60.0, pad: float = 0.02) -> np.ndarray:
    a = np.abs(x)
    thr = a.max() * 10 ** (floor_db / 20)
    idx = np.nonzero(a > thr)[0]
    if len(idx) == 0:
        return x
    end = min(len(x), idx[-1] + int(pad * SR))
    return fade(x[: end], 0.0005, min(0.03, end / SR / 4))


def seamless(x: np.ndarray, xfade: float) -> np.ndarray:
    """x is L + xfade long: equal-power crossfade its last xfade into its start; returns L samples."""
    n = int(xfade * SR)
    body = x[:-n].copy()
    tail = x[-n:]
    w = np.linspace(0, np.pi / 2, n)
    body[:n] = body[:n] * np.sin(w) + tail * np.cos(w)
    return body


# ---------------------------------------------------------------- filters
def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, [max(lo, 20), min(hi, SR / 2 - 100)], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, min(hz, SR / 2 - 100), btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, hz, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def resonator(x: np.ndarray, f: float, q: float) -> np.ndarray:
    b, a = signal.iirpeak(min(f, SR / 2 - 200), q, fs=SR)
    return signal.lfilter(b, a, x)


def noise(n: int) -> np.ndarray:
    return rng.uniform(-1, 1, n)


def shaped_noise(dur: float, center, bw_oct: float = 1.0, env=None, floor: float = 0.0) -> np.ndarray:
    """Noise whose spectrum is a Gaussian (in octaves) round center(t) Hz. center/env: callables of t (s) or numbers."""
    n = int(dur * SR)
    x = rng.standard_normal(n + 2048)
    f, tt, Z = signal.stft(x, SR, nperseg=1024, noverlap=768)
    tt = tt - 1024 / SR / 2
    c = center(np.maximum(tt, 0)) if callable(center) else np.full(len(tt), float(center))
    lf = np.log2(np.maximum(f, 20))[:, None]
    mask = np.exp(-0.5 * ((lf - np.log2(np.maximum(c, 30))[None, :]) / bw_oct) ** 2) + floor
    _, y = signal.istft(Z * mask, SR, nperseg=1024, noverlap=768)
    y = y[:n]
    y /= np.max(np.abs(y)) or 1
    if env is not None:
        t = tvec(n)
        y *= env(t) if callable(env) else env
    return y


def env_ar(n: int, a: float, decay: float) -> np.ndarray:
    t = tvec(n)
    att = np.minimum(t / max(a, 1e-4), 1)
    return att * np.exp(-np.maximum(t - a, 0) * decay)


# ---------------------------------------------------------------- tonal building blocks
def additive(freq, n: int, amps, phase0: float = 0.0, max_hz: float = 15000) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    ph = np.cumsum(f) / SR + phase0
    fmax = float(np.max(f))
    y = np.zeros(n)
    for k, a in enumerate(amps, start=1):
        if a == 0 or k * fmax > max_hz:
            continue
        y += a * np.sin(2 * np.pi * k * ph)
    return y


def partials(f0: float, dur: float, ratios, amps, decays, attack: float = 0.001) -> np.ndarray:
    """Inharmonic struck sound (bells, coins, glass, wood)."""
    n = int(dur * SR)
    t = tvec(n)
    y = np.zeros(n)
    for r, a, d in zip(ratios, amps, decays):
        if f0 * r < SR / 2 - 500:
            y += a * np.sin(2 * np.pi * f0 * r * t + rng.uniform(0, 6.28)) * np.exp(-t * d)
    y *= np.minimum(t / attack, 1)
    return y


BELL_R = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166]
BELL_A = [0.35, 1.0, 0.55, 0.35, 0.6, 0.25, 0.22, 0.18, 0.12]
BELL_D = [0.9, 1.6, 2.2, 2.6, 3.0, 4.0, 4.5, 5.0, 7.0]


def bell(f0: float, dur: float = 2.5, decay: float = 1.0, bright: float = 1.0) -> np.ndarray:
    amps = [a * (bright ** min(i, 4)) for i, a in enumerate(BELL_A)]
    return partials(f0, dur, BELL_R, amps, [d * decay for d in BELL_D], 0.002)


def noise_click(dur: float = 0.006, lo: float = 2000, hi: float = 9000) -> np.ndarray:
    n = int(dur * SR) + 1
    return bandpass(noise(n), lo, hi) * np.linspace(1, 0, n) ** 2


def glock(f0: float, dur: float = 1.0, decay: float = 4.0) -> np.ndarray:
    return partials(f0, dur, [1, 2.76, 5.40, 8.93], [1, 0.32, 0.12, 0.05],
                    [decay, decay * 2.5, decay * 5, decay * 8], 0.0015)


def coin(f0: float = 2600, dur: float = 0.45) -> np.ndarray:
    y = partials(f0, dur, [1, 1.41, 2.18, 2.93, 3.6], [1, 0.7, 0.45, 0.3, 0.15], [9, 12, 16, 20, 26], 0.0005)
    return y + 0.3 * np.pad(noise_click(0.004, 3000, 12000), (0, len(y)))[: len(y)]


def wood(f0: float = 900, dur: float = 0.2, decay: float = 35, q_noise: float = 0.4) -> np.ndarray:
    """Woodblock / crate knock: two damped partials + a click."""
    n = int(dur * SR)
    t = tvec(n)
    y = np.sin(2 * np.pi * f0 * t) * np.exp(-t * decay)
    y += 0.45 * np.sin(2 * np.pi * f0 * 2.37 * t) * np.exp(-t * decay * 1.8)
    nz = bandpass(noise(n), f0 * 0.8, f0 * 4) * np.exp(-t * decay * 3) * q_noise
    return (y + nz) * np.minimum(t / 0.0007, 1)


def thump(f0: float = 150, f1: float = 55, dur: float = 0.3, decay: float = 14) -> np.ndarray:
    n = int(dur * SR)
    t = tvec(n)
    f = f1 + (f0 - f1) * np.exp(-t * 30)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)
    y += 0.3 * lp(noise(n), 1500) * np.exp(-t * 60)
    return y


def glide_tone(f0: float, f1: float, dur: float, amps=(1, 0.3, 0.1), curve: str = "exp",
               a: float = 0.01, r: float = 0.05, vib=None) -> np.ndarray:
    n = int(dur * SR)
    t = tvec(n)
    x = t / dur
    f = f0 * (f1 / f0) ** x if curve == "exp" else f0 + (f1 - f0) * x
    if vib:
        f = f * 2 ** (vib[1] * np.sin(2 * np.pi * vib[0] * t) / 12)
    y = additive(f, n, amps)
    e = np.minimum(t / a, 1) * np.minimum((dur - t) / r, 1)
    return y * np.clip(e, 0, 1)


def ks_pluck(freq: float, dur: float, bright: float = 0.6, damp: float = 0.996, n_extra: float = 0.0) -> np.ndarray:
    """Karplus-Strong plucked string, processed one period-block at a time."""
    n = int((dur + n_extra) * SR)
    d = max(2, int(round(SR / freq)))
    y = np.zeros(n + d + 1)
    exc = rng.uniform(-1, 1, d)
    exc = lp(np.tile(exc, 3), 1500 + 9000 * bright)[d:2 * d]
    y[:d] = exc
    for k in range(d, n, d):
        e = min(k + d, n)
        prev = y[k - d:e - d]
        prev2 = y[k - d - 1:e - d - 1] if k - d - 1 >= 0 else np.concatenate([[0], y[k - d:e - d - 1]])
        y[k:e] = damp * 0.5 * (prev + prev2[: len(prev)])
    return y[:n]


# ---------------------------------------------------------------- instruments (Song-compatible)
class Add:
    """Additive instrument: harmonic amps, ADSR, vibrato, scoop (semitones at the attack), breath noise, lowpass."""

    def __init__(self, amps, a=0.01, d=0.1, s=0.7, r=0.1, vibrato=None, scoop=0.0, breath=0.0,
                 cutoff=None, gain=0.4, detune=0.0, bright_attack=0.0, trem=None):
        self.amps, self.a, self.d, self.s, self.r = amps, a, d, s, r
        self.vibrato, self.scoop, self.breath, self.cutoff, self.gain = vibrato, scoop, breath, cutoff, gain
        self.detune, self.bright_attack, self.trem = detune, bright_attack, trem

    def play(self, freq: float, dur: float, velocity: float = 1.0) -> np.ndarray:
        gate = int(dur * SR)
        n = gate + int(self.r * SR) + 1
        t = tvec(n)
        f = np.full(n, freq)
        if self.scoop:
            f *= 2 ** (-self.scoop * np.exp(-t / 0.035) / 12)
        if self.vibrato:
            rate, depth = self.vibrato
            ramp = np.clip((t - 0.12) / 0.25, 0, 1)
            f *= 2 ** (depth * ramp * np.sin(2 * np.pi * rate * t) / 12)
        y = additive(f, n, self.amps)
        if self.detune:
            y = 0.62 * y + 0.38 * additive(f * 2 ** (self.detune / 1200), n, self.amps, 0.3)
        if self.bright_attack:
            # brass-like: the upper harmonics bloom then settle
            hi = y - lp(y, 900)
            y = y - hi + hi * (1 + self.bright_attack * np.exp(-t / 0.08)) * 0.6
        if self.breath:
            y += self.breath * bandpass(noise(n), freq * 1.5, min(freq * 8, 12000)) * np.exp(-t * 6)
        if self.cutoff:
            y = lp(y, self.cutoff)
        if self.trem:
            y *= 1 - self.trem[1] * (0.5 + 0.5 * np.sin(2 * np.pi * self.trem[0] * t))
        return y * adsr(n, self.a, self.d, self.s, self.r, gate) * self.gain * velocity


class Pluck:
    def __init__(self, bright=0.6, damp=0.996, gain=0.5, body=None, release=0.08, sustain_cap=None):
        self.bright, self.damp, self.gain, self.body, self.release = bright, damp, gain, body, release
        self.sustain_cap = sustain_cap

    def play(self, freq: float, dur: float, velocity: float = 1.0) -> np.ndarray:
        hold = dur if self.sustain_cap is None else min(dur, self.sustain_cap)
        y = ks_pluck(freq, hold + self.release, self.bright, self.damp)
        n = len(y)
        g = int(hold * SR)
        env = np.ones(n)
        rel = n - g
        if rel > 0:
            env[g:] = np.linspace(1, 0, rel) ** 2
        att = min(len(y), int(0.0015 * SR))
        env[:att] *= np.linspace(0, 1, att)
        y = y * env
        if self.body:
            y = y + 0.5 * resonator(y, self.body, 3)
        return y * self.gain * velocity


class Mallet:
    def __init__(self, decay=4.0, gain=0.4, kind="glock"):
        self.decay, self.gain, self.kind = decay, gain, kind

    def play(self, freq: float, dur: float, velocity: float = 1.0) -> np.ndarray:
        if self.kind == "bell":
            y = bell(freq, max(dur, 1.2) + 0.6, self.decay)
        elif self.kind == "marimba":
            y = partials(freq, max(dur, 0.6) + 0.3, [1, 3.93, 9.2], [1, 0.25, 0.05],
                         [self.decay, self.decay * 4, self.decay * 9], 0.002)
        else:
            y = glock(freq, max(dur, 0.6) + 0.6, self.decay)
        return y * self.gain * velocity


# ---------------------------------------------------------------- voices (gibberish formant speech)
VOWELS = {  # F1, F2, F3 (Hz) for an adult; scaled per character
    "a": (800, 1250, 2600), "e": (450, 1950, 2650), "i": (320, 2300, 3000),
    "o": (480, 850, 2500), "u": (340, 750, 2450), "ah": (700, 1100, 2550),
}


def syllable(f0a: float, f0b: float, dur: float, vowel: str, fscale: float = 1.15, cons: str | None = "t",
             breath: float = 0.04, vib: float = 0.0, growl: float = 0.0, nasal: float = 0.0) -> np.ndarray:
    n = int(dur * SR)
    t = tvec(n)
    f = f0a * (f0b / f0a) ** (t / dur)
    f = f * (1 + 0.006 * np.sin(2 * np.pi * 5.3 * t) + rng.normal(0, 0.002, n).cumsum() * 0.0)
    if vib:
        f = f * 2 ** (vib * np.sin(2 * np.pi * 7.5 * t) / 12)
    nh = int(5500 / max(f0a, f0b))
    src = additive(f, n, [1 / k for k in range(1, nh + 1)])
    if growl:
        src *= 1 + growl * np.sin(2 * np.pi * 32 * t)
    src += breath * noise(n)
    F = [v * fscale for v in VOWELS[vowel]]
    y = resonator(src, F[0], 5) * 1.0 + resonator(src, F[1], 8) * 0.85 + resonator(src, F[2], 10) * 0.5
    if nasal:
        y = y * (1 - nasal) + nasal * resonator(src, 1100 * fscale, 4)
    env = np.minimum(t / 0.012, 1) * np.clip((dur - t) / 0.035, 0, 1)
    y = y * env
    if cons:
        cl = {"t": (0.012, 2500, 7000), "s": (0.05, 4000, 10000), "k": (0.015, 1500, 4000),
              "p": (0.008, 300, 2500), "m": (0.0, 0, 0), "b": (0.008, 150, 1200)}[cons]
        if cl[0] > 0:
            cn = int(cl[0] * SR)
            c = bandpass(noise(cn), cl[1], cl[2]) * np.linspace(1, 0.2, cn) * (0.5 if cons != "s" else 0.35)
            y = np.concatenate([c, y])
    return y


# ---------------------------------------------------------------- levels
def short_term_db(x: np.ndarray, win: float = 0.3) -> float:
    """Max short-term RMS (dBFS) over a sliding window, after a 120 Hz highpass (roughly what you hear)."""
    y = hp(x, 120)
    w = max(1, int(win * SR))
    if len(y) <= w:
        return 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-12)
    c = np.cumsum(np.concatenate([[0], y ** 2]))
    ms = (c[w:] - c[:-w]) / w
    return 10 * np.log10(ms.max() + 1e-12)


def integrated_db(x: np.ndarray) -> float:
    y = hp(x, 120)
    return 10 * np.log10(np.mean(y ** 2) + 1e-12)


def level(x: np.ndarray, target_db: float, mode: str = "short", max_limit_db: float = 4.0,
          ceiling_db: float = -2.0) -> tuple[np.ndarray, dict]:
    """Scale to a loudness target, then soft-limit peaks above the ceiling (by at most max_limit_db)."""
    x = np.nan_to_num(np.asarray(x, dtype=float))
    x = x - np.mean(x)
    cur = short_term_db(x) if mode == "short" else integrated_db(x)
    g = 10 ** ((target_db - cur) / 20)
    ceil = 10 ** (ceiling_db / 20)
    pk = np.max(np.abs(x)) * g
    if pk > ceil * 10 ** (max_limit_db / 20):
        g = ceil * 10 ** (max_limit_db / 20) / np.max(np.abs(x))
    y = x * g
    knee = 0.7 * ceil
    a = np.abs(y)
    over = a > knee
    limited = float(np.mean(over))
    y[over] = np.sign(y[over]) * (knee + (ceil - knee) * np.tanh((a[over] - knee) / (ceil - knee)))
    got = short_term_db(y) if mode == "short" else integrated_db(y)
    return y, {"target": target_db, "got": round(got, 1), "peak": round(20 * np.log10(np.max(np.abs(y)) + 1e-12), 2),
               "limited_pct": round(100 * limited, 3)}


def circular(fn, x: np.ndarray) -> np.ndarray:
    """Apply a (causal) filter to a loop as if it repeated forever, so the seam stays continuous."""
    n = len(x)
    return fn(np.concatenate([x, x, x]))[n:2 * n]
