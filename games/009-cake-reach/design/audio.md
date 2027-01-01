# Audio plan: Cake Too Far (009), audio composer, rev 2 (2027-01-01, the cute set)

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
