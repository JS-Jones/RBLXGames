"""Don't Shoot the Pigeons! - original music and sound effects (owner: audio-composer, design/audio.md).

Run from the repo root:  python3 games/004-bird-brain-heist/audio/compose.py [name ...]
Writes games/004-bird-brain-heist/audio/<Name>.ogg (names = AudioIds keys). No args = everything.
Mood (design/style.md): sunny, cheeky, toy-army. Major-key fife-and-tuba march in the lobby, a minor-key cartoon
chase in the match (D minor), the same chase hotter (E minor, faster) for the final rounds. Comedy SFX, no gore.
"""

import sys
from pathlib import Path

sys.path.insert(0, "scripts/audio")
from synth import *  # noqa: F401,F403
from synth import _jingle  # noqa: F401

OUT = Path("games/004-bird-brain-heist/audio")


# ---------------------------------------------------------------- helpers
def bars(*parts: str) -> str:
    """Join bar strings, checking each bar is exactly 16 steps."""
    for k, p in enumerate(parts):
        n = len(p.split())
        assert n == 16, f"bar {k} has {n} steps: {p}"
    return " ".join(parts)


def mix(length: float, *items) -> np.ndarray:
    """items: (start_seconds, array[, gain])."""
    out = np.zeros(int(length * SR))
    for it in items:
        t, a = it[0], it[1]
        g = it[2] if len(it) > 2 else 1.0
        s = int(t * SR)
        e = min(s + len(a), len(out))
        if s < len(out):
            out[s:e] += a[: e - s] * g
    return out


def tt(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def tone(freq_fn, dur: float, wave: str = "sine", decay: float = 0.0, duty: float = 0.5) -> np.ndarray:
    t = tt(dur)
    f = freq_fn(t) if callable(freq_fn) else np.full(len(t), float(freq_fn))
    y = osc(wave, f, len(t), duty)
    if decay:
        y *= np.exp(-t * decay)
    return fade(y)


def fade(y: np.ndarray, ms: float = 4) -> np.ndarray:
    n = min(len(y) // 2, int(ms / 1000 * SR))
    if n > 0:
        y = y.copy()
        y[:n] *= np.linspace(0, 1, n)
        y[-n:] *= np.linspace(1, 0, n)
    return y


def puff(dur: float = 0.3, lo: float = 200, hi: float = 2500, decay: float = 12) -> np.ndarray:
    t = tt(dur)
    return fade(bandpass_noise(len(t), lo, hi) * np.exp(-t * decay) * (1 - np.exp(-t * 300)))


def flutter(dur: float = 0.5, rate: float = 26, decay: float = 5) -> np.ndarray:
    t = tt(dur)
    am = (0.5 + 0.5 * np.sin(2 * np.pi * rate * t * (1 - 0.3 * t / dur))) ** 3
    return fade(bandpass_noise(len(t), 1500, 6000) * am * np.exp(-t * decay))


def bell(note: str, dur: float = 0.6, decay: float = 7) -> np.ndarray:
    f = note_freq(note)
    t = tt(dur)
    y = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 10)
    return fade(y * np.exp(-t * decay))


def arp(notes, step: float, inst: Instrument, hold: float | None = None) -> np.ndarray:
    hold = hold or step
    total = step * len(notes) + hold + inst.r + 0.05
    return mix(total, *[(k * step, inst.play(note_freq(n), hold)) for k, n in enumerate(notes) if n != "."])


def roll(dur: float, rate: float = 22, gain: float = 0.5) -> np.ndarray:
    hit = drum("snare", 1.0)
    k = int(dur * rate)
    return mix(dur + 0.3, *[(i / rate, hit, gain * (0.5 + 0.5 * i / max(k, 1))) for i in range(k)])


# ---------------------------------------------------------------- music: Lobby (F major march, 116 BPM, 16 bars)
def music_lobby() -> np.ndarray:
    s = Song(bpm=116)
    fife = Instrument("square", duty=0.25, a=0.004, d=0.1, s=0.55, r=0.06, vibrato=(5.5, 0.12), lowpass=5000, gain=0.32)
    glock = Instrument("triangle", a=0.001, d=0.18, s=0.0, r=0.1, gain=0.28)
    tuba = Instrument("triangle", a=0.004, d=0.15, s=0.6, r=0.05, gain=0.62)
    tubaz = Instrument("saw", a=0.004, d=0.15, s=0.5, r=0.05, lowpass=500, gain=0.18)
    stab = Instrument("square", duty=0.5, a=0.002, d=0.07, s=0.0, r=0.04, lowpass=1800, gain=0.09)

    A = bars(
        "C5 _ . A4 C5 _ . A4 F5 _ _ _ C5 _ . .",
        "Bb4 _ . G4 Bb4 _ . G4 E5 _ _ _ C5 _ . .",
        "A4 _ C5 _ F5 _ A5 _ G5 _ F5 _ E5 _ D5 _",
        "C5 _ _ _ _ _ . . G4 _ A4 _ Bb4 _ B4 _",
        "C5 _ . A4 C5 _ . A4 F5 _ _ _ C5 _ . .",
        "D5 _ . Bb4 D5 _ . Bb4 G5 _ _ _ F5 _ . .",
        "E5 _ G5 _ F5 _ E5 _ D5 _ C5 _ Bb4 _ G4 _",
        "F4 _ A4 _ C5 _ F5 _ _ _ . . . . . .",
    )
    B = bars(
        "D5 . D5 . D5 _ C5 _ Bb4 _ . . F4 _ . .",
        "C5 . C5 . C5 _ Bb4 _ A4 _ . . F4 _ . .",
        "Bb4 _ A4 _ G4 _ A4 _ Bb4 _ D5 _ G5 _ _ _",
        "E5 _ _ _ D5 _ C5 _ E5 _ G5 _ C6 _ _ _",
        "D5 . D5 . D5 _ C5 _ Bb4 _ . . F4 _ . .",
        "A4 . A4 . A4 _ C5 _ F5 _ . . A5 _ . .",
        "F5 _ E5 _ D5 _ _ _ E5 _ D5 _ C5 _ _ _",
        "C5 _ . . C5 . D5 . E5 . F5 . G5 _ . .",
    )
    s.add(fife, A, bar=0)
    s.add(fife, B, bar=8)
    s.add(glock, B, bar=8, transpose=12, velocity=0.8)
    # glock answers in the A section (fills the rests after the hook)
    s.add(glock, bars(". . . . . . . . . . . . . . A5 C6", ". . . . . . . . . . . . . . G5 C6",
                      ". . . . . . . . . . . . . . . .", ". . . . . . . . . . . . . . . .") * 1, bar=0, repeat=2)

    chords = {"F": ("F2", "C3", "F3+A3+C4"), "C": ("C2", "G2", "E3+G3+C4"), "Bb": ("Bb1", "F2", "F3+Bb3+D4"),
              "Gm": ("G2", "D2", "G3+Bb3+D4"), "Dm": ("D2", "A2", "F3+A3+D4"), "C7": ("C2", "G2", "E3+G3+Bb3")}
    prog = ["F", "C", "F", "C", "F", "Bb", "C", "F", "Bb", "F", "Gm", "C", "Bb", "F", "Dm", "C7"]
    for b, c in enumerate(prog):
        root, fifth, ch = chords[c]
        line = f"{root} _ . . . . . . {fifth} _ . . . . . ."
        if b in (7, 15):  # walk-up into the next section
            line = f"{root} _ . . {fifth} _ . . {root} _ . . {fifth} _ . ."
        s.add(tuba, line, bar=b)
        s.add(tubaz, line, bar=b)
        s.add(stab, f". . . . {ch} . . . . . . . {ch} . . .", bar=b)

    s.drums("kick", "x . . . . . . . x . . . . . . .", bar=0, repeat=16, gain=0.55)
    s.drums("snare", ". . . . X . . x . . . . X . x x", bar=0, repeat=7, gain=0.32)
    s.drums("snare", ". . . . X . . . x x x x X x X x", bar=7, gain=0.32)
    s.drums("snare", ". . . . X . . x . . . . X . x x", bar=8, repeat=7, gain=0.32)
    s.drums("snare", ". . . . x x x x x x x x X X X X", bar=15, gain=0.3)
    s.drums("hat", "x . x . x . x . x . x . x . x .", bar=0, repeat=16, gain=0.12)
    s.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.25)
    return s.render(bars=16, reverb=0.22, loop=True)


# ---------------------------------------------------------------- music: Match / MatchFinal (D minor chase)
def music_match(bpm: float, transpose: int, hot: bool) -> np.ndarray:
    s = Song(bpm=bpm)
    lead = Instrument("square", duty=0.25 if not hot else 0.125, a=0.003, d=0.08, s=0.6, r=0.05,
                      vibrato=(6, 0.1), lowpass=5500, gain=0.3)
    bass = Instrument("saw", a=0.002, d=0.09, s=0.4, r=0.03, lowpass=700, gain=0.42)
    sub = Instrument("triangle", a=0.002, d=0.1, s=0.7, r=0.03, gain=0.4)
    pad = Instrument("saw", a=0.2, d=0.4, s=0.6, r=0.4, detune=9, lowpass=1500, gain=0.09)
    blip = Instrument("triangle", a=0.001, d=0.08, s=0.0, r=0.05, gain=0.2)

    A = bars(
        "D5 . D5 . F5 . D5 . A5 _ _ _ G5 _ F5 _",
        "E5 _ D5 _ . . A4 _ D5 _ _ _ . . . .",
        "D5 . D5 . F5 . D5 . Bb5 _ _ _ A5 _ G5 _",
        "A5 _ _ _ G5 _ E5 _ C5 _ _ _ . . . .",
        "D5 . D5 . F5 . D5 . A5 _ _ _ G5 _ F5 _",
        "E5 _ F5 _ G5 _ A5 _ D6 _ _ _ C6 _ A5 _",
        "Bb5 _ A5 _ G5 _ F5 _ G5 _ F5 _ E5 _ D5 _",
        "C#5 _ _ _ E5 _ _ _ A5 _ _ _ . . . .",
    )
    B = bars(
        "A5 . A5 . A5 _ C6 _ A5 _ F5 _ . . . .",
        "G5 . G5 . G5 _ C6 _ G5 _ E5 _ . . . .",
        "F5 . F5 . F5 _ Bb5 _ D6 _ _ _ C6 _ Bb5 _",
        "A5 _ _ _ _ _ _ _ E5 _ C#5 _ A4 _ . .",
        "A5 . A5 . A5 _ C6 _ A5 _ F5 _ . . F5 .",
        "G5 . G5 . G5 _ C6 _ E6 _ _ _ D6 _ C6 _",
        "Bb5 _ A5 _ G5 _ D5 _ Bb5 _ A5 _ G5 _ F5 _",
        "E5 _ _ _ C#5 _ _ _ E5 . E5 . A5 . . .",
    )
    s.add(lead, A, bar=0, transpose=transpose)
    s.add(lead, B, bar=8, transpose=transpose)
    s.add(lead, A, bar=16, transpose=transpose)
    s.add(lead, A, bar=16, transpose=transpose - 12, velocity=0.45)  # A' doubles the hook an octave down
    # B answers: blips in the gaps
    s.add(blip, bars(". . . . . . . . . . . . D6 . F6 .", ". . . . . . . . . . . . C6 . E6 .",
                     ". . . . . . . . . . . . . . . .", ". . . . . . . . . . . . . . E6 ."),
          bar=8, repeat=2, transpose=transpose)

    roots = {"Dm": ("D2", "D3", "D3+F3+A3"), "Bb": ("Bb1", "Bb2", "D3+F3+Bb3"), "C": ("C2", "C3", "E3+G3+C4"),
             "A": ("A1", "A2", "C#3+E3+A3"), "F": ("F2", "F3", "F3+A3+C4"), "Gm": ("G1", "G2", "G3+Bb3+D4")}
    progA = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Bb", "A"]
    progB = ["F", "C", "Bb", "A", "F", "C", "Gm", "A"]
    prog = progA + progB + progA
    for b, c in enumerate(prog):
        lo, hi, ch = roots[c]
        s.add(bass, f"{lo} . {hi} . {lo} . {hi} . {lo} . {hi} . {lo} . {hi} .", bar=b, transpose=transpose)
        s.add(sub, f"{lo} _ _ _ . . . . {lo} _ _ _ . . . .", bar=b, transpose=transpose)
        if b >= 8:
            s.add(pad, f"{ch} _ _ _ _ _ _ _ _ _ _ _ _ _ _ _", bar=b, transpose=transpose)

    kick = "x . . . x . . x x . . . x . . ." if not hot else "x . . . x . . x x . x . x . . ."
    s.drums("kick", kick, bar=0, repeat=24, gain=0.6)
    s.drums("clap", ". . . . x . . . . . . . x . . .", bar=0, repeat=24, gain=0.4)
    s.drums("snare", ". . . . x . . . . . . . x . . x", bar=8, repeat=16, gain=0.22)
    hat = "x . x . x . x . x . x . x . x ." if not hot else "x x x x x x x x x x x x x x x x"
    s.drums("hat", hat, bar=0, repeat=24, gain=0.13)
    s.drums("openhat", ". . x . . . x . . . x . . . x .", bar=8, repeat=8, gain=0.08)
    for fb in (7, 15, 23):
        s.drums("tom", ". . . . . . . . x . x . . . . .", bar=fb, gain=0.4, pitch=180)
        s.drums("tom", ". . . . . . . . . . . . x . x x", bar=fb, gain=0.4, pitch=110)
    s.drums("crash", "x . . . . . . . . . . . . . . .", bar=8, gain=0.22)
    s.drums("crash", "x . . . . . . . . . . . . . . .", bar=16, gain=0.22)
    return s.render(bars=24, reverb=0.18, loop=True)


# ---------------------------------------------------------------- SFX: UI
def sfx_hover():
    return tone(2200, 0.03, "sine", 120)


def sfx_equip():
    clack = puff(0.05, 1500, 6000, 80)
    inst = Instrument("triangle", a=0.001, d=0.15, s=0.2, r=0.15, gain=0.6)
    return mix(0.5, (0, clack, 0.7), (0.03, inst.play(note_freq("G5"), 0.06)), (0.1, inst.play(note_freq("D6"), 0.18)))


def sfx_ready():
    inst = Instrument("square", duty=0.25, a=0.001, d=0.05, s=0.4, r=0.06, gain=0.45)
    return mix(0.3, (0, inst.play(note_freq("E6"), 0.05)), (0.07, inst.play(note_freq("A6"), 0.1)))


def sfx_hint():
    return reverb(mix(0.9, (0, bell("C6", 0.6, 8)), (0.08, bell("E6", 0.6, 8), 0.7)), 0.3)


def sfx_tick():
    t = tt(0.09)
    y = np.sin(2 * np.pi * 1150 * t) * np.exp(-t * 70) + 0.5 * np.sin(2 * np.pi * 2300 * t) * np.exp(-t * 120)
    return fade(y + 0.2 * puff(0.09, 2000, 8000, 150)[: len(t)])


def sfx_go():
    # drill-sergeant whistle: trilled pea whistle
    t = tt(0.55)
    f = 2900 * 2 ** (0.5 * np.sign(np.sin(2 * np.pi * 28 * t)) / 12)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(t / 0.02, 1) * np.minimum((0.55 - t) / 0.08, 1)
    return y + 0.15 * bandpass_noise(len(t), 2000, 6000) * np.minimum((0.55 - t) / 0.08, 1)


def sfx_youturret():
    brass = Instrument("saw", a=0.01, d=0.1, s=0.8, r=0.15, lowpass=2200, vibrato=(5, 0.12), gain=0.5)
    notes = [("G4+D4", 0.0, 0.1), ("G4+D4", 0.14, 0.1), ("C5+G4+E4", 0.28, 0.7)]
    parts = [(t0, brass.play(0, 0)) for t0 in []]
    for n, t0, d in notes:
        for nm in n.split("+"):
            parts.append((t0, brass.play(note_freq(nm), d)))
    return reverb(drive(mix(1.4, *parts, (0.0, roll(0.28, 24, 0.35)), (0.28, drum("crash"), 0.4)), 1.5), 0.2)


def sfx_draft():
    flicks = [(k * 0.06, puff(0.04, 3000, 9000, 90), 0.6) for k in range(4)]
    inst = Instrument("square", duty=0.25, a=0.002, d=0.08, s=0.5, r=0.12, vibrato=(6, 0.1), gain=0.4)
    tri = Instrument("triangle", a=0.002, d=0.2, s=0.3, r=0.2, gain=0.5)
    riff = [(0.28, inst.play(note_freq("D5"), 0.08)), (0.38, inst.play(note_freq("F5"), 0.08)),
            (0.48, inst.play(note_freq("A5"), 0.3)), (0.48, tri.play(note_freq("D4"), 0.3))]
    return reverb(mix(1.2, *flicks, *riff), 0.2)


def sfx_card_deal():
    return mix(0.4, *[(k * 0.09, puff(0.045, 2500, 9000, 80), 1 - 0.15 * k) for k in range(3)])


def sfx_card_flip():
    inst = Instrument("triangle", a=0.001, d=0.12, s=0.1, r=0.1, gain=0.5)
    return mix(0.35, (0, puff(0.05, 2500, 9000, 70)), (0.03, inst.play(note_freq("G5"), 0.1)))


def sfx_card_flip_epic():
    inst = Instrument("triangle", a=0.001, d=0.25, s=0.2, r=0.25, gain=0.4)
    sh = arp(["C6", "E6", "G6", "B6", "E7"], 0.035, inst, 0.15)
    return reverb(mix(0.9, (0, puff(0.05, 2500, 9000, 70)), (0.03, sh)), 0.3)


def sfx_legendary():
    harp = Instrument("triangle", a=0.001, d=0.3, s=0.2, r=0.3, gain=0.35)
    choir = Instrument("saw", a=0.25, d=0.3, s=0.7, r=0.6, detune=12, lowpass=1600, vibrato=(5, 0.08), gain=0.22)
    up = arp(["C5", "E5", "G5", "C6", "E6", "G6", "C7"], 0.05, harp, 0.2)
    pad = mix(2.0, *[(0.3, choir.play(note_freq(n), 1.0)) for n in ("C4", "E4", "G4", "C5")])
    return reverb(mix(2.2, (0, puff(0.06, 2500, 9000, 60)), (0.02, up), (0, pad), (0.33, drum("crash"), 0.35)), 0.35)


def sfx_card_pick():
    inst = Instrument("triangle", a=0.001, d=0.2, s=0.2, r=0.2, gain=0.55)
    thunk = tone(lambda t: 220 * np.exp(-t * 20) + 90, 0.08, "sine", 40)
    return mix(0.5, (0, thunk, 0.8), (0.02, inst.play(note_freq("C6"), 0.07)), (0.09, inst.play(note_freq("G6"), 0.2)))


def sfx_reveal():
    brass = Instrument("saw", a=0.01, d=0.15, s=0.8, r=0.2, lowpass=1200, gain=0.5)
    hits = []
    for t0, ns, d in [(0.0, ("D3", "D2"), 0.12), (0.2, ("D3", "D2"), 0.12), (0.4, ("Ab3", "D3", "Ab2"), 0.8)]:
        for nm in ns:
            hits.append((t0, brass.play(note_freq(nm), d)))
    trem = Instrument("saw", a=0.01, d=0.1, s=0.8, r=0.2, lowpass=1200, vibrato=(7, 0.25), gain=0.25)
    return reverb(drive(mix(1.8, *hits, (0.4, trem.play(note_freq("Ab4"), 0.8)), (0.0, drum("tom", 1, 90), 0.7),
                            (0.2, drum("tom", 1, 90), 0.7), (0.4, drum("crash"), 0.5), (0.4, drum("kick", 1.2))), 1.4), 0.25)


def sfx_recap():
    inst = Instrument("triangle", a=0.002, d=0.2, s=0.3, r=0.2, gain=0.5)
    sq = Instrument("square", duty=0.25, a=0.002, d=0.1, s=0.4, r=0.1, gain=0.25)
    a = arp(["G5", "C6", "E6", "G6"], 0.07, inst, 0.25)
    b = arp(["G4", "C5", "E5", "G5"], 0.07, sq, 0.25)
    return reverb(mix(1.0, (0, a), (0, b), (0.0, drum("snare", 0.6), 0.5)), 0.25)


# ---------------------------------------------------------------- SFX: match flow
def sfx_siren():
    # cartoon air-raid siren: wind up, hold, wind down a little
    dur = 2.4
    t = tt(dur)
    f = np.where(t < 1.0, 260 + 560 * (t / 1.0) ** 0.6, 820 - 180 * np.clip((t - 1.6) / 0.8, 0, 1))
    f = f * 2 ** (0.12 * np.sin(2 * np.pi * 5 * t) / 12)
    y = osc("saw", f, len(t)) * 0.6 + osc("sine", f * 1.5, len(t)) * 0.4
    y = lowpass(y, 2500) * np.minimum(t / 0.15, 1) * np.minimum((dur - t) / 0.4, 1)
    return reverb(y, 0.25)


def sfx_gate_drop():
    t = tt(0.7)
    clank = (np.sin(2 * np.pi * 330 * t) + 0.7 * np.sin(2 * np.pi * 497 * t) + 0.5 * np.sin(2 * np.pi * 781 * t)) * np.exp(-t * 9)
    return reverb(mix(0.8, (0, drum("tom", 1.2, 70)), (0.0, fade(clank), 0.35), (0, puff(0.15, 800, 6000, 25), 0.5),
                      (0.05, sfx_whoosh(), 0.5)), 0.2)


def sfx_alarm():
    # "AH-OOO-GAH" klaxon, twice
    def honk():
        t = tt(0.42)
        f = 230 + 270 * np.clip(t / 0.12, 0, 1) - 40 * np.clip((t - 0.25) / 0.17, 0, 1)
        y = lowpass(osc("square", f, len(t), 0.4) + 0.5 * osc("saw", f * 1.01, len(t)), 1800)
        return fade(drive(y, 2.0) * np.minimum((0.42 - t) / 0.06, 1), 8)
    return mix(1.1, (0, honk()), (0.55, honk()))


def sfx_sweep():
    # stragglers get swept: a big broom whoosh, three puffs and a slide whistle down
    t = tt(1.0)
    whoosh = bandpass_noise(len(t), 400, 3500) * np.sin(np.pi * t / t[-1]) ** 2
    slide = tone(lambda x: 1400 * (300 / 1400) ** (x / 0.9) * 2 ** (0.3 * np.sin(2 * np.pi * 7 * x) / 12), 0.9, "sine")
    slide *= np.minimum((0.9 - tt(0.9)) / 0.2, 1)
    return mix(1.6, (0, whoosh, 0.8), (0.35, puff(0.25), 0.7), (0.5, puff(0.25), 0.6), (0.62, puff(0.25), 0.6),
               (0.4, flutter(0.6), 0.5), (0.5, slide, 0.4))


def sfx_crossed():
    inst = Instrument("square", duty=0.25, a=0.002, d=0.1, s=0.5, r=0.15, vibrato=(6, 0.1), gain=0.4)
    tri = Instrument("triangle", a=0.002, d=0.3, s=0.4, r=0.3, gain=0.5)
    a = arp(["G5", "B5", "D6", "G6"], 0.07, inst, 0.35)
    sparkle = mix(0.8, *[(0.3 + k * 0.05, bell(n, 0.4, 10), 0.4) for k, n in enumerate(["D7", "G7", "B6", "D7"])])
    return reverb(mix(1.2, (0, a), (0.21, tri.play(note_freq("G4"), 0.35)), (0, sparkle), (0, drum("snare", 0.7), 0.4)), 0.25)


def sfx_crumb():
    i = Instrument("triangle", a=0.001, d=0.06, s=0.5, r=0.12, gain=0.55)
    return mix(0.35, (0, i.play(note_freq("B5"), 0.05)), (0.05, i.play(note_freq("E6"), 0.15)))


def sfx_win():
    lead = Instrument("square", duty=0.25, a=0.004, d=0.1, s=0.6, r=0.2, vibrato=(5.5, 0.12), gain=0.35)
    tri = Instrument("triangle", a=0.004, d=0.2, s=0.6, r=0.2, gain=0.5)
    s = Song(bpm=132)
    s.add(lead, "C5 . C5 . C5 . E5 _ G5 _ . . E5 _ G5 _ C6 _ _ _ _ _ _ _ _ _ _ _ . . . .")
    s.add(lead, "G4 . G4 . G4 . C5 _ E5 _ . . C5 _ E5 _ G5 _ _ _ _ _ _ _ _ _ _ _ . . . .", velocity=0.5)
    s.add(tri, "C3 _ _ _ G2 _ _ _ C3 _ _ _ G2 _ _ _ C3 _ _ _ _ _ _ _ _ _ _ _ . . . .")
    s.drums("snare", "x x x x x . x . x . x x x x x x X . . . . . . . . . . . . . . .", gain=0.35)
    s.drums("crash", ". . . . . . . . . . . . . . . . x . . . . . . . . . . . . . . .", gain=0.4)
    s.drums("kick", "x . . . . . . . x . . . . . . . x . . . . . . . . . . . . . . .", gain=0.5)
    return s.render(bars=2, reverb=0.25, loop=False)[: int(3.0 * SR)]


def sfx_lose():
    # comedy trombone "wah wah wah waaah"
    bone = Instrument("saw", a=0.03, d=0.1, s=0.8, r=0.15, lowpass=1100, gain=0.5)
    wobble = Instrument("saw", a=0.03, d=0.1, s=0.8, r=0.3, lowpass=1100, vibrato=(6, 0.5), slide=-0.6, gain=0.5)
    parts = [(0.0, bone.play(note_freq("G3"), 0.32)), (0.42, bone.play(note_freq("F#3"), 0.32)),
             (0.84, bone.play(note_freq("F3"), 0.32)), (1.26, wobble.play(note_freq("E3"), 1.1))]
    return reverb(mix(2.8, *parts), 0.2)


# ---------------------------------------------------------------- SFX: pigeons
def sfx_flap():
    t = tt(0.16)
    am = np.exp(-((t - 0.02) / 0.015) ** 2) + 0.7 * np.exp(-((t - 0.09) / 0.02) ** 2)
    return fade(bandpass_noise(len(t), 250, 2200) * am)


def coo(base: float = 330.0) -> np.ndarray:
    # "rru-COO-oo": a trilled throaty hum with a pitch arc
    dur = 0.62
    t = tt(dur)
    arc = np.interp(t, [0, 0.12, 0.2, 0.42, dur], [0.8, 0.85, 1.15, 1.05, 0.9])
    f = base * arc * 2 ** (0.35 * np.sin(2 * np.pi * 24 * t) * (t < 0.14) / 12)
    y = osc("triangle", f, len(t)) + 0.35 * osc("sine", f * 2, len(t))
    am = np.interp(t, [0, 0.03, 0.12, 0.15, 0.2, 0.45, dur], [0, 0.6, 0.6, 0.25, 1.0, 0.8, 0])
    y = lowpass(y * am * (0.85 + 0.15 * np.sin(2 * np.pi * 24 * t)), 1400)
    return y + 0.05 * bandpass_noise(len(t), 300, 1500) * am


def sfx_coo():
    return coo(330)


def squawk() -> np.ndarray:
    t = tt(0.22)
    f = 760 * (1 - 0.35 * t / 0.22) * 2 ** (0.6 * np.sin(2 * np.pi * 40 * t) / 12)
    return fade(lowpass(osc("square", f, len(t), 0.3), 2400) * np.exp(-t * 6))


def sfx_poof():
    return mix(0.8, (0, puff(0.35, 150, 2500, 9)), (0.02, flutter(0.6), 0.6), (0.0, squawk(), 0.35))


def sfx_poof_you():
    slide = tone(lambda x: 1300 * (260 / 1300) ** (x / 0.85) * 2 ** (0.35 * np.sin(2 * np.pi * 6 * x) / 12), 0.95, "sine")
    slide *= np.minimum((0.95 - tt(0.95)) / 0.25, 1)
    return reverb(mix(1.4, (0, puff(0.35, 150, 2500, 9)), (0.02, flutter(0.6), 0.6), (0, squawk(), 0.35),
                      (0.25, slide, 0.45)), 0.15)


def sfx_dash():
    t = tt(0.32)
    env = np.sin(np.pi * t / t[-1]) ** 1.5
    w = bandpass_noise(len(t), 900, 5000) * env
    fwip = tone(lambda x: 400 * (1800 / 400) ** (x / 0.14), 0.14, "sine", 10)
    return mix(0.4, (0, w, 0.8), (0, fwip, 0.35))


def sfx_shield_pop():
    blup = tone(lambda x: 380 * (1700 / 380) ** (x / 0.08), 0.08, "sine", 15)
    sparkle = mix(0.5, *[(0.05 + k * 0.04, bell(n, 0.3, 14), 0.3) for k, n in enumerate(["E6", "B6", "E7"])])
    return mix(0.6, (0, blup), (0.04, puff(0.12, 2500, 9000, 30), 0.6), (0, sparkle))


def sfx_poop_throw():
    plip = tone(lambda x: 1000 * (280 / 1000) ** (x / 0.14), 0.14, "sine", 8)
    return mix(0.3, (0, plip), (0, puff(0.1, 1500, 6000, 30), 0.3))


def sfx_splat():
    t = tt(0.45)
    squelch = tone(lambda x: 320 * (70 / 320) ** (x / 0.3) * (1 + 0.08 * np.sin(2 * np.pi * 35 * x)), 0.35, "triangle", 7)
    wet = lowpass(osc("noise", 0, len(t)), 1800) * np.exp(-t * 11) * (0.6 + 0.4 * np.sin(2 * np.pi * 45 * t))
    return mix(0.5, (0, fade(wet), 0.9), (0, squelch, 0.8), (0.0, drum("kick", 0.5), 0.4))


def sfx_ability():
    inst = Instrument("square", duty=0.5, a=0.001, d=0.03, s=0.6, r=0.06, gain=0.35)
    return reverb(arp(["C5", "E5", "G5", "C6", "E6"], 0.04, inst, 0.12), 0.2)


def sfx_ability_move():
    zip_ = tone(lambda x: 500 * (2400 / 500) ** (x / 0.2), 0.2, "square", 6, duty=0.25)
    return reverb(mix(0.5, (0, lowpass(zip_, 4000), 0.5), (0, sfx_whoosh()[: int(0.4 * SR)], 0.6)), 0.15)


def sfx_ability_sneak():
    smoke = puff(0.5, 200, 3000, 5)
    shimmer = arp(["E6", "C6", "A5", "E5"], 0.05, Instrument("triangle", a=0.001, d=0.2, s=0.2, r=0.2, gain=0.4), 0.15)
    return reverb(mix(0.8, (0, smoke, 0.8), (0.05, shimmer)), 0.3)


def sfx_ability_shield():
    pad = Instrument("triangle", a=0.05, d=0.2, s=0.6, r=0.3, vibrato=(8, 0.15), gain=0.35)
    ch = mix(0.9, *[(k * 0.04, pad.play(note_freq(n), 0.35)) for k, n in enumerate(["A5", "C#6", "E6", "A6"])])
    blup = tone(lambda x: 300 * (1200 / 300) ** (x / 0.12), 0.12, "sine", 10)
    return reverb(mix(1.0, (0, blup, 0.6), (0.03, ch)), 0.3)


def sfx_ability_party():
    stab = Instrument("square", duty=0.5, a=0.002, d=0.08, s=0.3, r=0.05, lowpass=3000, gain=0.3)
    s = Song(bpm=128)
    for n in ("A4", "C#5", "E5"):
        s.add(stab, f"{n} . {n} . . . {n} _ . . . . . . . .")
    s.drums("kick", "x . . . x . . . . . . . . . . .", gain=0.5)
    s.drums("openhat", ". . x . . . x . . . . . . . . .", gain=0.25)
    s.drums("clap", ". . . . x . . . . . . . . . . .", gain=0.4)
    return s.render(bars=1, reverb=0.2, loop=False)[: int(1.0 * SR)]


# ---------------------------------------------------------------- SFX: turret
def sfx_fire():
    # toy mortar "THOOMP" with a cork pop on top
    t = tt(0.6)
    f = 40 + 140 * np.exp(-t * 25)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
    blast = lowpass(osc("noise", 0, len(t)), 1200) * np.exp(-t * 14)
    pop = tone(lambda x: 1400 * (350 / 1400) ** (x / 0.05), 0.05, "sine", 30)
    return drive(mix(0.65, (0, fade(body)), (0, fade(blast), 0.7), (0, pop, 0.35)), 1.8)


def sfx_shell_whoosh():
    # incoming-shell whistle ("fweeee") + air rush; plays 3D on the shell
    dur = 1.3
    t = tt(dur)
    f = 1900 * (1000 / 1900) ** (t / dur)
    env = np.minimum(t / 0.08, 1) * np.minimum((dur - t) / 0.3, 1)
    whistle = np.sin(2 * np.pi * np.cumsum(f) / SR) * env * 0.5
    air = bandpass_noise(len(t), 600, 3000) * env * 0.6
    return whistle + air


def sfx_thud():
    return mix(0.4, (0, drum("kick", 1.0)), (0, puff(0.2, 100, 900, 18), 0.8))


def sfx_dome_bonk():
    t = tt(0.45)
    f = 620 * (300 / 620) ** (t / 0.45) * 2 ** (0.5 * np.sin(2 * np.pi * 14 * t) * np.exp(-t * 4) / 12)
    y = osc("sine", f, len(t)) * np.exp(-t * 7)
    click = tone(1800, 0.02, "sine", 200)
    return mix(0.5, (0, fade(y)), (0, click, 0.5))


def sfx_party_horn():
    t = tt(0.6)
    f = 420 * (1 + 0.12 * np.clip(t / 0.15, 0, 1)) * 2 ** (0.2 * np.sin(2 * np.pi * 9 * t) / 12)
    y = lowpass(osc("saw", f, len(t)) + 0.6 * osc("square", f * 1.005, len(t), 0.3), 2600)
    y *= np.minimum(t / 0.03, 1) * np.minimum((0.6 - t) / 0.1, 1)
    return fade(y + 0.15 * bandpass_noise(len(t), 1000, 4000) * np.exp(-t * 10))


def sfx_hit_poof():
    return reverb(mix(0.9, (0, bell("E6", 0.7, 6)), (0.0, bell("B6", 0.6, 7), 0.6), (0.02, puff(0.3, 200, 2500, 10), 0.6),
                      (0.04, flutter(0.5), 0.4)), 0.2)


def sfx_hit_pop():
    pop = tone(lambda x: 1600 * (600 / 1600) ** (x / 0.06), 0.06, "sine", 25)
    return mix(0.5, (0, pop), (0.02, puff(0.1, 2500, 9000, 30), 0.6), (0.03, bell("E5", 0.4, 9), 0.5))


def sfx_targeted():
    b = tone(1760, 0.06, "square", 0, duty=0.5)
    return lowpass(mix(0.22, (0, b), (0.11, b)), 4000)


def sfx_ping():
    p = bell("E6", 0.9, 5)
    return reverb(delay(mix(1.2, (0, p)), 0.22, 0.35, 0.35), 0.3)


def sfx_servo():
    dur = 0.38
    t = tt(dur)
    f = 170 * (1 + 0.25 * t / dur)
    y = lowpass(osc("saw", f, len(t)) + 0.5 * osc("square", f * 2.01, len(t), 0.3), 1300)
    return fade(y * np.minimum(t / 0.05, 1) * np.minimum((dur - t) / 0.1, 1) * (0.85 + 0.15 * np.sin(2 * np.pi * 50 * t)))


def sfx_ability_turret():
    # heavy "ka-CHUNK" load + power hum rising
    t = tt(0.6)
    hum = lowpass(osc("saw", 90 * (1 + t), len(t)), 800) * np.minimum(t / 0.1, 1) * np.minimum((0.6 - t) / 0.1, 1)
    return drive(mix(0.8, (0, drum("tom", 1.0, 160), 0.6), (0, puff(0.05, 1500, 6000, 80), 0.6),
                     (0.12, drum("kick", 1.0)), (0.12, puff(0.08, 800, 5000, 50), 0.6), (0.15, fade(hum), 0.4)), 1.6)


def sfx_ability_jam():
    # EMP / lockdown: electric zap falling into a buzz
    dur = 0.7
    t = tt(dur)
    f = 1800 * (120 / 1800) ** (t / dur)
    y = osc("square", f, len(t), 0.5) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 37 * t)))
    return fade(lowpass(y, 3500) * np.exp(-t * 2.5) + 0.3 * puff(dur, 2000, 8000, 6))


# ---------------------------------------------------------------- render
MUSIC = {
    "Lobby": music_lobby,
    "Match": lambda: music_match(138, 0, False),
    "MatchFinal": lambda: music_match(152, 2, True),
}
SFX = {
    "Hover": sfx_hover, "Equip": sfx_equip, "Ready": sfx_ready, "Hint": sfx_hint, "Tick": sfx_tick, "Go": sfx_go,
    "YouTurret": sfx_youturret, "Draft": sfx_draft, "CardDeal": sfx_card_deal, "CardFlip": sfx_card_flip,
    "CardFlipEpic": sfx_card_flip_epic, "Legendary": sfx_legendary, "CardPick": sfx_card_pick, "Reveal": sfx_reveal,
    "Recap": sfx_recap, "Siren": sfx_siren, "GateDrop": sfx_gate_drop, "Alarm": sfx_alarm, "Sweep": sfx_sweep,
    "Crossed": sfx_crossed, "Crumb": sfx_crumb, "Win": sfx_win, "Lose": sfx_lose,
    "Flap": sfx_flap, "Coo": sfx_coo, "Poof": sfx_poof, "PoofYou": sfx_poof_you, "Dash": sfx_dash,
    "ShieldPop": sfx_shield_pop, "PoopThrow": sfx_poop_throw, "Splat": sfx_splat,
    "Ability": sfx_ability, "AbilityMove": sfx_ability_move, "AbilitySneak": sfx_ability_sneak,
    "AbilityShield": sfx_ability_shield, "AbilityParty": sfx_ability_party,
    "Fire": sfx_fire, "ShellWhoosh": sfx_shell_whoosh, "Thud": sfx_thud, "DomeBonk": sfx_dome_bonk,
    "PartyHorn": sfx_party_horn, "HitPoof": sfx_hit_poof, "HitPop": sfx_hit_pop, "Targeted": sfx_targeted,
    "Ping": sfx_ping, "Servo": sfx_servo, "AbilityTurret": sfx_ability_turret, "AbilityJam": sfx_ability_jam,
}

def trim(x: np.ndarray, floor_db: float = -48.0) -> np.ndarray:
    """Cut the silent reverb tail of a one-shot (keeps 40 ms after the last audible sample)."""
    peak = np.max(np.abs(x)) or 1.0
    loud = np.nonzero(np.abs(x) > peak * 10 ** (floor_db / 20))[0]
    end = min(len(x), (loud[-1] if len(loud) else len(x)) + int(0.04 * SR))
    return fade(x[:end], 30)


if __name__ == "__main__":
    want = set(sys.argv[1:])
    for name, fn in {**MUSIC, **SFX}.items():
        if not want or name in want:
            x = fn()
            export(x if name in MUSIC else trim(x), OUT / f"{name}.ogg")
