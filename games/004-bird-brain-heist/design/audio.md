# Audio plan: Don't Shoot the Pigeons!

Built from the v26 build (client sound calls in `src/client/UI/*`, `View/*`), `design/sheet.md` and `design/style.md`
(sunny, cheeky, toy-army; comedy, no gore). Everything is original synth audio from `audio/compose.py`
(`python3 games/004-bird-brain-heist/audio/compose.py [Name ...]`). Format: `src/shared/AudioIds.luau` =
`{ Music = {...}, Sfx = {...} }` (what `lib/Sfx` reads). Reused (Approved, group-owned): Click, Buy, Error (= 002 Deny),
Whoosh (001, close call). Kit-name aliases: Coin/Score = Crumb, Results = Recap, Claim = Buy, Found = CardFlipEpic.

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Lobby | sunny toy-army march, cheeky | 116 | F major | 33.1 | yes (A 8 bars hook / B 8 bars call-and-answer + walk-up) | square fife lead, triangle glock answers, triangle+saw tuba oom-pah, square stabs, march snare, crash at B |
| Match | cartoon chase, rounds 1-7 | 138 | D minor (A7 turnaround) | 41.7 | yes (A / B in F major / A' octave-doubled) | square lead hook, saw octave-bounce bass + sub, detuned saw pad (B, A'), clap backbeat, tom fills |
| MatchFinal | same chase, hotter: rounds 8-10 | 152 | E minor | 37.9 | yes (same form) | thinner 12.5 % lead, 16th hats, busier kick |

**Intensity by round (REQUEST ui-engineer, `UI/init.luau` music()):** Lobby when KitPhase != Playing; Match rounds
1-7 with `Sfx.SetMusic({speed = 1 + 0.01 * (round - 1)})`; MatchFinal from round 8. Crossing tension: at SweepAt - 10 s
(the Alarm) `SetMusic({speed = +0.05, fade = 1})`, back to the round speed at Recap. Duck to volume 0.2 during Draft /
Reveal / Recap stings, 0.35 in Crossing. Results: stop music (`StopMusic(0.5)`), play Win / Lose.

## Sound effects
| Name | Trigger | Feel | Length (s) |
|------|---------|------|------------|
| Click / Hover | UI buttons / card hover | reused tick / tiny soft tick | 0.03 |
| Error | can't afford / not usable | reused 002 Deny | - |
| Buy / Equip | shop buy / equip | reused 002 Buy / clack-ching | 0.47 |
| Ready | lobby READY and turret reload ready | bright double chirp | 0.27 |
| Hint | onboarding line | soft two-bell chime | 0.78 |
| YouTurret | you are the turret this round | brass "da-da-DAA" + roll | 1.53 |
| Draft (new) | Draft phase opens | card shuffle + 3-note riff | 1.25 |
| CardDeal / CardFlip / CardFlipEpic / Legendary | cards deal / flip C,R / flip E / flip L | paper flicks, shimmer, harp + choir + crash | 0.26-2.0 |
| CardPick | card chosen | thunk + ding | 0.5 |
| Reveal | Reveal phase | comedy "dun dun DUNN" brass + toms | 1.84 |
| Siren / Tick / Go | Countdown start / each second / gate drop | cartoon air-raid wind-up / woodblock / trilled whistle | 2.74 / 0.09 / 0.55 |
| GateDrop | gate opens | metal clank + whoosh | 0.69 |
| Alarm | sweep warning (10 s left) | "AH-OO-GAH" klaxon x2 | 1.01 |
| Sweep | stragglers swept | broom whoosh, puffs, slide whistle down | 1.44 |
| Whoosh | close call | reused 001 whoosh | - |
| Crossed | you reach the Goal nest | G-major arpeggio + sparkles | 1.06 |
| Crumb | crumbs float (code pitches up with amount) | soft two-note coin | 0.35 |
| Recap | Recap phase | light tally arpeggio | 0.82 |
| Win / Lose | results | march fanfare / comedy trombone "wah-wah-wah-waaah" | 3.0 / 2.94 |
| Flap (new) | climb press, rate-limit 0.25 s | soft double wing thump | 0.16 |
| Coo (new) | pigeon voice bark: on Crossed, on Dash 1 in 3, random pitch 0.9-1.15 | trilled "rru-COO-oo" | 0.62 |
| Dash | dash | air whoosh + fwip | 0.36 |
| Poof / PoofYou | a pigeon poofs (3D) / you were poofed | puff + feather flutter + squawk / + sad slide whistle | 0.62 / 1.46 |
| ShieldPop | your shield popped | bubble blup + sparkle | 0.47 |
| PoopThrow / Splat | poop dropped / poop hits turret view | plip / cartoon squelch | 0.18 / 0.47 |
| Ability | any ability (fallback) | square arpeggio | 0.78 |
| AbilityMove (new) | Blink, BulletTime | zip + whoosh | 0.72 |
| AbilitySneak (new) | Invisibility, SmokeCloud, CrateDisguise, DecoyPigeon, MindSwap | smoke puff + falling shimmer | 0.84 |
| AbilityShield (new) | FlockShield | bubble chord | 1.13 |
| AbilityParty (new) | DiscoPigeon, ShowOff | disco stab bar | 1.0 |
| AbilityTurret (new) | Barrage, MegaShell, Mortar, AirStrike | heavy ka-CHUNK + hum | 0.79 |
| AbilityJam (new) | EmpPulse, Lockdown | falling electric zap | 0.7 |
| Fire (new) | every shell fired (3D at the turret barrel) | toy mortar THOOMP + cork pop | 0.64 |
| ShellWhoosh | 3D on the shell | falling whistle "fweee" + air | 1.3 |
| Thud / DomeBonk / PartyHorn | shell hits cover / nest dome / confetti shell skin | thump / cartoon bonk / party blower | 0.39-0.6 |
| HitPoof / HitPop | turret: hit a pigeon / popped a shield | ding + puff / glassy pop | 0.74 / 0.47 |
| Targeted | crosshair warning starts | two soft beeps | 0.21 |
| Ping | radar ping finds you | sonar ping + echo | 1.48 |
| Servo (new) | turret: aim starts moving fast (rate-limit 0.6 s) | short servo whirr | 0.38 |

Dropped: a glide loop (constant flying = sound fatigue; `lib/Sfx` plays one-shots only).

## Mix notes
Music 0.35 (0.2 under stings). All files peak at -1 dBFS, so loudness comes from code volumes: Flap 0.25,
Hover 0.2, Servo 0.25, Coo 0.45, Fire 0.6 (3D), ShellWhoosh 0.35 (3D), the rest as already wired (0.35-0.8).
Win/Lose play with music stopped. 3D sounds (Fire, ShellWhoosh, Poof of others) use `parent = part`.

## Upload log
All group-owned, named "Don't Shoot the Pigeons - <Name>", uploaded 2026-12-15, all **Approved** (`--status` checked the same day).
| Name | File | Asset ID | Status |
|------|------|----------|--------|
| Lobby | audio/Lobby.ogg | 73467409007471 | Approved |
| Match | audio/Match.ogg | 78660037382265 | Approved |
| MatchFinal | audio/MatchFinal.ogg | 115712319883715 | Approved |
| Hover | audio/Hover.ogg | 133044251572610 | Approved |
| Equip | audio/Equip.ogg | 97947514440191 | Approved |
| Ready | audio/Ready.ogg | 80891005245932 | Approved |
| Hint | audio/Hint.ogg | 126049680659080 | Approved |
| Tick | audio/Tick.ogg | 88133893425041 | Approved |
| Go | audio/Go.ogg | 114949978709531 | Approved |
| YouTurret | audio/YouTurret.ogg | 114012072079960 | Approved |
| Draft | audio/Draft.ogg | 110010060730774 | Approved |
| CardDeal | audio/CardDeal.ogg | 100772735321795 | Approved |
| CardFlip | audio/CardFlip.ogg | 96454372505338 | Approved |
| CardFlipEpic | audio/CardFlipEpic.ogg | 129395485723147 | Approved |
| Legendary | audio/Legendary.ogg | 85012320577975 | Approved |
| CardPick | audio/CardPick.ogg | 71457363349527 | Approved |
| Reveal | audio/Reveal.ogg | 126583407106240 | Approved |
| Recap | audio/Recap.ogg | 126432480740818 | Approved |
| Siren | audio/Siren.ogg | 97150607473342 | Approved |
| GateDrop | audio/GateDrop.ogg | 136113483798225 | Approved |
| Alarm | audio/Alarm.ogg | 112746073876385 | Approved |
| Sweep | audio/Sweep.ogg | 99117374867786 | Approved |
| Crossed | audio/Crossed.ogg | 130858962552043 | Approved |
| Crumb | audio/Crumb.ogg | 81941536281019 | Approved |
| Win | audio/Win.ogg | 85277827503785 | Approved |
| Lose | audio/Lose.ogg | 78311388387670 | Approved |
| Flap | audio/Flap.ogg | 115200946124750 | Approved |
| Coo | audio/Coo.ogg | 99747256390951 | Approved |
| Poof | audio/Poof.ogg | 73026603585790 | Approved |
| PoofYou | audio/PoofYou.ogg | 89386509618893 | Approved |
| Dash | audio/Dash.ogg | 135010724060339 | Approved |
| ShieldPop | audio/ShieldPop.ogg | 132213665897691 | Approved |
| PoopThrow | audio/PoopThrow.ogg | 82812383860151 | Approved |
| Splat | audio/Splat.ogg | 71454408064256 | Approved |
| Ability | audio/Ability.ogg | 136713695212894 | Approved |
| AbilityMove | audio/AbilityMove.ogg | 126573071514634 | Approved |
| AbilitySneak | audio/AbilitySneak.ogg | 97215285626606 | Approved |
| AbilityShield | audio/AbilityShield.ogg | 82190240436473 | Approved |
| AbilityParty | audio/AbilityParty.ogg | 120901934448913 | Approved |
| Fire | audio/Fire.ogg | 127761759831742 | Approved |
| ShellWhoosh | audio/ShellWhoosh.ogg | 98965834738252 | Approved |
| Thud | audio/Thud.ogg | 117008160066201 | Approved |
| DomeBonk | audio/DomeBonk.ogg | 106946387259709 | Approved |
| PartyHorn | audio/PartyHorn.ogg | 109093069975493 | Approved |
| HitPoof | audio/HitPoof.ogg | 85071687906241 | Approved |
| HitPop | audio/HitPop.ogg | 89143760889748 | Approved |
| Targeted | audio/Targeted.ogg | 130662465424699 | Approved |
| Ping | audio/Ping.ogg | 112970583848781 | Approved |
| Servo | audio/Servo.ogg | 104202262742535 | Approved |
| AbilityTurret | audio/AbilityTurret.ogg | 138010031478966 | Approved |
| AbilityJam | audio/AbilityJam.ogg | 126261695177976 | Approved |
| Click (002) | - | 137329164250190 | Approved (reuse) |
| Buy (002) | - | 127273950766564 | Approved (reuse) |
| Error = Deny (002) | - | 112606429071080 | Approved (reuse) |
| Whoosh (001) | - | 108235262990383 | Approved (reuse) |
