#!/usr/bin/env python3
"""Write src/shared/AudioIds.luau from audio/manifest.json + audio/uploads.json (ids 0 until uploaded = silent).

    python3 games/009-cake-reach/audio/gen_ids.py
Variants (HookCatch1..3) become arrays: pick one at random each time. Volumes are suggestions for Sound.Volume;
the files are already loudness-matched per bus (compose.py TARGET), so most volumes are equal.
"""

import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "src" / "shared" / "AudioIds.luau"

# group name: (section, volume, pitch lo, pitch hi, when)
MIX = {
    "HookCatch": ("Sfx", 0.65, 0.96, 1.04, "the tines catch the rail or the lip (wooden tok)"),
    "TableDrag": ("Sfx", 0.5, 0.8, 1.25, "LOOP while the table slides: volume 0..0.5 and pitch 0.8..1.25 with speed"),
    "TableTip": ("Sfx", 0.65, 0.95, 1.05, "the table tilts past ~12 degrees (once per tip)"),
    "TableThud": ("Sfx", 0.7, 0.92, 1.05, "the table lands on its side or back on its legs hard (padded bonk)"),
    "ForkTap": ("Sfx", 0.5, 0.94, 1.06, "tines touch wood without catching (plink)"),
    "ForkPickup": ("Sfx", 0.6, 1, 1, "Mortimer picks up the fork (kalimba up)"),
    "ChinaSmash": ("Sfx", 0.7, 0.95, 1.05, "a plate, cup or the cake stand breaks (glassy tinkles)"),
    "CupSetDown": ("Sfx", 0.5, 0.95, 1.08, "a cup or saucer lands gently / is placed"),
    "CakeFall": ("Sfx", 0.6, 0.95, 1.05, "NEW: the cake leaves the table / starts to fall (slide whistle down)"),
    "CakeSplat": ("Sfx", 0.7, 0.95, 1.05, "the cake touches the floor or rug (soft plop, the fail)"),
    "CakeSquish": ("Sfx", 0.6, 0.95, 1.05, "the tines spear the cake"),
    "BookThud": ("Sfx", 0.6, 0.92, 1.05, "a book falls or lands"),
    "RugSlide": ("Sfx", 0.5, 0.9, 1.1, "the rug is tugged (rate-limit ~0.4 s)"),
    "Chomp": ("Sfx", 0.7, 1, 1, "the cake reaches his mouth (WIN, first)"),
    "WinFanfare": ("Sfx", 0.8, 1, 1, "0.6 s after Chomp; duck the music to 0.2 for 3.5 s"),
    "ResetWhoosh": ("Sfx", 0.55, 1, 1, "level reset (R, or 2 s after a fail)"),
    "PhoneRing": ("Sfx", 0.65, 1, 1, "NEW: the telephone rings (repeat every 1.4 s until answered)"),
    "PhonePickup": ("Sfx", 0.6, 1, 1, "NEW: the receiver is lifted"),
    "CatMew": ("Sfx", 0.6, 0.95, 1.08, "NEW: the cat wakes / is nudged"),
    "TrainToot": ("Sfx", 0.6, 1, 1, "NEW: the toy train toots"),
    "WindWhoosh": ("Sfx", 0.5, 0.9, 1.1, "NEW: a gust (door or window opens)"),
    "CardFlip": ("Sfx", 0.6, 0.96, 1.04, "NEW: a story card turns over / a page of the story"),
    "KeepsakeChime": ("Sfx", 0.65, 1, 1, "NEW: a keepsake is found or unlocked"),
    "Grunt": ("Voice", 0.75, 0.96, 1.06, "a hard pull or a catch (max one per 0.6 s): squeaky 'hnn!'"),
    "Strain": ("Voice", 0.7, 0.98, 1.03, "full stretch held for 0.5 s"),
    "Sigh": ("Voice", 0.75, 1, 1, "idle 8 s, or after a reset"),
    "Grumble": ("Voice", 0.75, 1, 1, "the cake is lost (after CakeSplat): a tiny sulk"),
    "Hmph": ("Voice", 0.75, 0.97, 1.03, "china smashed; a near miss"),
    "Ooh": ("Voice", 0.75, 1, 1, "the cake comes within reach / lifted off the table"),
    "HmQuestion": ("Voice", 0.75, 1, 1, "puzzled lines; a poke he doesn't get"),
    "MumbleTrail": ("Voice", 0.75, 1, 1, "end of a grumpy line"),
    "MmHm": ("Voice", 0.75, 1, 1, "smug lines; a sneaky-solution stamp"),
    "Syl": ("Voice", 0.8, 1, 1, "talking babble: see design/audio.md (TalkPlan sets the pitch)"),
    "BellyBoing": ("Poke", 0.65, 0.95, 1.08, "poke the belly (boing + hup)"),
    "NoseHonk": ("Poke", 0.65, 0.95, 1.05, "poke the nose (squeaky toy)"),
    "HatSqueak": ("Poke", 0.55, 0.92, 1.1, "poke the hat"),
    "TuskTing": ("Poke", 0.55, 0.97, 1.03, "poke a tusk"),
    "FootGiggle": ("Poke", 0.75, 1, 1.06, "poke the feet"),
    "Huff": ("Poke", 0.75, 1, 1, "poke streak: Huff1, Huff2, Huff3 in order"),
    "Raspberry": ("Poke", 0.75, 1, 1, "after Huff3, the next poke (then the streak resets)"),
    "Fire": ("Room", 0.5, 1, 1, "LOOP always (2D, or 3D at the fireplace with RollOff 60)"),
    "Clock": ("Room", 0.45, 1, 1, "LOOP always"),
    "Sea": ("Room", 0.45, 1, 1, "LOOP always"),
    "Gull": ("Room", 0.5, 0.9, 1.1, "one at random every 25-45 s"),
    "Main": ("Music", 0.35, 1, 1, "LOOP in play; 0.2 under WinFanfare"),
    # the lazy day (design/acts.md "New sounds")
    "LineCast": ("Sfx", 0.55, 0.95, 1.05, "Line: the cast is let go (rod swish, a little zing, the reel ticking out)"),
    "LineReel": ("Sfx", 0.45, 0.85, 1.2, "LOOP while reeling in: volume 0..0.45 and pitch 0.85..1.2 with reel speed"),
    "LineSnap": ("Sfx", 0.6, 0.95, 1.05, "Line: reeled while straining too long, the line gives (soft pyoing)"),
    "HookSet": ("Sfx", 0.6, 0.97, 1.05, "Line: the hook takes the cord, ring or basket"),
    "CurtainSwish": ("Sfx", 0.55, 0.92, 1.08, "a curtain opens (scene 3, once per drape)"),
    "CatPatter": ("Sfx", 0.45, 0.9, 1.15, "LOOP while Biscuit runs (3D on the cat; pitch up a little with speed)"),
    "CatPounce": ("Sfx", 0.6, 0.95, 1.08, "Biscuit leaps or pounces on the dot"),
    "CatPurr": ("Sfx", 0.45, 0.95, 1.05, "LOOP while Biscuit naps or sits content (3D on the cat)"),
    "ToyIn": ("Sfx", 0.6, 0.95, 1.08, "a toy lands in the toy box"),
    "Blower": ("Sfx", 0.45, 0.9, 1.15, "LOOP while blowing: volume 0..0.45 with the puff, pitch with its strength"),
    "CastorRoll": ("Sfx", 0.45, 0.8, 1.25, "LOOP while the chair rolls on castors: volume and pitch with speed"),
    "CupRattle": ("Sfx", 0.55, 0.92, 1.08, "cups on the tray slide or land (max once per 0.3 s)"),
    "Snore": ("Sfx", 0.5, 0.95, 1.05, "LOOP (3D on Yuzu, RollOff ~30) while she sleeps; stop when she wakes"),
    "RopeCreak": ("Sfx", 0.5, 0.9, 1.1, "the rope or pulley takes weight or swings hard (max once per 0.8 s)"),
    "HighNote": ("Sfx", 0.6, 1, 1, "Dolores's high notes in order: HighNote[1], [2], [3] (not random)"),
    "CorkPop": ("Sfx", 0.65, 0.95, 1.08, "a cork is fired"),
    "BookTopple": ("Sfx", 0.55, 0.9, 1.2, "each book in the row tips over; raise the pitch 0.05 per book along the row"),
    "SwitchClick": ("Sfx", 0.6, 0.95, 1.05, "a light switch flips"),
    "CandlePuff": ("Sfx", 0.6, 0.92, 1.08, "a candle blows out"),
    "PartyBlower": ("Sfx", 0.6, 0.95, 1.1, "a party blower (scene 15, the friends cheer)"),
    "ClockWind": ("Sfx", 0.65, 1, 1, "the clock hands spin back to 8:00 (end of the day, 2.5 s)"),
    "StandUp": ("Sfx", 0.7, 1, 1, "secret ending: Mortimer stands up (hold Up; 3 s creak and a happy sigh)"),
    "DoorOpen": ("Sfx", 0.65, 1, 1, "the front door opens (with Room.Sea louder and WindWhoosh)"),
    "OldRing": ("Lore", 0.55, 1, 1, "the FIRST ring of each day only (the lighthouse line), instead of PhoneRing; repeat every 2.4 s"),
    "Crackle": ("Lore", 0.5, 1, 1, "that first call is answered: '(a crackle, like wind)'; also under Marigold's line"),
    "Foghorn": ("Lore", 0.45, 1, 1, "far off, rarely: one at random every 90-150 s from scene 3 on; layered under Dolores's HighNote3 (0.3)"),
    "Marigold": ("Lore", 0.6, 1, 1, "secret ending: her line through the Crackle, 'You can get up now' (reversed it hums the main tune)"),
    "DraughtHum": ("Lore", 0.3, 1, 1, "LOOP near the window; volume 0.05 + 0.02 per scene (barely there), off after 'Got Up'"),
    "BirthdayTune": ("Music", 0.45, 1, 1, "scene 15: the friends hum for his birthday (12 s, once); duck Main to 0.15"),
    "MusicBox": ("Music", 0.4, 1, 1, "LOOP on the menu: MusicBox[chapter] (1 = whole tune, each later one loses a note); same 16 s timing, swap at TimePosition"),
    "Dawn": ("Music", 0.45, 1, 1, "secret ending, once, from the moment he stands (40 s); stop Main and the room's DraughtHum"),
}


# talking moods (TalkPlan.luau): Speed, Spread (random wobble, semitones), Gap (min pause), EndFall (last syllable,
# negative = rises), Beat (the even pulse, s), Steps (the major-pentatonic notes the babble walks), Drift (over a line)
MOODS = {
    "Grumpy": dict(Speed=1.0, Spread=0.4, Gap=0.035, EndFall=1.5, Beat=0.165, Steps=[-3, 0, 2], Drift=-1),
    "Happy": dict(Speed=1.06, Spread=0.4, Gap=0.02, EndFall=-2, Beat=0.135, Steps=[-3, 0, 2, 4], Drift=0),
    "Puzzled": dict(Speed=1.0, Spread=0.4, Gap=0.03, EndFall=-5, Beat=0.15, Steps=[-3, 0, 2, 4], Drift=0),
    "Smug": dict(Speed=0.96, Spread=0.3, Gap=0.04, EndFall=1, Beat=0.17, Steps=[0, 2, 4], Drift=-1),
}


def lua(d):
    return ", ".join(f"{k} = {{ {', '.join(str(x) for x in v)} }}" if isinstance(v, list) else f"{k} = {v}"
                     for k, v in d.items())


def main():
    man = json.loads((HERE / "manifest.json").read_text())
    ups_path = HERE / "uploads.json"
    ups = json.loads(ups_path.read_text()) if ups_path.exists() else {}

    def aid(n):
        u = ups.get(n, {})
        return int(u.get("assetId") or 0) if u.get("moderation") == "Approved" else 0   # silent until approved

    groups: dict[str, list[str]] = {}
    for n in man:
        g = "Syl" if n.startswith("Syl_") else re.sub(r"\d+$", "", n)
        groups.setdefault(g, []).append(n)

    L = ["-- Generated by audio/gen_ids.py from audio/manifest.json + uploads.json. Do not edit by hand.",
         "-- 0 = not uploaded or not approved yet: play nothing. Arrays = variants: pick one at random (HighNote and MusicBox: by index, in order).",
         "-- Volume = suggested Sound.Volume, Pitch = {lo, hi} random PlaybackSpeed range. When = design/audio.md.",
         "return {"]

    def section(sec, indent="\t"):
        out = []
        for g, (s, *_r) in MIX.items():
            if s != sec or g == "Syl":
                continue
            if g not in groups:
                out.append(f"{indent}{g} = 0, -- not composed yet")
                continue
            names = groups[g]
            if len(names) == 1 and not re.search(r"\d$", names[0]):
                out.append(f"{indent}{g} = {aid(names[0])},")
            else:
                out.append(f"{indent}{g} = {{ {', '.join(str(aid(n)) for n in names)} }},")
        return out

    L += ["\tMusic = {"] + section("Music", "\t\t") + ["\t},"]
    L += ["\tSfx = {"] + section("Sfx", "\t\t") + ["\t},"]
    syl = groups.get("Syl", [])
    L += ["\tVoice = {", "\t\tMortimer = {"] + section("Voice", "\t\t\t")
    L += ["\t\t\t-- talking: one syllable per ~2 letters (design/audio.md, 'Talking')",
          "\t\t\tSyllableNames = { " + ", ".join(f'"{n[4:]}"' for n in syl) + " },",
          "\t\t\tSyllables = { " + ", ".join(str(aid(n)) for n in syl) + " },",
          "\t\t\tTalk = {",
          "\t\t\t\tBase = 1.0, -- PlaybackSpeed centre (his own voice; other characters: their own set)",
          "\t\t\t\tMoods = {",
          *[f"\t\t\t\t\t{m} = {{ {lua(v)} }}," for m, v in MOODS.items()],
          "\t\t\t\t},",
          "\t\t\t},",
          "\t\t},", "\t},"]
    L += ["\tPoke = {"] + section("Poke", "\t\t") + ["\t},"]
    L += ["\tRoom = {"] + section("Room", "\t\t") + ["\t},"]
    L += ["\tLore = {"] + section("Lore", "\t\t") + ["\t},"]
    L += ["\tVolume = {"] + [f"\t\t{g} = {v[1]}," for g, v in MIX.items()] + ["\t},"]
    L += ["\tPitch = {"] + [f"\t\t{g} = {{ {v[2]}, {v[3]} }}," for g, v in MIX.items()] + ["\t},"]
    L += ["}", ""]
    OUT.write_text("\n".join(L))
    print(f"wrote {OUT} ({sum(1 for n in man if aid(n))}/{len(man)} ids)")


if __name__ == "__main__":
    main()
