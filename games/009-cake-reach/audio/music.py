"""Cake Too Far: "Mortimer's Waltz", the one cosy music loop (imported by compose.py as music.main).

A small, slightly wonky sea-cottage waltz in F major, 3/4 at 112 BPM, 48 bars (about 77 s), loop-safe:
Intro (4, tuba + plucks) | A (16, accordion hook) | B (16, D minor, mandolin tremolo, accordion pads) |
A' (12, accordion + mandolin harmony) | back to the intro. Original melody; the wonk is humanised timing,
a lazy tuba and tiny pitch drift per note. Kept sparse so the slapstick sounds carry the comedy.
"""

from __future__ import annotations

import numpy as np

from dsp import SR, Add, Mallet, Pluck, bandpass, circular, lp, noise, put_wrap, synth, wood

BPM = 112
BEAT = 60 / BPM
BAR = 3 * BEAT
rng = np.random.default_rng(4242)

CHORD = {  # pluck voicing (beats 2 and 3), tuba root / fifth
    "F": (["A3", "C4", "F4"], "F2", "C2"), "C7": (["G3", "Bb3", "E4"], "C2", "G2"),
    "Bb": (["Bb3", "D4", "F4"], "Bb1", "F2"), "F7": (["A3", "Eb4", "F4"], "F2", "C2"),
    "Dm": (["A3", "D4", "F4"], "D2", "A1"), "A7": (["G3", "C#4", "E4"], "A1", "E2"),
    "Gm": (["G3", "Bb3", "D4"], "G1", "D2"),
}
A_CH = "F F C7 C7 C7 C7 F F F F7 Bb Bb F C7 F C7".split()
B_CH = "Dm Dm A7 A7 Dm Dm Gm A7 Bb Bb F F Gm C7 F C7".split()
# melody bars: "note:beats" tokens, "r" = rest
A_MEL = ["A4:1 C5:1 F5:1", "E5:2 D5:1", "C5:1 Bb4:1 G4:1", "C5:3",
         "Bb4:1 G4:1 E4:1", "G4:2 Bb4:1", "A4:1 G4:1 F4:1", "A4:3",
         "A4:1 C5:1 F5:1", "Eb5:2 D5:1", "D5:1 C5:1 Bb4:1", "D5:2 F5:1",
         "C5:1 A4:1 F4:1", "G4:1 A4:1 Bb4:1", "A4:3", "r:1 G4:1 E4:1"]
B_MEL = ["D5:2 E5:1", "F5:1 E5:1 D5:1", "C#5:2 E5:1", "A4:3",
         "D5:2 E5:1", "F5:1 G5:1 A5:1", "G5:1 F5:1 E5:1", "E5:3",
         "D5:2 F5:1", "Bb5:2 A5:1", "A5:1 G5:1 F5:1", "C5:3",
         "Bb4:1 D5:1 G5:1", "E5:2 C5:1", "F5:3", "E5:1 D5:1 C5:1"]


def nf(n: str) -> float:
    return synth.note_freq(n)


def third_below(n: str) -> str:
    """The diatonic (F major) third below, for the mandolin harmony."""
    names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
    pcs = {0, 2, 4, 5, 7, 9, 10}
    m = synth.note_midi(n)
    found = [k for k in range(m - 1, m - 6, -1) if k % 12 in pcs]
    if m % 12 not in pcs:   # Eb -> C (F7), C# -> A (A7): chord tones
        k = m - (3 if m % 12 == 3 else 4)
        return f"{names[k % 12]}{k // 12 - 1}"
    k = found[1]
    return f"{names[k % 12]}{k // 12 - 1}"


def accordion(gain: float = 0.3) -> Add:
    return Add([1, 0.75, 0.55, 0.5, 0.32, 0.26, 0.2, 0.14, 0.1, 0.07], a=0.04, d=0.12, s=0.82, r=0.1,
               detune=9, trem=(4.4, 0.08), breath=0.015, cutoff=4000, gain=gain)


def tuba() -> Add:
    return Add([1, 0.6, 0.32, 0.16, 0.08], a=0.04, d=0.15, s=0.6, r=0.12, scoop=0.6, breath=0.012, cutoff=1000,
               gain=0.6)


def clarinet(gain: float = 0.3) -> Add:
    """Soft clarinet-like lead: odd harmonics, a gentle vibrato."""
    return Add([1, 0.04, 0.45, 0.03, 0.24, 0.02, 0.11, 0.01, 0.05], a=0.03, d=0.1, s=0.8, r=0.08,
               vibrato=(5.2, 0.12), breath=0.008, cutoff=3200, gain=gain)


def main_bright() -> np.ndarray:
    """The owner's happier version (2027-01-01): same tune, 138 BPM, ukulele, glockenspiel, clarinet, bouncy bass."""
    return main(bright=True)


def main(bright: bool = False) -> np.ndarray:
    global BEAT, BAR
    BEAT = 60 / (138 if bright else BPM)
    BAR = 3 * BEAT
    bars = 48
    out = np.zeros(int(round(bars * BAR * SR)))
    if bright:
        acc, pad = clarinet(0.3), clarinet(0.08)
        tb = Add([1, 0.35, 0.1], a=0.006, d=0.22, s=0.25, r=0.08, cutoff=900, gain=0.55)
        mand = Mallet(decay=3.2, gain=0.26, kind="glock")
        strum = Pluck(bright=0.6, damp=0.993, gain=0.2, body=540, release=0.04, sustain_cap=0.22)
    else:
        acc, pad, tb = accordion(0.3), accordion(0.11), tuba()
        mand = Pluck(bright=0.55, damp=0.994, gain=0.32, body=420, release=0.06)
        strum = Pluck(bright=0.4, damp=0.992, gain=0.2, body=300, release=0.05, sustain_cap=0.3)

    def hum(x=0.008):
        return rng.uniform(-x, x)

    def drift(f):
        return f * 2 ** (rng.uniform(-5, 5) / 1200)

    def note(inst, n, t, beats, vel=1.0):
        put_wrap(out, inst.play(drift(nf(n)), beats * BEAT * 0.96, vel), t + hum())

    plan = [("I", c) for c in ["F", "F", "C7", "C7"]] + [("A", c) for c in A_CH] + [("B", c) for c in B_CH] \
        + [("A2", c) for c in A_CH[:8] + A_CH[12:]]
    mel_idx = [None] * 4 + list(range(16)) + list(range(16)) + list(range(8)) + list(range(12, 16))
    for b, ((sec, ch), mi) in enumerate(zip(plan, mel_idx)):
        t0 = b * BAR
        voicing, root, fifth = CHORD[ch]
        # tuba: oom on beat 1 (a touch late and lazy), root / fifth alternating by bar
        bass = root if b % 2 == 0 else fifth
        put_wrap(out, tb.play(nf(bass), BEAT * 0.9, 0.85 if sec != "B" else 0.75), t0 + 0.018 + hum(0.006))
        if sec == "I" and b == 3:
            note(tb, "E2", t0 + 2 * BEAT, 0.9, 0.6)   # a little walk-up into the tune
        # pah-pah: plucked chords on beats 2 and 3
        for beat in (1, 2):
            for k, v in enumerate(voicing):
                put_wrap(out, strum.play(nf(v), BEAT * 0.5, 0.8 - 0.1 * beat), t0 + beat * BEAT + 0.006 * k + hum(0.005))
        # brushes: soft swish on 2 and 3, a woodblock tock every 4 bars
        for beat in (1, 2):
            k = int(0.09 * SR)
            sw = bandpass(noise(k), 2500, 7000) * np.exp(-np.arange(k) / SR * 35) * 0.03
            put_wrap(out, sw, t0 + beat * BEAT + hum(0.004))
        if b % 4 == 0 or bright:
            put_wrap(out, wood(1050, 0.12, 45, 0.3) * (0.045 if bright else 0.06), t0 + hum(0.004))
        if mi is None:
            continue
        mel = (A_MEL if sec in ("A", "A2") else B_MEL)[mi]
        beat = 0.0
        for tok in mel.split():
            n, L = tok.split(":")
            L = float(L)
            t = t0 + beat * BEAT
            if n != "r":
                if sec == "A":
                    note(acc, n, t, L, 0.85)
                elif sec == "A2":
                    note(acc, n, t, L, 0.8)
                    note(mand, third_below(n), t + 0.012, min(L, 1), 0.55)
                else:  # B: mandolin tremolo on long notes, plain plucks on short ones
                    steps = max(1, int(L * 2)) if L >= 2 else 1
                    for s in range(steps):
                        note(mand, n, t + s * BEAT / 2, 0.5 if steps > 1 else L, 0.95 if s == 0 else 0.6)
            beat += L
        if sec == "B":  # accordion pads under the mandolin
            for v in voicing:
                put_wrap(out, pad.play(nf(v.replace("3", "4")) if v.endswith("3") else nf(v), BAR * 0.97, 0.9),
                         t0 + 0.01)
    # end of B / A': a small accordion wheeze as the bellows turn
    k = int(0.35 * SR)
    if not bright:
        put_wrap(out, bandpass(noise(k), 500, 2500) * np.sin(np.linspace(0, np.pi, k)) * 0.02, 36 * BAR - 0.3)
    out = circular(lambda z: synth.reverb(z, 0.16, 0.7), out)
    return circular(lambda z: lp(z, 9000), out)
