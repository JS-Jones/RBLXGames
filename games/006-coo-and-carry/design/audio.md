# Audio plan: Coo & Carry

Owner: audio-composer. All original synthesis (`audio/compose.py` + `audio/music.py` + `audio/dsp.py`, built on
`scripts/audio/synth.py`). IDs and mix data are generated into `src/shared/AudioIds.luau` by `audio/gen_ids.py`.
Re-render with `python3 games/006-coo-and-carry/audio/compose.py [Name ...]`, upload new or changed files with
`audio/upload.py`, refresh moderation with `audio/upload.py --status`, then run `gen_ids.py`.
**Reuse:** none by ID. The 001/002/005 sets are arcade and mining sounds in other keys. The wood, coin, bell and voice
building blocks here are new and reusable (`audio/dsp.py`).

## Music (one tune, F major, 120 BPM, 2 s bars, so every version crossfades)
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| LowSky | warm, bouncy countryside, light swing | 120 | F major | 48 (A8 B8 A2 8) | folded tail, seam checked | clarinet hook, oom-pah tuba, plucked off-beat chords, brushes, shaker, pad in B, glock counter-line in A2 |
| HighSky | soaring version of the same tune | 120 | F major | 48 | same bar grid as LowSky | legato flute + airy octave, big pad, sparkling 16th glock arpeggio, half-note bass, soft kick, tom swells |
| Town_Crumbsby | bakery and clock tower | 120 | F | 48 | yes | LowSky + accordion stabs, clock tick-tock in B, a bell at A2 |
| Town_Millwhistle | windmill, Barnaby's whistle | 120 | F | 48 | yes | tin-whistle lead, windmill sail swish every 2 bars |
| Town_Gullhaven | sea shanty | 120 | F | 48 | yes | accordion lead, more swing, ship's bell, rope creak |
| Town_Saucerton | dainty tea party | 120 | F | 48 | yes | harpsichord lead, teaspoon tinks |
| Town_Rindleford | alpine cheese town | 120 | F | 48 | yes | alpine horn lead, cowbells |
| BigOrder | tense and funny race | 120 | F minor (the hook bent to minor) | 32 (A8 B8) | yes | pizzicato hook, tick-tock woodblocks on every 8th, staccato tuba, reed B section, snare and tom fills; speed 1.06 in the last 30 s |
| StoryFinale (one-shot) | the hook as a brass fanfare + town cheer | 132 | F | 5.3 | no | brass, timpani roll, crash, glock, crowd |

## Sound effects (most important first; bus = baked loudness)
| Name | Trigger | Feel | Length (s) |
|------|---------|------|------------|
| FlapLight / FlapHeavy | every flap; Heavy when fill > 0.4 | feathery "fwup" / lower "whump" with the crate tower creaking | 0.2 / 0.3 |
| Wind (loop) | always in flight | airy band noise; volume and pitch follow speed | 8 loop |
| Ribbon (loop) + RibbonEnter | inside a tailwind ribbon / on entry | bright rush with an F6 shimmer / rising whoosh + glock run | 6 loop / 0.9 |
| Dash | DASH | sharp rising whoosh | 0.4 |
| SellCrate | each unit down the chute | crate knock + F6 coin tink; climbs the F major scale (SellSteps) | 0.3 |
| SellStamp | end of a sale | rubber STAMP + ka-CHING + coin shower + F major sparkle (the best sound) | 1.2 |
| TubeClick, Paper, Shutters, Delivered | letter into tube; card/bubble; window opens; DELIVERED! | brass slide-and-click; crinkles; creak + two bumps; stamp + ding | 0.3 to 0.9 |
| Voice_<personality> x7 | each bubble page | gibberish formant speech: deadpan flat and slow, boaster chesty arches, worrier trembling questions, excitable fast and rising, grumpy growl falling, gossip sing-song + giggle, fussy nasal staccato + "tsk tsk" | 1.3 to 2.0 |
| React_<key> x8 | reaction starts | Cheer horn + yay; Gasp inhale + stab; Stomp 3 stomps + grumble; Faint slide whistle + thud; Laugh bouncing pizz; HappyCry sobbing violin; **Deadpan one lonely clock tick**; Sniff two sniffs + "hm?" | 0.4 to 1.5 |
| HawkScreech, HawkDive | telegraph start; 1.0 s before impact | cartoon "kee-arr", fundamental 2-3 kHz (phone-safe); whistling dive that builds | 1.4 / 1.05 |
| Dodge, Bonk, CrateTumble, Catch, Shatter | dodge; hit; crate pops; caught; teacups land | whoosh + sparkle; wooden bonk + spring; clattering knocks; thwup + 2-note chime; glass pings | 0.5 to 0.9 |
| Ting | snatch glint on you | sharp bell-metal ting at 2-6 kHz (phone-safe) | 0.7 |
| Dizzy, Yoink | snatcher Dizzy; your snatch lands | circling chirps; slide-up + pop | 1.2 / 0.5 |
| FlashBell, Bell, Fanfare, OrderTick, OrderFizzle | Flash; Big Order start; FILLED!; last 10 s; fizzled | 3 town-bell strikes; low bell + horn call; brass + cheer; woodblock; sad trombone | 0.1 to 2.8 |
| Coins, CrateStack, Upgrade, Coo, Puffed, HomeWhoosh, Splash, Click, Deny | coins land; FILL; upgrade; perch; PUFFED!; HOME; sea; buttons; refusals | | 0.06 to 1.5 |
| AmbCountry / AmbHigh / AmbTown / AmbSea (loops) | low sky; high sky; inside a Safe Roof; sea | breeze + songbirds + a far pigeon; gusty high wind; far murmur, knocks, chimes; waves, gulls, buoy bell | 30 / 20 / 24 / 24 |

## Mix notes
- **Baked loudness (short-term max, dBFS):** key cues -11 (screech, ting, dodge, bonk, stamps, bells), voices -13,
  reactions -14.5, sfx -15, soft repeats -19 (flaps, sell ticks, click, paper, deadpan tick). Loops by integrated
  loudness: music -19.5, wind -24, ambience -28. All decoded peaks are at or below -0.6 dBFS (one-shot ceiling -2 dBFS before encoding).
- **Client volumes** are in `AudioIds.Mix` (music 0.3, ambience 0.45 to 0.5, key 0.8 to 0.9, the rest 0.45 to 0.7).
- **Ducking (`AudioIds.Duck`):** a talking recipient puts music at x0.55. HawkScreech and Ting put music and ambience
  at x0.5 for 1 s, so the warning is never masked. StoryFinale puts music at x0.15 for 5.5 s, Fanfare at x0.3.
- **Long-session comfort:** mellow leads (clarinet and flute, no raw squares); the shaker is kept low; random pitch
  ranges on repeated sounds; flaps and sell ticks sit 4 dB under the other sfx.
- **Phone speakers** (a 700 Hz to 8 kHz model): HawkScreech, Ting and Dodge lose 0.1 dB; voices 3 to 7 dB; Bonk 5 dB; Stomp 10 dB (its clomp survives, the boom doesn't).

## Wiring table (for the ui-engineer; the client owns playback)
Call `Sfx.Init(require(Shared.AudioIds))` once in the client bootstrap; nothing calls it yet, so the existing
`sfx("HawkScreech")` etc. calls are silent. Names already used in the client match: HawkScreech, Ting, Dodge, Bonk,
Bell, Fanfare.
| Moment (module) | Play |
|---|---|
| Music state (new small Audio module) | priority: BigOrder (order running) > Town_<T> (`TownMusic[T]`, inside the Safe Roof, low sky) > HighSky / LowSky (`Ctx.on("sky")`). For LowSky <-> HighSky <-> Town, copy the old track's TimePosition into the new one (all 48 s, same grid), fade 1.5 s |
| Ambience | Looped: AmbHigh above the Cloud Line, else AmbTown in a Safe Roof (+AmbSea in Gullhaven), AmbSea over the sea, else AmbCountry. 2 s crossfades |
| Flight (Control Pilot / AirFx) | FlapLight or FlapHeavy per flap (by fill), Dash on `Pilot.dashed`, Wind loop by speed, Ribbon loop + RibbonEnter on `inRibbon`, Puffed at 0 stamina, Splash on a sea dunk |
| Trade (MarketView, UI/Trade) | CrateStack on FILL; SellCrate per unit with `SellSteps`; SellStamp with the "SOLD +N" stamp |
| Mail (DeliveryView, UI/Mail) | TubeClick on take/reply/intro; Shutters open (then close at pitch 0.85); `Voices[to]` per bubble page; `Reactions[react]` on the punchline; Coins when the coins land; Delivered with the stamp; StoryFinale on an arc finale; Paper when the letter card opens |
| Danger (TelegraphView, LooseView, SnatchView) | HawkScreech (exists) + HawkDive at impactAt - 1.0; Dodge / Bonk (exist); CrateTumble on a pop (3D); Catch; Shatter for teacups (3D); Splash for a crate into the sea; Ting (exists, 2D); Dizzy; Yoink on SNATCH!; Deny on MISSED! |
| Events (UI/Order, Flash banner) | Bell (exists); Fanfare (exists); FlashBell on Flash start; OrderTick each second of the last 10 (pitch 1 / 0.84); OrderFizzle; BigOrder music |
| UI | Click on buttons, Deny on refusals, Upgrade on purchase, Coo on perch and in the intro basket, HomeWhoosh on HOME |

## Upload log
Group-owned, uploaded 2026-12-25 with `audio/upload.py` (`scripts/upload_asset.py`). The full per-file list with sha1 is in `audio/uploads.json`.
