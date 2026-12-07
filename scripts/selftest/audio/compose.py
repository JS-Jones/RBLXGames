"""Self-test: renders a short original jingle and a coin sound to prove the synth works.
Run from the repo root: python3 scripts/selftest/audio/compose.py"""
import sys
from pathlib import Path

sys.path.insert(0, "scripts/audio")
from synth import Instrument, Song, export, sfx_coin  # noqa: E402

out = Path(__file__).parent
lead = Instrument("square", duty=0.25, a=0.005, d=0.12, s=0.5, r=0.08, vibrato=(5.5, 0.12), gain=0.35)
bass = Instrument("triangle", a=0.002, d=0.2, s=0.7, r=0.05, gain=0.5)
pad = Instrument("saw", a=0.2, d=0.4, s=0.6, r=0.5, detune=8, lowpass=1600, gain=0.15)

song = Song(bpm=128)
song.add(lead, "C5 _ E5 _ G5 _ A5 _ G5 _ E5 _ D5 _ _ _  C5 _ E5 _ G5 _ C6 _ B5 _ G5 _ A5 _ _ _", bar=0)
song.add(bass, "C3 _ _ _ . . C3 _ A2 _ _ _ . . A2 _  F2 _ _ _ . . F2 _ G2 _ _ _ . . G2 _", bar=0)
song.add(pad, "C4+E4+G4 _ _ _ _ _ _ _ A3+C4+E4 _ _ _ _ _ _ _  F3+A3+C4 _ _ _ _ _ _ _ G3+B3+D4 _ _ _ _ _ _ _", bar=0)
song.drums("kick", "x . . . x . . . x . . . x . . .", bar=0, repeat=2)
song.drums("snare", ". . . . x . . . . . . . x . . X", bar=0, repeat=2)
song.drums("hat", "x x x x x x x x x x x x x x x x", bar=0, repeat=2, gain=0.2)
export(song.render(bars=2, reverb=0.2, loop=True), out / "selftest_jingle.ogg")
export(sfx_coin(), out / "selftest_coin.ogg")
