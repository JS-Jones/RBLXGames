"""A small numpy synthesizer and step sequencer for original game music and sound effects.

Use it from games/NNN/audio/compose.py:

    import sys; sys.path.insert(0, "scripts/audio")       # run from the repo root
    from synth import *

    lead = Instrument("square", duty=0.25, a=0.005, d=0.12, s=0.5, r=0.08, vibrato=(5.5, 0.15), gain=0.35)
    bass = Instrument("triangle", a=0.002, d=0.2, s=0.7, r=0.05, gain=0.5)
    pad  = Instrument("saw", a=0.3, d=0.5, s=0.6, r=0.6, detune=8, lowpass=1800, gain=0.18)

    song = Song(bpm=120)                       # 16 steps per bar (16th notes)
    A_lead = "E5 _ G5 _ A5 _ _ _  G5 _ E5 _ D5 _ _ _"     # one token per step; "_" holds, "." rests
    song.add(lead, A_lead, bar=0, repeat=2)
    song.add(bass, "A2 _ _ _ . . A2 _ C3 _ _ _ . . E2 _", bar=0, repeat=4)
    song.add(pad, "A3+C4+E4 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _", bar=0, repeat=4)   # "+" = chord
    song.drums("kick",  "x . . . x . . . x . . . x . . .", bar=0, repeat=4)
    song.drums("snare", ". . . . x . . . . . . . x . . X", bar=0, repeat=4)    # X = accent
    song.drums("hat",   "x x x x x x x x x x x x x x x x", bar=0, repeat=4, gain=0.25)
    audio = song.render(bars=4, reverb=0.25, loop=True)    # loop=True wraps tails so it loops seamlessly
    export(audio, "games/NNN/audio/main_theme.ogg")

    export(sfx_coin(), "games/NNN/audio/coin.ogg")

Waves: sine, square (duty), triangle, saw, noise. Instruments have an ADSR envelope, vibrato (rate Hz,
depth in semitones), detune (cents; adds a second voice), lowpass (Hz), slide (semitones over the note) and gain.
Drum kinds: kick, snare, hat, openhat, clap, tom (pitch=...), crash.
Effects: lowpass, highpass, delay, reverb, bitcrush, drive. Helpers: note_freq("C#4"), scale_notes("A", "minor", 3).
SFX: sfx_coin, sfx_jump, sfx_hit, sfx_explosion, sfx_powerup, sfx_lose, sfx_win, sfx_click, sfx_whoosh,
     sfx_blip(freq), sweep(f0, f1, dur, wave). All return float arrays at SR.
export(x, path.ogg|.mp3|.wav) normalises to -1 dBFS, converts with ffmpeg and prints the duration and peak.
"""

from __future__ import annotations

import re
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

SR = 44100
_rng = np.random.default_rng(1234)

NOTE_INDEX = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "harmonic_minor": [0, 2, 3, 5, 7, 8, 11], "pentatonic": [0, 2, 4, 7, 9],
    "minor_pentatonic": [0, 3, 5, 7, 10], "blues": [0, 3, 5, 6, 7, 10], "whole": [0, 2, 4, 6, 8, 10],
}


# ---------------------------------------------------------------- pitch helpers
def note_midi(name: str) -> int:
    m = re.fullmatch(r"([A-Ga-g])([#b]?)(-?\d)", name.strip())
    if not m:
        raise ValueError(f"Bad note name: {name!r} (use e.g. C4, F#3, Bb5)")
    letter, acc, octave = m.groups()
    n = NOTE_INDEX[letter.upper()] + (1 if acc == "#" else -1 if acc == "b" else 0)
    return 12 * (int(octave) + 1) + n


def note_freq(name: str) -> float:
    return 440.0 * 2 ** ((note_midi(name) - 69) / 12)


def scale_notes(root: str, scale: str = "major", octave: int = 4, count: int = 8) -> list[str]:
    """e.g. scale_notes("A", "minor", 3) -> ["A3", "B3", "C4", ...]"""
    names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    base = note_midi(f"{root}{octave}")
    steps = SCALES[scale]
    out = []
    for i in range(count):
        midi = base + steps[i % len(steps)] + 12 * (i // len(steps))
        out.append(f"{names[midi % 12]}{midi // 12 - 1}")
    return out


# ---------------------------------------------------------------- oscillators
def osc(kind: str, freq, n: int, duty: float = 0.5) -> np.ndarray:
    """freq: a number or an array of n per-sample frequencies."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    phase = np.cumsum(f) / SR
    frac = phase % 1.0
    if kind == "sine":
        return np.sin(2 * np.pi * phase)
    if kind == "square":
        return np.where(frac < duty, 1.0, -1.0)
    if kind == "triangle":
        return 4 * np.abs(frac - 0.5) - 1
    if kind == "saw":
        return 2 * frac - 1
    if kind == "noise":
        return _rng.uniform(-1, 1, n)
    raise ValueError(f"Unknown wave {kind!r}")


def adsr(n: int, a: float, d: float, s: float, r: float, gate: int) -> np.ndarray:
    """gate = samples the note is held; the release follows the gate."""
    env = np.zeros(n)
    a_n, d_n, r_n = max(1, int(a * SR)), max(1, int(d * SR)), max(1, int(r * SR))
    g = min(gate, n)
    idx = np.arange(g)
    held = np.where(idx < a_n, idx / a_n,
                    np.where(idx < a_n + d_n, 1 - (1 - s) * (idx - a_n) / d_n, s))
    env[:g] = held
    level = held[-1] if g > 0 else 0
    rel = np.arange(min(r_n, n - g))
    env[g:g + len(rel)] = level * (1 - rel / r_n)
    return env


# ---------------------------------------------------------------- effects
def _fftconv(x: np.ndarray, h: np.ndarray) -> np.ndarray:
    n = len(x) + len(h) - 1
    size = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(h, size), size)[: len(x)]


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """One-pole lowpass, computed as an FFT convolution with its (truncated) impulse response."""
    a = 1 - np.exp(-2 * np.pi * min(cutoff, SR / 2) / SR)
    if a >= 0.999 or len(x) == 0:
        return x.copy()
    taps = int(min(np.log(1e-5) / np.log(1 - a), SR)) + 1
    h = a * (1 - a) ** np.arange(taps)
    return _fftconv(x, h)


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - lowpass(x, cutoff)


def delay(x: np.ndarray, time: float = 0.25, feedback: float = 0.35, mix: float = 0.3) -> np.ndarray:
    d = int(time * SR)
    y = np.concatenate([x, np.zeros(d * 6)])
    wet = np.zeros_like(y)
    for k in range(1, 7):
        wet[d * k:d * k + len(x)] += x * (feedback ** (k - 1))
    return y * (1 - mix) + wet * mix


def _comb(x: np.ndarray, d: int, fb: float) -> np.ndarray:
    """y[n] = x[n] + fb*y[n-d], computed one block of d samples at a time."""
    y = x.copy()
    for k in range(d, len(y), d):
        e = min(k + d, len(y))
        y[k:e] += fb * y[k - d:e - d]
    return y


def _allpass(x: np.ndarray, d: int, g: float) -> np.ndarray:
    """y[n] = -g*x[n] + x[n-d] + g*y[n-d]."""
    y = -g * x
    y[d:] += x[:-d]
    for k in range(d, len(y), d):
        e = min(k + d, len(y))
        y[k:e] += g * y[k - d:e - d]
    return y


def reverb(x: np.ndarray, amount: float = 0.25, size: float = 1.0) -> np.ndarray:
    """Cheap Schroeder-style reverb (4 combs + 2 allpasses)."""
    if amount <= 0:
        return x
    tail = int(SR * 1.5 * size)
    y = np.concatenate([x, np.zeros(tail)])
    wet = np.zeros_like(y)
    for ms, fb in ((29.7, 0.77), (37.1, 0.75), (41.1, 0.73), (43.7, 0.71)):
        wet += _comb(y, int(ms * size * SR / 1000), fb)
    wet /= 4
    for ms in (5.0, 1.7):
        wet = _allpass(wet, int(ms * SR / 1000), 0.5)
    return y * (1 - amount) + highpass(wet, 200) * amount


def bitcrush(x: np.ndarray, bits: int = 6, downsample: int = 2) -> np.ndarray:
    y = np.repeat(x[::downsample], downsample)[: len(x)]
    q = 2 ** (bits - 1)
    return np.round(y * q) / q


def drive(x: np.ndarray, amount: float = 2.0) -> np.ndarray:
    return np.tanh(x * amount) / np.tanh(amount)


# ---------------------------------------------------------------- instruments
class Instrument:
    def __init__(self, wave: str = "square", duty: float = 0.5, a: float = 0.01, d: float = 0.1,
                 s: float = 0.7, r: float = 0.1, vibrato: tuple[float, float] | None = None,
                 detune: float = 0.0, lowpass: float | None = None, slide: float = 0.0,
                 gain: float = 0.4):
        self.wave, self.duty = wave, duty
        self.a, self.d, self.s, self.r = a, d, s, r
        self.vibrato, self.detune, self.cutoff, self.slide, self.gain = vibrato, detune, lowpass, slide, gain

    def play(self, freq: float, dur: float, velocity: float = 1.0) -> np.ndarray:
        gate = int(dur * SR)
        n = gate + int(self.r * SR) + 1
        t = np.arange(n) / SR
        f = np.full(n, freq)
        if self.slide:
            f *= 2 ** (self.slide * np.minimum(t / max(dur, 1e-3), 1) / 12)
        if self.vibrato:
            rate, depth = self.vibrato
            ramp = np.minimum(t / 0.15, 1)  # vibrato fades in
            f *= 2 ** (depth * ramp * np.sin(2 * np.pi * rate * t) / 12)
        y = osc(self.wave, f, n, self.duty)
        if self.detune:
            y = 0.6 * y + 0.4 * osc(self.wave, f * 2 ** (self.detune / 1200), n, self.duty)
        if self.cutoff:
            y = lowpass(y, self.cutoff)
        return y * adsr(n, self.a, self.d, self.s, self.r, gate) * self.gain * velocity


# ---------------------------------------------------------------- drums
def drum(kind: str, velocity: float = 1.0, pitch: float = 120.0) -> np.ndarray:
    if kind == "kick":
        n = int(0.35 * SR)
        t = np.arange(n) / SR
        f = 45 + 110 * np.exp(-t * 28)
        y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
        y += 0.3 * osc("noise", 0, n) * np.exp(-t * 200)
    elif kind == "snare":
        n = int(0.25 * SR)
        t = np.arange(n) / SR
        y = 0.5 * np.sin(2 * np.pi * 185 * t) * np.exp(-t * 25)
        y += highpass(osc("noise", 0, n), 1200) * np.exp(-t * 18)
    elif kind in ("hat", "openhat"):
        n = int((0.35 if kind == "openhat" else 0.06) * SR)
        t = np.arange(n) / SR
        y = highpass(osc("noise", 0, n), 6000) * np.exp(-t * (8 if kind == "openhat" else 60))
    elif kind == "clap":
        n = int(0.25 * SR)
        t = np.arange(n) / SR
        env = np.exp(-t * 22) + sum(np.exp(-np.maximum(t - k * 0.01, 0) * 200) * (t >= k * 0.01) for k in range(3))
        y = highpass(osc("noise", 0, n), 900) * env * 0.5
    elif kind == "tom":
        n = int(0.4 * SR)
        t = np.arange(n) / SR
        f = pitch * (1 + 0.5 * np.exp(-t * 20))
        y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8)
    elif kind == "crash":
        n = int(1.4 * SR)
        t = np.arange(n) / SR
        y = highpass(osc("noise", 0, n), 3000) * np.exp(-t * 3) * 0.6
    else:
        raise ValueError(f"Unknown drum {kind!r}")
    return y * velocity


# ---------------------------------------------------------------- sequencer
class Song:
    def __init__(self, bpm: float = 120, steps_per_bar: int = 16):
        self.bpm, self.steps_per_bar = bpm, steps_per_bar
        self.step_s = 60.0 / bpm / 4  # one step = a 16th note
        self.events: list[tuple[float, np.ndarray]] = []

    def _tokens(self, pattern: str) -> list[str]:
        return pattern.split()

    def add(self, inst: Instrument, pattern: str, bar: int = 0, repeat: int = 1,
            transpose: int = 0, velocity: float = 1.0):
        """pattern: one token per step. Note (C4), chord (C4+E4+G4), "_" = hold previous, "." or "-" = rest."""
        toks = self._tokens(pattern)
        for rep in range(repeat):
            start_step = (bar * self.steps_per_bar) + rep * len(toks)
            i = 0
            while i < len(toks):
                tok = toks[i]
                if tok in (".", "-", "_"):
                    i += 1
                    continue
                length = 1
                while i + length < len(toks) and toks[i + length] == "_":
                    length += 1
                accent = 1.25 if tok.endswith("!") else 1.0
                for name in tok.rstrip("!").split("+"):
                    freq = note_freq(name) * 2 ** (transpose / 12)
                    audio = inst.play(freq, length * self.step_s * 0.98, velocity * accent)
                    self.events.append(((start_step + i) * self.step_s, audio))
                i += length

    def drums(self, kind: str, pattern: str, bar: int = 0, repeat: int = 1, gain: float = 0.6,
              pitch: float = 120.0):
        """x = hit, X = accent, anything else = rest."""
        toks = self._tokens(pattern)
        hit = drum(kind, 1.0, pitch) * gain
        for rep in range(repeat):
            start_step = bar * self.steps_per_bar + rep * len(toks)
            for i, tok in enumerate(toks):
                if tok in ("x", "X"):
                    self.events.append(((start_step + i) * self.step_s, hit * (1.3 if tok == "X" else 1.0)))

    def render(self, bars: int, reverb: float = 0.0, loop: bool = True, swing: float = 0.0) -> np.ndarray:
        length = int(bars * self.steps_per_bar * self.step_s * SR)
        tail = int(3 * SR)
        buf = np.zeros(length + tail)
        for t, audio in self.events:
            s = int(t * SR)
            if swing and int(round(t / self.step_s)) % 2 == 1:
                s += int(swing * self.step_s * SR)
            e = min(s + len(audio), len(buf))
            if s < len(buf):
                buf[s:e] += audio[: e - s]
        if reverb:
            buf = globals()["reverb"](buf, reverb)[: length + tail]
        if loop:  # fold the tail back onto the start so the loop point is seamless
            out = buf[:length].copy()
            spill = buf[length:]
            out[: min(len(spill), length)] += spill[:length]
            return out
        return buf


# ---------------------------------------------------------------- sound effects
def sweep(f0: float, f1: float, dur: float, wave: str = "square", duty: float = 0.5,
          decay: float = 4.0) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    return osc(wave, f, n, duty) * np.exp(-t * decay) * 0.6


def sfx_blip(freq: float = 880, dur: float = 0.08, wave: str = "square") -> np.ndarray:
    return Instrument(wave, duty=0.25, a=0.001, d=0.04, s=0.4, r=0.03, gain=0.6).play(freq, dur)


def sfx_coin() -> np.ndarray:
    i = Instrument("square", duty=0.25, a=0.001, d=0.05, s=0.6, r=0.12, gain=0.5)
    a, b = i.play(note_freq("B5"), 0.07), i.play(note_freq("E6"), 0.25)
    out = np.zeros(int(0.07 * SR) + len(b))
    out[: len(a)] += a
    out[int(0.07 * SR):] += b
    return out


def sfx_jump() -> np.ndarray:
    return sweep(220, 660, 0.18, "square", 0.5, 6)


def sfx_hit() -> np.ndarray:
    n = int(0.2 * SR)
    t = np.arange(n) / SR
    return drive(sweep(400, 80, 0.2, "square", 0.5, 12) + 0.5 * osc("noise", 0, n) * np.exp(-t * 30), 2.5) * 0.7


def sfx_explosion() -> np.ndarray:
    n = int(1.0 * SR)
    t = np.arange(n) / SR
    y = lowpass(osc("noise", 0, n), 900) * np.exp(-t * 4) * 1.6
    return drive(y + drum("kick", 1.2), 2.0) * 0.8


def sfx_powerup() -> np.ndarray:
    i = Instrument("square", duty=0.5, a=0.001, d=0.03, s=0.7, r=0.03, gain=0.4)
    notes = scale_notes("C", "major", 5, 8)
    step = 0.05
    out = np.zeros(int(step * SR * len(notes) + 0.2 * SR))
    for k, nm in enumerate(notes):
        a = i.play(note_freq(nm), step)
        s = int(k * step * SR)
        out[s:s + len(a)] += a
    return out


def _jingle(notes: list[str], step: float, wave: str = "square") -> np.ndarray:
    i = Instrument(wave, duty=0.5, a=0.005, d=0.1, s=0.6, r=0.15, vibrato=(6, 0.1), gain=0.45)
    out = np.zeros(int(step * SR * (len(notes) + 4)))
    for k, nm in enumerate(notes):
        if nm in (".", "_"):
            continue
        hold = step * (3 if k == len(notes) - 1 else 1)
        a = i.play(note_freq(nm), hold)
        s = int(k * step * SR)
        e = min(s + len(a), len(out))
        out[s:e] += a[: e - s]
    return out


def sfx_win() -> np.ndarray:
    return _jingle(["C5", "E5", "G5", "C6", ".", "G5", "C6"], 0.11)


def sfx_lose() -> np.ndarray:
    return _jingle(["G4", "F#4", "F4", "E4"], 0.22, "triangle")


def sfx_click() -> np.ndarray:
    return sfx_blip(1200, 0.025)


def sfx_whoosh() -> np.ndarray:
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    env = np.sin(np.pi * t / t[-1]) ** 2
    return bandpass_noise(n, 600, 3000) * env * 0.8


def bandpass_noise(n: int, lo: float, hi: float) -> np.ndarray:
    return lowpass(highpass(osc("noise", 0, n), lo), hi)


# ---------------------------------------------------------------- export
def export(x: np.ndarray, path: str | Path, peak_db: float = -1.0) -> Path:
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    x = np.nan_to_num(np.asarray(x, dtype=float))
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 10 ** (peak_db / 20)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "out.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        if path.suffix == ".wav":
            path.write_bytes(wav.read_bytes())
        else:
            codec = ["-c:a", "libvorbis", "-q:a", "5"] if path.suffix == ".ogg" else ["-c:a", "libmp3lame", "-q:a", "3"]
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), *codec, str(path)], check=True)
    print(f"wrote {path} ({len(x) / SR:.2f}s, {path.stat().st_size // 1024} KB)")
    return path
