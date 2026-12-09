# Audio plan: Mega Ball Drop (M1 sound effects; music in 4B)

Low-poly arcade machine, so arcade-chime character throughout: sine + soft pulse-wave chimes with a 2.76x bell
partial and a hard tick on the front. **Everything is in C major / C pentatonic**, so the plink chain, combo
chimes, bin chords and jingles never clash, however they overlap. Source: `audio/compose.py` (synth.py).

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Main | Phase 4B (ID 0 for now; `Sfx.PlayMusic` is silent-safe) | | C major | | | |

## Sound effects
Pitch column: what the code does to `PlaybackSpeed` (FallMath).

| Name | Trigger | Feel | Pitch use | Len (s) |
|------|---------|------|-----------|---------|
| Plink | your peg hit | glassy C5 arcade chime, hard tick, tiny room | **climbs the chain**: C-pentatonic 15 steps, x1 to x6.7 (C5 to A7); resets after 0.4 s | 0.47 |
| Plink (others) | other players' pegs | same file, vol 0.15, 3D | random step 1-10, no chain | |
| Glug | each ball poured | hollow bubble "glu" up + "pop" | `pourPitch` 0.9 to 1.5 across the pour | 0.20 |
| Chime | combo rung (10..800) | "ding-DING!" G5 to C6 + C7 sparkle | +1 semitone per rung | 0.89 |
| Whoosh | pour start / gold ball | noise sweep | 0.8 / 1.2 | reused |
| Shimmer | gold ball | high pentatonic tinkles + airy wobble | 1 | 1.25 |
| Riser | lead ball in the last rows | detuned saw C4 to C6, noise swell, accelerating ticks | 1 | 1.80 |
| BinSoft | low-tier bin landing | one warm C5 bonk | 1 | 0.51 |
| BinTwo | tier 3-4 | C5 then G5 | 1 | 0.70 |
| BinTriad | tier 5 | rolled C-E-G-C | 1 | 0.99 |
| BinBig | tier 6+ | big C major stack, thump, cymbal | 1 (+ Sparkle) | 1.60 |
| Sparkle | with BinBig | twinkle run G7 down then up to C8 | 1 | 1.12 |
| Slam | payout | "ka-CHUNK" ratchet + machine latch + clank | 1 | 0.61 |
| CoinRoll | payout / Tickets arrive | accelerating ticket-counter ticks, "ching" | 1 / 1.2 | 1.45 |
| Fanfare | NEW BEST | pulse-lead G-C-E-G...G over brass chord | 1 | 2.14 |
| Bell | jackpot (yours / others' at 1.2, quiet) | C6/E6 alarm-bell trill, long ring | 1 / 1.2 | 1.94 |
| Arpeggio | jackpot | 3-octave C major run | 1 | 1.11 |
| TicketRain | jackpot | 70 tiny pentatonic ticks thinning out | 1 | 2.21 |
| SlideWhistle | near miss | comic "wheee-ooo" | 1 | 0.90 |
| Whump | ball pick-up | heavy rubber thump | 0.8 + 0.07 per ball | 0.40 |
| LevelUp | stat level | C-E-G-C run into a held chord | 1 (Speed 1.12) | 1.24 |
| Unlock | deck unlock | glass shatter + open Gsus chord | 1 | 1.49 |
| Buy | upgrade bought | "ka-CHING" register | 1 | 0.80 |
| Deny | can't afford | two soft low buzzes E3-C3 | 1 | 0.32 |
| Click | UI | short G6 tick | 1 | 0.08 |
| Now | tutorial gate opens | kick + "da-DING!" G5 to C6 | 1 | 0.81 |

Not made: `WaitTick` (named in the Audio header but never played). Kit sounds (`Coin`, `Tick`, `Win`...) are
unused by M1.

## Why the fall is addictive
The plink chain is a melody the player "writes" with each hit: a pentatonic ladder can never sound wrong,
and it climbs while the combo grows. Rung chimes land a semitone higher every time (escalation), and the
bin chord grows with the bin (Soft to Two to Triad to Big + Sparkle), so better landings literally sound bigger.

## Mix notes
Every file is peak-normalised; the code sets volumes (plink 0.5, others' plinks 0.15, bins 0.55, slam 0.9).
Music ducks 30% during your own fall (`Audio.duck`). Short tails (reverb trimmed at -54 dB) so 12 plinks/s stay clean.

## Reuse
Whoosh = game 001 `Whoosh` (108235262990383, group-owned, Approved). 001's other sounds are D-minor/haunted
and would clash with the C-major arcade set.

## Upload log (2026-12-09, group-owned, "Mega Ball Drop - <Name>")
| Name | File | Asset ID | Status |
|------|------|----------|--------|
| Plink | plink.ogg | 74800002678038 | Reviewing |
| Glug | glug.ogg | 98474006082394 | Reviewing |
| Chime | chime.ogg | 79314557151425 | Reviewing |
| Shimmer | shimmer.ogg | 91027406033513 | Reviewing |
| Riser | riser.ogg | 133132788635934 | Reviewing |
| BinSoft / BinTwo | bin_soft / bin_two | 107268866554730 / 84171793413444 | Reviewing |
| BinTriad / BinBig | bin_triad / bin_big | 135083564070456 / 80751400648361 | Reviewing |
| Sparkle / Slam | sparkle / slam | 110860467382996 / 94200610351678 | Reviewing |
| CoinRoll / Fanfare | coin_roll / fanfare | 88743844504462 / 92851803759170 | Reviewing |
| Bell / Arpeggio | bell / arpeggio | 103438071991451 / 117321629646992 | Reviewing |
| TicketRain / SlideWhistle | ticket_rain / slide_whistle | 134585106420283 / 81011452735640 | Reviewing |
| Whump / LevelUp | whump / level_up | 126876934408197 / 140320537600067 | Reviewing |
| Unlock / Buy | unlock / buy | 109202585661570 / 127273950766564 | Reviewing |
| Deny / Click / Now | deny / click / now | 112606429071080 / 137329164250190 / 78282645290478 | Reviewing |
| Whoosh | (game 001) | 108235262990383 | Approved |
