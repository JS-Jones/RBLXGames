# Audio plan: Be the Pinball: Ghost Rex

Owner: audio-composer. Phase 2 plan, 2026-12-07, aligned with `design/gdd.md`. Sources: `design/pitch.md`
(Revisions 2 and 3 and every Producer note), `design/decisions.md`, the try-3 section of `design/idea-rating.md`, and
the GDD. **Every sound is keyed to a named gameplay event from GDD section 20** (the `Event` column below). The
ranges and timings come from GDD 5.6, 5.11, 10.3, 10.5, 12.1 and 13.3.

**Sound identity: spooky-cute, never scary.** Everything is in **D minor**, so every bumper, rollover and stinger
fits the music. The haunted parts are a detuned "ghost" lead with wide vibrato, wind made of filtered noise, and
reverb. The fun parts are a bouncy octave bass, a swung clap beat, and bright bells on everything that scores.
The Rex is a cartoon "ooo-ROAR", not a monster growl. Big wins resolve to **D major**: the valley cheers for you.

All audio is synthesized with `scripts/audio/synth.py`. There are no samples. `games/001-be-the-pinball/audio/compose.py`
renders every file in Phase 4.

## Music

| Track (`AudioIds.Music`) | Mood | Tempo | Key | Length (s) | Loop | Instruments |
|-------|------|-------|-----|------------|------|-------------|
| `Calm` | Spooky-cute, bouncy, "rolling through a foggy valley" | 128 BPM, swing 0.12 | D minor | 45.0 (24 bars) | Yes (`loop=True`, bar 24 turns around into bar 1) | Ghost lead (triangle, detune 10, vibrato 5.5 Hz / 0.2 st), theremin "ooo" lead (sine, vibrato 6 Hz / 0.35 st, slide), music-box layer (square duty 0.125), octave-bounce bass (square, lowpass 900), soft pad (saw, detune 8, lowpass 1400), wind (noise, lowpass 500, slow ADSR), kick, clap, hat, toms. Reverb 0.25 |
| `Rampage` | Tense, fun chase: "the Rex is loose, everybody GO" | 160 BPM, straight | D minor with a Phrygian Eb (the "Rex note") | 30.0 (20 bars) | Yes, but it's sized to play exactly once across the 30 s Rampage | Rex brass (saw, detune 20, lowpass 1500, `drive`), alarm lead (square duty 0.25), the Calm hook on a detuned saw, 8th-note bass, four-on-the-floor kick, snare, 16th hats, low "stomp" toms (pitch 80), crash, a riser (saw with slide +24). Reverb 0.15 |

### Calm: "Fog Valley Shuffle" (Calm and Rising phases, the results hub)
Chords use one chord per bar. The A chord (C# in harmonic minor) leads every phrase back to D.

| Bars | Section | Chords | What happens |
|------|---------|--------|--------------|
| 1-8 | **A: the hook** | Dm, Bb, Gm, A (x2) | The ghost lead plays the hook. The bass bounces in octaves (`D2 . D3 . D2 . D3 . D2 . D3 . A2 . C3 .`). Kick on 1 and 3, clap on 2 and 4, swung 8th hats. The second ending resolves to D. |
| 9-16 | **B: the lift** | F, C, Bb, A, Dm, Gm, Bb-C, A | The relative-major lift. The theremin "ooo" plays long sliding notes, answered by a plucked square counter-arpeggio. Drums go half-time for bars 9-12 (kick 1, snare 3) with a wind swell, then back to full time. A tom fill in bar 16. |
| 17-24 | **A': hook reprise** | Dm, Bb, Gm, A (x2) | The hook again, doubled an octave up by the quiet music-box layer. Bar 24 is the turnaround: the melody ends on E5, and a descending 3-tom fill plus an open hat lead seamlessly into bar 1 (D5). |

**The hook** (bars 1-4, one token per 16th, checked against the chords):
```
Dm: D5 . F5 . A5 . . . G5 . F5 . A5 _ _ .
Bb: Bb5 _ A5 . F5 . D5 . F5 _ _ _ . . . .
Gm: G5 . Bb5 . D6 . . . C6 . Bb5 . A5 _ _ .
A:  A5 _ C#6 _ E6 _ . . C#6 . A5 . E5 _ _ .
```
"D-F-A, G-F-A" is the motif. Every other piece of music in the game quotes it: the Rampage B section, the Podium
fanfare (in major) and the GameOver jingle (in fragments).

### Rampage: "Rex Rampage" (the last 30 s of every Haunt Cycle; SHOULD tier, like the Haunt Cycle in GDD 1)
At 160 BPM a bar is 1.5 s, so 20 bars are exactly 30 s. The client starts the track on `RampageStart` (270 s, 4:30) with `fade = 0.3`, so the
**STOMP section lands on the final 6 seconds of the cycle** and works as an audible countdown to the Podium.

| Bars | Section | Chords | What happens |
|------|---------|--------|--------------|
| 1-8 | **A: Rex motif** | Dm, Dm, Bb, A (x2) | The Rex brass plays the motif `D2 . D2 . Eb2 _ D2 . . . C2 . D2 _ _ _` (the Eb is the menace). The alarm lead plays `A5 _ D6 _ C6 . A5 . Bb5 _ A5 . G5 . A5 .`. Four-on-the-floor kick, crash on bar 1. |
| 9-16 | **B: chase** | Gm, Eb, Bb, A (x2) | The Calm hook comes back on a detuned saw, faster and higher (the same valley, now in danger). A low tom "stomp" on beat 4 of every second bar is the Rex's footsteps. |
| 17-20 | **C: STOMP (the final 6 s)** | A pedal | Drums strip to kick plus floor toms on every beat. The riser climbs for 4 bars, the lead holds A5 with wide vibrato, and bar 20 has a 16th snare roll. It ends on an A-major stab that resolves into the D-major Podium fanfare (or back to bar 1 if Rampage overruns). |

### One-shot musical cues (played with `Sfx.Play`, not looped)
| Key (`AudioIds.Sfx`) | Event | Length (s) | Character |
|-----|--------|------------|-----------|
| `Podium` | `CycleEnd` at 300 s (Medals + Podium, 8 s) | 5.5 | The Calm hook in **D major** (`D5 F#5 A5 . G5 F#5 A5 _ D6 ...`) on detuned brass, with timpani toms on D2 and A2, a crash, a sparkle arpeggio, and a final D-major chord with a ghost "ooo" ring-out. |
| `GameOver` | `GameOver` (the last ball drained), before the results hub | 2.0 | A gentle "wah-wah": triangle A4, F4, D4, each sliding down -1 st with vibrato, over a soft tar gloop. Sad-cute, not punishing. |

### How the music follows the game (GDD 12.1: the cycle is 308 s)
`Sfx.SetMusic({ speed: number?, volume: number?, fade: number? })` is the accepted lib addition (REQUEST 1, owned by
the gameplay-engineer). Until it exists, every `Sfx.SetMusic` call below is skipped and the music just doesn't bend.

| Event | Music call | Notes |
|-------|-----------|-------|
| Join / `CyclePhase(Calm)` (0-120 s) | `Sfx.PlayMusic("Calm", { volume = 0.3, fade = 1.5 })` | `IntroSwoop` plays over it. |
| **`SurgeStart`** (120 s, Ghost Surge, everything x2) | `Sfx.SetMusic({ speed = 1.122, fade = 0.6 })`: Calm at +2 semitones and 143.6 BPM (E minor). Plus the Surge stinger (events table). | No extra upload. Without `SetMusic`, the Surge is the stinger plus the fog. Game-1 clients get the Surge too (the world runs for them). |
| `SurgeEnd` (140 s) | `Sfx.SetMusic({ speed = 1.0, fade = 1.0 })` | |
| `CyclePhase(Rising)` (140-270 s) | Calm stays at 1.0 | The rumble range grows to 65, which carries the tension. |
| `RampageWarning` (265 s) | No music change; the rumble cue (events table) | Not for game-1 clients. |
| **`RampageStart`** (270 s) | `Sfx.PlayMusic("Rampage", { volume = 0.38, fade = 0.3 })` | Fallback while `Rampage` isn't uploaded: `Sfx.SetMusic({ speed = 1.189, fade = 0.3 })` on Calm (+3 st, 152 BPM). A late joiner's STOMP lands a bar or two off, which is fine. |
| **`CycleEnd`** (300 s; `Podium` follows if there are 2 or more players) | `Sfx.StopMusic(0.4)`, then `Sfx.Play("Podium", { volume = 0.8 })` | It's the cycle-end fanfare for solo players too (their medal summary). Fallback while `Podium` is missing: `Sting` pitch 1.0, then `Sting` pitch 1.335 at +0.6 s, both at volume 0.7. |
| `CyclePhase(Calm)` (308 s, restart) | `Sfx.PlayMusic("Calm", { volume = 0.3, fade = 1.5 })`; also `Sfx.SetMusic({ speed = 1.0, fade = 0 })` to reset the fallback speed | |
| Results hub (`GameOver` until the next `GameStart`) | `Sfx.SetMusic({ volume = 0.2, fade = 0.5 })`; back to 0.3 (or 0.38 in Rampage) on `GameStart` | The hub is per player, but the cycle is server-wide. If Rampage starts while a player is in the hub, they hear it too, which is bait to press PLAY AGAIN. |
| **Game-1 clients** (GDD 0 item 3, 23) | They ignore `RampageWarning`, `RampageStart`, `CycleEnd` and `Podium` for music: **Calm plays through the whole cycle**, with no Rampage track, no roar, no fanfare and no stop. They do get the Surge speed-up. | Music never announces a Rex they can't see. Their only Rex is the private Rex Echo (events table). |

## Sound effects

### Upload budget and priority
The group key's monthly audio upload limit is unknown. There are **20 distinct files** in 3 tiers, matched to the GDD
scope tiers (GDD 1). Upload them in the order below and stop at the first quota error. Every SHOULD and COULD sound
has a **fallback built from MUST sounds**, so the game sounds complete with only the MUST tier. The code picks the
fallback with `Sfx.Has(name)`.

- **MUST (10 files, including the Calm loop):** upload in this order: `Reveal`, `Anticipate`, `Ding`, `Flip`, `Calm`,
  `Catch`, `Drain`, `Roar`, `Potion`, `Sting`.
- **SHOULD (6):** `Rumble`, `Rampage`, `Whoosh`, `Chime`, `Podium`, `GameOver`. `Rampage` and `Podium` belong to the
  Haunt Cycle, and the Spine Ramp's `Whoosh` to the ramp, which are all Should in GDD 1.
- **COULD (4):** `SurgeRiser`, `NewBest`, `EggCrack`, `Lantern`.

**Pitch is PlaybackSpeed.** `Sfx.Play(name, { pitch = p })` sets `Sound.PlaybackSpeed`, so a sound at pitch p also
lasts length/p. The tonal sounds (`Ding`, `Chime`, `Catch`, `Reveal`, `Sting`) only use whole semitone steps, so
they stay in tune with the music and with each other. Bell layers on rewards lean toward D major (D plus F#) on
purpose. The noisy sounds (`Flip`, `Roar`, `Rumble`, `Potion`, `Whoosh`, `Drain`, `Anticipate`) use free values.
0.5 = -12 st, 0.667 = -7 st, 0.749 = -5, 0.841 = -3, 0.891 = -2, 0.944 = -1, 1.06 = +1, 1.122 = +2, 1.189 = +3,
1.26 = +4, 1.335 = +5, 1.498 = +7, 2.0 = +12, 2.245 = +14, 2.378 = +15, 2.52 = +16, 2.997 = +19, 4.0 = +24.

### The asset table (one row per uploaded file)
`export()` normalises every file to -1 dBFS, so relative loudness is set only by the `volume` in the events table.

| Key | File | Length (s) | Character and synth recipe | Tier |
|-----|------|------------|----------------------------|------|
| `Calm` (Music) | `calm.ogg` | 45.0 | See Music | MUST |
| `Reveal` | `reveal.ogg` | 0.9 | **The best second in the game.** A "POOF + wheee-OOO!" Recipe: 0-60 ms a `bandpass_noise(800, 4000)` puff plus a `drum("kick")` thump at 0.5; a ghost squeal of triangle + sine (detune 15) sliding A4 up to A5 (`slide=+12`) with vibrato (7 Hz, 0.4 st) over 0.5 s; from 0.2 s, a bell tail of sines on D6 and A6 decaying to 0.9 s. `reverb(0.3)`. Pitched per tier (GDD 10.5). | MUST |
| `Anticipate` | `anticipate.ogg` | 0.35 | GDD 10.5 step 1: "a generic shimmer plus a rising whoosh" that covers the server round trip. A `highpass(noise, 4000)` shimmer with a 3 Hz wobble, plus a noise band sweeping up from 600 to 3000 Hz, plus a quiet sine glissando A5 to A6 with vibrato. A 20 ms attack, rising to the end, then a 50 ms tail, so the `Reveal` POOF lands on its peak. It's also the footprints whisper at low pitch. | MUST |
| `Ding` | `ding.ogg` | 0.4 | The skull-bumper bell. A sine on D6 with a 2.76x inharmonic partial at 0.25 (a bell), a triangle on D5 at 0.3 for body, a 4 ms `highpass(noise, 3000)` click, and a 60 ms sine thump sliding 140 to 60 Hz. `a=0.001`, decay 0.3 s, `drive(1.5)`. It's also the game's all-purpose "tick" at high pitch. | MUST |
| `Flip` | `flip.ogg` | 0.2 | A bone "TOK" plus air. `sweep(260, 90, 0.12, "triangle", decay=30)`, an 8 ms `bandpass_noise(2000, 6000)` click, and a 120 ms `bandpass_noise(400, 1500)` with a sin² envelope at 0.3. Also the catapult ratchet, the UI click and cracks. | MUST |
| `Catch` | `catch.ogg` | 0.7 | "Ghost in a jar." A 60 ms sine "fwip" sliding D7 down to D6 (suction), then a square (duty 0.25) arpeggio D5-F5-A5-D6 at 35 ms per note, then sine bells on D6 and A6 ringing to 0.7 s, plus 3 quiet `hat` sparkles. | MUST |
| `Drain` | `drain.ogg` | 1.1 | The Tar Pit "GLOOP." A sine sliding from 300 to 70 Hz with fast vibrato (14 Hz, 1 st, a bubbly wobble), a `lowpass(noise, 700)` splash with a fast decay, then two bubble plops (sine 200 to 500 Hz, 40 ms) at 0.6 s and 0.85 s. | MUST |
| `Roar` | `roar.ogg` | 1.4 | The Ghost Rex: a cartoon "ooo-ROAR." A saw sliding 110 to 70 Hz (`slide=-7`) with vibrato (9 Hz, 0.8 st), detune 25, lowpass 1200; `lowpass(noise, 600)` growl at 0.4; a 55 Hz sine sub; and a ghost overtone (triangle 440 to 330 Hz, vibrato, gain 0.2). Then `drive(3)`. Envelope: attack 0.08 s, hold 0.8 s, release 0.5 s. Spooky-cute, never gory. | MUST |
| `Potion` | `potion.ogg` | 1.0 | "Glug-glug-WHOOMP." Two bubble blips (sine sliding up 300 to 600 Hz, 50 ms) at 0 and 0.12 s, then a 0.7 s swell: a saw sweeping 150 to 600 Hz with a 6 Hz vibrato wobble, lowpass 1500, plus noise. **One file for both potions:** pitch 0.749 is a deep GIANT "WHOOMP", and pitch 1.498 is a chipmunk "wheep" for SHRINK. | MUST |
| `Sting` | `sting.ogg` | 1.6 | The big-win sting. A **D-major** brass stab (D5+F#5+A5, saw, detune 12, lowpass 2500, a=0.01) with a `drum("kick", 1.2)` and a `drum("crash")`, then a sparkle cascade of square (duty 0.125) notes D6-F#6-A6-D7 at 40 ms per note, then the chord rings out. `reverb(0.3)`. At pitch 1.0 it's the **Golden sting**; at 0.749 it's the **Shadow sting** (GDD 10.5). | MUST |
| `Rumble` | `rumble.ogg` | 1.6 | The Rex is near (the hint ladder's danger cue). **The first stomp hits at 0 ms with a 10 ms attack**, because the rumble band can be crossed in about 0.3 s (GDD 0 item 5), so the very first frame must be audible. Two stomp thumps (`drum("tom", pitch=45)`) at 0.0 and 0.8 s, a 38 + 55 Hz sine bed (fades in over 0.15 s), and **a 150-300 Hz `bandpass_noise` "debris rattle" so phone speakers hear it** (phones can't play 40 Hz). Fades out over 0.4 s, so re-triggers overlap smoothly. | SHOULD |
| `Rampage` (Music) | `rampage.ogg` | 30.0 | See Music | SHOULD |
| `Whoosh` | `whoosh.ogg` | 0.9 | The Spine Ramp ride through the skull's jaws. A noise band sweeping upward (crossfaded `bandpass_noise` layers: 400-1200, 1200-3000 and 3000-7000) under a sin² envelope peaking at 0.35 s, a hollow sine "ooo" sliding 300 to 600 Hz at gain 0.2, then a short `delay(0.09, 0.3, 0.25)` "throat" echo. | SHOULD |
| `Chime` | `chime.ogg` | 0.6 | The rollover chime: three bells D6, F6 and A6 at 60 ms apart (sine plus a 2.76x partial), with a soft `hat` shimmer. | SHOULD |
| `Podium` | `podium.ogg` | 5.5 | See Music | SHOULD |
| `GameOver` | `gameover.ogg` | 2.0 | See Music | SHOULD |
| `SurgeRiser` | `surge.ogg` | 2.0 | A detuned saw sweeping 110 to 880 Hz under a snare roll accelerating from 8ths to 32nds, ending on a crash and a ghost "OOO" (sine, vibrato). | COULD |
| `NewBest` | `newbest.ogg` | 2.2 | The hook motif in **D major** as a fast square-lead jingle (`D5 F#5 A5 . G5 F#5 A5 _ D6`), with a crash and a sparkle arpeggio. | COULD |
| `EggCrack` | `eggcrack.ogg` | 0.35 | Two sharp cracks (`bandpass_noise(1500, 6000)`, 5 ms) 60 ms apart, then a shell rattle (three 20 ms noise ticks). | COULD |
| `Lantern` | `lantern.ogg` | 1.2 | "FWOOM, light." A low sine swell (D3) under a bell bloom D5-A5-D6 and a soft upward noise whoosh. | COULD |

### The events table (GDD section 20 events, with exact pitch, volume, 2D/3D and fallback)
Volumes are `Sound.Volume` (the lib default is 0.6). **2D** means no `parent` (SoundService). **3D** means
`parent = <part>`. "+0.1 s" means `task.delay(0.1, ...)`. "rnd 0.97-1.03" means a random pitch in that range on every
play. The fallback is used when the named SHOULD or COULD sound isn't uploaded or approved (`Sfx.Has` is false); "-"
means every sound in the row is MUST. Events not listed here (`GhostFlee`, `GhostFade`, `RexRespawn`, `JackpotUpdate`,
`BallRescue`, `GameStart`, `OnboardStep`, `NextGoal`, `AfkOn`/`AfkOff`, `InviteOpened`, `FlipRelease`) are silent on purpose.

**Table and ball** (your own ball only, always 2D)

| Event | Sound(s): pitch, volume | Fallback |
|-------|-------------------------|----------|
| `IntroSwoop` | `Whoosh` pitch 0.6, volume 0.6; at the Rex flicker (+1.8 s), `Reveal` pitch 1.0, volume 0.5 | Drop the Whoosh |
| `ChargeStart`, then every 0.1 s while charging | `Flip` volume 0.3, pitch = 0.6 + 0.6 × charge (a catapult ratchet). The meter fills **0 → 1 in 1.0 s** (GDD 5.6), so that's 10 clicks rising from 0.6 to 1.2. In game 1's first launch it fills in 1.6 s, so 16 clicks over the same pitch range. At charge 1 the clicks stop (the meter holds). | - |
| `ChargeInWindow` (once per entry) | `Ding` pitch 2.0, volume 0.4 | - |
| `Launch` (and the ball-save auto-launch 0.8 s after `BallSave`) | `Flip` pitch 0.7, volume 0.8; `Whoosh` pitch 1.335, volume 0.5. A release below charge 0.15 does nothing and plays nothing. | Drop the Whoosh |
| `SkillShot` | `Chime` pitch 1.498, volume 0.8; `Catch` pitch 1.335, volume 0.6 at +0.1 s | `Ding` pitches 2.0, 2.378 and 2.997 at 60 ms steps, volume 0.5, plus the Catch |
| `BumperHit` (normal size) | `Ding` by `bumperId`: L pitch 1.0, Nest (middle) 1.189, R 1.498 (the D-minor triad, so a combo plays an arpeggio). Volume 0.55 | - |
| `BumperHit` (`giant`) | The same pitches × 0.749, volume 0.8, plus `Flip` pitch 0.6, volume 0.4 for weight | - |
| `BumperHit` (`tiny`) | The same pitches × 1.498, volume 0.4 | - |
| `SlingHit` | `Flip` pitch 1.3, volume 0.5; `Ding` pitch 0.667, volume 0.35 | - |
| `Flip` | `Flip` pitch rnd 0.97-1.03, volume 0.5 | - |
| **`PerfectFlip`** | `Flip` pitch 1.0, volume 0.6; `Ding` pitch 2.0, volume 0.45; `Ding` pitch 2.997, volume 0.35 at +0.05 s (a bright "ting-ting!"). When `streak` reaches 3 (a daily challenge), also `Chime` pitch 1.498, volume 0.5 at +0.1 s | Streak 3: `Ding` pitch 4.0, volume 0.3 |
| `LaneLit` | `Chime` pitch by `letterIndex`: 1 → 1.0, 2 → 1.122, 3 → 1.189, 4 → 1.335. Volume 0.55. An already-lit lane (+100) plays `Ding` pitch 2.0, volume 0.25 | `Ding` pitch 2.0, 2.245, 2.378 or 2.997 by letter, volume 0.45 |
| `RoarComplete` | `Chime` pitch 1.0, then `Chime` pitch 1.498 at +0.12 s, both volume 0.7; `Catch` pitch by `newMultiplier` (x2 1.0, x3 1.122, x4 1.26, x5 1.335), volume 0.7 at +0.25 s | `Ding` 2.0, 2.378, 2.997 and 4.0 at 70 ms steps, volume 0.5, plus the Catch |
| `RampEnter` | `Whoosh` pitch 1.0, volume 0.75 (the 1.1 s ride) | `Potion` pitch 1.122, volume 0.3 |
| `RampRun` | `Ding` pitch 1.498, volume 0.5; with `combo`, also `Chime` pitch 1.335, volume 0.6 | Combo: `Ding` pitch 2.0, volume 0.4 |
| `KickbackFire` | `Flip` pitch 0.6, volume 0.7; `Ding` pitch 1.0, volume 0.3. With `silent` (game 1), only the `Flip`: the physical thunk stays, the "reward" bell goes | - |
| `BallSave` | `Chime` pitch 0.749, volume 0.6; `Flip` pitch 0.6, volume 0.5 | `Ding` pitch 1.498, then 2.0 at +0.08 s, volume 0.45 |
| `StuckKick` | `Flip` pitch 0.8, volume 0.4 | - |
| `Drain` | `Drain` pitch 1.0, volume 0.8 | - |
| `ExtraBall` | `Catch` pitch 1.26, volume 0.7; `Ding` pitch 2.0, volume 0.4 at +0.1 s | - |
| `GameOver` | `Drain` pitch 0.749, volume 0.8; `GameOver` pitch 1.0, volume 0.7 at +0.3 s | Drain only |
| `NewBest` | `NewBest` pitch 1.0, volume 0.85 | `Sting` pitch 1.122, volume 0.85 |

**Ghosts: the hint ladder** (GDD 10.3; all distances from your ball's surface)

| Event | Sound(s): pitch, volume, 2D/3D | Fallback |
|-------|--------------------------------|----------|
| Footprints over 60 studs | Silent: the faint prints are visual only | - |
| `FootprintsNear(warm)` (once per ghost, inside 60) | `Anticipate` pitch 0.667 (plain) or 0.841 (warm), volume 0.2, **3D on the ghost's newest print**. At most one per 0.6 s. It's the same sound as the reveal anticipation, slower and quieter, so players learn "that whisper means a ghost". | - |
| **`RexRumble(c)`** (inside **50** in Calm, **65** in Rising and Rampage; continuous) | `Rumble`, **2D**, with **volume = 0.35 + 0.55·c** and **pitch = 0.9 + 0.2·c**. Trigger rule: play **at once** the frame `c` first goes above 0; re-trigger **every 1.0 s** while `c > 0`; and also re-trigger at once whenever `c` has risen by 0.35 or more since the last trigger (with a 0.25 s minimum gap). Recommended: `c = clamp((range - d) / (range - 25), 0, 1)`, so `c` reaches 1 at the reveal edge. | `Roar` pitch 0.45, volume 0.1 + 0.35·c, with the same trigger rule but every 2.0 s |

**Why the rumble rule changed.** With the GDD's bands, a ball at 100-150 studs/s crosses from 50 (or 65) to 25 in
about 0.2-0.3 s. A 1.5 s repeat would never escalate in time, and a faded-in onset would arrive after the reveal. So
the first trigger is the warning: the stomp at 0 ms is loud even at the band's edge (volume 0.35 at `c = 0`). The jump
rule makes a fast approach sound like 2-3 rapid stomps rising in pitch. The 1.0 s cadence is for a slow approach or a
nearby Rex: about one stomp a second.

**Ghosts: the reveal ladder** (GDD 10.5, "the best second in the game")

| Event | Sound(s) | Fallback |
|-------|----------|----------|
| `RevealAnticipation` (your ball enters 25) | `Anticipate` pitch 1.0, volume 0.5, 2D. It covers the server round trip of about 0.1 s, so the `Reveal` lands on its peak. | - |
| `GhostReveal` with `witnessLevel = full` | The tier ladder below, **2D** | - |
| `GhostReveal` with `witnessLevel = lite` (within 60) | `Reveal` at the tier pitch, at **half** the tier volume, **3D on the ghost**. No bells and no sting (GDD 10.5: "the burst and sound only, at half volume, 3D"). | - |
| `GhostReveal` with `witnessLevel = none` | Silent | - |

The reveal is graded on three axes at once, exactly as in GDD 10.5. The squeal's pitch rises with the tier, bell
layers arrive from Rare upward, and Golden and Shadow add their sting 0.12 s later, so the squeal reads first and
then the boom lands. **Shadow breaks the ladder on purpose:** its squeal drops deep and eerie under a darker sting and
a sub growl. After five tiers of "higher means better", the rarest ghost sounds *different*. The slow motion (Moon and
above) is visual only, so the sounds play at normal speed.

| Tier | `Reveal` pitch / volume | Layers (GDD 10.5 "stinger") |
|------|-------------------------|-----------------------------|
| Fog | 0.841 / 0.45 | none |
| Moss | 0.944 / 0.5 | none |
| Bone (Rare) | 1.0 / 0.6 | **bell layer:** `Ding` pitch 2.0, volume 0.3 at +0.05 s |
| Moon (Epic) | 1.122 / 0.7 | **2 bells:** `Ding` pitch 2.0 at +0.05 s and 2.52 at +0.1 s, volume 0.35 |
| Ember (Legendary) | 1.26 / 0.8 | **3 bells:** the Moon bells plus `Ding` pitch 2.997, volume 0.4 at +0.15 s |
| Golden | 1.498 / 0.9 | **Golden sting:** `Sting` pitch 1.0, volume 0.9 at +0.12 s |
| Shadow (Mythic) | **0.667** / 1.0 | **Shadow sting** + **sub growl:** `Sting` pitch 0.749, volume 1.0 at +0.12 s; `Roar` pitch 0.6, volume 0.35 |

**Ghosts: catches, companions and the rest**

| Event | Sound(s): pitch, volume, 2D/3D | Fallback |
|-------|--------------------------------|----------|
| `GhostCatch` (yours) | `Catch` pitch by tier: Fog 0.891, Moss 0.944, Bone 1.0, Moon 1.06, Ember 1.122, Golden 1.26, Shadow 1.335. Volume 0.7, 2D | - |
| `Assist` | `Catch` pitch 1.498, volume 0.4, 2D (a lighter "you too!" ping) | - |
| `CompanionSparkle` (same species, GDD 13.3) | **Silent**, as the GDD specifies: the sparkle and the +1 are visual only | - |
| `CompanionChirp(slot, tier)` | `Catch` pitch 2.0, volume 0.25, 2D. If 2 or 3 companions chirp on one event, stagger them 0.08 s apart at pitches 2.0, 2.378 and 2.997 (a little chord) | - |
| `SquadMatch` (once per event) | `Catch` pitch 2.0, volume 0.4; `Chime` pitch 1.498, volume 0.6 at +0.1 s. It replaces any chirps on the same event | `Ding` pitch 2.0 and 2.997 at +0.1 and +0.15 s, volume 0.4 |
| `MasteryStar` | `Catch` pitch 1.26, volume 0.6 | - |
| `IndexNew` (played when it's shown; in game 1 it's queued until the hub) | `Catch` pitch 1.335, volume 0.6; `Ding` pitch 2.0, volume 0.35 at +0.1 s | - |
| `LureSpawn` | `Anticipate` pitch 1.26, volume 0.5; `Ding` pitch 2.52, volume 0.3 at +0.15 s | - |
| `ServerBanner(Golden / Shadow)` (everyone except the catcher and game-1 clients) | `Sting` pitch 1.0 (Golden) or 0.749 (Shadow), volume 0.45, 2D | - |
| `ServerBanner(RexBonk / CrownSteal)` | `Sting` pitch 1.0, volume 0.4, 2D (the people involved already hear their own sounds) | - |
| `LanternUse` | `Lantern` pitch 1.0, volume 0.7 | `Potion` pitch 1.0, volume 0.4, plus `Ding` pitch 1.498, volume 0.4 |
| `LanternGain` | `Ding` pitch 1.498, then 2.0 at +0.08 s, volume 0.4 | - |

**The Ghost Rex** (`all except game 1`: game-1 clients never play any row in this table except the Rex Echo rows)

| Event | Sound(s): pitch, volume, 2D/3D | Fallback |
|-------|--------------------------------|----------|
| `RexReveal` | For balls within 25: `Roar` pitch 1.0, volume 0.9, 2D. For everyone else: `Roar` pitch 1.0, volume 0.4, **3D on the Rex** | - |
| `RexLunge` | Silent (the reveal's roar covers it) | - |
| `Gulp` (the victim) | `Drain` pitch 1.498, volume 0.6 (the gulp) | - |
| `Gulp` (everyone else) | `Drain` pitch 1.498, volume 0.3, 3D on the Rex | - |
| `GulpSpit` (the victim) | `Whoosh` pitch 0.749, volume 0.7; `Flip` pitch 0.6, volume 0.5 | `Potion` pitch 1.335, volume 0.4, plus the Flip |
| **`RexBonk`** (the bonker) | `Ding` pitch 0.5, volume 1.0 (a huge BONK); `Roar` pitch 1.4, volume 0.7 (a cartoon yelp); `Sting` pitch 1.0, volume 1.0 at +0.15 s. With `rampage` (jackpot x2), also `Sting` pitch 1.498, volume 0.7 at +0.5 s | - |
| `RexBonk` (everyone else) | `Ding` pitch 0.5, volume 0.5, 3D on the Rex (plus the `ServerBanner` sting) | - |
| `RexRescue` (the rescued ball) | `Ding` pitch 1.498, volume 0.5; `Catch` pitch 1.335, volume 0.6 at +0.1 s | - |
| `RexEchoAppear` (game 1 only, private) | `Roar` pitch 1.0, volume 0.9, 2D. While it approaches, the client runs the same `Rumble` rule as `RexRumble` using its distance to the Echo, so the tutorial teaches "rumble means Rex" | Rumble fallback as above |
| `RexEchoBonk` (game 1 only) | Exactly like `RexBonk` for the bonker (without the Rampage extra). The new player's biggest moment must sound like the real thing | - |

**Potions and the Nest**

| Event | Sound(s): pitch, volume, 2D/3D | Fallback |
|-------|--------------------------------|----------|
| `PotionSpawn` | `Potion` pitch 2.0, volume 0.2, **3D on the pedestal** (a small bubble that starts the race) | - |
| `PotionGrow` (self) | `Potion` pitch 0.749, volume 0.85, 2D. It plays on the client's touch, under the 0.25 s glug animation (GDD 11.1) | - |
| `PotionMegaGrow` (self) | `Potion` pitch 0.6, volume 1.0; `Ding` pitch 0.749, volume 0.5 | - |
| `PotionShrink` (self) | `Potion` pitch 1.498, volume 0.7 | - |
| `PotionGrow` / `PotionShrink` / `PotionMegaGrow` (others) | The same pitch, volume 0.3, 3D on their orb | - |
| `PotionDenied` | `Drain` pitch 2.0, volume 0.3 (a fizzle) | - |
| `SizeWarning` (the last **2 s** of GROW, MEGA GROW or SHRINK, GDD 5.11) | `Ding` pitch 2.0, volume 0.25, every 0.5 s (4 ticks), in step with the blinking timer ring | - |
| `SizeEnd` | `Flip` pitch 0.6, volume 0.4 (a "pop") | - |
| `GiantShove` / `Shoved` | `Ding` pitch 0.5: the giant hears it at volume 0.5 (2D), the shoved player at 0.6 (2D), and others 3D at 0.3 | - |
| `EyeEnter` | `Whoosh` pitch 1.5, volume 0.5 (sucked into the eye socket) | `Potion` pitch 1.6, volume 0.4 |
| `EggCrack(index, reward)` | `EggCrack` pitch rnd 0.95-1.05, volume 0.7, then the reward at +0.2 s: +25 Fossils → `Catch` 1.0; +1 LANTERN → `Ding` 1.498 then 2.0; MEGA GROW → `Potion` 0.6; +1 ball → `Catch` 1.26 plus `Ding` 2.0. Reward volume 0.7 | `Flip` pitch 1.6, then 1.3 at +0.06 s, volume 0.6 |
| `NestExit` | `Flip` pitch 0.7, volume 0.6; `Whoosh` pitch 1.2, volume 0.5 | Drop the Whoosh |

**Cycle and social**

| Event | Sound(s): pitch, volume, 2D/3D | Fallback |
|-------|--------------------------------|----------|
| `SurgeStart` | `SurgeRiser` pitch 1.0, volume 0.7, plus the music speed-up | `Reveal` pitch 0.749, volume 0.6, plus `Whoosh` pitch 0.6, volume 0.6 if Whoosh exists |
| `RampageWarning` (265 s; not game 1) | `Rumble` pitch 0.8, volume 0.6, 2D | `Roar` pitch 0.6, volume 0.4 |
| `RampageStart` (270 s; not game 1) | `Roar` pitch 0.85, volume 1.0, 2D, plus the music switch | - |
| `RampageEnd` | Nothing extra: the Rampage track's STOMP section ends on the cycle | - |
| `MedalEarned(tier)` | Bronze `Chime` pitch 0.841; Silver `Chime` 1.0; Gold `Chime` 1.26 plus `Sting` 1.26 at volume 0.6. Volume 0.75 | `Catch` at the same pitch |
| `CycleEnd` / `Podium` | See "How the music follows the game" | - |
| `CrownAppear` | `Ding` pitch 1.0, then 1.498 at +0.08 s, volume 0.35 | - |
| `CrownGain` (you) | `Ding` pitch 1.0, 1.498 and 2.0 at 0.08 s steps, volume 0.4 | - |
| `CrownLost` (you, without a steal) | `Ding` pitch 1.498, then 1.0 at +0.08 s, volume 0.3 | - |
| `CrownSteal` (the thief) | `Ding` pitch 0.5, volume 0.9; `Sting` pitch 0.891, volume 0.9 at +0.1 s | - |
| `CrownSteal` (the victim) | `Drain` pitch 1.335, volume 0.5 (a "bloop") | - |
| `CrownSteal` (everyone else) | `Ding` pitch 0.5, volume 0.5, 3D on the victim's orb | - |
| `CrownShield` (the victim) | `Ding` pitch 1.498, volume 0.3 | - |
| `FriendBoost` | `Catch` pitch 1.122, volume 0.4 | - |

**Hub and meta** (all 2D)

| Event | Sound(s): pitch, volume | Fallback |
|-------|-------------------------|----------|
| `FossilsEarned` (each count-up line) | `Ding` volume 0.15, pitch rising from 2.0 to 3.0 over the count, at most one per 0.05 s; each finished line plays `Flip` pitch 1.2, volume 0.3 | - |
| `FirstGameBonus` / `WelcomeBonus` | `Catch` pitch 1.0, volume 0.6 | - |
| `ShopUnlocked` | `Catch` pitch 1.122, volume 0.7; `Ding` pitch 2.52, volume 0.35 at +0.1 s | - |
| `ShopBuy` | `Catch` pitch 0.841, volume 0.7; `Ding` pitch 2.0, volume 0.4 at +0.1 s | - |
| `Equip` / `CompanionEquip` | `Flip` pitch 1.5, volume 0.35; `Ding` pitch 2.0, volume 0.25 (companions: `Catch` pitch 2.0, volume 0.3, its first chirp) | - |
| `IndexSkinUnlocked` | `Sting` pitch 1.26, volume 0.6 | - |
| `StreakClaim` | `Flip` pitch 0.7, volume 0.6 (the lid); `Catch` pitch 1.0, volume 0.7 at +0.15 s | - |
| `ChallengeTick` | `Ding` pitch 2.378, volume 0.3 | - |
| `ChallengeDone` | `Catch` pitch 1.122, volume 0.6 | - |
| `ChallengesAllDone` | `Sting` pitch 1.122, volume 0.7 | - |
| `TutorialPrompt` | `Ding` pitch 2.0, volume 0.3 | - |
| Every UI button tap | `Flip` pitch 1.8, volume 0.3 (a small bone click) | - |

## Mix notes

**Levels.** Music sits under everything: Calm at 0.3, Rampage at 0.38, and 0.2 on the hub. Frequent table sounds stay
at 0.3-0.55, so the rare moments (Epic+ reveals, stings, the jackpot at 0.85-1.0) clearly jump out. Loudness tracks
rarity on purpose: the loudest things you ever hear are a Shadow reveal and a Rex Jackpot.

**Twelve balls without noise.**
1. **Only your own ball's table sounds play** (every `C`-source table event in GDD 20 is "self"), always 2D. Other
   players' bumper hits are seen as flashes and never heard, so 12 balls never turn into a wall of dings.
2. **Shared world events are 3D and quieter:** lite reveals (half volume, on the ghost), other players' gulps,
   bonks, potions and crown steals (0.3-0.5, on the Rex or the orb). Server-wide banners are 2D at 0.4-0.45.
3. **3D rolloff** (part of the accepted REQUEST 1): when `Sfx.Play` gets a BasePart as `parent`, it sets
   `RollOffMode = Enum.RollOffMode.InverseTapered`, `RollOffMinDistance = 15` and `RollOffMaxDistance = 120`. The
   table is 196 × 320 studs, so far-away events fade out.
4. **Per-sound caps** (the client audio wrapper, owned by the ui-engineer): at most 3 overlapping `Ding`, 2 `Flip`,
   2 `Reveal` and 2 `Rumble`; a 50 ms minimum gap per sound name (`Flip` 60 ms; the ratchet and count-up are
   exempt, as they're already paced); at most 16 voices in total. When a cap is hit, drop the new sound, never the
   old one.

**Ducking** (with `Sfx.SetMusic`). On `Sting` and on Epic+ reveals: `Sfx.SetMusic({ volume = 0.4 × current, fade = 0.1 })`,
then back to the current level after 1.5 s with `fade = 0.5`. On `GameOver`: duck to 50% until the hub, then 0.2.
Without `SetMusic`, nothing ducks, and the levels above are set so the game still reads.

**Silent-safe.** Every call goes through `lib/Sfx`, so an ID of 0 or one still in moderation plays nothing. The
game must work completely without sound: the camera shake carries the rumble, and the visuals carry the reveal.

**Phase 4 listening checks.** Notes stay in D minor (Rampage also allows Eb), and wins resolve to D major. The loop
seams must be inaudible (render twice back to back and listen at the join). There must be no clipping before
normalisation (keep the summed peak under about 1.5 before `export`). The rumble must be audible on a phone-like
band (play it through `highpass(x, 150)` and check it still reads), and its first stomp must peak within 20 ms.

## Code dependencies (REQUEST 1: accepted)
- **The gameplay-engineer (`lib/Sfx`, Phase 3/4)** adds:
  - `Sfx.SetMusic({ speed: number?, volume: number?, fade: number? })`, which tweens the current music's
    `PlaybackSpeed` and `Volume` over `fade` seconds. It's used for the Ghost Surge (speed 1.122), the Rampage fallback
    (speed 1.189), ducking and the hub dip. It does nothing if no music is playing.
  - The 3D rolloff above, whenever `Sfx.Play`'s `parent` is a BasePart.
- **The ui-engineer (a client audio wrapper in `src/client`)** applies the per-sound caps, the minimum gaps, the
  `Sfx.Has` fallbacks, the delayed layers, the `RexRumble` trigger rule and the game-1 filter from this document.

## Phase 4: render notes (2026-12-07)
`python3 games/001-be-the-pinball/audio/compose.py` renders all 20 files in about 11 s and prints the table below.
Every music note is checked against the key in code (`check_key`): D natural plus harmonic minor for Calm, plus Eb
for Rampage, and D major for Podium and NewBest. Loops: the decoded `.ogg` files are exactly 45.000 s and 30.000 s,
and played twice back to back, the step at the join (0.11) is below the 99th-percentile step elsewhere (0.15 and 0.25),
so there's no click. Rumble: the first stomp peaks at 9.7 ms, and through a 150 Hz highpass it's still -17.5 dB RMS.

| Key | Dur s | RMS dBFS | Crest dB | Energy 150 Hz-4 kHz | Phone RMS (HP 150 Hz) |
|-----|-------|----------|----------|---------------------|-----------------------|
| Calm | 45.00 | -13.2 | 12.2 | 69% | -14.6 |
| Rampage | 30.00 | -13.5 | 12.5 | 30% | -17.2 |
| Reveal | 0.90 | -11.5 | 10.5 | 92% | -12.0 |
| Anticipate | 0.35 | -15.8 | 14.8 | 80% | -15.9 |
| Ding | 0.40 | -11.6 | 10.6 | 98% | -11.8 |
| Flip | 0.20 | -19.8 | 18.8 | 91% | -21.1 |
| Catch | 0.70 | -15.0 | 14.0 | 75% | -16.1 |
| Drain | 1.10 | -13.8 | 12.8 | 86% | -15.6 |
| Roar | 1.40 | -6.6 | 5.6 | 45% | -9.6 |
| Potion | 1.00 | -12.7 | 11.7 | 98% | -13.4 |
| Sting | 1.60 | -9.1 | 8.1 | 67% | -10.4 |
| Rumble | 1.60 | -12.3 | 11.3 | 22% | -17.4 |
| Whoosh | 0.90 | -14.9 | 13.9 | 89% | -15.3 |
| Chime | 0.60 | -15.5 | 14.5 | 99% | -15.6 |
| Podium | 5.50 | -11.2 | 10.2 | 40% | -13.7 |
| GameOver | 2.00 | -11.2 | 10.2 | 99% | -12.2 |
| SurgeRiser | 2.00 | -10.4 | 9.4 | 50% | -11.0 |
| NewBest | 2.20 | -9.7 | 8.7 | 49% | -11.4 |
| EggCrack | 0.35 | -23.6 | 22.6 | 74% | -23.8 |
| Lantern | 1.20 | -16.0 | 15.0 | 80% | -16.8 |

Every file peaks at -1 dBFS (`export` normalises). The short clicks (`Flip`, `EggCrack`) have a low RMS because
they're mostly a transient, which is the intent. Their peaks carry them.

**What changed from the plan while composing** (all small, none change a key, length, pitch or event):
- **Calm:** a quiet square "edge" (duty 0.25, lowpass 3.5 kHz) doubles the triangle ghost lead, so the hook reads on
  phone speakers. Bar 8 (the second ending) splits A | Dm, and the melody lands on D6. The bass plays half-time in
  bars 9-12, under the half-time drums. A low wind bed runs under the A sections, with the planned swell in bars 9-12.
- **Rampage:** the Rex brass motif sits at D3, an octave above the plan, so it doesn't muddy the 8th-note bass. It
  follows the chords: the Bb bar plays it on Bb, and the A bar uses Bb as the Phrygian "sting" over A. The Calm hook in
  B is reshaped onto Gm, Eb, Bb and A (the same "up-up, down-down" contour). The A-major stab is on beat 4 of bar 20.
- **Roar:** the ghost "ooo" leads in for 0.18 s, then the ROAR. A 450-1300 Hz "AW" formant was added and the sub
  lowered, so it isn't just sub-bass.
- **Flip:** a short 1.05 kHz hollow knock was added (the "TOK" on phones).
- **Rumble:** the stomp sub was lowered, with a 300-900 Hz debris crunch on each stomp and a soft limiter, so phones hear it.
- **Sting:** a D4 under the D-major stab, a kick highpassed at 90 Hz, and a soft limiter, so the chord is loud and not the crash.
- Music, `Sting`, `Podium`, `NewBest` and `SurgeRiser` go through a gentle tanh limiter before normalising, so a single
  kick or crash doesn't set the peak and leave everything else quiet.

## Phase 4B event audit (2026-12-07)
Checked against the built game: every server `Net.send`/`broadcast` name, every client `Bus.Fire`, and every
`Ctx.on`/`Audio.Ui` in `src/client/UI/Audio.luau`. Every row in the events tables above has a live sender (the sim
events `Launch`, `PerfectFlip`, `IntroSwoop`, `NestExit` come from `Table/Reporter`, `Table/Intro` and `Table/Nest`;
`PotionGrow/Shrink/MegaGrow` from `Potions`; `CompanionChirp`/`SquadMatch` from `Collection`; the hub rows go through
`Audio.Ui`). No sound plays for an event that no longer exists. No new files are needed: the additions below reuse
uploaded sounds.

| Event | Sound(s): pitch, volume, 2D/3D | Tier | Why |
|-------|--------------------------------|------|-----|
| `Audio.Ui("Error")` (a refused hub action) | `Drain` pitch 2.0, volume 0.3 (the `PotionDenied` fizzle) | Built | Already wired; documented here |
| `GhostFlee` (your revealed ghost starts running) | `Whoosh` pitch 1.6, volume 0.3, 3D on the ghost | SHOULD | Starts the chase: "it's running, go!" |
| `GhostFade` (an uncaught ghost you revealed is gone) | `Drain` pitch 1.8, volume 0.25, 2D (a soft "bloop", the one that got away) | SHOULD | The miss is currently silent, so the 8 s window has no ending |
| `NestDenied` (kicked back out of the eye) | `Drain` pitch 2.0, volume 0.3, plus `Flip` pitch 0.7, volume 0.5 | SHOULD | Same family as `PotionDenied`; the kick needs a thunk |
| `KickbackArmed` | **Silent** (revised in Phase 6 round 1). Re-arming after `RoarComplete` is already covered by the ROAR fanfare; the other re-arms are the hidden stale/cap rules, so a ding there would sound random | - | A ding there tells the player nothing |
| `BallRescue` / `BallReset` | `Flip` pitch 0.8, volume 0.4 (like `StuckKick`) | COULD | The ball teleports to the plunger; a thunk explains it |
| `RexRespawn`, `RampExit`, `GateReturn`, `SizeApplied`, `LaneRoll`, `FlipHit`, `GhostGone` | Silent on purpose | - | Covered by the rumble ladder, the ramp's `RampRun`, `Flip`, the potion sounds and `LaneLit`/`LaneRelit` |

## Upload log
All 20 files were uploaded on 2026-12-07 in tier order, group-owned (`scripts/upload_asset.py`). No quota or
permission errors. The status is what `--status` reported at the final check.

| Name | File | Tier | Asset ID | Uploaded (UTC) | Status |
|------|------|------|----------|----------------|--------|
| Reveal | `audio/reveal.ogg` | MUST | 117713843285912 | 2026-12-07 08:03:36 | Approved (checked 20:13 UTC) |
| Anticipate | `audio/anticipate.ogg` | MUST | 131960590386947 | 2026-12-07 08:03:43 | Approved (checked 20:13 UTC) |
| Ding | `audio/ding.ogg` | MUST | 124363942594324 | 2026-12-07 08:03:47 | Approved (checked 20:13 UTC) |
| Flip | `audio/flip.ogg` | MUST | 79172735061189 | 2026-12-07 08:03:50 | Approved (checked 20:13 UTC) |
| Calm (Music) | `audio/calm.ogg` | MUST | 84662087226994 | 2026-12-07 08:03:54 | Approved (checked 20:13 UTC) |
| Catch | `audio/catch.ogg` | MUST | 104704472056606 | 2026-12-07 08:03:58 | Approved (checked 20:13 UTC) |
| Drain | `audio/drain.ogg` | MUST | 112631394349226 | 2026-12-07 08:04:01 | Approved (checked 20:13 UTC) |
| Roar | `audio/roar.ogg` | MUST | 111248337120372 | 2026-12-07 08:04:05 | Approved (checked 20:13 UTC) |
| Potion | `audio/potion.ogg` | MUST | 106518026114393 | 2026-12-07 08:04:08 | Approved (checked 20:13 UTC) |
| Sting | `audio/sting.ogg` | MUST | 106266442011568 | 2026-12-07 08:04:12 | Approved (checked 20:13 UTC) |
| Rumble | `audio/rumble.ogg` | SHOULD | 112621901332764 | 2026-12-07 08:04:19 | Approved (checked 20:13 UTC) |
| Rampage (Music) | `audio/rampage.ogg` | SHOULD | 106904447210030 | 2026-12-07 08:04:23 | Approved (checked 20:13 UTC) |
| Whoosh | `audio/whoosh.ogg` | SHOULD | 108235262990383 | 2026-12-07 08:04:26 | Approved (checked 20:13 UTC) |
| Chime | `audio/chime.ogg` | SHOULD | 136979302623236 | 2026-12-07 08:04:30 | Approved (checked 20:13 UTC) |
| Podium | `audio/podium.ogg` | SHOULD | 73919744059030 | 2026-12-07 08:04:33 | Approved (checked 20:13 UTC) |
| GameOver | `audio/gameover.ogg` | SHOULD | 133198584163784 | 2026-12-07 08:04:37 | Approved (checked 20:13 UTC) |
| SurgeRiser | `audio/surge.ogg` | COULD | 79765977490101 | 2026-12-07 08:04:43 | Approved (checked 20:13 UTC) |
| NewBest | `audio/newbest.ogg` | COULD | 107465931343079 | 2026-12-07 08:04:47 | Approved (checked 20:13 UTC) |
| EggCrack | `audio/eggcrack.ogg` | COULD | 76793023060730 | 2026-12-07 08:04:51 | Approved (checked 20:13 UTC) |
| Lantern | `audio/lantern.ogg` | COULD | 123210377671192 | 2026-12-07 08:04:54 | Approved (checked 20:13 UTC) |
