#!/usr/bin/env python3
"""Rock Tycoon: original music and the NEW sound effects (design/audio.md). Run from the repo root:

    python3 games/005-rock-tycoon/audio/compose.py [name ...]

The drop sounds (Plink, bins, Slam, tally...) are game 002's uploads, reused by asset ID, unchanged.
Everything here is in C major / C pentatonic so it agrees with 002's plink chain and bin chords.
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts" / "audio"))
from synth import *  # noqa: E402,F403

OUT = Path(__file__).resolve().parent
N = note_freq


# ---------------------------------------------------------------- helpers
def buf(sec):
    return np.zeros(int(sec * SR))


def tvec(sec):
    return np.arange(int(sec * SR)) / SR


def put(out, sig, t, gain=1.0):
    s = int(t * SR)
    e = min(s + len(sig), len(out))
    if e > s:
        out[s:e] += sig[: e - s] * gain
    return out


def tail(x, sec=0.03):
    n = min(len(x), int(sec * SR))
    x[-n:] *= np.linspace(1, 0, n)
    return x


def chime(freq, dur=0.5, decay=9.0, partial=0.22, square=0.12, click=0.25):
    """Arcade chime (same voice as 002): sine + octave + bell partial + a soft pulse edge + a tick."""
    t = tvec(dur)
    n = len(t)
    env = np.exp(-t * decay) * np.minimum(t / 0.0015, 1)
    y = np.sin(2 * np.pi * freq * t)
    y += 0.35 * np.sin(2 * np.pi * 2 * freq * t) * np.exp(-t * decay * 0.8)
    y += partial * np.sin(2 * np.pi * 2.76 * freq * t) * np.exp(-t * decay * 2.2)
    if square:
        y += square * lowpass(osc("square", freq, n, 0.125), 5000) * np.exp(-t * decay * 2.5)
    y *= env
    if click:
        y += click * highpass(osc("noise", 0, n), 4000) * np.exp(-t * 400)
    return y


def thump(f0=140, f1=55, dur=0.3, decay=12):
    t = tvec(dur)
    f = f1 + (f0 - f1) * np.exp(-t * 25)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)


def noise_hit(dur, lo, hi, decay):
    t = tvec(dur)
    return bandpass_noise(len(t), lo, hi) * np.exp(-t * decay)


def ring(freqs, dur, decay):
    """Inharmonic metal ring (pickaxe tip, tank wall)."""
    t = tvec(dur)
    y = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * decay * (1 + k * 0.4)) / (1 + k) for k, f in enumerate(freqs))
    return y * np.minimum(t / 0.001, 1)


def trim(x, floor_db=-54.0):
    a = np.abs(x)
    above = np.nonzero(a > a.max() * 10 ** (floor_db / 20))[0]
    end = min(len(x), above[-1] + int(0.02 * SR)) if len(above) else len(x)
    return tail(x[:end].copy(), 0.02)


# ---------------------------------------------------------------- mining
def mine():
    """Pickaxe on stone: a stony crack, a short steel ping and a low knock. Played pitched 0.9-1.1."""
    out = buf(0.3)
    put(out, noise_hit(0.12, 1200, 6000, 45), 0, 0.9)
    put(out, ring([2350, 3420, 5100], 0.25, 22), 0, 0.35)
    put(out, thump(220, 90, 0.18, 22), 0, 0.8)
    return out


def mine_crit():
    """Critical swing: the normal hit, a brighter ping and a quick C6-G6 sparkle."""
    out = buf(0.55)
    put(out, mine(), 0, 1.0)
    put(out, ring([3135, 4700], 0.3, 14), 0.0, 0.3)
    put(out, chime(N("C6"), 0.3, 12, click=0.1), 0.05, 0.45)
    put(out, chime(N("G6"), 0.35, 11, click=0.1), 0.11, 0.4)
    return out


def rock_break():
    """The vein cracks open: a crumble of falling chunks, then a small reward chime E5-G5-C6."""
    out = buf(0.85)
    put(out, thump(160, 50, 0.35, 9), 0, 1.0)
    put(out, noise_hit(0.3, 150, 2500, 10), 0, 0.8)
    rng = np.random.default_rng(5)
    for k in range(7):
        t0 = 0.05 + k * 0.045 + rng.uniform(0, 0.02)
        put(out, noise_hit(0.06, 400, 3500, 70), t0, 0.5 * (1 - k / 9))
        put(out, thump(180 - k * 12, 80, 0.08, 40), t0, 0.35)
    for k, nm in enumerate(("E5", "G5", "C6")):
        put(out, chime(N(nm), 0.35, 10, click=0.05), 0.22 + k * 0.07, 0.35)
    return out


def backpack_full():
    """Soft 'bag is stuffed': a leather thump and a gentle descending G4-C4 boop (not an error buzz)."""
    out = buf(0.45)
    put(out, thump(120, 60, 0.2, 18), 0, 0.8)
    put(out, noise_hit(0.08, 200, 1200, 40), 0, 0.4)
    boop = Instrument("triangle", a=0.003, d=0.12, s=0.3, r=0.08, gain=0.6)
    put(out, boop.play(N("G4"), 0.1), 0.04)
    put(out, boop.play(N("C4"), 0.16), 0.16)
    return out


def tank_load():
    """A rock lands in the steel tank: a hollow clunk with a metal-wall ring."""
    out = buf(0.5)
    put(out, thump(150, 70, 0.3, 14), 0, 1.0)
    put(out, ring([310, 470, 690, 1130], 0.45, 9), 0.0, 0.45)
    put(out, noise_hit(0.05, 600, 4000, 80), 0, 0.5)
    return out


def smelt():
    """Furnace: a fire whoosh up, a sizzle, and the new ball pops out (bright up-pop to G5)."""
    out = buf(0.7)
    t = tvec(0.4)
    roar = lowpass(osc("noise", 0, len(t)), 900) * np.sin(np.pi * np.minimum(t / 0.4, 1)) ** 1.5
    put(out, roar, 0, 0.9)
    put(out, noise_hit(0.3, 3000, 9000, 12), 0.1, 0.2)
    put(out, sweep(N("C5"), N("G5"), 0.09, "sine") * np.exp(-tvec(0.09) * 10)[: len(sweep(N("C5"), N("G5"), 0.09, "sine"))], 0.34, 0.8)
    put(out, chime(N("G5"), 0.3, 12, square=0.05, click=0.1), 0.42, 0.45)
    return out


def belt_hum():
    """Seamless 2 s loop: low motor hum (whole cycles) + roller ticks every 1/8 s."""
    dur = 2.0
    t = tvec(dur)
    y = 0.5 * np.sin(2 * np.pi * 55 * t) + 0.25 * np.sin(2 * np.pi * 110 * t) + 0.08 * osc("saw", 55, len(t))
    y = lowpass(y, 500) * (1 + 0.1 * np.sin(2 * np.pi * 2 * t))
    ticks = buf(dur)
    for k in range(16):
        put(ticks, noise_hit(0.025, 1500, 5000, 160), k / 8, 0.25 if k % 2 == 0 else 0.15)
    y = y + ticks
    return y  # loop: not trimmed, no fade (whole cycles of 55/110 Hz and 2 Hz)


def gate():
    """Upgrader pass: a quick bright zap-ding at C6 (the client pitches it up a semitone per gate)."""
    out = buf(0.35)
    put(out, sweep(N("C5"), N("C6"), 0.05, "square", 0.25) * 0.25, 0)
    put(out, chime(N("C6"), 0.3, 13, square=0.15, click=0.2), 0.04, 1.0)
    put(out, noise_hit(0.12, 6000, 12000, 30), 0.04, 0.2)
    return out


def pad_buy():
    """Tycoon pad buy: cha-ching coins, a wooden build thunk, and C-E-G up."""
    out = buf(0.8)
    put(out, thump(200, 80, 0.2, 18), 0.0, 0.7)
    put(out, noise_hit(0.06, 500, 3000, 60), 0.0, 0.5)
    for k, nm in enumerate(("C5", "E5", "G5")):
        put(out, chime(N(nm), 0.4, 9, square=0.15), 0.05 + k * 0.06, 0.6)
    put(out, chime(N("C6"), 0.5, 7, square=0.1), 0.25, 0.6)
    put(out, ring([4186, 5274], 0.2, 20), 0.27, 0.15)
    return out


# ---------------------------------------------------------------- milestones
def area_unlock():
    """Gate boulders tumble away, then a rising C-F-G-C fanfare."""
    out = buf(2.2)
    rng = np.random.default_rng(9)
    for k in range(5):
        t0 = k * 0.11 + rng.uniform(0, 0.03)
        put(out, thump(130 - k * 10, 45, 0.4, 8), t0, 0.7)
        put(out, noise_hit(0.25, 100, 1500, 12), t0, 0.4)
    brass = Instrument("saw", a=0.02, d=0.2, s=0.7, r=0.25, detune=7, lowpass=2600, gain=0.35)
    seq = [("C4+E4+G4+C5", 0.55, 0.18), ("F4+A4+C5+F5", 0.75, 0.18), ("G4+B4+D5+G5", 0.95, 0.18),
           ("C5+E5+G5+C6", 1.15, 0.7)]
    for ch, t0, d in seq:
        for nm in ch.split("+"):
            put(out, brass.play(N(nm), d), t0)
    put(out, chime(N("C6"), 0.9, 4), 1.15, 0.6)
    put(out, chime(N("G6"), 0.9, 4), 1.2, 0.4)
    put(out, drum("crash") * 0.5, 1.15)
    return reverb(out, 0.25)


def rebirth():
    """Rebirth: a long rising sweep into a held, shimmering C-major choir chord with a bell on top."""
    out = buf(3.6)
    t = tvec(1.2)
    rise = osc("saw", 110 * 2 ** (3 * t / 1.2), len(t)) * (t / 1.2) ** 2
    put(out, lowpass(rise, 3000), 0, 0.35)
    put(out, highpass(osc("noise", 0, len(t)), 2000) * (t / 1.2) ** 3, 0, 0.25)
    choir = Instrument("saw", a=0.05, d=0.6, s=0.6, r=1.0, detune=10, vibrato=(5, 0.08), lowpass=2200, gain=0.22)
    for nm in ("C3", "G3", "C4", "E4", "G4", "C5"):
        put(out, choir.play(N(nm), 1.4), 1.2)
    for k, nm in enumerate(("C6", "E6", "G6", "C7")):
        put(out, chime(N(nm), 1.2, 3.5, square=0.05), 1.2 + k * 0.09, 0.4)
    put(out, drum("kick") * 0.9, 1.2)
    put(out, drum("crash") * 0.6, 1.2)
    return reverb(out, 0.35)


# ---------------------------------------------------------------- event stingers
def rich_rocks():
    """RICH ROCKS: a heavy rock crunch, then a gold pentatonic run up (C D E G A C)."""
    out = buf(1.6)
    put(out, mine(), 0, 0.9)
    put(out, thump(110, 45, 0.4, 8), 0, 0.8)
    for k, nm in enumerate(("C5", "D5", "E5", "G5", "A5", "C6", "E6")):
        put(out, chime(N(nm), 0.45, 8, square=0.15), 0.12 + k * 0.065, 0.55)
    put(out, chime(N("G6"), 0.9, 4), 0.6, 0.45)
    return reverb(out, 0.2)


def double_smelt():
    """DOUBLE SMELT: two furnace roars with two bright pops (G5 then C6) and a closing 'ding-ding'."""
    out = buf(1.5)
    put(out, smelt(), 0, 0.8)
    put(out, smelt(), 0.3, 0.8)
    put(out, chime(N("C6"), 0.4, 8), 0.75, 0.6)
    put(out, chime(N("E6"), 0.4, 8), 0.75, 0.4)
    put(out, chime(N("C6"), 0.6, 6), 0.95, 0.6)
    put(out, chime(N("G6"), 0.6, 6), 0.95, 0.45)
    return reverb(out, 0.2)


def gold_hour():
    """GOLD HOUR: a warm bell toll and a slow-swelling C-major (add9) chord."""
    out = buf(2.4)
    t = tvec(1.6)
    bellf = N("C5")
    toll = sum(a * np.sin(2 * np.pi * bellf * m * t) * np.exp(-t * d) for m, a, d in
               ((1, 1, 2.0), (2.0, 0.5, 3), (2.76, 0.35, 4.5), (5.4, 0.15, 7)))
    put(out, toll, 0, 0.7)
    pad = Instrument("saw", a=0.5, d=0.4, s=0.8, r=0.7, detune=9, lowpass=2000, gain=0.2)
    for nm in ("C4", "E4", "G4", "D5"):
        put(out, pad.play(N(nm), 1.0), 0.15)
    for k, nm in enumerate(("G5", "C6", "E6")):
        put(out, chime(N(nm), 0.7, 5), 0.5 + k * 0.12, 0.35)
    return reverb(out, 0.3)


# ---------------------------------------------------------------- elemental producers (one ball each; low, short)
def elem_water():
    """Bubbly bloop: a sine that bends up with a wobble, two little bubbles after."""
    out = buf(0.4)
    t = tvec(0.14)
    f = 300 * 2 ** (1.6 * t / 0.14)
    put(out, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 14), 0, 0.9)
    for k, f0 in enumerate((700, 900)):
        tt = tvec(0.06)
        ff = f0 * 2 ** (1.0 * tt / 0.06)
        put(out, np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-tt * 40), 0.12 + k * 0.07, 0.4)
    return out


def elem_fire():
    """Ember puff: a short soft roar with crackles."""
    out = buf(0.45)
    t = tvec(0.3)
    put(out, lowpass(osc("noise", 0, len(t)), 1200) * np.sin(np.pi * t / 0.3), 0, 0.8)
    rng = np.random.default_rng(3)
    for _ in range(6):
        put(out, noise_hit(0.012, 2000, 8000, 300), rng.uniform(0.02, 0.35), 0.5)
    return out


def elem_spark():
    """Lightning zap: a crushed square sweep down with a fizz."""
    out = buf(0.3)
    z = sweep(2400, 500, 0.18, "square", 0.3) * np.exp(-tvec(0.18) * 10)[: len(sweep(2400, 500, 0.18, "square", 0.3))]
    put(out, bitcrush(z, 5, 3), 0, 0.5)
    put(out, noise_hit(0.15, 4000, 12000, 25), 0, 0.3)
    return out


def elem_void():
    """Void pulse: a low detuned swell that inhales, a dark C/G hum that stays in key."""
    out = buf(0.6)
    t = tvec(0.5)
    env = np.sin(np.pi * t / 0.5) ** 2
    y = np.sin(2 * np.pi * N("C3") * t) + 0.6 * np.sin(2 * np.pi * N("G3") * 1.004 * t) + 0.3 * np.sin(2 * np.pi * N("C4") * 0.996 * t)
    put(out, y * env, 0, 0.8)
    return reverb(out, 0.3)


# ---------------------------------------------------------------- music
def _bar(tokens: str) -> str:
    assert len(tokens.split()) == 16, tokens
    return tokens


CH = {  # root lo, root hi, triad, arp (4 notes)
    "C": ("C2", "C3", "E3+G3+C4", "C4 E4 G4 E4"), "Am": ("A1", "A2", "E3+A3+C4", "A3 C4 E4 C4"),
    "F": ("F1", "F2", "F3+A3+C4", "F3 A3 C4 A3"), "G": ("G1", "G2", "D3+G3+B3", "G3 B3 D4 B3"),
    "Dm": ("D2", "D3", "F3+A3+D4", "D4 F4 A4 F4"), "Em": ("E2", "E3", "E3+G3+B3", "E3 G3 B3 G3"),
}


def main_theme():
    """Calm, warm workshop loop: 92 BPM, C major, A (hook) / B (lift) / A' (hook with bells), 24 bars ~63 s."""
    song = Song(bpm=92)
    mallet = Instrument("sine", a=0.001, d=0.35, s=0.0, r=0.25, gain=0.45)          # marimba-ish lead
    mallet_oct = Instrument("triangle", a=0.001, d=0.2, s=0.0, r=0.15, gain=0.12)
    flute = Instrument("triangle", a=0.04, d=0.2, s=0.7, r=0.2, vibrato=(5, 0.1), gain=0.3)
    bass = Instrument("triangle", a=0.004, d=0.25, s=0.6, r=0.08, gain=0.5)
    pad = Instrument("saw", a=0.4, d=0.6, s=0.6, r=0.6, detune=8, lowpass=1200, gain=0.07)
    pluck = Instrument("square", duty=0.125, a=0.001, d=0.08, s=0.0, r=0.05, lowpass=2500, gain=0.07)

    hook = [  # A: C Am F G | C Am Dm G
        "E5 _ G5 _ C6 _ _ _ G5 _ A5 _ G5 _ E5 _",
        "C5 _ E5 _ A5 _ _ _ G5 _ E5 _ C5 _ _ _",
        "A4 _ C5 _ F5 _ E5 _ C5 _ _ _ A4 _ C5 _",
        "D5 _ _ _ G5 _ _ _ B4 _ D5 _ . . . .",
        "E5 _ G5 _ C6 _ _ _ G5 _ A5 _ G5 _ E5 _",
        "C5 _ E5 _ A5 _ _ _ G5 _ E5 _ C5 _ _ _",
        "D5 _ F5 _ A5 _ G5 _ F5 _ D5 _ F5 _ E5 _",
        "D5 _ _ _ _ _ _ _ B4 _ C5 _ D5 _ . .",
    ]
    lift_ = [  # B: F G Em Am | F G C G
        "C5 _ _ _ _ _ A4 _ C5 _ D5 _ E5 _ _ _",
        "D5 _ _ _ _ _ B4 _ D5 _ E5 _ G5 _ _ _",
        "G5 _ _ _ E5 _ _ _ B4 _ _ _ E5 _ _ _",
        "C5 _ _ _ E5 _ _ _ A5 _ _ _ G5 _ E5 _",
        "F5 _ _ _ E5 _ _ _ C5 _ _ _ A4 _ C5 _",
        "D5 _ _ _ G5 _ _ _ B5 _ _ _ A5 _ G5 _",
        "E5 _ _ _ _ _ _ _ G5 _ _ _ C6 _ _ _",
        "B5 _ _ _ _ _ _ _ D5 _ _ _ . . . .",
    ]
    chordsA = ["C", "Am", "F", "G", "C", "Am", "Dm", "G"]
    chordsB = ["F", "G", "Em", "Am", "F", "G", "C", "G"]
    sections = [(0, hook, chordsA, "A"), (8, lift_, chordsB, "B"), (16, hook, chordsA, "A2")]

    for start, mel, chords, kind in sections:
        for i, (m, ch) in enumerate(zip(mel, chords)):
            bar = start + i
            if kind == "B":
                song.add(flute, _bar(m), bar=bar)
            else:
                song.add(mallet, _bar(m), bar=bar)
            if kind == "A2":
                song.add(mallet_oct, _bar(m), bar=bar, transpose=12)
            lo, hi, triad, arp4 = CH[ch]
            song.add(bass, _bar(f"{lo} _ _ _ . . {hi} . {lo} _ _ _ . . {hi} ."), bar=bar)
            song.add(pad, _bar(triad + " _" * 15), bar=bar)
            a = arp4.split()
            song.add(pluck, _bar(" ".join(f"{n} ." for n in a * 2)), bar=bar, transpose=12)

    for bar in range(24):
        kind = "B" if 8 <= bar < 16 else "A"
        song.drums("kick", "x . . . . . . . x . x . . . . .", bar=bar, gain=0.45)
        song.drums("snare", ". . . . x . . . . . . . x . . .", bar=bar, gain=0.16)
        song.drums("hat", "x . x . x . x . x . x . x . x x" if kind == "B" else ". . x . . . x . . . x . . . x .",
                   bar=bar, gain=0.12)
        song.drums("tom", ". . . . . . . . . . . . . . x .", bar=bar, gain=0.12 if bar % 4 == 3 else 0.0, pitch=150)
    song.drums("snare", ". . . . . . . . . . . . x . x x", bar=7, gain=0.18)
    song.drums("snare", ". . . . . . . . x . x . x x x x", bar=15, gain=0.2)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.18)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=16, gain=0.18)
    return song.render(bars=24, reverb=0.22, loop=True)


def deep_theme():
    """Deep loop (Magma Vent on): A minor (relative of the plot's C major), 100 BPM, A / B / A' over 24 bars ~58 s.
    Darker and driving: pulse bass in 8ths, detuned saw lead, tom fills; still warm, never scary."""
    song = Song(bpm=100)
    lead = Instrument("saw", a=0.01, d=0.2, s=0.6, r=0.15, detune=6, lowpass=2200, vibrato=(5, 0.1), gain=0.22)
    bell = Instrument("sine", a=0.001, d=0.4, s=0.0, r=0.3, gain=0.18)
    bass = Instrument("triangle", a=0.003, d=0.1, s=0.6, r=0.04, gain=0.55)
    sub = Instrument("square", duty=0.5, a=0.003, d=0.1, s=0.5, r=0.03, lowpass=500, gain=0.12)
    pad = Instrument("saw", a=0.5, d=0.6, s=0.6, r=0.6, detune=10, lowpass=900, gain=0.08)
    pluck = Instrument("square", duty=0.125, a=0.001, d=0.07, s=0.0, r=0.04, lowpass=2000, gain=0.07)
    hook = [  # A: Am F C G | Am F G E(G#-free: Em)
        "A4 _ _ _ C5 _ E5 _ _ _ D5 _ C5 _ B4 _",
        "A4 _ _ _ _ _ F4 _ A4 _ C5 _ A4 _ _ _",
        "G4 _ _ _ C5 _ E5 _ G5 _ _ _ E5 _ C5 _",
        "D5 _ _ _ B4 _ _ _ G4 _ _ _ . . . .",
        "A4 _ _ _ C5 _ E5 _ _ _ D5 _ C5 _ B4 _",
        "C5 _ _ _ _ _ A4 _ F5 _ E5 _ C5 _ _ _",
        "D5 _ _ _ G5 _ _ _ F5 _ E5 _ D5 _ _ _",
        "E5 _ _ _ _ _ _ _ B4 _ D5 _ E5 _ . .",
    ]
    lift_ = [  # B: F G Am Em | F G Am Am
        "A5 _ _ _ _ _ G5 _ F5 _ _ _ C5 _ _ _",
        "B4 _ _ _ D5 _ _ _ G5 _ _ _ D5 _ _ _",
        "C5 _ _ _ E5 _ _ _ A5 _ _ _ G5 _ E5 _",
        "B4 _ _ _ _ _ _ _ G4 _ _ _ B4 _ _ _",
        "C5 _ _ _ F5 _ _ _ A5 _ _ _ C6 _ _ _",
        "B5 _ _ _ _ _ G5 _ D5 _ _ _ G5 _ _ _",
        "A5 _ _ _ E5 _ _ _ C5 _ _ _ E5 _ _ _",
        "A4 _ _ _ _ _ _ _ . . . . . . . .",
    ]
    chordsA = ["Am", "F", "C", "G", "Am", "F", "G", "Em"]
    chordsB = ["F", "G", "Am", "Em", "F", "G", "Am", "Am"]
    for start, mel, chords, kind in ((0, hook, chordsA, "A"), (8, lift_, chordsB, "B"), (16, hook, chordsA, "A2")):
        for i, (m, ch) in enumerate(zip(mel, chords)):
            bar = start + i
            song.add(lead, _bar(m), bar=bar)
            if kind != "A":
                song.add(bell, _bar(m), bar=bar, transpose=12)
            lo, hi, triad, arp4 = CH[ch]
            song.add(bass, _bar(" ".join([f"{lo} . {hi} ."] * 4)), bar=bar)
            song.add(sub, _bar(" ".join([f"{lo} ."] * 8)), bar=bar, transpose=12)
            song.add(pad, _bar(triad + " _" * 15), bar=bar)
            a = arp4.split()
            song.add(pluck, _bar(" ".join(a * 4)), bar=bar, transpose=12)
    for bar in range(24):
        song.drums("kick", "x . . . x . . . x . . . x . . x", bar=bar, gain=0.5)
        song.drums("snare", ". . . . x . . . . . . . x . . .", bar=bar, gain=0.22)
        song.drums("hat", "x . x x x . x x x . x x x . x x", bar=bar, gain=0.1)
    for bar in (3, 7, 11, 15, 19, 23):
        for k, p in enumerate((180, 140, 110, 90)):
            song.drums("tom", ". " * (8 + k * 2) + "x" + " ." * (7 - k * 2), bar=bar, gain=0.25, pitch=p)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.2)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=16, gain=0.2)
    return song.render(bars=24, reverb=0.25, loop=True)


# ---------------------------------------------------------------- ambience beds (seamless loops, played at ~0.12)
def seamless(x, xfade):
    """x is (length + xfade) long: crossfade its last xfade samples into the start, return length samples."""
    n = len(x) - xfade
    out = x[:n].copy()
    ramp = np.linspace(0, 1, xfade)
    out[:xfade] = out[:xfade] * ramp + x[n:] * (1 - ramp)
    return out


def amb_cave(sec=24.0):
    """Crystal Cave: a low airy room tone and water drips (pitched plinks with a little echo) in C pentatonic."""
    xf = int(2 * SR)
    n = int(sec * SR) + xf
    t = np.arange(n) / SR
    air = lowpass(osc("noise", 0, n), 350) * (0.6 + 0.4 * np.sin(2 * np.pi * t / sec))
    drips = np.zeros(n)
    rng = np.random.default_rng(21)
    notes = ["C6", "D6", "E6", "G6", "A6", "G5", "E5"]
    tt = 0.4
    while tt < sec:
        d = tvec(0.25)
        f = N(rng.choice(notes)) * 2 ** (0.4 * np.exp(-d * 40))
        put(drips, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-d * 22), tt, rng.uniform(0.25, 0.6))
        tt += rng.uniform(0.6, 2.0)
    drips = delay(drips, 0.31, 0.35, 0.35)[:n]
    return seamless(air * 0.5 + reverb(drips, 0.4)[:n], xf)


def amb_magma(sec=24.0):
    """Magma Vent: a deep slow-breathing rumble with lava bubbles and the odd hiss."""
    xf = int(2 * SR)
    n = int(sec * SR) + xf
    t = np.arange(n) / SR
    rumble = lowpass(osc("noise", 0, n), 120) * 3 * (0.7 + 0.3 * np.sin(2 * np.pi * 3 * t / sec))
    rumble += 0.15 * np.sin(2 * np.pi * 41 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / sec))
    fx = np.zeros(n)
    rng = np.random.default_rng(33)
    tt = 0.3
    while tt < sec:
        d = tvec(0.12)
        f0 = rng.uniform(90, 180)
        f = f0 * 2 ** (1.2 * d / 0.12)
        put(fx, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * d / 0.12), tt, rng.uniform(0.2, 0.45))
        if rng.random() < 0.15:
            h = tvec(1.2)
            put(fx, bandpass_noise(len(h), 2500, 7000) * np.sin(np.pi * h / 1.2) ** 2, tt, 0.12)
        tt += rng.uniform(0.25, 1.2)
    return seamless(rumble * 0.8 + reverb(fx, 0.25)[:n], xf)


def amb_diamond(sec=24.0):
    """Diamond Core: a cold glassy drone (C + G + D, slow beating) with high crystal twinkles."""
    xf = int(2 * SR)
    n = int(sec * SR) + xf
    t = np.arange(n) / SR
    drone = sum(a * np.sin(2 * np.pi * N(nm) * t) * (0.6 + 0.4 * np.sin(2 * np.pi * (k + 1) * t / sec + k))
                for k, (nm, a) in enumerate((("C4", 0.4), ("G4", 0.3), ("D5", 0.2), ("C5", 0.15))))
    drone += 0.1 * np.sin(2 * np.pi * N("G4") * 1.003 * t)
    sparkle = np.zeros(n)
    rng = np.random.default_rng(44)
    tt = 0.5
    while tt < sec:
        nm = rng.choice(["C7", "D7", "E7", "G7", "A6", "G6"])
        put(sparkle, chime(N(nm), 0.6, 7, square=0.0, click=0.0), tt, rng.uniform(0.1, 0.25))
        tt += rng.uniform(0.3, 1.4)
    return seamless(drone * 0.5 + reverb(sparkle, 0.5)[:n], xf)


SOUNDS = {
    "mine": mine, "mine_crit": mine_crit, "rock_break": rock_break, "backpack_full": backpack_full,
    "tank_load": tank_load, "smelt": smelt, "gate": gate, "pad_buy": pad_buy,
    "area_unlock": area_unlock, "rebirth": rebirth,
    "rich_rocks": rich_rocks, "double_smelt": double_smelt, "gold_hour": gold_hour,
    "elem_water": elem_water, "elem_fire": elem_fire, "elem_spark": elem_spark, "elem_void": elem_void,
}

if __name__ == "__main__":
    only = set(sys.argv[1:])
    for name, fn in SOUNDS.items():
        if only and name not in only:
            continue
        export(trim(fn()), OUT / f"{name}.ogg")
    if not only or "belt_hum" in only:
        export(belt_hum(), OUT / "belt_hum.ogg")  # loop: no trim
    if not only or "main" in only:
        export(main_theme(), OUT / "main.ogg")  # loop: no trim
    for name, fn in (("deep", deep_theme), ("amb_cave", amb_cave), ("amb_magma", amb_magma), ("amb_diamond", amb_diamond)):
        if not only or name in only:
            export(fn(), OUT / f"{name}.ogg")  # loops: no trim
