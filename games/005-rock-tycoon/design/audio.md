# Audio plan: Rock Tycoon

Planned from the built game (src/client: Mining, Belt, Pads, Events, Elements, Banner, Fall/*). Everything is in
C major / C pentatonic so the new sounds agree with 002's plink chain and bin chords. Source: `audio/compose.py`.

## Reused unchanged (owner rule: the drop keeps 002's sounds)
Game 002's group-owned uploads, by asset ID (studio/catalog/002-mega-ball-drop.md): Plink, Glug, Chime, Shimmer, Riser,
BinSoft/BinTwo/BinTriad/BinBig, Sparkle, Slam, CoinRoll, Fanfare, Bell, Arpeggio, TicketRain, SlideWhistle, Whump,
LevelUp, Unlock, Buy, Deny, Click, Now, Siren, RingPass, FloorUnlock, Treadmill, Lift, AbilityActivate, FeverStart
(FEVER stays 002's stinger), GoldenHourStart, Supersize; Whoosh (001).

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Main (plot) | calm, warm, satisfying workshop | 92 BPM | C major | 62.6 (24 bars) | seamless (tail folded) | sine mallet hook (A), triangle flute (B lift), triangle bass, soft saw pad, square pluck arps, light kick/snare/hat |

Form: A (hook, C Am F G / C Am Dm G) · B (lift, F G Em Am / F G C G, flute) · A' (hook + octave mallet). The drop
ducks it (Fall/Audio).

| Deep | deeper, driving, still warm | 100 BPM | A minor (relative of C) | 57.6 (24 bars) | seamless | detuned saw lead, sine bells, 8th-note pulse bass, dark pad, pluck arps, kick/snare/hats, tom fills |

Deep plays from the Magma Vent unlock on (review round 1, F8: one loop is thin for a 2-hour run). Form A / B / A' (bells).

## Ambience beds (`AudioIds.Amb`, Looped, volume about 0.12, per area zone)
| Name | Area | Feel | Length (s) |
|------|------|------|------------|
| Cave | Crystal Cave | low room air + C-pentatonic water drips with echo | 24 (2 s crossfade loop) |
| Magma | Magma Vent | slow-breathing deep rumble, lava bubbles, rare hiss | 24 |
| Diamond | Diamond Core | glassy C/G/D drone with slow beating + high crystal twinkles | 24 |

## Sound effects (new)
| Name | Trigger | Feel | Length (s) |
|------|---------|------|------------|
| Mine | each pickaxe swing that lands (Mining.luau, pitched 0.9-1.1) | stony crack + steel ping + knock | 0.23 |
| MineCrit | a critical swing | the hit + bright ping + C6-G6 sparkle | 0.48 |
| RockBreak | a vein / rock cracks open | crumble of chunks + E5-G5-C6 reward | 0.73 |
| BackpackFull | "Backpack full!" toast | soft thump + G4-C4 boop (not an error buzz) | 0.42 |
| TankLoad | each rock deposited into the tank | hollow steel clunk | 0.47 |
| Smelt | furnace makes a ball (Belt.luau) | fire whoosh + sizzle + ball pop to G5 | 0.70 |
| BeltHum | conveyor running (Looped Sound at the belt) | low motor hum + roller ticks | 2.00 loop |
| Gate | ball passes an upgrader gate (pitched +1 semitone per gate) | zap-ding C6 | 0.35 |
| PadBuy | any tycoon pad purchase | thunk + coins + C-E-G-C | 0.77 |
| AreaUnlock | a new area's gate opens (Banner) | boulders tumble + C-F-G-C brass fanfare | 2.42 |
| Rebirth | rebirth at $1T | rising sweep into a choir C chord + bells | 3.73 |
| RichRocks | Rich Rocks event starts | rock crunch + gold pentatonic run | 1.52 |
| DoubleSmelt | Double Smelt event starts | two furnace roars + ding-ding | 1.71 |
| GoldHour | Gold Hour event starts | bell toll + Cadd9 swell | 1.93 |
| ElemWater / ElemFire / ElemSpark / ElemVoid | an elemental producer emits a ball (quiet, max 1 per 0.5 s each) | bloop / ember puff / zap / dark hum | 0.2-0.85 |

## Mix notes
- Every file is normalised to -1 dBFS; balance is set by the client's volume. Suggested: Music 0.35, Mine 0.55,
  Smelt 0.5, Gate 0.35, TankLoad 0.5, Elem* 0.25-0.3, BeltHum 0.1-0.15 (it is dense: mean -7 dB), stingers 0.6-0.8.
- Drop sounds keep 002's levels. The music ducks during a pour (existing Fall/Audio).

## Upload log
All group-owned, uploaded 2026-12-18, moderation **Approved** for every asset (checked with `--status`).
Note: a first batch of the same 19 files was uploaded minutes earlier but its IDs were lost (output truncated; the
group can't be listed with our key). Those are unused duplicates; only the IDs below are wired.

| Name | File | Asset ID | Status |
|------|------|----------|--------|
| Main | main.ogg | 71136970034279 | Approved |
| Mine | mine.ogg | 79318487597954 | Approved |
| MineCrit | mine_crit.ogg | 85460474994637 | Approved |
| RockBreak | rock_break.ogg | 92107014364394 | Approved |
| BackpackFull | backpack_full.ogg | 101852495605615 | Approved |
| TankLoad | tank_load.ogg | 83497772965774 | Approved |
| Smelt | smelt.ogg | 115568538390985 | Approved |
| BeltHum | belt_hum.ogg | 80355056741133 | Approved |
| Gate | gate.ogg | 73441725614524 | Approved |
| PadBuy | pad_buy.ogg | 120234201192665 | Approved |
| AreaUnlock | area_unlock.ogg | 77830124358044 | Approved |
| Rebirth | rebirth.ogg | 130613912623528 | Approved |
| RichRocks | rich_rocks.ogg | 111781855864735 | Approved |
| DoubleSmelt | double_smelt.ogg | 71245637300577 | Approved |
| GoldHour | gold_hour.ogg | 114696983611888 | Approved |
| ElemWater | elem_water.ogg | 127419543817869 | Approved |
| ElemFire | elem_fire.ogg | 135525570323952 | Approved |
| ElemSpark | elem_spark.ogg | 127384246993228 | Approved |
| ElemVoid | elem_void.ogg | 88642120089622 | Approved |
| Music.Deep | deep.ogg | 121820690534991 | Approved |
| Amb.Cave | amb_cave.ogg | 102355858036746 | Approved |
| Amb.Magma | amb_magma.ogg | 114882847309667 | Approved |
| Amb.Diamond | amb_diamond.ogg | 74349371153970 | Approved |
