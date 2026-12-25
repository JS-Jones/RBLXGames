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
Status as of the last `upload.py --status` check (Reviewing = silent until Roblox approves it; no code change needed).

| Name | File | Asset ID | Status |
|------|------|----------|--------|
| FlapLight | flap_light.ogg | 90645193476568 | Approved |
| FlapHeavy | flap_heavy.ogg | 123669116865293 | Approved |
| Wind | loop_wind.ogg | 118793692095295 | Approved |
| Ribbon | loop_ribbon.ogg | 117577188031271 | Approved |
| RibbonEnter | ribbon_enter.ogg | 93113021852786 | Approved |
| Dash | dash.ogg | 94347866421531 | Approved |
| SellCrate | sell_crate.ogg | 123163661055638 | Approved |
| SellStamp | sell_stamp.ogg | 92204818525694 | Approved |
| TubeClick | tube_click.ogg | 92021267412586 | Approved |
| Paper | paper.ogg | 136575438582397 | Approved |
| Shutters | shutters.ogg | 108641591514073 | Approved |
| Delivered | delivered.ogg | 91863164697399 | Approved |
| Voice_deadpan | voice_deadpan.ogg | 73410794566517 | Approved |
| Voice_boaster | voice_boaster.ogg | 121878903472959 | Approved |
| Voice_worrier | voice_worrier.ogg | 106576610197312 | Approved |
| Voice_excitable | voice_excitable.ogg | 120746834708553 | Approved |
| Voice_grumpy | voice_grumpy.ogg | 103947343658245 | Approved |
| Voice_gossip | voice_gossip.ogg | 119074658898160 | Approved |
| Voice_fussy | voice_fussy.ogg | 75571692159644 | Approved |
| React_Deadpan | react_deadpan.ogg | 84301248182866 | Approved |
| React_Cheer | react_cheer.ogg | 78535434164110 | Approved |
| React_Gasp | react_gasp.ogg | 133020312617124 | Approved |
| React_Stomp | react_stomp.ogg | 130480912353847 | Approved |
| React_Faint | react_faint.ogg | 109147725805669 | Approved |
| React_Laugh | react_laugh.ogg | 122160457591398 | Approved |
| React_HappyCry | react_happycry.ogg | 91098958403098 | Approved |
| React_Sniff | react_sniff.ogg | 88128433641405 | Approved |
| HawkScreech | hawk_screech.ogg | 97636050874591 | Approved |
| HawkDive | hawk_dive.ogg | 132889307462746 | Approved |
| Dodge | dodge.ogg | 110313110624203 | Approved |
| Bonk | bonk.ogg | 117579189823886 | Approved |
| CrateTumble | crate_tumble.ogg | 118953275805896 | Approved |
| Catch | catch.ogg | 86879565287874 | Approved |
| Shatter | shatter.ogg | 132241071972849 | Approved |
| Ting | ting.ogg | 83450196919614 | Approved |
| FlashBell | flash_bell.ogg | 88384481280947 | Approved |
| Bell | big_order_bell.ogg | 79776824435439 | Approved |
| Coins | coins.ogg | 102619846484451 | Approved |
| Upgrade | upgrade.ogg | 97821786658015 | Approved |
| Click | click.ogg | 124670224228074 | Approved |
| Deny | deny.ogg | 75844615369243 | Approved |
| LowSky | music_low_sky.ogg | 74262853097852 | Approved |
| HighSky | music_high_sky.ogg | 74701859455123 | Approved |
| BigOrder | music_big_order.ogg | 110363242592600 | Approved |
| StoryFinale | story_finale.ogg | 84783185189491 | Approved |
| Fanfare | fanfare.ogg | 131516067489701 | Approved |
| AmbCountry | amb_country.ogg | 127863465099665 | Approved |
| AmbHigh | amb_high.ogg | 119241328492634 | Approved |
| AmbTown | amb_town.ogg | 84032223866091 | Reviewing |
| AmbSea | amb_sea.ogg | 105527906592869 | Approved |
| CrateStack | crate_stack.ogg | 77572825560046 | Approved |
| Coo | coo.ogg | 94059472842377 | Reviewing |
| Puffed | puffed.ogg | 81160236474213 | Approved |
| HomeWhoosh | home_whoosh.ogg | 81745556262508 | Approved |
| Splash | splash.ogg | 139365979468942 | Approved |
| Dizzy | dizzy.ogg | 114273473042622 | Approved |
| Yoink | yoink.ogg | 110324772033067 | Reviewing |
| OrderTick | order_tick.ogg | 130418840092223 | Reviewing |
| OrderFizzle | order_fizzle.ogg | 81613481269016 | Approved |
| Town_Crumbsby | music_town_crumbsby.ogg | 70584120735261 | Reviewing |
| Town_Millwhistle | music_town_millwhistle.ogg | 139868437588387 | Reviewing |
| Town_Gullhaven | music_town_gullhaven.ogg | 140167564881648 | Reviewing |
| Town_Saucerton | music_town_saucerton.ogg | 140432503853891 | Reviewing |
| Town_Rindleford | music_town_rindleford.ogg | 121273717285238 | Reviewing |
