#!/usr/bin/env python3
"""Cake Too Far (009): every original sound, voice, room loop and the music (plan: design/audio.md).

Run from the repo root:  python3 games/009-cake-reach/audio/compose.py [name ...]
Writes audio/<file>.ogg and audio/manifest.json (name, file, kind, bus, loudness, seam). With names, renders only those.
Everything is synthesised here (scripts/audio/synth.py + audio/dsp.py, adapted from 006). Levels are baked per bus
(dsp.level) so the client's volumes stay simple (AudioIds.Volume). `--test` renders the offline gibberish test
sentence to audio/test/ (not uploaded).
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from dsp import (SR, Add, additive, bandpass, bell, buf, circular, fade, glide_tone, glock, hp, level, lp,  # noqa: E402
                 noise, partials, put, put_wrap, resonator, rng, shaped_noise, synth, thump, trim, tvec, wood,
                 VOWELS)


def nf(n: str) -> float:
    return synth.note_freq(n)


def env_peak(n: int, a: float, d: float) -> np.ndarray:
    t = tvec(n)
    return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) * d)


def slow_noise(n: int, hz: float, seed: int) -> np.ndarray:
    """Smooth random wander in -1..1 (for pitch jitter and wobble)."""
    r = np.random.default_rng(seed)
    k = max(2, int(n / SR * hz) + 2)
    pts = r.uniform(-1, 1, k)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), pts)


def rev(x: np.ndarray, amt: float = 0.15, size: float = 0.6) -> np.ndarray:
    """Small cottage room: pad the tail, reverb it."""
    return synth.reverb(np.concatenate([x, np.zeros(int(0.6 * SR))]), amt, size)


# ================================================================ the cute set (voice, reactions, effects: cute.py)
import cute  # noqa: E402
from cute import SYLLABLES, syl  # noqa: E402,F401


# ================================================================ the room
def fire_loop(sec: float = 12.0) -> np.ndarray:
    n = int(sec * SR)
    t = tvec(n)
    roar = circular(lambda z: lp(hp(z, 60), 380), rng.standard_normal(n))
    roar /= np.max(np.abs(roar))
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * 2 * t / sec) * np.sin(2 * np.pi * 3 * t / sec + 1)
    out = roar * swell * 0.5
    r = np.random.default_rng(700)
    tm = 0.0
    while tm < sec:
        k = int(r.uniform(0.002, 0.007) * SR)
        c = bandpass(noise(k), r.uniform(1200, 2500), r.uniform(4000, 7500)) * env_peak(k, 0.0003, 600)
        put_wrap(out, c, tm, r.uniform(0.15, 0.6) * (1.6 if r.random() < 0.1 else 1))
        tm += r.exponential(0.11)
    for tm in r.uniform(0, sec, 6):   # a log settling, a soft pop
        put_wrap(out, wood(r.uniform(180, 260), 0.12, 40, 0.6), tm, 0.35)
    hiss = circular(lambda z: bandpass(z, 2500, 7000), rng.standard_normal(n))
    out += hiss / np.max(np.abs(hiss)) * 0.025
    return circular(lambda z: lp(z, 7500), out)


def clock_loop() -> np.ndarray:
    """A slow pendulum clock: tick, tock, once a second. 4 s loop."""
    out = buf(4.0)
    for i in range(4):
        f = 2100 if i % 2 == 0 else 1700
        put_wrap(out, wood(f, 0.12, 90, 0.3) + 0.3 * partials(f * 1.9, 0.12, [1, 1.5], [1, 0.4], [80, 120]), i * 1.0)
        put_wrap(out, wood(f * 0.5, 0.08, 80, 0.1) * 0.25, i * 1.0 + 0.012)
    return circular(lambda z: synth.reverb(z, 0.12, 0.5), out)


def sea_loop(sec: float = 20.0) -> np.ndarray:
    """Distant surf heard through the cottage wall."""
    out = buf(sec)
    period = sec / 4
    r = np.random.default_rng(800)
    for k in range(4):
        L = period * 1.7
        w = shaped_noise(L, lambda t: 260 + 380 * np.sin(np.pi * np.clip(t / L, 0, 1)), 1.3,
                         lambda t: np.sin(np.pi * np.clip(t / L, 0, 1)) ** 2)
        w += 0.25 * shaped_noise(L, 1400, 0.9, lambda t: np.clip(np.sin(np.pi * np.clip(t / L * 1.4 - 0.35, 0, 1)), 0, 1) ** 3)
        put_wrap(out, w, k * period + r.uniform(-0.5, 0.5), r.uniform(0.75, 1.0))
    return circular(lambda z: lp(hp(z, 50), 1600), out)


def gull(k: int) -> np.ndarray:
    out = buf(1.6)
    r = np.random.default_rng(900 + k)
    calls = 3 if k == 0 else 2
    for i in range(calls):
        f0 = r.uniform(1350, 1600)
        c = glide_tone(f0, f0 * 0.72, r.uniform(0.22, 0.32), (1, 0.55, 0.3, 0.12), a=0.01, r=0.08, vib=(18, 0.35))
        put(out, c, i * r.uniform(0.3, 0.38))
    return lp(rev(out, 0.3, 1.0), 3200)


# ================================================================ the list
# name: (file, kind, bus, build). kind: sfx | loop | music.
TARGET = {"win": -11.0, "syll": -14.0, "voice": -14.0, "key": -15.0, "sfx": -16.5, "soft": -20.0,
          "music": -22.0, "lore": -19.0, "amb": -27.0, "far": -31.0, "draught": -36.0}   # the voice sits above effects, below the win fanfare

C = cute
SOUNDS = {
    # fork, table, props
    **{f"HookCatch{k + 1}": (f"hook_catch_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.hook_catch(k))) for k in range(3)},
    "TableDrag": ("table_drag_loop.ogg", "loop", "soft", C.table_drag),
    "TableTip": ("table_tip.ogg", "sfx", "sfx", C.table_tip),
    "TableThud": ("table_thud.ogg", "sfx", "key", C.table_thud),
    **{f"ForkTap{k + 1}": (f"fork_tap_{k + 1}.ogg", "sfx", "soft", (lambda k=k: C.fork_tap(k))) for k in range(3)},
    "ForkPickup": ("fork_pickup.ogg", "sfx", "sfx", C.fork_pickup),
    **{f"ChinaSmash{k + 1}": (f"china_smash_{k + 1}.ogg", "sfx", "key", (lambda k=k: C.china_smash(k))) for k in range(2)},
    **{f"CupSetDown{k + 1}": (f"cup_set_down_{k + 1}.ogg", "sfx", "soft", (lambda k=k: C.cup_set_down(k))) for k in range(2)},
    "CakeFall": ("cake_fall.ogg", "sfx", "sfx", C.cake_fall),
    "CakeSplat": ("cake_splat.ogg", "sfx", "key", C.cake_splat),
    **{f"CakeSquish{k + 1}": (f"cake_squish_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.cake_squish(k))) for k in range(2)},
    "BookThud": ("book_thud.ogg", "sfx", "sfx", C.book_thud),
    **{f"RugSlide{k + 1}": (f"rug_slide_{k + 1}.ogg", "sfx", "soft", (lambda k=k: C.rug_slide(k))) for k in range(2)},
    "Chomp": ("chomp.ogg", "sfx", "key", C.chomp),
    "WinFanfare": ("win_fanfare.ogg", "sfx", "win", C.win_fanfare),
    "ResetWhoosh": ("reset_whoosh.ogg", "sfx", "sfx", C.reset_whoosh),
    # the story
    "PhoneRing": ("phone_ring.ogg", "sfx", "key", C.phone_ring),
    "PhonePickup": ("phone_pickup.ogg", "sfx", "sfx", C.phone_pickup),
    "CatMew": ("cat_mew.ogg", "sfx", "sfx", C.cat_mew),
    "TrainToot": ("train_toot.ogg", "sfx", "sfx", C.train_toot),
    "WindWhoosh": ("wind_whoosh.ogg", "sfx", "soft", C.wind_whoosh),
    "CardFlip": ("card_flip.ogg", "sfx", "sfx", C.card_flip),
    "KeepsakeChime": ("keepsake_chime.ogg", "sfx", "key", C.keepsake_chime),
    # Mortimer's reactions
    **{f"Grunt{k + 1}": (f"mort_grunt_{k + 1}.ogg", "sfx", "voice", (lambda k=k: C.grunt(k))) for k in range(3)},
    **{f"Strain{k + 1}": (f"mort_strain_{k + 1}.ogg", "sfx", "voice", (lambda k=k: C.strain(k))) for k in range(2)},
    "Sigh": ("mort_sigh.ogg", "sfx", "voice", C.sigh),
    "Grumble": ("mort_grumble.ogg", "sfx", "voice", C.grumble),
    "Hmph": ("mort_hmph.ogg", "sfx", "voice", C.hmph),
    "Ooh": ("mort_ooh.ogg", "sfx", "voice", C.ooh),
    # Mortimer's talking set (gibberish syllables + mood pieces)
    **{f"Syl_{s}": (f"mort_syl_{s.lower()}.ogg", "sfx", "syll", (lambda s=s: syl(s))) for s in SYLLABLES},
    "HmQuestion": ("mort_hm_question.ogg", "sfx", "voice", C.hm_question),
    "MumbleTrail": ("mort_mumble_trail.ogg", "sfx", "voice", C.mumble_trail),
    "MmHm": ("mort_mm_hm.ogg", "sfx", "voice", C.mm_hm),
    # pokes
    **{f"BellyBoing{k + 1}": (f"poke_belly_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.belly_boing(k))) for k in range(2)},
    **{f"NoseHonk{k + 1}": (f"poke_nose_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.nose_honk(k))) for k in range(2)},
    **{f"HatSqueak{k + 1}": (f"poke_hat_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.hat_squeak(k))) for k in range(2)},
    **{f"TuskTing{k + 1}": (f"poke_tusk_{k + 1}.ogg", "sfx", "sfx", (lambda k=k: C.tusk_ting(k))) for k in range(2)},
    **{f"FootGiggle{k + 1}": (f"poke_foot_{k + 1}.ogg", "sfx", "voice", (lambda k=k: C.foot_giggle(k))) for k in range(2)},
    **{f"Huff{k + 1}": (f"poke_huff_{k + 1}.ogg", "sfx", "voice", (lambda k=k: C.huff(k))) for k in range(3)},
    "Raspberry": ("poke_raspberry.ogg", "sfx", "voice", C.raspberry),
    # the room
    "Fire": ("room_fire_loop.ogg", "loop", "amb", fire_loop),
    "Clock": ("room_clock_loop.ogg", "loop", "far", clock_loop),
    "Sea": ("room_sea_loop.ogg", "loop", "amb", sea_loop),
    **{f"Gull{k + 1}": (f"room_gull_{k + 1}.ogg", "sfx", "far", (lambda k=k: gull(k))) for k in range(2)},
}

try:  # the music lives in music.py (composed last)
    import music  # noqa: E402
    SOUNDS["Main"] = ("music_main.ogg", "music", "music", music.main_bright)
except ImportError:
    pass

# ================================================================ the lazy day (design/acts.md "New sounds": day.py)
import day as D  # noqa: E402

SOUNDS.update({
    "LineCast": ("day_line_cast.ogg", "sfx", "sfx", D.line_cast),
    "LineReel": ("day_line_reel_loop.ogg", "loop", "soft", D.line_reel),
    "LineSnap": ("day_line_snap.ogg", "sfx", "sfx", D.line_snap),
    "HookSet": ("day_hook_set.ogg", "sfx", "sfx", D.hook_set),
    "CurtainSwish": ("day_curtain_swish.ogg", "sfx", "sfx", D.curtain_swish),
    "CatPatter": ("day_cat_patter_loop.ogg", "loop", "soft", D.cat_patter),
    "CatPounce": ("day_cat_pounce.ogg", "sfx", "sfx", D.cat_pounce),
    "CatPurr": ("day_cat_purr_loop.ogg", "loop", "soft", D.cat_purr),
    "ToyIn": ("day_toy_in.ogg", "sfx", "sfx", D.toy_in),
    "Blower": ("day_blower_loop.ogg", "loop", "soft", D.blower),
    "CastorRoll": ("day_castor_roll_loop.ogg", "loop", "soft", D.castor_roll),
    "CupRattle": ("day_cup_rattle.ogg", "sfx", "soft", D.cup_rattle),
    "Snore": ("day_snore_loop.ogg", "loop", "amb", D.snore),
    "RopeCreak": ("day_rope_creak.ogg", "sfx", "soft", D.rope_creak),
    **{f"HighNote{k + 1}": (f"day_high_note_{k + 1}.ogg", "sfx", "voice", (lambda k=k: D.high_note(k))) for k in range(3)},
    "CorkPop": ("day_cork_pop.ogg", "sfx", "sfx", D.cork_pop),
    "BookTopple": ("day_book_topple.ogg", "sfx", "soft", D.book_topple),
    "SwitchClick": ("day_switch_click.ogg", "sfx", "sfx", D.switch_click),
    "CandlePuff": ("day_candle_puff.ogg", "sfx", "sfx", D.candle_puff),
    "PartyBlower": ("day_party_blower.ogg", "sfx", "sfx", D.party_blower),
    "ClockWind": ("day_clock_wind.ogg", "sfx", "key", D.clock_wind),
    "StandUp": ("day_stand_up.ogg", "sfx", "key", D.stand_up),
    "DoorOpen": ("day_door_open.ogg", "sfx", "sfx", D.door_open),
    # the lore (design/lore.md)
    "OldRing": ("lore_old_ring.ogg", "sfx", "lore", D.old_ring),
    "Crackle": ("lore_crackle.ogg", "sfx", "lore", D.crackle),
    "Foghorn": ("lore_foghorn.ogg", "sfx", "lore", D.foghorn),
    "Marigold": ("lore_marigold.ogg", "sfx", "lore", D.marigold),
    "DraughtHum": ("lore_draught_hum_loop.ogg", "loop", "draught", D.draught_hum),
    # music
    "BirthdayTune": ("music_birthday_tune.ogg", "sting", "music", D.birthday_tune),
    **{f"MusicBox{k}": (f"music_box_{k}.ogg", "music", "music", (lambda k=k: D.music_box(k))) for k in range(1, 6)},
    "Dawn": ("music_dawn.ogg", "sting", "music", D.dawn),
})


def seam_db(y: np.ndarray) -> float:
    """Loop seam jump vs the signal's typical sample step (dB; <= ~6 dB is inaudible)."""
    typ = np.median(np.abs(np.diff(y))) + 1e-12
    return round(20 * np.log10(abs(y[0] - y[-1]) / typ + 1e-12), 1)


def render(name: str, arr: dict | None = None) -> dict:
    file, kind, bus, build = SOUNDS[name]
    x = np.asarray(build(), dtype=float)
    looped = kind in ("music", "loop")
    if not looped:
        x = trim(x, -60)
    y, info = level(x, TARGET[bus], "integrated" if (looped or bus in ("syll", "music")) else "short",
                    max_limit_db=2.0 if looped else 4.0)
    if not looped:
        y = fade(y, 0.001, 0.005)
    if arr is not None:
        arr[name] = y
    peak = float(np.max(np.abs(y)))
    synth.export(y, HERE / file, peak_db=20 * np.log10(peak))
    hf = float(np.sum(np.abs(np.fft.rfft(y)[int(len(y) * 6000 / SR):]) ** 2) / (np.sum(np.abs(np.fft.rfft(y)) ** 2) + 1e-12))
    out = {"name": name, "file": file, "kind": kind, "bus": bus, "seconds": round(len(y) / SR, 3), **info,
           "hf6k_pct": round(100 * hf, 1)}
    if looped:
        out["seam_db"] = seam_db(y)
    return out


# ================================================================ offline talking test (not uploaded)
def talk_plan(text: str, mood: str, seed: int = 7):
    """Python twin of TalkPlan.plan (same recipe, numpy random): [(t, name, speed)] and the end time."""
    from gen_ids import MOODS
    m = MOODS[mood.capitalize()]
    names = list(SYLLABLES)
    r = np.random.default_rng(seed)
    letters = [c for c in text.lower() if c.isalpha()]
    n = len(letters)
    count = min(24, max(2, round(n / 2)))
    breaths = set()
    seen = 0
    for ch in text.rstrip(" .,!?;:"):
        if ch.isalpha():
            seen += 1
        elif ch in ",.;:!?" and seen:
            breaths.add(min(max(round(seen / 2), 1), count - 1))
    if n > 14 and not {count // 2 - 1, count // 2, count // 2 + 1} & breaths:
        breaths.add(count // 2)
    steps, pos, t, out = m["Steps"], (len(m["Steps"]) + 1) // 2, 0.0, []
    for i in range(1, count + 1):
        c = letters[min(2 * i, n) - 1]
        nm = names[(ord(c) * 7 + i) % len(names)]
        if i > 1 and len(steps) > 1:
            mv = int(r.integers(-1, 2))
            if mv == 0 and r.random() < 0.5:
                mv = 1
            if not 1 <= pos + mv <= len(steps):
                mv = -mv
            pos = min(max(pos + mv, 1), len(steps))
        semis = steps[pos - 1] + r.uniform(-m["Spread"] / 2, m["Spread"] / 2) + m["Drift"] * i / count
        if i == count:
            semis -= m["EndFall"]
        speed = m["Speed"] * 2 ** (semis / 12)
        dur = SYLLABLE_LEN[nm] / speed
        out.append((t, nm, speed))
        if i < count:
            slot = m["Beat"] * (1.5 if r.random() < 0.18 else 1)
            t += max(dur + m["Gap"] * r.uniform(0.5, 1.5), slot) + (0.1 if i in breaths else 0)
        else:
            t += dur
    return out, t


SYLLABLE_LEN: dict = {}
TAILS = {"puzzled": "HmQuestion", "smug": "MmHm", "grumpy": "MumbleTrail"}


def speak(text: str, mood: str = "grumpy", seed: int = 7, pitch: float = 1.0, tail: bool = True) -> np.ndarray:
    """Render a subtitle as the game would (PlaybackSpeed = resample: pitch and length together)."""
    clips = {s: level(trim(syl(s), -60), TARGET["syll"], "integrated")[0] for s in SYLLABLES}
    SYLLABLE_LEN.update({s: len(x) / SR for s, x in clips.items()})
    plan, end = talk_plan(text, mood, seed)
    out = np.zeros(int((end + 1.0) * SR))

    def play(x, t, sp):
        y = np.interp(np.arange(0, len(x) - 1, sp), np.arange(len(x)), x)
        put(out, y, t)

    for t, nm, sp in plan:
        play(clips[nm], t, sp * pitch)
    if tail and mood in TAILS:
        name = TAILS[mood]
        x = level(trim(np.asarray(SOUNDS[name][3](), float), -60), TARGET["voice"])[0]
        play(x, end + 0.08, pitch)
    return trim(out, -60)


def preview() -> np.ndarray:
    """About 30 s for the owner: three babbled lines (Mortimer happy, grumpy; Prudence puzzled), then the effects."""
    mix = np.zeros(int(31 * SR))
    t = 0.3
    for text, mood, pitch in [("Oh my, a cake! Just for me?", "happy", 1.0),
                              ("Forty years of waiting. I can wait.", "grumpy", 1.0),
                              ("Who left the fork on the rug?", "puzzled", 1.3)]:
        y = speak(text, mood, pitch=pitch)
        put(mix, y * 10 ** (1.5 / 20), t)
        t += len(y) / SR + 0.6
    fx = ["PhoneRing", "PhonePickup", "HookCatch1", "ForkTap1", "ForkPickup", "TableTip", "TableThud", "CakeSquish1",
          "Ooh", "CakeFall", "CakeSplat", "Grumble", "ChinaSmash1", "Hmph", "CupSetDown1",
          "BellyBoing1", "NoseHonk1", "TuskTing1", "FootGiggle1", "Huff3", "Raspberry", "CatMew",
          "TrainToot", "WindWhoosh", "CardFlip", "KeepsakeChime", "ResetWhoosh", "Chomp", "WinFanfare"]
    vol = __import__("gen_ids").MIX
    for name in fx:
        file, kind, bus, build = SOUNDS[name]
        x = level(trim(np.asarray(build(), float), -60), TARGET[bus])[0]
        g = vol[re.sub(r"\d+$", "", name)][1]
        if t + len(x) / SR > len(mix) / SR:
            mix = np.concatenate([mix, np.zeros(len(x) + SR)])
        put(mix, x * g / 0.75, t)
        t += max(0.4, min(len(x) / SR, 0.8)) + 0.08
    return fade(trim(mix, -60), 0.002, 0.05)


def main(argv: list[str]) -> None:
    if "--test" in argv:
        tdir = HERE / "test"
        tdir.mkdir(exist_ok=True)
        for mood in ("grumpy", "happy", "puzzled", "smug"):
            synth.export(speak("The table panicked.", mood), tdir / f"say_the_table_panicked_{mood}.wav")
        return
    if "--preview" in argv:
        synth.export(preview(), HERE / "preview_cute.ogg", peak_db=-1.5)
        return
    names = argv or list(SOUNDS)
    man_path = HERE / "manifest.json"
    man = json.loads(man_path.read_text()) if man_path.exists() else {}
    for n in names:
        man[n] = render(n)
        r = man[n]
        print(f"  {n:16s} {r['bus']:5s} {r['seconds']:6.2f}s loud {r['got']:6.1f} (target {r['target']}) "
              f"peak {r['peak']:5.1f} lim {r['limited_pct']}% hf {r['hf6k_pct']}% seam {r.get('seam_db', '-')}")
    man_path.write_text(json.dumps({k: man[k] for k in SOUNDS if k in man}, indent=1))


if __name__ == "__main__":
    main(sys.argv[1:])
