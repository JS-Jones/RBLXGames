# Audio plan: Mega Ball Drop (M1 SFX + 4B batch 2: music and new SFX)

Low-poly arcade machine, so arcade-chime character throughout: sine + soft pulse-wave chimes with a 2.76x bell
partial and a hard tick on the front. **Everything is in C major / C pentatonic**, so the music, plink chain, combo
chimes, bin chords and jingles never clash, however they overlap. Source: `audio/compose.py` (synth.py);
`python3 games/002-mega-ball-drop/audio/compose.py [name ...]` renders all or some.

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Main | upbeat arcade, bright, never tense | 128 BPM | C major | 60.0 (32 bars) | yes (tails folded) | 25% pulse lead, 12.5% pulse + sine bell octave double (A'), triangle octave bass + filtered pulse, soft saw pad, 12.5% arp, four-on-floor kick, clap, hats, fills |

| Bars | Section | Chords | What happens |
|------|---------|--------|--------------|
| 1-8 | A: hook | C Am F G x2 | Hook `C E G E-G . A G E`, bouncing octave bass; snare pickup into B |
| 9-16 | B: lift | F G Em Am F G C G | Longer, higher lead lines, 16th arp, open hats; snare roll; G-to-C turnaround |
| 17-24 | A': hook reprise | C Am F G x2 | Hook doubled an octave up (pulse + bell); tom fill into C |
| 25-32 | C: breakdown and build | C Am F G x2 | Call-and-response lead, half-time kick, held bass; full drums return bar 29; snare build in 32 loops to bar 1 |

Ducks 30% during your own fall (`Audio.duck`). FEVER's "music layer" can be `Sfx.SetMusic({ speed = 1.08 })`.

## Sound effects
Pitch column: what the code does to `PlaybackSpeed`.

| Name | Trigger | Feel | Pitch use | Len (s) |
|------|---------|------|-----------|---------|
| Plink | your peg hit | glassy C5 arcade chime, hard tick | **chain**: C-pentatonic 15 steps, x1 to x6.7 | 0.47 |
| Plink (others) | other players' pegs | same file, vol 0.15, 3D | random step 1-10 | |
| Glug | each ball poured | bubble "glu" up + "pop" | `pourPitch` 0.9-1.5 | 0.20 |
| Chime | combo rung | "ding-DING!" G5 to C6 + sparkle | +1 semitone per rung | 0.89 |
| Whoosh | pour start / gold ball | noise sweep (game 001 reuse) | 0.8 / 1.2 | |
| Shimmer | gold ball | high pentatonic tinkles | 1 | 1.25 |
| Riser | last rows | saw C4 to C6, swell, ticks | 1 | 1.80 |
| BinSoft / BinTwo / BinTriad / BinBig | bin landing by tier | C5 bonk / C-G / rolled C-E-G-C / big stack + cymbal | 1 | 0.5-1.6 |
| Sparkle | with BinBig | twinkle run to C8 | 1 | 1.12 |
| Slam | payout | "ka-CHUNK" latch + clank | 1 | 0.61 |
| CoinRoll | payout / Tickets arrive | accelerating ticket ticks, "ching" | 1 / 1.2 | 1.45 |
| Fanfare | NEW BEST | pulse lead over brass | 1 | 2.14 |
| Bell / Arpeggio / TicketRain | jackpot | alarm-bell trill / 3-octave run / 70 falling ticks | 1 (Bell 1.2 for others) | 1.9 / 1.1 / 2.2 |
| SlideWhistle | near miss | comic "wheee-ooo" | 1 | 0.90 |
| Whump | ball pick-up | heavy rubber thump | 0.8 + 0.07 per ball | 0.40 |
| LevelUp | stat level | C-E-G-C into a held chord | 1 (Speed 1.12) | 1.24 |
| Unlock | deck unlock (lock bar shatters) | glass shatter + open chord | 1 | 1.49 |
| Buy / Deny / Click | shop, UI | "ka-CHING" / two soft buzzes / G6 tick | 1 | 0.8 / 0.3 / 0.08 |
| Now | tutorial gate | kick + "da-DING!" | 1 | 0.81 |
| **Siren** | cup dash "THE CUP IS COMING!" | two-tone arcade wail climbing an octave and speeding up, noise swell | 1; **3.0 s**: stop it (`Sound:Stop`) at the catch, or let it end into the jackpot freeze | 3.00 |
| **RingPass** | ball threads a gem ring | sparkly bell "shing" C5 + G5 + C6 | **C-major step per ring**: ring n plays `2^(MAJOR[n]/12)`, MAJOR = {0,2,4,5,7,9,11,12,14,16}; 10 rings = a rising scale C5 to E6 | 0.64 |
| **FloorUnlock** | new floor unlocked | big fanfare: C-C-C-G, F A G, high C on a brass chord + arpeggio | 1 | 2.81 |
| **JumpPad** | jump-pad launch / floor skip | springy "boi-OING" + whoosh | 1 (0.9-1.1 random ok) | 0.60 |
| **Treadmill** | each AFK Speed step | soft belt "tup" + E6 tick | 1 | 0.21 |
| **Lift** | each AFK Strength rep | soft weight clunk + C6 tick | 1 | 0.29 |
| **JumpingJack** | each AFK Jump rep | light springy "bip" + G6 tick | 1 | 0.27 |
| **AbilityActivate** | server-wide buff | power-up swoop into a glowing C chord | 1 | 1.69 |
| **FeverStart** | FEVER begins | chiptune octave run, kick-clap, big C hit + sparkle | 1 | 2.02 |
| **GoldenHourStart** | Golden Hour begins | warm descending bell peal over a pad, golden shimmer | 1 | 2.62 |
| **Supersize** | prestige bought | 2 s huge rising whoosh, deep boom, bright C chord | 1 | 3.65 |

**Training tie-in:** the three AFK ticks sound on the C major triad (E6, C6, G6), so the `LevelUp` chime (C-E-G-C)
resolves them when a training level lands. Suggested volume 0.25-0.3, at most 1 tick per rep. They're soft
enough to loop for minutes.

Not made: `WaitTick` (never played). Kit sounds (`Coin`, `Tick`...) are unused. GDD §11 "Mega Split bloop" is not
requested yet: ask if wanted.

## Why the fall is addictive
The plink chain is a melody the player "writes" with each hit. A pentatonic ladder can never sound wrong, and it
climbs as the combo grows. Rung chimes land a semitone higher each time, ring threads climb a major scale, and the
bin chord grows with the bin, so better drops literally sound bigger.

## Mix notes
Every file is peak-normalised; the code sets volumes (music 0.35, plink 0.5, others 0.15, bins 0.55, slam 0.9).
SFX reverb tails are trimmed at -54 dB so 12 plinks/s stay clean. Main is not trimmed (exact 60 s loop).

## Reuse
Whoosh = game 001 `Whoosh` (108235262990383, Approved). 001's other sounds are D-minor/haunted and would clash.

## Upload log (group-owned, "Mega Ball Drop - <Name>")
Batch 1 (2026-12-09): all **Approved** (checked with `--status` the same day).
| Name | Asset ID | Name | Asset ID |
|------|----------|------|----------|
| Plink | 74800002678038 | Glug | 98474006082394 |
| Chime | 79314557151425 | Shimmer | 91027406033513 |
| Riser | 133132788635934 | BinSoft | 107268866554730 |
| BinTwo | 84171793413444 | BinTriad | 135083564070456 |
| BinBig | 80751400648361 | Sparkle | 110860467382996 |
| Slam | 94200610351678 | CoinRoll | 88743844504462 |
| Fanfare | 92851803759170 | Bell | 103438071991451 |
| Arpeggio | 117321629646992 | TicketRain | 134585106420283 |
| SlideWhistle | 81011452735640 | Whump | 126876934408197 |
| LevelUp | 140320537600067 | Unlock | 109202585661570 |
| Buy | 127273950766564 | Deny | 112606429071080 |
| Click | 137329164250190 | Now | 78282645290478 |
| Whoosh (001) | 108235262990383 | | |

Batch 2 (2026-12-09): status in the table (see the latest `--status` check).
| Name | Asset ID | Name | Asset ID |
|------|----------|------|----------|
| Main (music) | 137744992984833 | Siren | 85752112226465 |
| RingPass | 128528933853601 | FloorUnlock | 89586449532942 |
| JumpPad | 85300075794000 | Treadmill | 120784592826658 |
| Lift | 71407231379675 | JumpingJack | 88775139893330 |
| AbilityActivate | 137226921688887 | FeverStart | 118901304895829 |
| GoldenHourStart | 101911481544661 | Supersize | 126883082698065 |
