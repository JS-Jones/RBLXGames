# Audio plan: Cake Too Far (009), audio composer, rev 1 (2027-01-01)

Cosy sea-cottage sound: wood, china, a fire, a slow clock, the sea outside, and one grumpy walrus. Everything is
synthesised in `audio/compose.py` (+ `dsp.py` adapted from 006, `music.py`); nothing from the reference game.
Rebuild: `python3 games/009-cake-reach/audio/compose.py`, then `audio/upload.py` (changed files only),
then `audio/gen_ids.py` writes `src/shared/AudioIds.luau`. Ids at 0 or not yet approved = play nothing.
Reuse checked: catalog 001/002/005 and games 006/008 audio. No clip fits this room, so the sounds are new.
006's DSP toolbox and upload/ids scripts were adapted.

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Main, "Mortimer's Waltz" | cosy, a bit wonky, sleepy | 112 BPM, 3/4 | F major (B: D minor) | 77.1 | seamless | accordion, mandolin tremolo, plucked oom-pah, lazy tuba, brushes |
Form: Intro 4 bars | A 16 (accordion hook) | B 16 (mandolin, D minor) | A' 12 (accordion + mandolin thirds) | loop.
Baked 7 dB under the effects. At Volume 0.35 it sits well under the comedy.

## Sound effects (AudioIds.Sfx; arrays = random variant; pitch ranges in AudioIds.Pitch)
| Name | Trigger | Feel | Length (s) |
|------|---------|------|------------|
| HookCatch x3 | the tines catch the rail or the lip | wooden tock with a silver ring | 0.75 |
| TableDrag (loop) | while the table slides: volume 0..0.6, pitch 0.7..1.35 with speed; stop at rest | stick-slip wood scrape | 2.4 loop |
| TableTip | the table tilts past ~12° (once per tip) | creak and a wobble | 0.8 |
| TableThud | the table lands hard (on its side, or back on its legs) | heavy wood, one leg late | 0.6 |
| ForkTap x3 | the tines touch wood without catching | light tick | 0.27 |
| ForkPickup | the fork is picked up | scrape and a shimmer | 0.7 |
| ChinaSmash x2 | a plate, cup or cake stand breaks | crack and shards | 1.3 |
| CupSetDown x2 | a cup or saucer is set down or lands gently | china clink, double touch | 0.45 |
| CakeSplat | the cake hits the floor or the rug (the fail) | wet thud and crumbs | 0.5 |
| CakeSquish x2 | the tines spear the cake | soft squelch, tiny tine tick | 0.3 |
| BookThud | a book lands | papery thump | 0.4 |
| RugSlide x2 | the rug is tugged (at most once per 0.4 s) | fabric swish | 0.6-0.8 |
| Chomp | the cake reaches his mouth (WIN) | two nom-noms and an "mm" | 0.8 |
| WinFanfare | 0.6 s after Chomp | weary sea-dog accordion and tuba, ship's bell, the bellows wheeze | 3.6 |
| ResetWhoosh | level reset | soft swoosh and a tiny glock | 0.8 |

## Mortimer (AudioIds.Voice.Mortimer)
| Name | When |
|------|------|
| Grunt x3 | hard pull or a catch (at most one per 0.6 s) |
| Strain x2 | at full stretch for 0.5 s |
| Sigh | idle for 8 s, or after a reset |
| Grumble | the cake is lost (after CakeSplat) |
| Hmph | china smashed, a near miss |
| Ooh | the cake comes within reach or leaves the table |
| HmQuestion / MumbleTrail / MmHm | the end of puzzled / grumpy / smug subtitle lines (or alone) |

### Talking (decision 11a): gibberish for subtitles
`Syllables` is 20 clips from one voice: 60-180 ms each, equal loudness, clean edges. `SyllableNames` is the same order.
1. Count = max(2, round(letters / 2)). Syllable i uses the letter at position 2i: index = (byte(letter) * 7 + i) % 20 + 1.
   The same line always sounds the same.
2. PlaybackSpeed = Mood.Speed * 2^(semis/12), with semis = uniform(-Spread/2, +Spread/2) - 1.5 * i / count
   (he drifts down through a line). The last syllable also subtracts EndFall (negative = rises, for questions).
   Speed changes pitch and length together, as on Roblox.
3. Start the next syllable when the previous one ends (clip length / speed) plus a gap of uniform(0.5, 1.5) * Mood.Gap.
   Insert a 0.1 s breath at the middle of lines over 14 letters, and at every comma or full stop.
4. Moods (in AudioIds `Talk.Moods`): Grumpy 0.92 / ±1 semitone / gap 45 ms / falls; Happy 1.12 / ±1.75 / 30 ms / rises;
   Puzzled 1.0 / ±1.25 / 40 ms / rises 2.5 (end on HmQuestion); Smug 0.96 / ±0.75 / 50 ms (end on MmHm).
   Max 24 syllables per line. Open the muzzle on each syllable start, close 60% of the way through.
5. Use one Sound per syllable (pre-create 3 and round-robin them), Volume 0.75, 2D.
Offline check: `audio/test/say_the_table_panicked_<mood>.wav` (`compose.py --test`), about 5.5 syllables per second.
It reads as a walrus talking. Other characters get their own `Voice.<Name>` set with the same fields.

## Pokes (decision 11b, AudioIds.Poke)
| Name | When |
|------|------|
| BellyBoing x2 | belly (boing + "hup") |
| NoseHonk x2 | nose |
| HatSqueak x2 | hat |
| TuskTing x2 | a tusk |
| FootGiggle x2 | feet |
| Huff[1..3] | a poke streak (pokes < 1.2 s apart): the 2nd, 4th and 6th poke of a streak, in order |
| Raspberry | the poke after Huff3 (2.7 s), then the streak resets and he ignores pokes for 3 s |

## Room (AudioIds.Room)
Fire (12 s loop, 0.5), Clock (4 s loop: tick, tock once a second, 0.45) and Sea (20 s loop of distant surf, 0.45)
play all the time. One Gull (random of 2, pitch 0.9-1.1) every 25-45 s. All loops are seamless (seam checked).

## Mix notes
- Files are loudness-matched per bus (compose.py TARGET): key cues (smash, thud, splat, chomp, win) -12,
  voice -14, syllables -15, sfx -15, soft repeats -19, music -22, room -27/-31. So most volumes are 0.5-0.8.
- Duck the music to 0.2 during WinFanfare (4 s) and to 0.25 while a subtitle talks. Never duck for sfx.
- Checked with the analysis tools: no clipping (peaks ≤ -1.4 dBFS after encoding), under 7% energy above 6 kHz,
  no clicks at loop seams. Every key sound stays audible through a phone-speaker band (700 Hz-8 kHz);
  the boing and the thuds got extra mid knock for that.

## Upload log
All group-owned, uploaded 2027-01-01 with `audio/upload.py`. Ids and states are in `audio/uploads.json`, and the
ids are in `src/shared/AudioIds.luau`. 74 effects, voice, poke and room sounds: all **Approved** (checked 2027-01-01).
Music Main (137837347008979): Reviewing at the last check; `upload.py --status` refreshes it.
