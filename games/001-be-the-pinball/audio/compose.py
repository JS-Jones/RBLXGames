#!/usr/bin/env python3
"""Be the Pinball: Ghost Rex. Original synthesized music and sound effects (no samples).

Run from the repo root:
    python3 games/001-be-the-pinball/audio/compose.py            # render every file + print the stats table
    python3 games/001-be-the-pinball/audio/compose.py ding roar  # render only some files

The plan (keys, recipes, pitches, volumes, tiers) is design/audio.md. Everything is in D minor; wins resolve to
D major. Every music note is checked against the allowed pitch classes before rendering.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "scripts" / "audio"))

from synth import (SR, Instrument, Song, adsr, bandpass_noise, delay, drive, drum, export,  # noqa: E402
                   highpass, lowpass, note_freq, note_midi, osc, reverb, sweep)

# ------------------------------------------------------------------ helpers

PC = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
      "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
D_MINOR_PLUS = {PC[n] for n in ("D", "E", "F", "G", "A", "Bb", "C", "C#")}  # natural + harmonic minor
RAMPAGE_KEY = D_MINOR_PLUS | {PC["Eb"]}                                    # plus the Phrygian "Rex note"
D_MAJOR = {PC[n] for n in ("D", "E", "F#", "G", "A", "B", "C#")}


def bars(*b: str) -> str:
    """Join one-bar patterns, checking each has exactly 16 steps."""
    for i, x in enumerate(b):
        n = len(x.split())
        if n != 16:
            raise ValueError(f"bar {i} has {n} steps, not 16: {x!r}")
    return " ".join(b)


def check_key(label: str, pattern: str, allowed: set[int]) -> None:
    for tok in pattern.split():
        if tok in (".", "-", "_"):
            continue
        for name in tok.rstrip("!").split("+"):
            if note_midi(name) % 12 not in allowed:
                raise ValueError(f"{label}: {name} is outside the key")


def place(buf: np.ndarray, x: np.ndarray, t: float, gain: float = 1.0) -> None:
    s = int(t * SR)
    e = min(s + len(x), len(buf))
    if s < len(buf):
        buf[s:e] += x[: e - s] * gain


def blank(seconds: float) -> np.ndarray:
    return np.zeros(int(seconds * SR))


def tvec(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * SR)) / SR


def finish(x: np.ndarray, length: float, fade: float = 0.05) -> np.ndarray:
    """Trim to length seconds and fade the last `fade` seconds so nothing clicks off."""
    n = int(length * SR)
    y = np.zeros(n)
    y[: min(n, len(x))] = x[:n]
    f = int(fade * SR)
    if f > 0:
        y[-f:] *= np.linspace(1, 0, f) ** 2
    return y


def glide(f0: float, f1: float, seconds: float, wave: str = "sine", vib: tuple[float, float] | None = None,
          duty: float = 0.5) -> np.ndarray:
    """An exponential pitch glide from f0 to f1 (Hz), with optional vibrato (rate Hz, depth semitones)."""
    t = tvec(seconds)
    f = f0 * (f1 / f0) ** (t / seconds)
    if vib:
        f = f * 2 ** (vib[1] * np.minimum(t / 0.1, 1) * np.sin(2 * np.pi * vib[0] * t) / 12)
    return osc(wave, f, len(t), duty)


def bell(freq: float, seconds: float, decay: float = 7.0, partial: float = 0.25) -> np.ndarray:
    """Sine plus an inharmonic 2.76x partial: a small struck bell."""
    t = tvec(seconds)
    y = np.sin(2 * np.pi * freq * t) * np.exp(-t * decay)
    y += partial * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-t * decay * 2.2)
    att = np.minimum(t / 0.001, 1)
    return y * att


def sweep_band(seconds: float, f0: float, f1: float, q: float = 0.7) -> np.ndarray:
    """Noise through a band-pass whose centre glides exponentially from f0 to f1 (Chamberlin SVF)."""
    n = int(seconds * SR)
    noise = osc("noise", 0, n)
    t = np.arange(n) / SR
    fc = f0 * (f1 / f0) ** (t / seconds)
    fco = 2 * np.sin(np.pi * np.minimum(fc, SR / 6) / SR)
    low = band = 0.0
    out = np.empty(n)
    for i in range(n):
        low += fco[i] * band
        high = noise[i] - low - q * band
        band += fco[i] * high
        out[i] = band
    return out / (np.max(np.abs(out)) or 1)


def env_ar(seconds: float, attack: float, release: float, peak_at: float | None = None) -> np.ndarray:
    """Linear attack to 1, hold, then a squared release over the last `release` seconds."""
    t = tvec(seconds)
    e = np.minimum(t / max(attack, 1e-4), 1)
    r0 = seconds - release
    e = np.where(t > r0, e * np.clip(1 - (t - r0) / release, 0, 1) ** 2, e)
    return e


class Scoop(Instrument):
    """An instrument whose notes scoop up into pitch (a theremin "ooo") instead of starting dead on it."""

    def __init__(self, *args, scoop: float = 2.0, scoop_time: float = 0.07, **kw):
        super().__init__(*args, **kw)
        self.scoop, self.scoop_time = scoop, scoop_time

    def play(self, freq: float, dur: float, velocity: float = 1.0) -> np.ndarray:
        gate = int(dur * SR)
        n = gate + int(self.r * SR) + 1
        t = np.arange(n) / SR
        f = freq * 2 ** (-self.scoop * np.exp(-t / self.scoop_time) / 12)
        if self.vibrato:
            rate, depth = self.vibrato
            ramp = np.minimum(t / 0.25, 1)
            f = f * 2 ** (depth * ramp * np.sin(2 * np.pi * rate * t) / 12)
        y = osc(self.wave, f, n, self.duty)
        if self.detune:
            y = 0.6 * y + 0.4 * osc(self.wave, f * 2 ** (self.detune / 1200), n, self.duty)
        if self.cutoff:
            y = lowpass(y, self.cutoff)
        return y * adsr(n, self.a, self.d, self.s, self.r, gate) * self.gain * velocity


def soft_limit(x: np.ndarray, ceiling_rms_ratio: float = 4.0) -> np.ndarray:
    """Gentle tanh limiter: tames rare transient peaks so the music isn't quiet after normalising."""
    rms = np.sqrt(np.mean(x ** 2)) or 1.0
    k = ceiling_rms_ratio * rms
    return np.tanh(x / k) * k


# ------------------------------------------------------------------ music: Calm "Fog Valley Shuffle"

def calm() -> np.ndarray:
    song = Song(bpm=128)  # 1.875 s per bar, 24 bars = 45.0 s
    ghost = Instrument("triangle", a=0.01, d=0.15, s=0.75, r=0.12, vibrato=(5.5, 0.2), detune=10, gain=0.50)
    ghost_hi = Instrument("square", duty=0.25, a=0.004, d=0.1, s=0.35, r=0.08, vibrato=(5.5, 0.12),
                          lowpass=3500, gain=0.07)  # a thin edge on the hook so phones hear it
    theremin = Scoop("sine", a=0.09, d=0.3, s=0.85, r=0.35, vibrato=(6.0, 0.35), scoop=2.0, gain=0.46)
    musicbox = Instrument("square", duty=0.125, a=0.001, d=0.16, s=0.0, r=0.06, lowpass=5000, gain=0.11)
    pluck = Instrument("square", duty=0.25, a=0.001, d=0.11, s=0.0, r=0.05, lowpass=2600, gain=0.13)
    bass = Instrument("square", duty=0.5, a=0.002, d=0.12, s=0.55, r=0.05, lowpass=900, gain=0.30)
    pad = Instrument("saw", a=0.35, d=0.6, s=0.65, r=0.5, detune=8, lowpass=1400, gain=0.055)
    wind = Instrument("noise", a=1.6, d=0.5, s=0.8, r=1.6, lowpass=500, gain=0.20)

    # The hook (bars 1-4) and its answer (bars 5-8; bar 8 is the second ending, resolving to Dm on beat 3)
    hook = [
        "D5 . F5 . A5 . . . G5 . F5 . A5 _ _ .",        # Dm
        "Bb5 _ A5 . F5 . D5 . F5 _ _ _ . . . .",       # Bb
        "G5 . Bb5 . D6 . . . C6 . Bb5 . A5 _ _ .",     # Gm
        "A5 _ C#6 _ E6 _ . . C#6 . A5 . E5 _ _ .",     # A  (ends on E5: the turnaround into D5)
    ]
    answer = [
        "D5 . F5 . A5 . . . G5 . F5 . A5 _ D6 .",      # Dm
        "D6 _ C6 . Bb5 . A5 . F5 _ _ _ . . . .",       # Bb
        "G5 . Bb5 . D6 . . . C6 . Bb5 . A5 . G5 .",    # Gm
        "A5 _ C#6 _ E6 _ . . D6 _ _ _ _ _ . .",        # A | Dm (second ending)
    ]
    # B: the relative-major lift on the theremin "ooo"
    b_theremin = [
        "A5 _ _ _ _ _ _ _ G5 _ _ _ F5 _ _ _",          # F
        "G5 _ _ _ _ _ _ _ E5 _ _ _ C5 _ _ _",          # C
        "F5 _ _ _ _ _ D5 _ _ _ F5 _ Bb5 _ _ _",        # Bb
        "A5 _ _ _ _ _ _ _ C#6 _ _ _ E6 _ _ _",         # A
        "D6 _ _ _ _ _ _ _ A5 _ _ _ F5 _ _ _",          # Dm
        "G5 _ _ _ _ _ Bb5 _ _ _ D6 _ _ _ _ _",         # Gm
        "D6 _ _ _ Bb5 _ _ _ C6 _ _ _ E6 _ _ _",        # Bb | C
        "E6 _ _ _ _ _ C#6 _ _ _ _ _ A5 _ _ _",         # A
    ]

    def arp(a: str, b: str, c: str) -> str:
        return f". {a} . {b} . {c} . {b} . {a} . {b} . {c} . {b}"

    b_arp = [arp("A4", "C5", "F5"), arp("G4", "C5", "E5"), arp("F4", "Bb4", "D5"), arp("E4", "A4", "C#5"),
             arp("F4", "A4", "D5"), arp("G4", "Bb4", "D5"), ". F4 . Bb4 . D5 . Bb4 . G4 . C5 . E5 . C5",
             arp("E4", "A4", "C#5")]

    def bounce(lo: str, hi: str, x: str, y: str) -> str:
        return f"{lo} . {hi} . {lo} . {hi} . {lo} . {hi} . {x} . {y} ."

    def half(r: str, h: str, f: str) -> str:
        return f"{r} _ _ _ _ _ {h} _ . . {f} _ {r} _ _ _"

    B = {"Dm": bounce("D2", "D3", "A2", "C3"), "Bb": bounce("Bb1", "Bb2", "F2", "A2"),
         "Gm": bounce("G1", "G2", "D2", "F2"), "A": bounce("A1", "A2", "E2", "C#3"),
         "F": bounce("F2", "F3", "C3", "A2"), "C": bounce("C2", "C3", "G2", "E2")}
    bass_a = [B["Dm"], B["Bb"], B["Gm"], B["A"], B["Dm"], B["Bb"], B["Gm"], "A1 . A2 . A1 . C#3 . D2 . D3 . D2 . A2 ."]
    bass_b = [half("F2", "F3", "C3"), half("C2", "C3", "G2"), half("Bb1", "Bb2", "F2"), half("A1", "A2", "E2"),
              B["Dm"], B["Gm"], "Bb1 . Bb2 . Bb1 . Bb2 . C2 . C3 . C2 . E2 .", B["A"]]
    bass_a2 = [B["Dm"], B["Bb"], B["Gm"], B["A"], B["Dm"], B["Bb"], B["Gm"], B["A"]]

    CH = {"Dm": "A3+D4+F4", "Bb": "Bb3+D4+F4", "Gm": "G3+Bb3+D4", "A": "A3+C#4+E4", "F": "A3+C4+F4", "C": "G3+C4+E4"}

    def hold(c: str) -> str:
        return f"{CH[c]} " + " ".join(["_"] * 15)

    def split(c1: str, c2: str) -> str:
        return f"{CH[c1]} " + " ".join(["_"] * 7) + f" {CH[c2]} " + " ".join(["_"] * 7)

    pad_a = [hold("Dm"), hold("Bb"), hold("Gm"), hold("A"), hold("Dm"), hold("Bb"), hold("Gm"), split("A", "Dm")]
    pad_b = [hold("F"), hold("C"), hold("Bb"), hold("A"), hold("Dm"), hold("Gm"), split("Bb", "C"), hold("A")]
    pad_a2 = [hold("Dm"), hold("Bb"), hold("Gm"), hold("A")] * 2

    lead_a = bars(*hook, *answer)
    lead_a2 = bars(*hook, *answer[:3], hook[3])  # bar 24 ends on E5 and turns around into bar 1's D5
    parts = {
        "lead A": lead_a, "lead A'": lead_a2, "theremin": bars(*b_theremin), "arp": bars(*b_arp),
        "bass": bars(*bass_a, *bass_b, *bass_a2), "pad": bars(*pad_a, *pad_b, *pad_a2),
    }
    for k, v in parts.items():
        check_key(f"Calm {k}", v, D_MINOR_PLUS)

    # A (bars 1-8)
    song.add(ghost, lead_a, bar=0)
    song.add(ghost_hi, lead_a, bar=0)
    # B (bars 9-16)
    song.add(theremin, bars(*b_theremin), bar=8)
    song.add(pluck, bars(*b_arp), bar=8)
    # A' (bars 17-24), doubled an octave up by the music box
    song.add(ghost, lead_a2, bar=16)
    song.add(ghost_hi, lead_a2, bar=16)
    song.add(musicbox, lead_a2, bar=16, transpose=12)
    song.add(bass, parts["bass"], bar=0)
    song.add(pad, parts["pad"], bar=0)
    # Wind: a quiet bed in A, a swell through the half-time B bars, then the bed again
    hold4 = "C4 " + " ".join(["_"] * 63)
    song.add(wind, hold4, bar=0, velocity=0.45)
    song.add(wind, hold4, bar=4, velocity=0.35)
    song.add(wind, hold4, bar=8, velocity=1.0)
    song.add(wind, hold4, bar=16, velocity=0.4)
    song.add(wind, hold4, bar=20, velocity=0.35)

    kick = "x . . . . . . . x . . . . . . ."
    kick_push = "x . . . . . . . x . . x . . . ."
    clap = ". . . . x . . . . . . . x . . ."
    hats = "x . x x x . x x x . x x x . x x"
    for start in (0, 16):  # the A sections
        for b in range(8):
            song.drums("kick", kick_push if b % 2 == 1 else kick, bar=start + b, gain=0.55)
            song.drums("clap", clap, bar=start + b, gain=0.42)
            if not (start == 16 and b == 7):
                song.drums("hat", hats, bar=start + b, gain=0.20)
    # B: half time for bars 9-12, then full time; a tom fill in bar 16
    song.drums("kick", "x . . . . . . . . . . . . . . .", bar=8, repeat=4, gain=0.55)
    song.drums("snare", ". . . . . . . . x . . . . . . .", bar=8, repeat=4, gain=0.30)
    song.drums("hat", "x . . . x . . . x . . . x . . .", bar=8, repeat=4, gain=0.16)
    song.drums("kick", kick, bar=12, repeat=4, gain=0.55)
    song.drums("clap", clap, bar=12, repeat=3, gain=0.42)
    song.drums("hat", hats, bar=12, repeat=4, gain=0.20)
    song.drums("clap", ". . . . x . . . . . . . . . . .", bar=15, gain=0.42)
    song.drums("tom", ". . . . . . . . x . x . . . . .", bar=15, gain=0.45, pitch=220)
    song.drums("tom", ". . . . . . . . . . . . x . x .", bar=15, gain=0.45, pitch=160)
    song.drums("tom", ". . . . . . . . . . . . . . . x", bar=15, gain=0.50, pitch=115)
    # Bar 24 turnaround: hats stop, three descending toms and an open hat lead back into bar 1
    song.drums("hat", "x . x x x . x x x . . . . . . .", bar=23, gain=0.20)
    song.drums("tom", ". . . . . . . . . . x . . . . .", bar=23, gain=0.45, pitch=210)
    song.drums("tom", ". . . . . . . . . . . . x . . .", bar=23, gain=0.45, pitch=155)
    song.drums("tom", ". . . . . . . . . . . . . . x .", bar=23, gain=0.50, pitch=110)
    song.drums("openhat", ". . . . . . . . . . . . . . x .", bar=23, gain=0.22)

    x = song.render(bars=24, reverb=0.25, loop=True, swing=0.12)
    return soft_limit(x, 4.5)


# ------------------------------------------------------------------ music: Rampage "Rex Rampage"

def rampage() -> np.ndarray:
    song = Song(bpm=160)  # 1.5 s per bar, 20 bars = 30.0 s
    brass = Instrument("saw", a=0.01, d=0.15, s=0.7, r=0.08, detune=20, lowpass=1500, gain=0.30)
    alarm = Instrument("square", duty=0.25, a=0.004, d=0.08, s=0.55, r=0.05, vibrato=(7, 0.12), lowpass=4000, gain=0.21)
    hooksaw = Instrument("saw", a=0.005, d=0.12, s=0.6, r=0.08, detune=14, vibrato=(6, 0.15), lowpass=3200, gain=0.25)
    holdlead = Instrument("square", duty=0.25, a=0.01, d=0.2, s=0.8, r=0.1, vibrato=(6.5, 0.6), lowpass=3500, gain=0.16)
    bass = Instrument("square", duty=0.5, a=0.002, d=0.08, s=0.6, r=0.03, lowpass=800, gain=0.24)
    riser = Instrument("saw", a=0.4, d=0.1, s=1.0, r=0.04, detune=12, slide=24, lowpass=3000, gain=0.10)
    stab = Instrument("saw", a=0.005, d=0.25, s=0.0, r=0.1, detune=15, lowpass=2600, gain=0.22)

    rex = [
        "D3 . D3 . Eb3 _ D3 . . . C3 . D3 _ _ _",        # Dm  (the Eb is the menace)
        "D3 . D3 . Eb3 _ D3 . . . F3 . A3 _ _ _",        # Dm
        "Bb2 . Bb2 . C3 _ Bb2 . . . A2 . Bb2 _ _ _",     # Bb
        "A2 . A2 . Bb2 _ A2 . . . G2 . A2 _ _ _",        # A   (Bb over A: the Phrygian sting)
    ]
    alarm_a = [
        "A5 _ D6 _ C6 . A5 . Bb5 _ A5 . G5 . A5 .",
        "A5 _ D6 _ C6 . A5 . Bb5 _ A5 . F5 . D5 .",
        "F5 _ Bb5 _ A5 . F5 . G5 _ F5 . D5 . F5 .",
        "E5 _ A5 _ G5 . E5 . F5 _ E5 . C#5 . E5 .",
    ]
    hook_b = [
        "G5 . Bb5 . D6 . . . C6 . Bb5 . D6 _ _ .",       # Gm  (the Calm motif shape, in danger)
        "Eb6 _ D6 . Bb5 . G5 . Bb5 _ _ _ . . . .",       # Eb
        "F5 . Bb5 . D6 . . . C6 . Bb5 . D6 _ _ .",       # Bb
        "C#6 _ E6 _ A6 _ . . E6 . C#6 . A5 _ _ .",       # A
    ]
    hook_b2 = hook_b[:3] + ["C#6 _ E6 _ A6 _ . . G6 . E6 . C#6 . E6 ."]

    def eighths(lo: str, hi: str) -> str:
        return f"{lo} . {lo} . {hi} . {lo} . {lo} . {lo} . {hi} . {lo} ."

    bass_a = [eighths("D2", "D3"), eighths("D2", "D3"), eighths("Bb1", "Bb2"), eighths("A1", "A2")] * 2
    bass_b = [eighths("G1", "G2"), eighths("Eb2", "Eb3"), eighths("Bb1", "Bb2"), eighths("A1", "A2")] * 2
    bass_c = [eighths("A1", "A2")] * 4

    def pump(c: str) -> str:
        return f"{c} _ _ . . . {c} _ _ . . . . . . ."

    brass_b = [pump("G3+D4"), pump("Eb3+Bb3"), pump("Bb2+F3"), pump("A2+E3")] * 2
    brass_c = [f"A2+E3 _ . . A2+E3 _ . . A2+E3 _ . . A2+E3 _ . ."] * 4
    lead_c = ["A5 " + " ".join(["_"] * 47), "A5 . A5 . A5 . A5 . A5 A5 A5 A5 . . . ."]
    stab_c = ". . . . . . . . . . . . A4+C#5+E5+A5 _ . ."

    parts = {"rex": bars(*rex, *rex), "alarm": bars(*alarm_a, *alarm_a), "hook": bars(*hook_b, *hook_b2),
             "bass": bars(*bass_a, *bass_b, *bass_c), "brass": bars(*brass_b, *brass_c),
             "lead C": " ".join(lead_c), "stab": stab_c}
    for k, v in parts.items():
        check_key(f"Rampage {k}", v, RAMPAGE_KEY)

    song.add(brass, parts["rex"], bar=0)
    song.add(alarm, parts["alarm"], bar=0)
    song.add(hooksaw, parts["hook"], bar=8)
    song.add(alarm, parts["hook"], bar=8, transpose=-12, velocity=0.6)
    song.add(bass, parts["bass"], bar=0)
    song.add(brass, parts["brass"], bar=8)
    song.add(holdlead, parts["lead C"], bar=16)
    song.add(riser, "A3 " + " ".join(["_"] * 63), bar=16)
    song.add(stab, stab_c, bar=19)

    four = "x . . . x . . . x . . . x . . ."
    back = ". . . . x . . . . . . . x . . ."
    hats16 = "x x X x x x X x x x X x x x X x"
    song.drums("kick", four, bar=0, repeat=16, gain=0.48)
    song.drums("snare", back, bar=0, repeat=16, gain=0.42)
    song.drums("hat", hats16, bar=0, repeat=16, gain=0.13)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=0, gain=0.35)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.35)
    for b in (9, 11, 13, 15):  # the Rex's footsteps
        song.drums("tom", ". . . . . . . . . . . . X . . .", bar=b, gain=0.55, pitch=80)
    # C: STOMP. Kick + floor toms on every beat, a snare roll building through bar 20
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=16, gain=0.3)
    song.drums("kick", four, bar=16, repeat=4, gain=0.65)
    song.drums("tom", four, bar=16, repeat=4, gain=0.45, pitch=72)
    song.drums("tom", ". . x . . . x . . . x . . . x .", bar=16, repeat=3, gain=0.25, pitch=96)
    song.drums("hat", "x . x . x . x . x . x . x . x .", bar=16, repeat=3, gain=0.12)
    song.drums("snare", "x x x x x x x x . . . . . . . .", bar=19, gain=0.22)
    song.drums("snare", ". . . . . . . . x x x X . . . .", bar=19, gain=0.36)
    song.drums("crash", ". . . . . . . . . . . . x . . .", bar=19, gain=0.22)

    x = song.render(bars=20, reverb=0.15, loop=True)
    return soft_limit(x, 4.0)


# ------------------------------------------------------------------ musical cues

def podium() -> np.ndarray:
    song = Song(bpm=132)
    brass = Instrument("saw", a=0.01, d=0.15, s=0.7, r=0.25, detune=12, vibrato=(5.5, 0.12), lowpass=2800, gain=0.30)
    chord = Instrument("saw", a=0.01, d=0.6, s=0.55, r=1.2, detune=10, lowpass=2400, gain=0.13)
    sparkle = Instrument("square", duty=0.125, a=0.001, d=0.09, s=0.0, r=0.05, lowpass=6000, gain=0.12)
    ooo = Scoop("sine", a=0.15, d=0.4, s=0.8, r=0.9, vibrato=(6, 0.35), scoop=3, gain=0.25)
    bass = Instrument("triangle", a=0.005, d=0.2, s=0.7, r=0.3, gain=0.40)
    melody = bars("D5 . F#5 . A5 . . . G5 . F#5 . A5 _ _ .",
                  "B5 . A5 . G5 . B5 . C#6 . E6 . A5 . C#6 .",
                  "D6 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _")
    chords = bars("D4+F#4+A4 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _",
                  "G4+B4+D5 _ _ _ _ _ _ _ A4+C#5+E5 _ _ _ _ _ _ _",
                  "D4+F#4+A4+D5 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _")
    bline = bars("D3 _ _ _ A2 _ _ _ D3 _ _ _ F#3 _ _ _", "G2 _ _ _ B2 _ _ _ A2 _ _ _ C#3 _ _ _",
                 "D2 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _")
    spark = bars(". . . . . . . . . . . . . . . .", ". . . . . . . . . . . . . . . .",
                 "D6 F#6 A6 D7 F#6 A6 D7 . . . . . . . . .")
    for k, v in {"melody": melody, "chords": chords, "bass": bline, "sparkle": spark}.items():
        check_key(f"Podium {k}", v, D_MAJOR)
    song.add(brass, melody)
    song.add(chord, chords)
    song.add(bass, bline)
    song.add(sparkle, spark)
    song.add(ooo, ". . . . . . . . . . . . . . . . " * 2 + "A5 _ _ D6 _ _ _ _ _ _ _ _ _ _ _ _")
    song.drums("tom", "X . . . . . . . . . . . . . . .", bar=0, gain=0.7, pitch=note_freq("D2"))
    song.drums("tom", ". . . . . . . . x . x x X . . .", bar=1, gain=0.55, pitch=note_freq("A2"))
    song.drums("tom", "X . . . . . . . . . . . . . . .", bar=2, gain=0.8, pitch=note_freq("D2"))
    song.drums("kick", "x . . . . . . . . . . . . . . .", bar=2, gain=0.35)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=2, gain=0.5)
    song.drums("snare", ". . . . x . . . . . . . x . . .", bar=0, gain=0.3)
    x = song.render(bars=3, reverb=0.25, loop=False)
    return finish(soft_limit(x, 3.5), 5.5, 0.6)


def gameover() -> np.ndarray:
    out = blank(2.0)
    sad = Instrument("triangle", a=0.01, d=0.1, s=0.8, r=0.18, vibrato=(5, 0.25), slide=-1, gain=0.6)
    edge = Instrument("square", duty=0.25, a=0.01, d=0.1, s=0.5, r=0.15, vibrato=(5, 0.25), slide=-1,
                      lowpass=2000, gain=0.08)
    for t, nm, dur in ((0.0, "A4", 0.36), (0.42, "F4", 0.36), (0.84, "D4", 0.85)):
        place(out, sad.play(note_freq(nm), dur), t)
        place(out, edge.play(note_freq(nm), dur), t)
    # a soft tar gloop underneath
    t = tvec(0.6)
    gl = glide(220, 90, 0.6, "sine", vib=(12, 0.8)) * np.exp(-t * 4) * 0.25
    place(out, gl, 0.9)
    for bt in (1.45, 1.65):
        place(out, glide(240, 520, 0.045, "sine") * np.hanning(int(0.045 * SR)) * 0.25, bt)
    return finish(out, 2.0, 0.2)


def newbest() -> np.ndarray:
    song = Song(bpm=150)
    lead = Instrument("square", duty=0.5, a=0.003, d=0.08, s=0.6, r=0.12, vibrato=(6, 0.1), lowpass=5000, gain=0.30)
    harm = Instrument("square", duty=0.25, a=0.003, d=0.08, s=0.5, r=0.12, lowpass=4000, gain=0.13)
    sparkle = Instrument("square", duty=0.125, a=0.001, d=0.08, s=0.0, r=0.04, gain=0.12)
    bass = Instrument("triangle", a=0.003, d=0.1, s=0.7, r=0.2, gain=0.4)
    mel = bars("D5 . F#5 . A5 . G5 . F#5 . A5 _ _ . D6 _", "_ _ _ _ _ _ _ _ _ _ _ _ . . . .")
    hm = bars("A4 . D5 . F#5 . E5 . D5 . F#5 _ _ . A5 _", "_ _ _ _ _ _ _ _ _ _ _ _ . . . .")
    sp = bars(". . . . . . . . . . . . . . . .", "D6 F#6 A6 D7 F#6 A6 D7 A6 D7 . . . . . . .")
    bl = bars("D3 _ _ _ A2 _ _ _ D3 _ _ _ . . D2 _", "_ _ _ _ _ _ _ _ _ _ _ _ . . . .")
    for k, v in {"lead": mel, "harm": hm, "sparkle": sp, "bass": bl}.items():
        check_key(f"NewBest {k}", v, D_MAJOR)
    song.add(lead, mel)
    song.add(harm, hm)
    song.add(sparkle, sp)
    song.add(bass, bl)
    song.drums("snare", ". . . . . . . . . . x x X . . .", gain=0.3)
    song.drums("crash", ". . . . . . . . . . . . . . x .", gain=0.5)
    song.drums("kick", ". . . . . . . . . . . . . . x .", gain=0.6)
    x = song.render(bars=2, reverb=0.2, loop=False)
    return finish(soft_limit(x, 3.5), 2.2, 0.35)


# ------------------------------------------------------------------ sound effects (MUST)

def sfx_reveal() -> np.ndarray:
    out = blank(2.2)
    t = tvec(0.07)
    puff = bandpass_noise(len(t), 800, 4000) * np.exp(-t * 45) * 0.9
    place(out, puff, 0.0)
    place(out, drum("kick", 0.5), 0.0)
    squeal = Instrument("triangle", a=0.02, d=0.1, s=0.9, r=0.18, vibrato=(7, 0.4), slide=12, detune=15, gain=0.45)
    squeal_s = Instrument("sine", a=0.02, d=0.1, s=0.9, r=0.18, vibrato=(7, 0.4), slide=12, gain=0.35)
    squeal_e = Instrument("square", duty=0.25, a=0.02, d=0.1, s=0.7, r=0.15, vibrato=(7, 0.4), slide=12,
                          lowpass=3000, gain=0.07)
    for ins in (squeal, squeal_s, squeal_e):
        place(out, ins.play(note_freq("A4"), 0.5), 0.03)
    place(out, bell(note_freq("D6"), 0.75, 6.0), 0.2, 0.28)
    place(out, bell(note_freq("A6"), 0.75, 7.0), 0.23, 0.2)
    out = reverb(out, 0.3)
    return finish(out, 0.9, 0.12)


def sfx_anticipate() -> np.ndarray:
    dur = 0.35
    t = tvec(dur)
    shimmer = highpass(osc("noise", 0, len(t)), 4000) * (0.6 + 0.4 * np.sin(2 * np.pi * 3 * t)) * 0.35
    band = sweep_band(dur, 600, 3000, q=0.5) * 0.7
    gl = glide(note_freq("A5"), note_freq("A6"), dur, "sine", vib=(9, 0.3)) * 0.18
    rise = np.minimum(t / 0.02, 1) * (0.25 + 0.75 * (t / 0.30) ** 2)
    rise = np.where(t > 0.30, np.clip(1 - (t - 0.30) / 0.05, 0, 1), np.minimum(rise, 1.0))
    return (shimmer + band + gl) * rise


def sfx_ding() -> np.ndarray:
    dur = 0.4
    t = tvec(dur)
    d6, d5 = note_freq("D6"), note_freq("D5")
    y = np.sin(2 * np.pi * d6 * t) * np.exp(-t * 11)
    y += 0.25 * np.sin(2 * np.pi * d6 * 2.76 * t) * np.exp(-t * 25)
    y += 0.3 * osc("triangle", d5, len(t)) * np.exp(-t * 14)
    click = highpass(osc("noise", 0, len(t)), 3000) * np.exp(-t * 900) * 0.5
    th = tvec(0.06)
    thump = glide(140, 60, 0.06, "sine") * np.exp(-th * 50) * 0.5
    y += click
    y[: len(thump)] += thump
    y *= np.minimum(t / 0.001, 1)
    return finish(drive(y, 1.5), dur, 0.04)


def sfx_flip() -> np.ndarray:
    dur = 0.2
    out = blank(dur)
    t = tvec(dur)
    place(out, sweep(260, 90, 0.12, "triangle", decay=30) * 1.2, 0.0)
    tc = tvec(0.008)
    place(out, bandpass_noise(len(tc), 2000, 6000) * np.exp(-tc * 400) * 1.4, 0.0)
    ta = tvec(0.12)
    air = bandpass_noise(len(ta), 400, 1500) * np.sin(np.pi * ta / ta[-1]) ** 2 * 0.3 * 2.0
    place(out, air, 0.0)
    # the bone "TOK": a short hollow knock in the phone band
    tk = tvec(0.05)
    knock = (np.sin(2 * np.pi * 1050 * tk) + 0.5 * np.sin(2 * np.pi * 1630 * tk)) * np.exp(-tk * 90) * 0.35
    place(out, knock, 0.0)
    out *= np.minimum(t / 0.0005, 1)
    return finish(out, dur, 0.03)


def sfx_catch() -> np.ndarray:
    dur = 0.7
    out = blank(1.2)
    tf = tvec(0.06)
    place(out, glide(note_freq("D7"), note_freq("D6"), 0.06, "sine") * np.minimum(tf / 0.005, 1) * 0.4, 0.0)
    arp = Instrument("square", duty=0.25, a=0.001, d=0.05, s=0.5, r=0.04, lowpass=5000, gain=0.32)
    for k, nm in enumerate(("D5", "F5", "A5", "D6")):
        place(out, arp.play(note_freq(nm), 0.035), 0.06 + k * 0.035)
    place(out, bell(note_freq("D6"), 0.6, 6.5), 0.20, 0.45)
    place(out, bell(note_freq("A6"), 0.6, 7.5), 0.20, 0.3)
    for k, st in enumerate((0.22, 0.32, 0.45)):
        place(out, drum("hat", 0.5 - 0.1 * k), st)
    out = reverb(out, 0.15, 0.6)
    return finish(out, dur, 0.12)


def sfx_drain() -> np.ndarray:
    dur = 1.1
    out = blank(dur)
    tg = tvec(0.75)
    gl = glide(300, 70, 0.75, "sine", vib=(14, 1.0))
    gl_h = glide(300, 70, 0.75, "triangle", vib=(14, 1.0)) * 0.4  # harmonics so phones hear the gloop
    place(out, (gl + gl_h) * np.minimum(tg / 0.01, 1) * np.exp(-tg * 2.6) * 0.8, 0.0)
    ts = tvec(0.3)
    place(out, lowpass(osc("noise", 0, len(ts)), 700) * np.exp(-ts * 16) * 1.6, 0.0)
    for bt in (0.6, 0.85):
        tb = tvec(0.04)
        plop = glide(200, 500, 0.04, "sine") * np.sin(np.pi * tb / tb[-1]) * 0.45
        place(out, plop, bt)
    return finish(out, dur, 0.06)


def sfx_roar() -> np.ndarray:
    dur = 1.4
    out = blank(dur)
    # the ghost "ooo" lead-in
    ooo = Scoop("triangle", a=0.06, d=0.1, s=0.9, r=0.15, vibrato=(6, 0.5), scoop=4, scoop_time=0.12, gain=0.25)
    place(out, ooo.play(330, 0.22), 0.0)
    t0 = 0.18
    n = int((dur - t0) * SR)
    t = np.arange(n) / SR
    roar_d = dur - t0
    f = 110 * 2 ** (-7 * np.minimum(t / 1.0, 1) / 12)
    f = f * 2 ** (0.8 * np.minimum(t / 0.1, 1) * np.sin(2 * np.pi * 9 * t) / 12)
    saw = 0.6 * osc("saw", f, n) + 0.4 * osc("saw", f * 2 ** (25 / 1200), n)
    body = lowpass(saw, 1200)
    vowel = lowpass(highpass(saw, 450), 1300) * 2.4  # the "AW" formant, for phone speakers
    growl = lowpass(osc("noise", 0, n), 600) * 0.4 * (1 + 0.5 * np.sin(2 * np.pi * 23 * t))
    sub = np.sin(2 * np.pi * 55 * t) * 0.15
    over = osc("triangle", 440 * 2 ** (-5 * t / roar_d / 12) * 2 ** (0.4 * np.sin(2 * np.pi * 6 * t) / 12), n) * 0.2
    env = np.minimum(t / 0.08, 1)
    env = np.where(t > 0.8, np.clip(1 - (t - 0.8) / (roar_d - 0.8), 0, 1) ** 1.5, env)
    y = drive((body + vowel + growl + sub + over) * env, 3.0)
    place(out, y, t0)
    return finish(out, dur, 0.08)


def sfx_potion() -> np.ndarray:
    dur = 1.0
    out = blank(dur)
    for bt in (0.0, 0.12):
        tb = tvec(0.05)
        blip = glide(300, 600, 0.05, "sine") * np.sin(np.pi * tb / tb[-1]) * 0.6
        blip += glide(300, 600, 0.05, "triangle") * np.sin(np.pi * tb / tb[-1]) * 0.2
        place(out, blip, bt)
    sw = 0.7
    ts = tvec(sw)
    f = 150 * (600 / 150) ** (ts / sw) * 2 ** (0.6 * np.sin(2 * np.pi * 6 * ts) / 12)
    saw = osc("saw", f, len(ts)) * 0.6 + osc("saw", f * 1.006, len(ts)) * 0.4
    swell = lowpass(saw, 1500) + bandpass_noise(len(ts), 300, 2500) * 0.35
    env = np.sin(np.pi * np.minimum(ts / sw, 1)) ** 1.5 * np.minimum(ts / 0.05, 1)
    place(out, swell * env * 0.7, 0.25)
    return finish(out, dur, 0.05)


def sfx_sting() -> np.ndarray:
    out = blank(3.2)
    brass = Instrument("saw", a=0.01, d=0.25, s=0.55, r=0.6, detune=12, lowpass=2500, vibrato=(5.5, 0.1), gain=0.35)
    for nm in ("D5", "F#5", "A5"):
        place(out, brass.play(note_freq(nm), 0.75), 0.0)
    place(out, brass.play(note_freq("D4"), 0.75), 0.0, 0.6)
    place(out, highpass(drum("kick", 1.2), 90), 0.0, 0.6)
    place(out, drum("crash", 1.0), 0.0, 0.4)
    sp = Instrument("square", duty=0.125, a=0.001, d=0.07, s=0.2, r=0.15, gain=0.22)
    for k, nm in enumerate(("D6", "F#6", "A6", "D7")):
        place(out, sp.play(note_freq(nm), 0.04), 0.08 + k * 0.04)
    out = reverb(out, 0.3)
    return finish(soft_limit(out, 3.0), 1.6, 0.35)


# ------------------------------------------------------------------ sound effects (SHOULD / COULD)

def sfx_rumble() -> np.ndarray:
    dur = 1.6
    out = blank(dur)
    t = tvec(dur)
    for st in (0.0, 0.8):
        place(out, drum("tom", 1.0, 45) * 0.45, st)
        tt = tvec(0.18)
        thud = bandpass_noise(len(tt), 180, 1000) * np.exp(-tt * 22) * np.minimum(tt / 0.002, 1) * 2.2
        thud += osc("triangle", 90 * (1 + 0.6 * np.exp(-tt * 30)), len(tt)) * np.exp(-tt * 18) * 0.6
        place(out, thud, st)
        place(out, bandpass_noise(int(0.35 * SR), 300, 900) * np.exp(-tvec(0.35) * 9) * 0.6, st + 0.02)
    bed = (np.sin(2 * np.pi * 38 * t) + np.sin(2 * np.pi * 55 * t)) * 0.12 * np.minimum(t / 0.15, 1)
    rattle = bandpass_noise(len(t), 150, 300) * 1.6 * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * t)) * np.minimum(t / 0.01, 1)
    out += bed + rattle
    return finish(soft_limit(out, 3.0), dur, 0.4)


def sfx_whoosh() -> np.ndarray:
    dur = 0.9
    t = tvec(dur)
    band = sweep_band(dur, 450, 5500, q=0.6)
    env = np.where(t < 0.35, np.sin(np.pi / 2 * t / 0.35) ** 2, np.cos(np.pi / 2 * np.clip((t - 0.35) / 0.55, 0, 1)) ** 2)
    ooo = glide(300, 600, dur, "sine", vib=(5, 0.3)) * 0.2
    y = band * env + ooo * env
    y = delay(y, 0.09, 0.3, 0.25)
    return finish(y, dur, 0.08)


def sfx_chime() -> np.ndarray:
    out = blank(0.8)
    for k, nm in enumerate(("D6", "F6", "A6")):
        place(out, bell(note_freq(nm), 0.6, 8.0), k * 0.06, 0.5)
        place(out, osc("triangle", note_freq(nm) / 2, int(0.15 * SR)) * np.exp(-tvec(0.15) * 25) * 0.15, k * 0.06)
    place(out, drum("hat", 0.35), 0.0)
    place(out, drum("hat", 0.25), 0.12)
    return finish(out, 0.6, 0.1)


def sfx_surge() -> np.ndarray:
    out = blank(2.6)
    rd = 1.45
    t = tvec(rd)
    f = 110 * 8 ** (t / rd)
    saw = osc("saw", f, len(t)) * 0.6 + osc("saw", f * 1.008, len(t)) * 0.4
    place(out, lowpass(saw, 3500) * (0.25 + 0.75 * t / rd) * 0.5, 0.0)
    # a snare roll accelerating from 8ths to 32nds
    pos, step = 0.0, 0.18
    while pos < rd:
        place(out, drum("snare", 0.35 + 0.5 * pos / rd), pos)
        pos += step
        step = max(0.045, step * 0.86)
    place(out, drum("crash", 1.0), rd)
    place(out, drum("kick", 0.6), rd)
    ooo = Scoop("sine", a=0.05, d=0.2, s=0.8, r=0.4, vibrato=(6, 0.5), scoop=3, gain=0.4)
    place(out, ooo.play(note_freq("A5"), 0.3), rd)
    place(out, ooo.play(note_freq("D6"), 0.3), rd + 0.02, 0.7)
    out = reverb(out, 0.2)
    return finish(soft_limit(out, 3.5), 2.0, 0.3)


def sfx_eggcrack() -> np.ndarray:
    out = blank(0.35)
    for ct in (0.0, 0.06):
        tc = tvec(0.03)
        crack = bandpass_noise(len(tc), 1500, 6000) * np.exp(-tc * 150) * 1.2
        crack += (np.sin(2 * np.pi * 850 * tc) + 0.6 * np.sin(2 * np.pi * 1370 * tc)) * np.exp(-tc * 90) * 0.5
        place(out, crack, ct)
    for k, rt in enumerate((0.15, 0.2, 0.26)):
        tr = tvec(0.02)
        tick = bandpass_noise(len(tr), 2000, 7000) * np.exp(-tr * 250) * (0.5 - 0.1 * k)
        place(out, tick, rt)
    return finish(out, 0.35, 0.03)


def sfx_lantern() -> np.ndarray:
    dur = 1.2
    out = blank(dur)
    t = tvec(dur)
    swell = 0.6 * np.sin(2 * np.pi * note_freq("D3") * t) + 0.6 * osc("triangle", note_freq("D4"), len(t))
    out += swell * np.sin(np.pi * t / dur) ** 1.5 * 0.35
    for k, nm in enumerate(("D5", "A5", "D6")):
        place(out, bell(note_freq(nm), 0.9, 4.5), 0.08 + k * 0.08, 0.5)
    tw = tvec(0.6)
    place(out, sweep_band(0.6, 300, 2500, q=0.8) * np.sin(np.pi * tw / tw[-1]) ** 2 * 0.3, 0.0)
    out = reverb(out, 0.25, 0.8)
    return finish(out, dur, 0.15)


# ------------------------------------------------------------------ render + stats

FILES = {
    # key: (file, builder, is_loop)
    "Calm": ("calm.ogg", calm, True),
    "Rampage": ("rampage.ogg", rampage, True),
    "Reveal": ("reveal.ogg", sfx_reveal, False),
    "Anticipate": ("anticipate.ogg", sfx_anticipate, False),
    "Ding": ("ding.ogg", sfx_ding, False),
    "Flip": ("flip.ogg", sfx_flip, False),
    "Catch": ("catch.ogg", sfx_catch, False),
    "Drain": ("drain.ogg", sfx_drain, False),
    "Roar": ("roar.ogg", sfx_roar, False),
    "Potion": ("potion.ogg", sfx_potion, False),
    "Sting": ("sting.ogg", sfx_sting, False),
    "Rumble": ("rumble.ogg", sfx_rumble, False),
    "Whoosh": ("whoosh.ogg", sfx_whoosh, False),
    "Chime": ("chime.ogg", sfx_chime, False),
    "Podium": ("podium.ogg", podium, False),
    "GameOver": ("gameover.ogg", gameover, False),
    "SurgeRiser": ("surge.ogg", sfx_surge, False),
    "NewBest": ("newbest.ogg", newbest, False),
    "EggCrack": ("eggcrack.ogg", sfx_eggcrack, False),
    "Lantern": ("lantern.ogg", sfx_lantern, False),
}


def db(x: float) -> float:
    return 20 * np.log10(max(x, 1e-9))


def stats(key: str, raw: np.ndarray, path: Path, is_loop: bool) -> str:
    peak = float(np.max(np.abs(raw))) or 1.0
    y = raw / peak * 10 ** (-1 / 20)  # what export() writes
    rms = float(np.sqrt(np.mean(y ** 2)))
    spec = np.abs(np.fft.rfft(y)) ** 2
    freqs = np.fft.rfftfreq(len(y), 1 / SR)
    band = float(spec[(freqs >= 150) & (freqs <= 4000)].sum() / (spec.sum() or 1))
    phone = db(float(np.sqrt(np.mean(highpass(y, 150) ** 2))))
    onset_ms = float(np.argmax(np.abs(y) >= 0.5 * np.max(np.abs(y))) / SR * 1000)
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
                                str(path)], capture_output=True, text=True).stdout.strip() or 0)
    if is_loop:
        d = np.abs(np.diff(y))
        seam = abs(y[0] - y[-1])
        seam_txt = f"{seam:.4f} (p99 step {np.percentile(d, 99):.4f})"
    else:
        seam_txt = f"end {abs(y[-1]):.4f}"
    return (f"| {key:<10} | {dur:6.2f} | {db(peak):+6.1f} | {db(rms):6.1f} | {db(1) - 1 - db(rms):5.1f} "
            f"| {band * 100:5.1f}% | {phone:6.1f} | {onset_ms:6.0f} | {seam_txt} |")


def main(argv: list[str]) -> int:
    want = {a.lower() for a in argv}
    rows = []
    for key, (fname, build, is_loop) in FILES.items():
        if want and key.lower() not in want and fname.split(".")[0] not in want:
            continue
        raw = build()
        path = export(raw, HERE / fname)
        rows.append(stats(key, raw, path, is_loop))
    print()
    print("| Key        | Dur s  | RawPk  | RMS dB | Crest | 150-4k | Phone dB | Onset ms | Seam (loop) / end sample |")
    print("|------------|--------|--------|--------|-------|--------|----------|----------|--------------------------|")
    print("\n".join(rows))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
