#!/usr/bin/env python3
"""Write src/shared/AudioIds.luau from audio/manifest.json + audio/uploads.json (ids 0 until uploaded).

    python3 games/006-coo-and-carry/audio/gen_ids.py
"""

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "src" / "shared" / "AudioIds.luau"

# name: (volume, pitch lo, pitch hi, bus, note). Files are already loudness-matched per bus (compose.py TARGET).
MIX = {
    "LowSky": (0.3, 1, 1, "Music", "below the Cloud Line, outside towns"),
    "HighSky": (0.3, 1, 1, "Music", "above the Cloud Line; same key/tempo/length as LowSky: swap at the same TimePosition"),
    "BigOrder": (0.34, 1, 1.06, "Music", "while a Big Order runs; SetMusic speed 1.06 in its last 30 s"),
    "Town_Crumbsby": (0.3, 1, 1, "Music", "inside the town's Safe Roof, low sky"),
    "Town_Millwhistle": (0.3, 1, 1, "Music", ""),
    "Town_Gullhaven": (0.3, 1, 1, "Music", ""),
    "Town_Saucerton": (0.34, 1, 1, "Music", "mixed 1 dB quieter, hence 0.34"),
    "Town_Rindleford": (0.3, 1, 1, "Music", ""),
    "Wind": (0.6, 0.8, 1.35, "Air", "Looped; volume 0 -> 0.6 and pitch 0.8 -> 1.35 with airspeed (0 -> MaxH x2.5)"),
    "Ribbon": (0.5, 1, 1.1, "Air", "Looped while in a tailwind ribbon; fade 0.3 s"),
    "AmbCountry": (0.45, 1, 1, "Ambience", "Looped; low sky away from towns and sea"),
    "AmbHigh": (0.5, 1, 1, "Ambience", "Looped; above the Cloud Line"),
    "AmbTown": (0.5, 1, 1, "Ambience", "Looped; inside a town's Safe Roof"),
    "AmbSea": (0.5, 1, 1, "Ambience", "Looped; over or near the sea and in Gullhaven (with AmbTown)"),
    "FlapLight": (0.45, 0.95, 1.12, "Sfx", "each flap; random pitch; crossfade to FlapHeavy by fill"),
    "FlapHeavy": (0.5, 0.85, 1.0, "Sfx", "each flap when fill > 0.4; pitch 1.0 -> 0.85 as fill -> 1"),
    "Dash": (0.6, 0.95, 1.05, "Sfx", "your DASH (2D); others' dash 3D at 0.4"),
    "RibbonEnter": (0.6, 0.97, 1.03, "Sfx", "entering a ribbon"),
    "Coo": (0.5, 0.92, 1.08, "Sfx", "perch, intro basket, idle; 3D for others"),
    "Puffed": (0.6, 1, 1, "Sfx", "stamina hits 0 (PUFFED!)"),
    "HomeWhoosh": (0.6, 1, 1, "Sfx", "HOME teleport"),
    "Splash": (0.7, 0.95, 1.05, "Sfx", "SPLOOSH into the sea; crate into the sea at 0.4, 3D"),
    "SellCrate": (0.55, 1, 2, "Sfx", "each unit down the chute: pitch = SellSteps[min(i, #SellSteps)]"),
    "SellStamp": (0.85, 1, 1, "Key", "SOLD +N stamp at the end of a chute run"),
    "CrateStack": (0.55, 0.95, 1.05, "Sfx", "FILL / +1 at a stall"),
    "Coins": (0.55, 0.97, 1.03, "Sfx", "delivery coins land on your bird; coin toasts"),
    "TubeClick": (0.65, 0.97, 1.03, "Sfx", "a letter clicks into the leg tube (TAKE, reply, intro)"),
    "Paper": (0.5, 0.9, 1.1, "Sfx", "letter card opens; speech bubble page turn"),
    "Shutters": (0.55, 1, 1, "Sfx", "shutters open (pitch 1); close at pitch 0.85; 3D at the window"),
    "Delivered": (0.75, 1, 1, "Key", "DELIVERED! stamp"),
    "React_Cheer": (0.65, 0.97, 1.03, "Voice", ""),
    "React_Gasp": (0.65, 0.97, 1.03, "Voice", ""),
    "React_Stomp": (0.65, 0.97, 1.03, "Voice", ""),
    "React_Faint": (0.65, 1, 1, "Voice", ""),
    "React_Laugh": (0.65, 0.97, 1.03, "Voice", ""),
    "React_HappyCry": (0.65, 1, 1, "Voice", ""),
    "React_Deadpan": (0.7, 1, 1, "Voice", "ONE tick at the start of the 1 s hold; no music duck release until the shake"),
    "React_Sniff": (0.65, 1, 1, "Voice", ""),
    "HawkScreech": (0.9, 0.97, 1.03, "Key", "telegraph start (2D for the target; 3D rollMax 400 for others)"),
    "HawkDive": (0.7, 1, 1, "Sfx", "start it 1.0 s before impactAt (builds to the hit)"),
    "Dodge": (0.8, 1, 1, "Key", "DODGE! and DODGED!"),
    "Bonk": (0.8, 0.95, 1.05, "Key", "BONKED! (hawk hit or snatch hit on you)"),
    "CrateTumble": (0.6, 0.9, 1.1, "Sfx", "a crate pops off a tower (3D at the crate)"),
    "Catch": (0.65, 1, 1.1, "Sfx", "CAUGHT!"),
    "Shatter": (0.6, 0.95, 1.05, "Sfx", "teacup crate lands (3D, rollMax 200)"),
    "Ting": (0.9, 1, 1, "Key", "the snatch glint on you (2D, never 3D: players react to it)"),
    "Dizzy": (0.6, 1, 1, "Sfx", "a snatcher goes Dizzy (3D; 2D if it's you)"),
    "Yoink": (0.65, 1, 1, "Sfx", "SNATCH! (your snatch lands)"),
    "FlashBell": (0.7, 1, 1, "Key", "Market Flash starts"),
    "Bell": (0.8, 1, 1, "Key", "Big Order announced"),
    "Fanfare": (0.75, 1, 1, "Key", "Big Order FILLED!"),
    "OrderTick": (0.55, 0.84, 1, "Sfx", "last 10 s of an unfilled Big Order, alternate pitch 1 / 0.84"),
    "OrderFizzle": (0.6, 1, 1, "Sfx", "The party fizzled!"),
    "StoryFinale": (0.85, 1, 1, "Key", "story arc finale delivered (duck music to 0.15 for 5.5 s)"),
    "Upgrade": (0.7, 1, 1, "Sfx", "bought an upgrade"),
    "Click": (0.45, 0.95, 1.05, "UI", "buttons"),
    "Deny": (0.5, 1, 1, "UI", "can't afford, FULL!, MISSED!, SOLD OUT"),
}
VOICE_VOL = (0.75, "Voice", "one clip per bubble page, at the window (3D rollMax 150) or 2D when it's your delivery")
RECIPIENTS = {  # id: (personality, pitch)
    "GrannyPip": ("deadpan", 1.12), "BakerCrumble": ("boaster", 1.0), "PostmasterGus": ("worrier", 0.86),
    "Barnaby": ("excitable", 1.0), "FarmerOats": ("worrier", 0.78), "BakerDough": ("grumpy", 1.0),
    "CaptainFlounder": ("boaster", 0.85), "KeeperWick": ("gossip", 0.84), "Bess": ("gossip", 1.06),
    "MadameBrew": ("fussy", 1.0), "MayorBrie": ("fussy", 0.84), "ShepherdFennel": ("grumpy", 1.14),
}
REACTIONS = ["Cheer", "Gasp", "Stomp", "Faint", "Laugh", "HappyCry", "Deadpan", "Sniff"]
TOWNS = ["Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford"]


def lua_num(v):
    return str(int(v)) if float(v).is_integer() else f"{v:g}"


def main():
    man = json.loads((HERE / "manifest.json").read_text())
    ups_path = HERE / "uploads.json"
    ups = json.loads(ups_path.read_text()) if ups_path.exists() else {}

    def aid(n):
        return int(ups.get(n, {}).get("assetId") or 0)

    L = ["--!strict", "--[[",
         "\tAudioIds (owner: audio-composer). Generated by games/006-coo-and-carry/audio/gen_ids.py from",
         "\taudio/manifest.json + audio/uploads.json; plan, wiring table and upload log in design/audio.md.",
         "\tAll audio is original (audio/compose.py). 0 = not uploaded: lib/Sfx stays silent.",
         "\tSfx.Init(AudioIds) reads Music and Sfx. Loops need Looped Sounds made by the client (Sfx.Play destroys at 15 s).",
         "\tMix[name] = { volume, pitch = { lo, hi }, bus }: files are loudness-matched per bus, so these volumes",
         "\tare the whole mix. Duck: what lowers what while it plays.",
         "]]", "", "return {"]
    for table, kinds in (("Music", ("music",)), ("Sfx", ("sfx",)), ("Loops", ("loop",))):
        L.append(f"\t{table} = {{")
        for n, r in man.items():
            if r["kind"] in kinds:
                L.append(f"\t\t{n} = {aid(n)}, -- {r['seconds']:g} s")
        L.append("\t},")
    L.append("\t-- Music by place: a town's own version of the theme inside its Safe Roof (low sky only).")
    L.append("\tTownMusic = {")
    for t in TOWNS:
        L.append(f'\t\t{t} = "Town_{t}",')
    L.append("\t},")
    L.append("\t-- Recipient gibberish: AudioIds.Sfx[Voices[id].sfx] at Voices[id].pitch (x random 0.97..1.03).")
    L.append("\tVoices = {")
    for rid, (p, pitch) in RECIPIENTS.items():
        L.append(f'\t\t{rid} = {{ sfx = "Voice_{p}", pitch = {lua_num(pitch)} }},')
    L.append("\t},")
    L.append("\t-- Theme.Reactions key -> stinger, played as the reaction starts (style.md: the punchline).")
    L.append("\tReactions = {")
    for r in REACTIONS:
        L.append(f'\t\t{r} = "React_{r}",')
    L.append("\t},")
    L.append("\t-- SellCrate pitch per unit (F major scale, the music's key): unit i uses SellSteps[min(i, #SellSteps)].")
    steps = [0, 2, 4, 5, 7, 9, 11, 12]
    L.append("\tSellSteps = { " + ", ".join(f"{2 ** (s / 12):.3f}" for s in steps) + " },")
    L.append("\tDuck = {")
    L.append("\t\tVoice = { music = 0.55, seconds = 1.6 }, -- while a recipient talks")
    L.append("\t\tKey = { music = 0.5, ambience = 0.5, seconds = 1.0 }, -- HawkScreech, Ting")
    L.append("\t\tStoryFinale = { music = 0.15, seconds = 5.5 },")
    L.append("\t\tFanfare = { music = 0.3, seconds = 2.4 },")
    L.append("\t},")
    L.append("\tMix = {")
    for n in man:
        if n.startswith("Voice_"):
            v, bus, note = VOICE_VOL
            lo, hi = 0.97, 1.03
        else:
            v, lo, hi, bus, note = MIX[n]
        c = f" -- {note}" if note else ""
        L.append(f'\t\t{n} = {{ volume = {lua_num(v)}, pitch = {{ {lua_num(lo)}, {lua_num(hi)} }}, bus = "{bus}" }},{c}')
    L.append("\t},")
    L.append("}")
    OUT.write_text("\n".join(L) + "\n")
    print(f"wrote {OUT} ({sum(1 for n in man if aid(n))}/{len(man)} uploaded)")


if __name__ == "__main__":
    main()
