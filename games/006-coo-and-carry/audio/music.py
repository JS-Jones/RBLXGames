"""Coo & Carry music (imported by compose.py). All tracks share one tune, F major, 120 BPM, 2 s bars.

LowSky / HighSky / Town_* are 24 bars (48.000 s): A (8) B (8) A2 (8), so they crossfade (or swap at the same
TimePosition) without a jump. BigOrder is the same tune bent into F minor, 16 bars (32 s). StoryFinale is a one-shot.
"""

from __future__ import annotations

import numpy as np

from dsp import (SR, Add, Mallet, Pluck, bell, buf, glock, lp, note_midi, put, put_wrap, shaped_noise, synth,
                 thump, wood)

BPM = 120
STEP = 60 / BPM / 4
BAR = 16 * STEP

NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]


def nm(midi: int) -> str:
    return f"{NAMES[midi % 12]}{midi // 12 - 1}"


CH = {  # chord -> (bass root, tones)
    "F": ("F", ["F", "A", "C"]), "C": ("C", ["C", "E", "G"]), "C7": ("C", ["C", "E", "G", "Bb"]),
    "Dm": ("D", ["D", "F", "A"]), "Bb": ("Bb", ["Bb", "D", "F"]), "Am": ("A", ["A", "C", "E"]),
    "Gm": ("G", ["G", "Bb", "D"]), "F/A": ("A", ["F", "A", "C"]),
    "Fm": ("F", ["F", "Ab", "C"]), "Db": ("Db", ["Db", "F", "Ab"]), "Bbm": ("Bb", ["Bb", "Db", "F"]),
    "Ab": ("Ab", ["Ab", "C", "Eb"]), "Eb": ("Eb", ["Eb", "G", "Bb"]),
}
PC = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


def in_range(pc_name: str, lo: int, hi: int) -> int:
    pc = PC[pc_name]
    m = lo + ((pc - lo) % 12)
    return m if m <= hi else m - 12


def voicing(ch: str, lo: int = 60, hi: int = 72) -> str:
    return "+".join(nm(in_range(t, lo, hi)) for t in CH[ch][1][:3])


# ---------------------------------------------------------------- the tune (one token per 16th; "_" hold, "." rest)
MEL_A = [
    "C5 _ A4 . C5 _ F5 _ _ _ E5 . F5 . G5 .",
    "E5 _ C5 . G4 _ C5 _ _ _ . . E5 . D5 .",
    "D5 _ A4 . D5 _ F5 _ _ _ E5 . D5 . C5 .",
    "D5 _ _ _ Bb4 _ _ _ C5 _ _ _ G4 _ _ _",
    "C5 _ A4 . C5 _ F5 _ _ _ E5 . F5 . A5 .",
    "C6 _ A5 . E5 _ _ _ F5 _ D5 . A5 _ F5 .",
    "G5 _ Bb5 . G5 . D5 . E5 _ G5 . C6 _ Bb5 .",
    "A5 _ _ _ F5 _ _ _ . . C5 . F5 _ . .",
]
MEL_A2_END = "A5 _ _ _ F5 _ _ _ C5 _ D5 _ E5 _ G5 _"
MEL_B = [
    "F5 _ _ _ D5 _ Bb4 _ D5 _ F5 _ Bb5 _ _ _",
    "A5 _ _ _ G5 _ F5 _ C5 _ _ _ . . . .",
    "Bb5 _ _ _ A5 _ G5 _ D5 _ G5 _ Bb5 _ _ _",
    "C6 _ _ _ Bb5 _ G5 _ E5 _ _ _ . . . .",
    "D6 _ _ _ C6 _ Bb5 _ F5 _ _ _ D5 _ F5 _",
    "C6 _ _ _ A5 _ F5 _ C5 _ _ _ A4 _ C5 _",
    "Bb4 _ D5 _ G5 _ Bb5 _ C6 _ Bb5 _ G5 _ E5 _",
    "G5 _ _ _ E5 _ C5 _ Bb4 . C5 . D5 . E5 .",
]
CH_A = [("F", "F"), ("C", "C"), ("Dm", "Dm"), ("Bb", "C"), ("F", "F"), ("Am", "Dm"), ("Gm", "C7"), ("F", "F")]
CH_A2 = CH_A[:7] + [("F", "C7")]
CH_B = [("Bb", "Bb"), ("F", "F"), ("Gm", "Gm"), ("C", "C"), ("Bb", "Bb"), ("F/A", "F/A"), ("Gm", "C7"), ("C7", "C7")]

FORM_CH = CH_A + CH_B + CH_A2                     # 24 bars
FORM_MEL = MEL_A + MEL_B + MEL_A[:7] + [MEL_A2_END]


def legato(bar: str) -> str:
    """Rests after a note become holds (for the soaring high-sky lead)."""
    out, last_note = [], False
    for tok in bar.split():
        if tok == "." and last_note:
            out.append("_")
        else:
            out.append(tok)
            last_note = tok not in (".",)
    return " ".join(out)


def bass_bar(c1: str, c2: str, walk: bool) -> str:
    r1 = nm(in_range(CH[c1][0], 40, 51))
    r2 = nm(in_range(CH[c2][0], 40, 51))
    f1 = nm(in_range(CH[c1][1][2], 40, 52))
    t = ["."] * 16
    t[0], t[1] = r1, "_"
    if c1 == c2:
        t[8], t[9] = f1, "_"
    else:
        t[8], t[9] = r2, "_"
    if walk:
        t[14] = nm(in_range(CH[c2][1][1], 40, 55))
    return " ".join(t)


def stab_bar(c1: str, c2: str) -> str:
    t = ["."] * 16
    t[4], t[5] = voicing(c1), "_"
    t[12], t[13] = voicing(c2), "_"
    return " ".join(t)


def pad_bar(c1: str, c2: str) -> str:
    if c1 == c2:
        return " ".join([voicing(c1, 53, 67)] + ["_"] * 15)
    return " ".join([voicing(c1, 53, 67)] + ["_"] * 7 + [voicing(c2, 53, 67)] + ["_"] * 7)


def arp_bar(c1: str, c2: str) -> str:
    out = []
    for i in range(16):
        ch = c1 if i < 8 else c2
        tones = [in_range(x, 72, 84) for x in CH[ch][1][:3]]
        tones.sort()
        seq = [tones[0], tones[1], tones[2], tones[0] + 12, tones[2], tones[1], tones[2], tones[0] + 12]
        out.append(nm(seq[i % 8]))
    return " ".join(out)


def third_bar(c1: str, c2: str) -> str:
    t = ["."] * 16
    a = nm(in_range(CH[c1][1][1], 76, 88))
    b = nm(in_range(CH[c2][1][1], 76, 88))
    t[0], t[6], t[8], t[14] = a, a, b, b
    return " ".join(t)


# ---------------------------------------------------------------- instruments
def lead_clarinet():
    return Add([1, 0.02, 0.55, 0.02, 0.32, 0.01, 0.16, 0, 0.08, 0, 0.04], a=0.018, d=0.12, s=0.75, r=0.09,
               vibrato=(5.2, 0.12), scoop=0.4, breath=0.02, cutoff=4200, gain=0.34)


def lead_flute():
    return Add([1, 0.22, 0.07, 0.03], a=0.05, d=0.2, s=0.8, r=0.25, vibrato=(5.0, 0.16), breath=0.05,
               cutoff=6000, gain=0.36)


def lead_whistle():
    return Add([1, 0.04, 0.01], a=0.02, d=0.1, s=0.85, r=0.06, vibrato=(6.2, 0.22), scoop=1.2, breath=0.03,
               gain=0.34)


def lead_accordion():
    return Add([1 / k ** 1.1 for k in range(1, 14)], a=0.03, d=0.1, s=0.85, r=0.08, detune=9, cutoff=3200,
               trem=(6.0, 0.12), gain=0.3)


def lead_harpsi():
    return Pluck(bright=0.85, damp=0.993, gain=0.55, body=1800, release=0.06)


def lead_horn():
    return Add([1 / k ** 0.9 for k in range(1, 12)], a=0.06, d=0.15, s=0.8, r=0.15, vibrato=(4.5, 0.1),
               cutoff=2600, gain=0.3, bright_attack=1.6, scoop=0.5)


def tuba():
    return Add([1, 0.7, 0.45, 0.25, 0.12, 0.06], a=0.012, d=0.12, s=0.55, r=0.06, cutoff=1800, gain=0.36)


def stab_pluck():
    return Pluck(bright=0.55, damp=0.985, gain=0.2, body=900, release=0.04, sustain_cap=0.12)


def stab_accordion():
    return Add([1 / k for k in range(1, 10)], a=0.008, d=0.06, s=0.5, r=0.04, detune=7, cutoff=2200, gain=0.07)


def pad():
    return synth.Instrument("saw", a=0.5, d=0.6, s=0.7, r=0.9, detune=9, lowpass=1300, gain=0.075)


# ---------------------------------------------------------------- percussion helpers
def hits(song, audio: np.ndarray, pattern: str, bar: int = 0, repeat: int = 1, gain: float = 1.0):
    toks = pattern.split()
    for rep in range(repeat):
        for i, tok in enumerate(toks):
            if tok in ("x", "X"):
                t = (bar * 16 + rep * len(toks) + i) * STEP
                song.events.append((t, audio * gain * (1.3 if tok == "X" else 1.0)))


SHAKER = None


def shaker() -> np.ndarray:
    global SHAKER
    if SHAKER is None:
        n = int(0.07 * SR)
        e = np.minimum(np.arange(n) / (0.01 * SR), 1) * np.exp(-np.arange(n) / SR * 55)
        SHAKER = shaped_noise(0.07, 7500, 0.6) * e
    return SHAKER


def tamb() -> np.ndarray:
    jingle = sum(np.sin(2 * np.pi * f * np.arange(int(0.18 * SR)) / SR) for f in (5400, 6650, 7900, 9100))
    n = len(jingle)
    return (0.4 * jingle / 4 + shaped_noise(0.18, 8000, 0.5) * 0.8) * np.exp(-np.arange(n) / SR * 22)


def soft_kick() -> np.ndarray:
    return thump(120, 50, 0.3, 13) * 0.6


def brush() -> np.ndarray:
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    return shaped_noise(0.16, 3500, 1.0) * np.minimum(t / 0.004, 1) * np.exp(-t * 20) * 0.7 \
        + 0.25 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)


# ---------------------------------------------------------------- arrangements
def drums_low(song, bars_total: int = 24):
    for b in range(bars_total):
        sec_b = 8 <= b < 16
        hits(song, soft_kick(), "x . . . . . . . x . . . . . x ." if not sec_b else "x . . . . . . . x . . . . . . .", b)
        hits(song, brush(), ". . . . x . . . . . . . x . . .", b, gain=0.55)
        hits(song, shaker(), "x . x . x . x . x . x . x . x .", b, gain=0.24)
        if b % 8 == 7:
            hits(song, brush(), ". . . . . . . . . . x . x . X x", b, gain=0.4)
        if b >= 16:
            hits(song, tamb(), ". . . . x . . . . . . . x . . .", b, gain=0.18)


def arrange_low(lead, perc=None, stabs=None, counter=None, swing=0.16, lead_gain=1.0) -> np.ndarray:
    s = synth.Song(bpm=BPM)
    for b, (bar, (c1, c2)) in enumerate(zip(FORM_MEL, FORM_CH)):
        s.add(lead, bar, bar=b, velocity=lead_gain)
        s.add(tuba(), bass_bar(c1, c2, walk=b >= 8), bar=b)
        s.add(stabs or stab_pluck(), stab_bar(c1, c2), bar=b)
        if b >= 8:
            s.add(pad(), pad_bar(c1, c2), bar=b, velocity=0.8 if b < 16 else 0.6)
        if b >= 16:
            s.add(counter or Mallet(decay=5, gain=0.09), third_bar(c1, c2), bar=b)
    drums_low(s)
    if perc:
        perc(s)
    return s.render(bars=24, reverb=0.16, loop=True, swing=swing)


def low_sky() -> np.ndarray:
    return arrange_low(lead_clarinet())


def high_sky() -> np.ndarray:
    s = synth.Song(bpm=BPM)
    fl, air = lead_flute(), Add([1], a=0.08, d=0.3, s=0.7, r=0.4, vibrato=(5, 0.1), gain=0.07)
    for b, (bar, (c1, c2)) in enumerate(zip(FORM_MEL, FORM_CH)):
        lb = legato(bar)
        s.add(fl, lb, bar=b)
        s.add(air, lb, bar=b, transpose=12)
        root1 = nm(in_range(CH[c1][0], 40, 51))
        root2 = nm(in_range(CH[c2][0], 40, 51))
        s.add(tuba(), f"{root1} " + "_ " * 7 + f"{root2} " + "_ " * 7, bar=b, velocity=0.7)
        s.add(pad(), pad_bar(c1, c2), bar=b, velocity=1.5)
        s.add(Mallet(decay=6, gain=0.05), arp_bar(c1, c2), bar=b, velocity=0.9 if b >= 8 else 0.6)
        hits(s, soft_kick(), "x . . . . . . . x . . . . . . .", b, gain=0.55)
        hits(s, shaker(), ". . x . . . x . . . x . . . x .", b, gain=0.22)
        if b % 8 == 0:
            cr = shaped_noise(2.0, 7000, 0.9) * np.exp(-np.arange(int(2.0 * SR)) / SR * 2.2)
            hits(s, cr, "x" + " ." * 15, b, gain=0.12)
        if b % 8 == 7:
            for k, p in enumerate((98, 110, 131, 147)):
                hits(s, synth.drum("tom", 1.0, p), ". " * (8 + 2 * k) + "x" + " ." * (7 - 2 * k), b, gain=0.18)
    return s.render(bars=24, reverb=0.32, loop=True, swing=0.12)


# ---------------------------------------------------------------- towns: same tune, one instrument and one sound of their own
def perc_clock(song):            # Crumbsby: the clock tower ticks on the beat in the B section
    tick = wood(1500, 0.08, 60) * 0.25
    tock = wood(1150, 0.08, 60) * 0.25
    for b in range(8, 16):
        hits(song, tick, "x . . . . . . . x . . . . . . .", b)
        hits(song, tock, ". . . . x . . . . . . . x . . .", b)
    hits(song, bell(note_freq_f("F5"), 2.5, 1.2) * 0.12, "x" + " ." * 15, 16)


def note_freq_f(n: str) -> float:
    return 440.0 * 2 ** ((note_midi(n) - 69) / 12)


def perc_mill(song):             # Millwhistle: a creaky windmill sail swish every two bars
    sw = shaped_noise(1.0, lambda t: 500 + 900 * np.sin(np.pi * np.clip(t, 0, 1)), 0.7,
                      lambda t: np.sin(np.pi * np.clip(t / 1.0, 0, 1)) ** 2) * 0.12
    for b in range(0, 24, 2):
        hits(song, sw, ". . . . . . . . x . . . . . . .", b)


def perc_sea(song):              # Gullhaven: a ship's bell on section starts, rope-creak on the offbeat
    for b in (0, 8, 16):
        hits(song, bell(note_freq_f("C6"), 2.0, 1.6) * 0.1, "x . . . . . x" + " ." * 9, b)
    cr = wood(420, 0.12, 30, 0.8) * 0.12
    for b in range(24):
        hits(song, cr, ". . . . . . x . . . . . . . x .", b)


def perc_tea(song):              # Saucerton: teaspoon-on-cup tinks
    tink = glock(note_freq_f("C7"), 0.4, 14) * 0.07
    for b in range(24):
        hits(song, tink, ". . x . . . . . . . x . . . . ." if b % 2 else ". . . . . . x . . . . . . . x .", b)


def perc_alps(song):             # Rindleford: cowbells
    def cowbell(f):
        n = int(0.35 * SR)
        t = np.arange(n) / SR
        y = np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + np.sign(np.sin(2 * np.pi * f * 1.48 * t)) * 0.5
        return lp(y, 3500) * np.exp(-t * 14)
    a, b2 = cowbell(560) * 0.06, cowbell(760) * 0.05
    for b in range(24):
        hits(song, a, "x . . . . . . . . . x . . . . .", b)
        hits(song, b2, ". . . . . . x . . . . . . . x .", b)


def town(tid: str) -> np.ndarray:
    if tid == "Crumbsby":
        return arrange_low(lead_clarinet(), perc_clock, stab_accordion())
    if tid == "Millwhistle":
        return arrange_low(lead_whistle(), perc_mill)
    if tid == "Gullhaven":
        return arrange_low(lead_accordion(), perc_sea, stab_accordion(), swing=0.2)
    if tid == "Saucerton":
        return arrange_low(lead_harpsi(), perc_tea, counter=Mallet(decay=6, gain=0.06), lead_gain=1.5)
    if tid == "Rindleford":
        return arrange_low(lead_horn(), perc_alps)
    raise ValueError(tid)


# ---------------------------------------------------------------- Big Order: the tune in F minor, ticking, sneaky
BO_A = [
    "C5 . Ab4 . C5 . F5 . . . E5 . F5 . G5 .",
    "Ab5 . F5 . Db5 . F5 . . . Eb5 . Db5 . C5 .",
    "Db5 . Bb4 . Db5 . F5 . . . Eb5 . Db5 . C5 .",
    "E5 . G4 . C5 . E5 . G5 . Bb5 . G5 . E5 .",
    "C5 . Ab4 . C5 . F5 . . . E5 . F5 . G5 .",
    "F5 . Ab5 . Db6 . . . Bb5 . Ab5 . F5 . Eb5 .",
    "Db5 . F5 . Bb5 . . . C6 . Bb5 . G5 . E5 .",
    "F5 . . . C5 . . . E5 . F5 . G5 . Bb5 .",
]
BO_B = [
    "Ab4 . Ab4 . Db5 . F5 . Ab5 _ _ _ F5 . Db5 .",
    "C5 . C5 . Eb5 . Ab5 . C6 _ _ _ Ab5 . Eb5 .",
    "Db5 . Db5 . F5 . Bb5 . Db6 _ _ _ Bb5 . F5 .",
    "E5 . G5 . C6 . G5 . E5 . C5 . E5 . G5 .",
    "F5 _ Ab5 _ F5 _ Db5 _ Ab4 _ Db5 _ F5 _ Ab5 _",
    "C6 _ Ab5 _ Eb5 _ C5 _ Bb4 _ Eb5 _ G5 _ Bb5 _",
    "Db6 _ Bb5 _ F5 _ Db5 _ E5 _ G5 _ Bb5 _ C6 _",
    "C6 . . . G5 . . . E5 . C5 . Bb4 . G4 .",
]
BO_CH = [("Fm", "Fm"), ("Db", "Db"), ("Bbm", "Bbm"), ("C7", "C7"), ("Fm", "Fm"), ("Db", "Db"), ("Bbm", "C7"), ("Fm", "C7"),
         ("Db", "Db"), ("Ab", "Ab"), ("Bbm", "Bbm"), ("C", "C"), ("Db", "Db"), ("Ab", "Eb"), ("Bbm", "C7"), ("C7", "C7")]


def big_order() -> np.ndarray:
    s = synth.Song(bpm=BPM)
    pizz = Pluck(bright=0.6, damp=0.975, gain=0.95, body=700, release=0.03, sustain_cap=0.1)
    reed = Add([1, 0.02, 0.5, 0.02, 0.3, 0, 0.15], a=0.01, d=0.08, s=0.6, r=0.05, cutoff=3500, gain=0.26,
               vibrato=(6, 0.1))
    for b, (bar, (c1, c2)) in enumerate(zip(BO_A + BO_B, BO_CH)):
        s.add(pizz if b < 8 else reed, bar, bar=b)
        if b >= 8:
            s.add(pizz, bar, bar=b, velocity=0.4, transpose=-12)
        r1 = nm(in_range(CH[c1][0], 40, 51))
        f1 = nm(in_range(CH[c1][1][2], 40, 52))
        r2 = nm(in_range(CH[c2][0], 40, 51))
        f2 = nm(in_range(CH[c2][1][2], 40, 52))
        s.add(tuba(), f"{r1} . . . {f1} . . . {r2} . . . {f2} . {r2} .", bar=b, velocity=0.95)
        s.add(stab_pluck(), stab_bar(c1, c2), bar=b, velocity=1.2)
        tick, tock = wood(1700, 0.06, 70) * 0.28, wood(1250, 0.06, 70) * 0.28
        hits(s, tick, "x . . . x . . . x . . . x . . .", b)
        hits(s, tock, ". . x . . . x . . . x . . . x .", b)
        hits(s, soft_kick(), "x . . . . . . x x . . . . . . .", b, gain=0.9)
        hits(s, brush(), ". . . . x . . . . . . . x . . x", b, gain=0.6)
        if b % 8 == 7:
            hits(s, brush(), "x x x x x x x x x x x x x x X X", b, gain=0.25)
            for k, p in enumerate((165, 147, 131, 110)):
                hits(s, synth.drum("tom", 1.0, p), ". " * (8 + 2 * k) + "x" + " ." * (7 - 2 * k), b, gain=0.3)
    return s.render(bars=16, reverb=0.12, loop=True, swing=0.0)


# ---------------------------------------------------------------- one-shots built on the tune
def story_finale() -> np.ndarray:
    """~5 s: the hook on brass and bells, timpani roll, the town cheers on a big F chord."""
    s = synth.Song(bpm=132)
    brass = Add([1 / k ** 0.8 for k in range(1, 14)], a=0.02, d=0.12, s=0.8, r=0.2, vibrato=(5, 0.12),
                cutoff=3400, gain=0.3, bright_attack=1.8)
    hook = "C5 . A4 . C5 . F5 _ _ _ E5 . F5 . G5 . A5 _ _ _ _ _ F5 _ C6 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _"
    s.add(brass, hook, bar=0)
    s.add(brass, "A4 . F4 . A4 . C5 _ _ _ C5 . C5 . E5 . F5 _ _ _ _ _ C5 _ A5 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _",
          bar=0, velocity=0.55)
    s.add(tuba(), "F2 _ . . C3 _ . . F2 _ . . C3 _ . . F2 _ _ _ _ _ C2 _ F2 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _", bar=0)
    s.add(Mallet(decay=3, gain=0.18), "F6 . . . . . . . . . . . . . . . A6 . . . . . F6 . C7 . . . . . . . "
          ". . . . . . . .", bar=0)
    s.add(pad(), "F3+A3+C4 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ F3+A3+C4+F4 _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _",
          bar=0, velocity=2.0)
    for i in range(16):
        hits(s, synth.drum("tom", 1.0, 70), ". " * i + "x" + " ." * (15 - i), 0, gain=0.12 + 0.02 * i)
    cr = shaped_noise(2.5, 7000, 0.9) * np.exp(-np.arange(int(2.5 * SR)) / SR * 1.6)
    hits(s, cr, "x" + " ." * 15, 1, gain=0.35)
    hits(s, soft_kick(), "x" + " ." * 15, 1, gain=1.2)
    y = s.render(bars=3, reverb=0.3, loop=False)
    cheer = crowd_cheer(2.6)
    put(y, cheer, 2.0, 0.22)
    end = int(5.4 * SR)
    y = y[:end]
    y[-int(0.6 * SR):] *= np.linspace(1, 0, int(0.6 * SR)) ** 2
    return y


def crowd_cheer(dur: float) -> np.ndarray:
    """A small town's 'yaaay!': many short rising formant voices + claps."""
    from dsp import syllable, rng
    out = buf(dur + 0.6)
    for k in range(22):
        f0 = rng.uniform(180, 420)
        syl = syllable(f0, f0 * rng.uniform(1.15, 1.5), rng.uniform(0.35, 0.8), rng.choice(["a", "e", "ah"]),
                       fscale=rng.uniform(1.0, 1.4), cons=None, breath=0.08)
        put(out, syl, rng.uniform(0, 0.4), rng.uniform(0.15, 0.3))
    clap = synth.drum("clap", 1.0)
    for k in range(40):
        put(out, clap, rng.uniform(0.05, dur - 0.2), rng.uniform(0.1, 0.25))
    out = lp(out, 6000)
    t = np.arange(len(out)) / SR
    return out * np.clip((dur + 0.6 - t) / 1.2, 0, 1)
