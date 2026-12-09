#!/usr/bin/env python3
"""Mega Ball Drop: original sound effects (design/audio.md). Run from the repo root:

    python3 games/002-mega-ball-drop/audio/compose.py

Everything is in C major / C pentatonic so the plink chain, the combo chimes and the bin chords agree.
Plink is rendered at C5: FallMath.plinkPitch climbs it up to +33 semitones (A7), so it stays short and bright.
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "scripts" / "audio"))
from synth import *  # noqa: E402,F403

OUT = Path(__file__).resolve().parent


def buf(sec):
    return np.zeros(int(sec * SR))


def put(out, sig, t, gain=1.0):
    s = int(t * SR)
    e = min(s + len(sig), len(out))
    if e > s:
        out[s:e] += sig[: e - s] * gain
    return out


def tvec(sec):
    return np.arange(int(sec * SR)) / SR


def chime(freq, dur=0.5, decay=9.0, partial=0.22, square=0.12, click=0.25):
    """Arcade chime: sine body + a soft pulse edge + a bell partial (2.76x) + a tiny attack click."""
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


def chord_seq(freqs, gap, dur, **kw):
    out = buf(gap * len(freqs) + dur)
    for k, f in enumerate(freqs):
        put(out, chime(f, dur, **kw), k * gap, 1.0 / (1 + 0.15 * k))
    return out


def thump(f0=140, f1=55, dur=0.3, decay=12):
    t = tvec(dur)
    f = f1 + (f0 - f1) * np.exp(-t * 25)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)


def tail(x, sec=0.03):
    """Fade the last few ms so nothing clicks at the end."""
    n = min(len(x), int(sec * SR))
    x[-n:] *= np.linspace(1, 0, n)
    return x


N = note_freq
C5 = N("C5")

# ---------------------------------------------------------------- the fall
def plink():
    # One bright peg note at C5, glassy with a hard tick on the front. Pitch-climbed by the chain.
    y = chime(C5, 0.45, decay=11, partial=0.28, square=0.18, click=0.35)
    y = put(buf(0.5), y, 0)
    return tail(reverb(y, 0.12, 0.5))


def glug():
    # Per-ball pour: a hollow bubble "glu" sliding up, then a "pop".
    t = tvec(0.16)
    f = 180 * (520 / 180) ** (t / t[-1])
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) ** 0.7
    out = buf(0.2)
    put(out, body, 0, 0.8)
    put(out, chime(N("G5"), 0.07, decay=50, partial=0, square=0.3, click=0.5), 0.11, 0.55)
    return tail(out)


def chime_rung():
    # Combo rung: "ding-DING!" G5 -> C6 with a C7 sparkle on top. Played a semitone higher per rung.
    out = buf(0.9)
    put(out, chime(N("G5"), 0.4, decay=10), 0, 0.7)
    put(out, chime(N("C6"), 0.8, decay=5), 0.07, 1.0)
    put(out, chime(N("E6"), 0.6, decay=7, square=0), 0.07, 0.35)
    put(out, chime(N("C7"), 0.4, decay=12, square=0), 0.12, 0.3)
    return tail(reverb(out, 0.2, 0.6))


def shimmer():
    # Gold ball: a high wobbling shimmer of fast pentatonic tinks.
    out = buf(1.1)
    notes = ["C7", "E7", "G6", "D7", "A6", "C7", "G7", "E7", "A7", "C8"]
    for k, nm in enumerate(notes):
        put(out, chime(N(nm), 0.25, decay=18, square=0, click=0.1), k * 0.07, 0.5 - k * 0.025)
    t = tvec(1.1)
    air = highpass(osc("noise", 0, len(t)), 7000) * np.sin(np.pi * t / t[-1]) ** 2 * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t))
    out += 0.12 * air
    return tail(reverb(out, 0.25))


def riser():
    # Last rows: held 1.8 s riser, a detuned saw C4 -> C6 under a rising noise band and a 16th tick roll.
    dur = 1.8
    t = tvec(dur)
    f = N("C4") * 4 ** (t / dur) ** 1.4
    saw = osc("saw", f, len(t)) * 0.6 + osc("saw", f * 1.006, len(t)) * 0.4
    saw = lowpass(saw, 3500)
    env = (t / dur) ** 1.5 * 0.8 + 0.05
    noise = highpass(osc("noise", 0, len(t)), 2500) * (t / dur) ** 2
    out = saw * env * 0.35 + noise * 0.18
    step = 0.1
    k = 0
    while k * step < dur - 0.05:
        put(out, chime(N("C6") * 2 ** (min(k, 24) / 24), 0.06, decay=60, square=0.2, partial=0), k * step, 0.12 + 0.2 * k * step / dur)
        k += 1
        step = max(0.04, step * 0.94)
    return tail(out, 0.02)


def bin_soft():
    # Low bins: one warm marimba-ish C5 "bonk".
    y = chime(C5, 0.5, decay=12, partial=0.1, square=0.05)
    out = buf(0.55)
    put(out, y, 0)
    put(out, thump(260, 130, 0.15, 25), 0, 0.3)
    return tail(out)


def bin_two():
    # Mid bins: two notes, C5 then G5.
    out = chord_seq([C5, N("G5")], 0.08, 0.6, decay=8)
    return tail(reverb(out, 0.15, 0.6))


def bin_triad():
    # Good bins: C-E-G rolled fast, plus the octave.
    out = chord_seq([C5, N("E5"), N("G5"), N("C6")], 0.055, 0.8, decay=6)
    return tail(reverb(out, 0.2, 0.7))


def bin_big():
    # Top bins: a big C major chord stack with a bass thump and a cymbal wash.
    out = buf(1.6)
    for k, nm in enumerate(["C4", "G4", "C5", "E5", "G5", "C6", "E6"]):
        put(out, chime(N(nm), 1.4, decay=3.2, square=0.2), k * 0.03, 0.6)
    put(out, thump(150, 60, 0.5, 6), 0, 1.0)
    put(out, drum("crash"), 0, 0.25)
    return tail(reverb(out, 0.25))


def sparkle():
    # x25 extra on the top bins: falling-then-rising twinkles.
    out = buf(1.0)
    notes = ["G7", "E7", "C7", "A6", "C7", "E7", "G7", "C8"]
    for k, nm in enumerate(notes):
        put(out, chime(N(nm), 0.3, decay=14, square=0.1, click=0.15), k * 0.06, 0.45)
    return tail(reverb(out, 0.3))


# ---------------------------------------------------------------- payout
def slam():
    # "ka-CHUNK": a ratchet click, then a heavy machine latch with a metallic clank.
    out = buf(0.7)
    ka = highpass(osc("noise", 0, int(0.03 * SR)), 2500) * np.exp(-tvec(0.03) * 120)
    put(out, ka, 0, 0.8)
    put(out, chime(N("G3"), 0.08, decay=40, partial=0, square=0.6, click=0), 0, 0.4)
    t0 = 0.09
    put(out, thump(180, 45, 0.5, 8), t0, 1.4)
    put(out, lowpass(osc("noise", 0, int(0.25 * SR)), 1200) * np.exp(-tvec(0.25) * 22), t0, 0.9)
    clank = sum(np.sin(2 * np.pi * f * tvec(0.4)) for f in (523, 1440, 2210)) * np.exp(-tvec(0.4) * 16)
    put(out, clank, t0, 0.25)
    return tail(drive(out, 1.8))


def coin_roll():
    # Ticket counter: 1.1 s of fast alternating ticks that speed up, ending on a bright "ching".
    out = buf(1.45)
    t, k = 0.0, 0
    while t < 1.05:
        f = N("E6") if k % 2 == 0 else N("G6")
        put(out, chime(f, 0.06, decay=60, partial=0.1, square=0.35, click=0.3), t, 0.45)
        k += 1
        t += max(0.035, 0.075 - k * 0.0018)
    put(out, chime(N("C7"), 0.4, decay=8), 1.06, 0.8)
    put(out, chime(N("G7"), 0.3, decay=10, square=0), 1.06, 0.3)
    return tail(out)


def fanfare():
    # NEW BEST: a short brassy C major fanfare, pulse lead over a chord, with a drum hit.
    out = buf(2.2)
    lead = Instrument("square", duty=0.25, a=0.005, d=0.08, s=0.7, r=0.12, vibrato=(6, 0.12), gain=0.45)
    brass = Instrument("saw", a=0.01, d=0.2, s=0.7, r=0.25, detune=10, lowpass=2600, gain=0.25)
    seq = [("G4", 0, 0.1), ("C5", 0.12, 0.1), ("E5", 0.24, 0.1), ("G5", 0.36, 0.22), ("E5", 0.6, 0.1), ("G5", 0.72, 0.8)]
    for nm, at, d in seq:
        put(out, lead.play(N(nm), d), at)
    for nm in ("C4", "E4", "G4", "C5"):
        put(out, brass.play(N(nm), 0.9), 0.72)
    put(out, drum("snare"), 0.6, 0.3)
    put(out, drum("kick"), 0.72, 0.6)
    put(out, drum("crash"), 0.72, 0.3)
    put(out, chime(N("C7"), 0.6, decay=6, square=0), 0.72, 0.3)
    return tail(reverb(out, 0.22))


def bell():
    # Jackpot bell: a big ringing alarm-bell trill on C6/E6 with a long tail.
    out = buf(1.8)
    t = 0.0
    k = 0
    while t < 0.7:
        f = N("C6") if k % 2 == 0 else N("E6")
        put(out, chime(f, 1.0, decay=4, partial=0.4, square=0.15, click=0.4), t, 0.5)
        t += 0.055
        k += 1
    put(out, chime(N("C6"), 1.2, decay=3, partial=0.5), 0.72, 0.9)
    return tail(reverb(out, 0.25))


def arpeggio():
    # Jackpot: a fast 3-octave C major arpeggio up.
    out = buf(1.4)
    notes = ["C5", "E5", "G5", "C6", "E6", "G6", "C7", "E7", "G7", "C8"]
    for k, nm in enumerate(notes):
        put(out, chime(N(nm), 0.35 if k < len(notes) - 1 else 0.7, decay=10, square=0.25), k * 0.045, 0.55)
    return tail(reverb(out, 0.2))


def ticket_rain():
    # Jackpot: 2.2 s of tickets raining, many tiny pentatonic ticks thinning out.
    rng = np.random.default_rng(7)
    out = buf(2.4)
    penta = ["C6", "D6", "E6", "G6", "A6", "C7", "D7", "E7", "G7"]
    for i in range(70):
        at = (rng.random() ** 1.5) * 2.1
        f = N(penta[rng.integers(len(penta))])
        put(out, chime(f, 0.12, decay=35, partial=0.1, square=0.3, click=0.3), at, 0.25 * (1 - at / 2.4))
    return tail(reverb(out, 0.2))


def slide_whistle():
    # Near miss: comic "wheee-ooo", slide up then down, with a wobble.
    dur = 0.9
    t = tvec(dur)
    semis = np.where(t < 0.35, -7 + 19 * (t / 0.35), 12 - 19 * ((t - 0.35) / 0.55))
    f = N("C5") * 2 ** ((semis + 0.3 * np.sin(2 * np.pi * 7 * t)) / 12)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.15 * osc("triangle", f * 2, len(t))
    y += 0.05 * bandpass_noise(len(t), 1000, 4000)
    env = np.minimum(t / 0.03, 1) * np.minimum((dur - t) / 0.15, 1)
    return tail(y * env * 0.7)


def whump():
    # Ball pick-up: a heavy soft-rubber "whump" (pitch rises with each ball in the stack).
    out = buf(0.4)
    put(out, thump(120, 50, 0.4, 10), 0, 1.0)
    put(out, lowpass(osc("noise", 0, int(0.12 * SR)), 600) * np.exp(-tvec(0.12) * 30), 0, 0.6)
    put(out, chime(N("C4"), 0.2, decay=20, partial=0, square=0.1, click=0), 0, 0.3)
    return tail(drive(out, 1.5))


# ---------------------------------------------------------------- progress and UI
def level_up():
    out = buf(1.3)
    for k, nm in enumerate(["C5", "E5", "G5", "C6"]):
        put(out, chime(N(nm), 0.3, decay=12, square=0.3), k * 0.07, 0.6)
    for nm in ("E6", "G6", "C7"):
        put(out, chime(N(nm), 0.9, decay=4.5, square=0.15), 0.3, 0.45)
    put(out, highpass(osc("noise", 0, int(0.6 * SR)), 6000) * np.exp(-tvec(0.6) * 6), 0.3, 0.08)
    return tail(reverb(out, 0.2))


def unlock():
    # Deck unlock: a glassy shatter, then a bright open chord.
    out = buf(1.5)
    n = int(0.35 * SR)
    put(out, highpass(osc("noise", 0, n), 3000) * np.exp(-tvec(0.35) * 14), 0, 0.5)
    rng = np.random.default_rng(3)
    for i in range(10):
        put(out, chime(rng.uniform(2500, 6000), 0.15, decay=30, square=0, click=0.2), rng.random() * 0.25, 0.2)
    for k, nm in enumerate(["G4", "C5", "D5", "G5", "C6"]):
        put(out, chime(N(nm), 1.1, decay=3.5, square=0.2), 0.18 + k * 0.035, 0.45)
    return tail(reverb(out, 0.3))


def buy():
    # Upgrade bought: "ka-CHING" register.
    out = buf(0.8)
    put(out, highpass(osc("noise", 0, int(0.04 * SR)), 2000) * np.exp(-tvec(0.04) * 100), 0, 0.6)
    put(out, thump(200, 90, 0.12, 30), 0, 0.5)
    put(out, chime(N("E6"), 0.6, decay=7, partial=0.4, square=0.2), 0.06, 0.7)
    put(out, chime(N("C7"), 0.6, decay=7, partial=0.4, square=0.1), 0.1, 0.6)
    return tail(reverb(out, 0.15))


def deny():
    # Can't afford: two low soft buzzes, friendly not harsh.
    out = buf(0.4)
    b = Instrument("square", duty=0.5, a=0.005, d=0.05, s=0.6, r=0.04, lowpass=900, gain=0.5)
    put(out, b.play(N("E3"), 0.08), 0)
    put(out, b.play(N("C3"), 0.14), 0.12)
    return tail(out)


def click():
    out = buf(0.08)
    put(out, chime(N("G6"), 0.06, decay=80, partial=0, square=0.4, click=0.5), 0)
    return tail(out, 0.01)


def now():
    # Tutorial gate opens: punchy "da-DING!" G5 -> C6 with a kick, unmistakable.
    out = buf(0.8)
    put(out, drum("kick"), 0, 0.5)
    put(out, chime(N("G5"), 0.15, decay=20, square=0.5), 0, 0.7)
    put(out, chime(N("C6"), 0.6, decay=6, square=0.5), 0.09, 1.0)
    put(out, chime(N("G6"), 0.5, decay=8, square=0), 0.09, 0.35)
    return tail(reverb(out, 0.15))



# ---------------------------------------------------------------- batch 2 (gdd rev 4)
def siren():
    # Cup dash: a two-tone arcade siren wail that climbs and speeds up for 3 s, over a noise swell.
    dur = 3.0
    t = tvec(dur)
    rate = 2.5 + 5.5 * (t / dur) ** 1.5                  # wail speed rises
    wail = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(rate) / SR))
    semis = -12 + 12 * (t / dur) + 5 * wail              # G4/C5-ish two tone, climbing an octave
    f = C5 * 2 ** (semis / 12)
    f = lowpass(f, 40)                                    # soften the tone switches
    y = 0.6 * osc("square", f, len(t), 0.3) + 0.4 * osc("triangle", f * 2, len(t))
    y = lowpass(y, 4000) * (0.25 + 0.75 * (t / dur))
    y += 0.25 * highpass(osc("noise", 0, len(t)), 3000) * (t / dur) ** 2
    return tail(drive(y * 0.7, 1.4), 0.02)


def ring_pass():
    # Gem ring thread: a sparkly bell "shing" on C5, pitched up one C-major scale step per ring.
    out = buf(0.7)
    put(out, highpass(osc("noise", 0, int(0.12 * SR)), 5000) * np.exp(-tvec(0.12) * 25), 0, 0.25)
    put(out, chime(C5, 0.6, decay=6, partial=0.45, square=0.2, click=0.3), 0, 1.0)
    put(out, chime(N("G5"), 0.5, decay=8, partial=0.3, square=0), 0.035, 0.45)
    put(out, chime(N("C6"), 0.4, decay=10, square=0), 0.07, 0.3)
    return tail(reverb(out, 0.2, 0.6))


def floor_unlock():
    # New floor: a bigger fanfare than NEW BEST, rising to a high C with drums and a cymbal.
    out = buf(3.0)
    lead = Instrument("square", duty=0.25, a=0.005, d=0.08, s=0.75, r=0.15, vibrato=(6, 0.12), gain=0.45)
    brass = Instrument("saw", a=0.01, d=0.25, s=0.7, r=0.35, detune=10, lowpass=2800, gain=0.22)
    seq = [("C5", 0, 0.09), ("C5", 0.1, 0.09), ("C5", 0.2, 0.09), ("G5", 0.3, 0.28), ("F5", 0.6, 0.1),
           ("A5", 0.72, 0.1), ("G5", 0.84, 0.2), ("C6", 1.08, 1.1)]
    for nm, at, d in seq:
        put(out, lead.play(N(nm), d), at)
    for nm, at, d in (("C4+E4+G4", 0, 0.28), ("F4+A4+C5", 0.6, 0.2), ("G4+B4+D5", 0.84, 0.2), ("C4+E4+G4+C5", 1.08, 1.2)):
        for x in nm.split("+"):
            put(out, brass.play(N(x), d), at)
    for at in (0, 0.1, 0.2):
        put(out, drum("snare"), at, 0.25)
    put(out, drum("kick"), 1.08, 0.7)
    put(out, drum("crash"), 1.08, 0.35)
    put(out, arpeggio(), 1.1, 0.35)
    return tail(reverb(out, 0.25))


def jump_pad():
    # Jump pad launch: a springy "boi-OING" rising with wobble, plus a whoosh.
    dur = 0.6
    t = tvec(dur)
    f = 120 * (900 / 120) ** (np.minimum(t / 0.35, 1)) * (1 + 0.08 * np.sin(2 * np.pi * 22 * t) * np.exp(-t * 5))
    y = osc("triangle", f, len(t)) * np.exp(-t * 4) * np.minimum(t / 0.004, 1)
    y += 0.4 * thump(160, 60, dur, 14)
    whoosh = bandpass_noise(len(t), 800, 4000) * np.sin(np.pi * t / dur) ** 2
    return tail(y * 0.8 + 0.3 * whoosh)


def treadmill():
    # AFK Speed tick: a soft belt "tup" + a quiet E6 tick (a chord tone that leads into LevelUp's C major).
    out = buf(0.22)
    put(out, lowpass(osc("noise", 0, int(0.05 * SR)), 1500) * np.exp(-tvec(0.05) * 80), 0, 0.6)
    put(out, thump(140, 90, 0.12, 30), 0, 0.5)
    put(out, chime(N("E6"), 0.18, decay=30, partial=0.1, square=0.1, click=0.1), 0.01, 0.4)
    return tail(out)


def lift():
    # AFK Strength rep: a soft weight "clunk" + a C6 tick.
    out = buf(0.35)
    put(out, thump(110, 55, 0.25, 16), 0, 0.8)
    clank = sum(np.sin(2 * np.pi * f * tvec(0.2)) for f in (660, 1720)) * np.exp(-tvec(0.2) * 30)
    put(out, clank, 0, 0.15)
    put(out, chime(N("C6"), 0.25, decay=20, partial=0.15, square=0.1, click=0.1), 0.02, 0.4)
    return tail(out)


def jumping_jack():
    # AFK Jump rep: a light springy "bip" G5 to G6 + a G6 tick.
    dur = 0.18
    t = tvec(dur)
    f = N("G5") * 2 ** (np.minimum(t / 0.06, 1))
    y = osc("triangle", f, len(t)) * np.exp(-t * 18) * np.minimum(t / 0.003, 1) * 0.6
    out = buf(0.3)
    put(out, y, 0)
    put(out, chime(N("G6"), 0.2, decay=25, partial=0.1, square=0.1, click=0.1), 0.05, 0.35)
    return tail(out)


def ability_activate():
    # Server-wide buff: a power-up swoop into a glowing C major chord with a shimmer.
    out = buf(1.8)
    t = tvec(0.45)
    f = N("C4") * 8 ** (t / t[-1])
    sw = (0.6 * osc("saw", f, len(t)) + 0.4 * osc("saw", f * 1.007, len(t)))
    put(out, lowpass(sw, 5000) * (t / t[-1]) * 0.35, 0)
    put(out, bandpass_noise(len(t), 1500, 7000) * (t / t[-1]) ** 2, 0, 0.2)
    pad = Instrument("saw", a=0.01, d=0.4, s=0.5, r=0.6, detune=12, lowpass=3000, gain=0.25)
    for nm in ("C4", "G4", "C5", "E5", "G5"):
        put(out, pad.play(N(nm), 0.5), 0.45)
    for k, nm in enumerate(["C6", "E6", "G6", "C7"]):
        put(out, chime(N(nm), 0.5, decay=8, square=0.15), 0.45 + k * 0.05, 0.4)
    put(out, drum("kick"), 0.45, 0.6)
    return tail(reverb(out, 0.25))


def fever_start():
    # FEVER: a punchy chiptune stinger, kick-clap hits under a fast octave lead, ending on a big C hit.
    out = buf(2.0)
    lead = Instrument("square", duty=0.5, a=0.002, d=0.05, s=0.7, r=0.06, gain=0.4)
    notes = ["G5", "G6", "A5", "A6", "B5", "B6", "C6", "C7"]
    for k, nm in enumerate(notes):
        put(out, lead.play(N(nm), 0.07), k * 0.075)
    for k in range(4):
        put(out, drum("kick"), k * 0.15, 0.6)
        put(out, drum("clap"), k * 0.15 + 0.075, 0.35)
    hit = 0.6
    brass = Instrument("saw", a=0.005, d=0.3, s=0.6, r=0.4, detune=14, lowpass=3500, gain=0.25)
    for nm in ("C4", "G4", "C5", "E5", "G5", "C6"):
        put(out, brass.play(N(nm), 0.6), hit)
    put(out, drum("kick"), hit, 0.9)
    put(out, drum("crash"), hit, 0.4)
    put(out, sparkle(), hit, 0.3)
    return tail(drive(reverb(out, 0.2), 1.3))


def golden_hour_start():
    # Golden Hour: warm, regal bells, C-G-E-C descending peal over a soft pad, then a golden shimmer.
    out = buf(3.0)
    pad = Instrument("triangle", a=0.3, d=0.5, s=0.7, r=0.9, detune=8, gain=0.3)
    for nm in ("C4", "E4", "G4", "C5"):
        put(out, pad.play(N(nm), 1.6), 0)
    for k, nm in enumerate(["C6", "G5", "E5", "C5", "E5", "G5", "C6"]):
        put(out, chime(N(nm), 1.2, decay=3.5, partial=0.5, square=0.1), k * 0.16, 0.5)
    put(out, shimmer(), 1.2, 0.4)
    return tail(reverb(out, 0.35))


def supersize():
    # Prestige: a huge rising whoosh (2 s) into a deep boom and a bright C major chord.
    out = buf(3.4)
    dur = 2.0
    t = tvec(dur)
    f = 55 * 16 ** (t / dur) ** 1.3
    sw = sum(osc("saw", f * 2 ** (c / 1200), len(t)) for c in (-12, 0, 9)) / 3
    sw = lowpass(sw, 2500) * (t / dur) ** 1.2
    noise = (bandpass_noise(len(t), 300, 1500) * 0.6 + bandpass_noise(len(t), 1500, 7000) * (t / dur)) * (t / dur) ** 1.5
    put(out, sw * 0.45 + noise * 0.4, 0)
    put(out, thump(90, 35, 1.2, 3), dur, 1.6)
    put(out, lowpass(osc("noise", 0, int(0.8 * SR)), 800) * np.exp(-tvec(0.8) * 5), dur, 0.6)
    put(out, drum("crash"), dur, 0.4)
    for k, nm in enumerate(["C4", "G4", "C5", "E5", "G5", "C6", "E6", "G6"]):
        put(out, chime(N(nm), 1.3, decay=3, square=0.2), dur + 0.02 * k, 0.45)
    return tail(drive(reverb(out, 0.3), 1.4))


# ---------------------------------------------------------------- music: Main (C major, 128 BPM, 32 bars = 60 s)
def _bar(tokens: str) -> str:
    toks = tokens.split()
    assert len(toks) == 16, (len(toks), tokens)
    return tokens


ROOTS = {"C": ("C2", "C3", "C4+E4+G4", "C5 E5 G5 E5"), "Am": ("A1", "A2", "A3+C4+E4", "A4 C5 E5 C5"),
         "F": ("F1", "F2", "F3+A3+C4", "F4 A4 C5 A4"), "G": ("G1", "G2", "G3+B3+D4", "G4 B4 D5 B4"),
         "Em": ("E2", "E3", "E3+G3+B3", "E4 G4 B4 G4")}


def main_theme():
    song = Song(bpm=128)
    lead = Instrument("square", duty=0.25, a=0.004, d=0.1, s=0.55, r=0.08, vibrato=(5.5, 0.12), gain=0.32)
    lead2 = Instrument("square", duty=0.125, a=0.002, d=0.08, s=0.4, r=0.1, gain=0.12)
    bell = Instrument("sine", a=0.001, d=0.25, s=0.0, r=0.2, gain=0.2)
    bass = Instrument("triangle", a=0.002, d=0.12, s=0.7, r=0.04, gain=0.55)
    bass_pulse = Instrument("square", duty=0.5, a=0.002, d=0.1, s=0.5, r=0.03, lowpass=700, gain=0.14)
    pad = Instrument("saw", a=0.08, d=0.4, s=0.55, r=0.3, detune=9, lowpass=1600, gain=0.08)
    arp = Instrument("square", duty=0.125, a=0.001, d=0.06, s=0.2, r=0.03, gain=0.09)

    hook = [  # A: the hook, chords C Am F G | C Am F G(-C)
        "C5 _ E5 _ G5 _ E5 G5 _ _ A5 _ G5 _ E5 _",
        "A4 _ C5 _ E5 _ _ _ D5 _ C5 _ A4 _ _ _",
        "F5 _ E5 _ C5 _ A4 _ C5 _ _ _ F5 _ G5 _",
        "G5 _ _ _ D5 _ G5 _ B5 _ A5 _ G5 _ _ _",
        "C5 _ E5 _ G5 _ E5 G5 _ _ A5 _ G5 _ E5 _",
        "A4 _ C5 _ E5 _ _ _ D5 _ C5 _ A4 _ _ _",
        "F5 _ E5 _ C5 _ A4 _ C5 _ _ _ F5 _ A5 _",
        "G5 _ A5 _ B5 _ D6 _ C6 _ _ _ . . . .",
    ]
    lift_ = [  # B: the lift, chords F G Em Am | F G C G
        "A5 _ _ _ _ _ C6 _ A5 _ G5 _ F5 _ _ _",
        "G5 _ _ _ _ _ B5 _ D6 _ B5 _ G5 _ _ _",
        "E5 _ G5 _ B5 _ _ _ G5 _ E5 _ G5 _ _ _",
        "A5 _ _ _ _ _ _ _ C6 _ B5 _ A5 _ G5 _",
        "F5 _ A5 _ C6 _ _ _ A5 _ C6 _ D6 _ _ _",
        "D6 _ _ _ B5 _ G5 _ D6 _ _ _ E6 _ D6 _",
        "C6 _ _ _ _ _ _ _ G5 _ E5 _ G5 _ _ _",
        "D5 _ E5 _ F5 _ G5 _ A5 _ B5 _ D6 _ . .",
    ]
    brk = [  # C: breakdown call-and-response over C Am F G (x2)
        "C6 _ . . G5 . . . E5 _ . . . . . .",
        "A5 _ . . E5 . . . C5 _ . . . . . .",
        "F5 _ . . C6 . . . A5 _ . . . . . .",
        "G5 _ . . B5 . . . D6 _ _ _ _ _ _ _",
        "C6 _ . . G5 . . . E5 _ G5 _ C6 _ . .",
        "A5 _ . . E5 . . . C6 _ E6 _ A5 _ . .",
        "F5 _ A5 _ C6 _ F6 _ E6 _ D6 _ C6 _ B5 _",
        "G5 _ B5 _ D6 _ G6 _ F6 _ D6 _ B5 _ G5 _",
    ]
    chordsA = ["C", "Am", "F", "G"] * 2
    chordsB = ["F", "G", "Em", "Am", "F", "G", "C", "G"]
    sections = [(0, hook, chordsA, "A"), (8, lift_, chordsB, "B"), (16, hook, chordsA, "A2"), (24, brk, chordsA, "C")]

    for start, mel, chords, kind in sections:
        for i, (m, ch) in enumerate(zip(mel, chords)):
            bar = start + i
            song.add(lead, _bar(m), bar=bar)
            if kind == "A2":
                song.add(lead2, _bar(m), bar=bar, transpose=12)     # octave double
                song.add(bell, _bar(m), bar=bar, transpose=12)
            lo, hi, triad, arp4 = ROOTS[ch]
            if kind == "C" and i < 4:
                song.add(bass, _bar(f"{lo} _ _ _ _ _ _ _ {hi} _ _ _ _ _ _ _"), bar=bar)
            else:
                song.add(bass, _bar(f"{lo} . {hi} . {lo} . {hi} . {lo} . {hi} . {lo} . {hi} ."), bar=bar)
                song.add(bass_pulse, _bar(f"{hi} . {hi} . {hi} . {hi} . {hi} . {hi} . {hi} . {hi} ."), bar=bar)
            song.add(pad, _bar(triad + " _" * 15), bar=bar)
            if kind in ("B", "C"):
                a = arp4.split()
                song.add(arp, _bar(" ".join(a * 4)), bar=bar, transpose=12)

    four = "x . . . x . . . x . . . x . . ."
    for bar in range(32):
        kind = "C" if bar >= 24 else "B" if 8 <= bar < 16 else "A"
        if kind == "C" and bar < 28:
            song.drums("kick", "x . . . . . . . x . . . . . . .", bar=bar, gain=0.55)
            song.drums("hat", ". . x . . . x . . . x . . . x .", bar=bar, gain=0.18)
        else:
            song.drums("kick", four, bar=bar, gain=0.6)
            song.drums("clap", ". . . . x . . . . . . . x . . .", bar=bar, gain=0.4)
            song.drums("hat", ". . x . . . x . . . x . . . x .", bar=bar, gain=0.22)
            song.drums("hat", "x . . . x . . . x . . . x . . .", bar=bar, gain=0.08)
            if kind == "B" and bar % 2 == 1:
                song.drums("openhat", ". . . . . . . . . . . . . . x .", bar=bar, gain=0.15)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=0, gain=0.3)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.3)
    song.drums("crash", "x . . . . . . . . . . . . . . .", bar=16, gain=0.3)
    song.drums("snare", ". . . . . . . . . . . . x . x x", bar=7, gain=0.3)
    song.drums("snare", ". . . . . . . . x . x . x x x x", bar=15, gain=0.35)
    song.drums("snare", "x . x . x . x . x x x x x x x x", bar=27, gain=0.3)
    song.drums("snare", ". . . . . . . . x . x x x x X X", bar=31, gain=0.35)
    for k, p in enumerate((200, 160, 120)):
        song.drums("tom", ". . . . . . . . " + ". " * (k * 2) + "x" + " ." * (7 - k * 2), bar=23, gain=0.35, pitch=p)
    return song.render(bars=32, reverb=0.18, loop=True)


def trim(x, floor_db=-54.0):
    """Cut the silent reverb tail (below floor_db of the peak) and fade the cut."""
    a = np.abs(x)
    above = np.nonzero(a > a.max() * 10 ** (floor_db / 20))[0]
    end = min(len(x), above[-1] + int(0.02 * SR)) if len(above) else len(x)
    return tail(x[:end].copy(), 0.02)


SOUNDS = {
    "plink": plink, "glug": glug, "chime": chime_rung, "shimmer": shimmer, "riser": riser,
    "bin_soft": bin_soft, "bin_two": bin_two, "bin_triad": bin_triad, "bin_big": bin_big, "sparkle": sparkle,
    "slam": slam, "coin_roll": coin_roll, "fanfare": fanfare, "bell": bell, "arpeggio": arpeggio,
    "ticket_rain": ticket_rain, "slide_whistle": slide_whistle, "whump": whump,
    "siren": siren, "ring_pass": ring_pass, "floor_unlock": floor_unlock, "jump_pad": jump_pad,
    "treadmill": treadmill, "lift": lift, "jumping_jack": jumping_jack, "ability_activate": ability_activate,
    "fever_start": fever_start, "golden_hour_start": golden_hour_start, "supersize": supersize,
    "level_up": level_up, "unlock": unlock, "buy": buy, "deny": deny, "click": click, "now": now,
}

if __name__ == "__main__":
    only = set(sys.argv[1:])
    for name, fn in SOUNDS.items():
        if only and name not in only:
            continue
        export(trim(fn()), OUT / f"{name}.ogg")
    if not only or "main" in only:
        export(main_theme(), OUT / "main.ogg")  # loop: no trim
