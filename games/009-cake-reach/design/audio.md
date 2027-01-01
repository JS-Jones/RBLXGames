# Audio plan: Cake Too Far (009), audio composer, rev 3 (2027-01-01, the lazy day and the lore)

Cosy sea-cottage sound: wood, china, a fire, a slow clock, the sea outside, and one grumpy walrus. Everything is
synthesised in `audio/compose.py` (+ `dsp.py` adapted from 006, `music.py`); nothing from the reference game.
Rebuild: `python3 games/009-cake-reach/audio/compose.py`, then `audio/upload.py` (changed files only),
then `audio/gen_ids.py` writes `src/shared/AudioIds.luau`. Ids at 0 or not yet approved = play nothing.
Reuse checked: catalog 001/002/005 and games 006/008 audio. No clip fits this room, so the sounds are new.
006's DSP toolbox and upload/ids scripts were adapted.

Rev 2 (owner: "I don't like the noises it makes when it talks; all the noises cuter"): the voice, reactions, pokes,
effects and music were redone in `audio/cute.py` (the room loops stayed). Old walrus builders were removed.

## Music
| Track | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| Main, "Mortimer's Waltz" (bright) | happy, bouncy, cosy | 138 BPM, 3/4 | F major (B: D minor) | 62.6 | seamless | clarinet-like lead, ukulele strums, glockenspiel, bouncy plucked bass, woodblock, brushes |
Form: Intro 4 bars | A 16 (clarinet hook) | B 16 (glockenspiel, D minor) | A' 12 (clarinet + glock thirds) | loop.
`music.main(bright=False)` still renders the old accordion version. Baked at -22 (Volume 0.35).

## Sound effects (AudioIds.Sfx; arrays = random variant; pitch ranges in AudioIds.Pitch)
| Name | Trigger | Feel | Length (s) |
|------|---------|------|------------|
| HookCatch x3 | the tines catch the rail or the lip | wooden tok, a marimba knock, a tiny ping | 0.37 |
| TableDrag (loop) | while the table slides: volume 0..0.5, pitch 0.8..1.25 with speed | soft brushy rumble, little wood clicks | 2.4 loop |
| TableTip | the table tilts past ~12 degrees | "whoo-oop?" rising slide and a wobble | 0.64 |
| TableThud | the table lands hard | padded bonk, marimba G3 | 0.5 |
| ForkTap x3 | the tines touch wood without catching | kalimba plink | 0.22 |
| ForkPickup | the fork is picked up | kalimba C-E-G up | 0.7 |
| ChinaSmash x2 | a plate, cup or cake stand breaks | soft crack, glassy tinkles | 1.2 |
| CupSetDown x2 | a cup or saucer is set down | tink-tink | 0.32 |
| CakeFall (new) | the cake leaves the table / starts to fall | slide whistle down | 0.9 |
| CakeSplat | the cake hits the floor or the rug (the fail) | soft plop, two crumbs | 0.42 |
| CakeSquish x2 | the tines spear the cake | soft shlp, a tiny squee | 0.13 |
| BookThud | a book lands | pillowy pomf | 0.32 |
| RugSlide x2 | the rug is tugged (max once per 0.4 s) | soft swish, a hint of whistle | 0.55-0.7 |
| Chomp | the cake reaches his mouth (WIN) | "nom-nom, mm!" | 0.8 |
| WinFanfare | 0.6 s after Chomp | slide up, kalimba run, ukulele I-IV-V-I, glock sparkle, a tiny "yaaay" | 3.3 |
| ResetWhoosh | level reset | gentle whoosh, glock sparkle up | 0.9 |
| PhoneRing (new) | the telephone rings (repeat every 1.4 s until answered) | two-tone toy trill E6/C6, two bursts | 0.88 |
| PhonePickup (new) | the receiver is lifted | tok-tok, a bloop, a ding | 0.5 |
| CatMew (new) | the cat wakes or is nudged | sleepy "mi-aow" | 0.7 |
| TrainToot (new) | the toy train | "toot-tooot" (A major triad) | 1.0 |
| WindWhoosh (new) | a door or window opens, a gust | gentle gust | 1.5 |
| CardFlip (new) | a story card turns over | fwip and a pluck | 0.42 |
| KeepsakeChime (new) | a keepsake is found or unlocked | music box G-B-D-G | 1.6 |

## Mortimer (AudioIds.Voice.Mortimer): a small cuddly creature
| Name | When | Sound |
|------|------|-------|
| Grunt x3 | hard pull or a catch (max one per 0.6 s) | squeaky "hnn!" |
| Strain x2 | at full stretch for 0.5 s | "nnnnh~" rising, trembling |
| Sigh | idle 8 s, or after a reset | tiny "haah~" |
| Grumble | the cake is lost (after CakeSplat) | a sulk: "mu-mu-mu-muuu" stepping down |
| Hmph | china smashed, a near miss | "hm-pf!" |
| Ooh | the cake comes within reach | "oooh!" rising |
| HmQuestion / MumbleTrail / MmHm | the end of puzzled / grumpy / smug lines | "hmm?" / "nu-nu-muu" / "mm-HM!" |

### Talking (decision 11a, rev 2): a soft babble
`Syllables` is 20 clips of one voice: Ba Mi Wo Nu Bwee Pa Mo Wi Nya Bu Me Wa Nee Bo Mu Pi Yo Da Moo Bi, 75-135 ms,
fundamental 300-380 Hz (measured medians 306-397), a 1.5-4 semitone hop inside each, soft 6-14 ms attacks, harmonics
rolling off 1/k^1.9 under 4.2 kHz, no fry, almost no noise (spectral centroid 620-910 Hz, 0% energy above 5 kHz),
integrated loudness equal to 0.1 dB. Prudence plays the same set x1.3 (about 400-500 Hz): still round.
1. Count = max(2, round(letters / 2)), index = (byte(letter 2i) * 7 + i) % 20 + 1 (the same line, the same syllables).
2. Pitch: each mood walks its major-pentatonic `Steps` (semitones) up or down one step per syllable (bias upward,
   bounce at the edges), plus Spread wobble, Drift over the line, minus EndFall on the last syllable.
3. Rhythm: an even `Beat` (18% of syllables hold 1.5 beats), never shorter than the clip plus `Gap`;
   a 0.1 s breath at commas, full stops and the middle of lines over 14 letters.
4. Moods: Grumpy 1.0 / steps -3 0 2 / beat 165 ms / drifts -1 and falls 1.5 (a tiny sulk);
   Happy 1.06 / -3 0 2 4 / 135 ms / rises 2; Puzzled 1.0 / -3 0 2 4 / 150 ms / rises 5 (then HmQuestion);
   Smug 0.96 / 0 2 4 / 170 ms / falls 1 (then MmHm). Pace 4.7-7.0 syllables per second. Max 24 per line.
5. One Sound per syllable (pre-created), Volume 0.8, 2D. `compose.py --test` and `--preview` render offline examples
   with the Python twin of TalkPlan (`talk_plan`).

## Pokes (decision 11b, AudioIds.Poke)
| Name | When | Sound |
|------|------|-------|
| BellyBoing x2 | belly | toy boing + "hup!" |
| NoseHonk x2 | nose | squeaky toy "hwee-onk" |
| HatSqueak x2 | hat | small squeak |
| TuskTing x2 | a tusk | glockenspiel ting |
| FootGiggle x2 | feet | "hee-hee-hee" |
| Huff[1..3] | the 2nd, 4th and 6th poke of a streak | "hmf", "hmp!", "hnnf!" (higher each time) |
| Raspberry | the poke after Huff3 | a small "pfft-brr" |

## Room (AudioIds.Room), unchanged from rev 1
Fire (12 s loop, 0.5), Clock (4 s loop, 0.45), Sea (20 s loop, 0.45), one Gull every 25-45 s.

## Rev 3: the lazy day (design/acts.md "New sounds"; builders in `audio/day.py`)
Owner brief: every noise cute, soft and short, never harsh; the lore gentle and a little uncanny, never scary.
All synthesised (no samples, no known melodies). Volumes and pitch ranges are in `AudioIds.Volume` / `AudioIds.Pitch`
(generated from `audio/gen_ids.py` MIX, which also holds the When line below).

### Effects (AudioIds.Sfx)
| Name | When | Sound | Length (s) |
|------|------|-------|------------|
| LineCast | the cast is let go | rod swish, a small zing, the reel ticking out | 0.73 |
| LineReel (loop) | while reeling: volume 0..0.45, pitch 0.85..1.2 with reel speed | soft ratchet, 12 ticks/s, a small whirr | 1.0 loop |
| LineSnap | the line gives (strained too long) | a soft "pyoing" and a little slide down | 0.53 |
| HookSet | the hook takes the cord, ring or basket | brass "tik", kalimba C6-G6 blip | 0.4 |
| CurtainSwish | a curtain opens | soft fabric, tiny brass rings | 0.63 |
| CatPatter (loop) | while Biscuit runs (3D on the cat) | muffled paws, 4 strides/s | 1.0 loop |
| CatPounce | Biscuit leaps or pounces | a trilled "mrrp!" and a soft landing | 0.45 |
| CatPurr (loop) | while Biscuit naps or sits | 25 Hz purr, one breath per loop | 2.0 loop |
| ToyIn | a toy lands in the toy box | wooden clonk, kalimba C6-E6 "ta-da" | 0.74 |
| Blower (loop) | while blowing: volume with the puff, pitch with strength | a soft fan, a little 20 Hz putter | 1.5 loop |
| CastorRoll (loop) | the chair rolls on castors: volume and pitch with speed | soft rumble, a tick per wheel turn | 1.2 loop |
| CupRattle | cups on the tray slide or land (max every 0.3 s) | tink-tik-tink | 0.48 |
| Snore (loop, tiny) | Yuzu asleep (3D, RollOff ~30); stop when she wakes | a small "hnk" in, a little whistle out | 3.2 loop |
| RopeCreak | the rope or pulley takes weight (max every 0.8 s) | a slow, soft "eeerk" | 0.82 |
| HighNote x3 | Dolores's high notes, **in order** 1, 2, 3 (not random) | silly soft opera "laaa~" on C5, E5, G5, wide vibrato | 1.45 |
| CorkPop | a cork is fired | a round "pop", a fizz, a tiny ping | 0.4 |
| BookTopple | each book in the row tips; raise the pitch 0.05 per book | a soft wooden "tok" | 0.21 |
| SwitchClick | a light switch flips | "tk-chk" and a low "bmp" | 0.15 |
| CandlePuff | a candle blows out | a small "fff" and a "pyu" | 0.55 |
| PartyBlower | scene 15, the friends cheer | a party horn unrolling and rolling back | 0.8 |
| ClockWind | the hands spin back to 8:00 | soft ticks speeding up and settling, a backwards sparkle falling F-D-C-A (the music box's lost notes), a chime | 2.5 |
| StandUp | secret ending: Mortimer stands (hold Up) | a slow chair creak, then a long happy "haah~" | 3.1 |
| DoorOpen | the front door opens | latch, a gentle hinge, fresh air | 1.7 |

### The lore (AudioIds.Lore): gentle, a little uncanny
| Name | When | Sound | Length (s) |
|------|------|-------|------------|
| OldRing | the first ring of each day only (the lighthouse line) instead of PhoneRing; repeat every 2.4 s | two thin old gongs, F6 and D6 (the first two lost notes), 12 strikes/s, slightly flat, a little wow | 2.0 |
| Crackle | that call is answered: "(a crackle, like wind)"; under Marigold's line | wind on the line, a wire singing at ~880 Hz, a few soft lowpassed crackles, phone band | 4.0 |
| Foghorn | far off, one every 90-150 s from scene 3; under HighNote3 at 0.3 | a low F2 "hooo" through fog (lowpassed, big reverb), sinks a semitone at the end | 3.2 |
| Marigold | secret ending: her line through the Crackle | tender puffin babble ("ma-mo-mi") with soft pre-echo swells. **Reversed it hums the main tune's first phrase** (A4 C5 F5 E5 D5 C5 Bb4 G4 C5): built as that hum, then reversed. Checked on the decoded file: the reversed pitch track reads exactly those 9 notes | 3.9 |
| DraughtHum (loop) | near the window; volume 0.05 + 0.02 per scene; off after "Got Up" | cold air 250-900 Hz breathing, a faint drone (F3 pair beating 3 times a loop, C4) | 12.0 loop |

### Music (AudioIds.Music)
| Name | When | Notes | Length (s) |
|------|------|-------|------------|
| BirthdayTune | scene 15, once; duck Main to 0.15 | our own melody, F major, 4/4, 80 BPM, degrees 1 3 5 6 5 3 / 4 6 8 7 / 6 5 4 3 2 5 / 3 2 7 1 (no repeated pickup, not 3/4: nothing like the well-known song), hummed by three friend voices (melody, octave below, a third below) over a soft ukulele F / Bb C / Gm C / F | 11.8 |
| MusicBox x5 (loops) | the menu: MusicBox[chapter]. 1 = the whole tune; each later one loses one more note: F5 (bar 1), D5 (bar 2), C5 (bar 4), A4 (bar 8) | "Mortimer's Waltz" bars 1-8 on a music box (comb tines, broken-chord accompaniment), 90 BPM 3/4, exactly 16.0 s, same seed and timing in all five, so swapping at the same TimePosition is seamless | 16.0 loop |
| Dawn | secret ending, once, from the moment he stands; stop Main and DraughtHum | intro 1 bar / A 8 (the music box; the four lost notes come back, doubled by a soft clarinet and glockenspiel) / B 8 (the warm F-major half of the B theme on clarinet, music box arpeggios, strums) / tag "A C F" / a long F chord | 39.8 |

### Checked in numbers (decoded .ogg, rev 3)
Peaks -2.1 to -21.5 dBFS, no clipped samples, limiter on under 0.9% of samples, under 1% energy above 6 kHz.
Every loop's seam step (last sample to first) is below the file's 99th-percentile sample step (most below the median).
The five music boxes are 705,600 samples each; at each lost note MusicBox5 is 3-5 dB quieter there than MusicBox1
(the accompaniment keeps going). Buses: lore -19, draught -36 (barely there), music stings integrated -22.

## Mix notes
- Buses (compose.py TARGET): win -11, talking syllables -14 (integrated), voice -14, key cues -15, sfx -16.5,
  soft repeats -20, music -22, room -27/-31. The voice sits above the effects and below the win fanfare.
- Volumes: voice 0.75-0.8, effects 0.5-0.7, WinFanfare 0.8, music 0.35 (0.2 under the fanfare, 0.25 under talk).
- Checked in numbers (decoded .ogg): peaks -1.6 to -12 dBFS (soft limiter on under 3.6% of samples), no clipping,
  every file starts and ends at silence (raised-cosine fades), under 1.5% energy above 5 kHz (CupSetDown1 5.7%, a glass tink).
- Owner preview: `audio/preview_cute.ogg` (30.8 s): Mortimer happy, Mortimer grumpy, Prudence puzzled, then the effects.

## Upload log
All group-owned, uploaded 2027-01-01 with `audio/upload.py` (ids and states in `audio/uploads.json`, ids in
`src/shared/AudioIds.luau`). Rev 1: 74 sounds + music, all Approved. Rev 2 (the cute set): 78 new or changed
files uploaded (room loops and gulls unchanged, same ids); all 83 ids **Approved** at the check on 2027-01-01, music included.
Rev 3 (the lazy day and the lore, 2027-01-01): 36 new files (23 effects in 25 files, 5 lore, BirthdayTune, MusicBox1-5,
Dawn) uploaded group-owned with `audio/upload.py`; all 36 **Approved** at the `--status` check the same day, so
all 120 ids are live. `gen_ids.py` now writes an id only once its state is Approved (anything else stays 0 = silent).
