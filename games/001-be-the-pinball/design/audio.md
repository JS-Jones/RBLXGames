# Audio plan: Be the Pinball: Ghost Rex

Owner: audio-composer. Phase 2 plan, 2026-12-07. Sources: `design/pitch.md` (Revisions 2 and 3 and every Producer
note), `design/decisions.md`, and the try-3 section of `design/idea-rating.md`. `design/gdd.md` didn't exist yet when
this was written, so the moments below are named after the pitch. The Producer reconciles them with the GDD's
gameplay-event list, and only the **Moment** column should need renaming.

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

### Rampage: "Rex Rampage" (the last 30 s of every Haunt Cycle)
At 160 BPM a bar is 1.5 s, so 20 bars are exactly 30 s. The client starts the track at 4:30 with `fade = 0.3`, so the
**STOMP section lands on the final 6 seconds of the cycle** and works as an audible countdown to the Podium.

| Bars | Section | Chords | What happens |
|------|---------|--------|--------------|
| 1-8 | **A: Rex motif** | Dm, Dm, Bb, A (x2) | The Rex brass plays the motif `D2 . D2 . Eb2 _ D2 . . . C2 . D2 _ _ _` (the Eb is the menace). The alarm lead plays `A5 _ D6 _ C6 . A5 . Bb5 _ A5 . G5 . A5 .`. Four-on-the-floor kick, crash on bar 1. |
| 9-16 | **B: chase** | Gm, Eb, Bb, A (x2) | The Calm hook comes back on a detuned saw, faster and higher (the same valley, now in danger). A low tom "stomp" on beat 4 of every second bar is the Rex's footsteps. |
| 17-20 | **C: STOMP (the final 6 s)** | A pedal | Drums strip to kick plus floor toms on every beat. The riser climbs for 4 bars, the lead holds A5 with wide vibrato, and bar 20 has a 16th snare roll. It ends on an A-major stab that resolves into the D-major Podium fanfare (or back to bar 1 if Rampage overruns). |

### One-shot musical cues (played with `Sfx.Play`, not looped)
| Key (`AudioIds.Sfx`) | Moment | Length (s) | Character |
|-----|--------|------------|-----------|
| `Podium` | 5:00, Medals + Podium (8 s) | 5.5 | The Calm hook in **D major** (`D5 F#5 A5 . G5 F#5 A5 _ D6 ...`) on detuned brass, with timpani toms on D2 and A2, a crash, a sparkle arpeggio, and a final D-major chord with a ghost "ooo" ring-out. |
| `GameOver` | Ball 3 drains, before the results hub | 2.0 | A gentle "wah-wah": triangle A4, F4, D4, each sliding down -1 st with vibrato, over a soft tar gloop. Sad-cute, not punishing. |

### How the music follows the game
| State | Music call | Notes |
|-------|-----------|-------|
| Join, Calm (0:00-2:00) | `Sfx.PlayMusic("Calm", { volume = 0.3, fade = 1.5 })` | |
| **Ghost Surge (2:00-2:20, everything x2)** | Calm **sped up to PlaybackSpeed 1.122** (+2 semitones, which is 143.6 BPM in E minor), tweened over 0.6 s. Plus the Surge-start stinger (see the events table). At 2:20, tween back to 1.0 over 1.0 s. | No extra upload. It needs a small lib function (see REQUEST 1). Without it, the Surge is expressed only by its stinger and the fog, and the music stays put. |
| Rising (2:20-4:30) | Calm stays at 1.0 | The rumble range grows, which carries the tension. At **4:25**: the warning (see the events table). |
| **REX RAMPAGE (4:30-5:00)** | `Sfx.PlayMusic("Rampage", { volume = 0.38, fade = 0.3 })` at exactly 4:30 server time | A late joiner starts mid-cycle. Use `Sfx.PlayMusic` as normal; their STOMP will be off by a bar or two, which is fine. |
| Medals + Podium (5:00, 8 s) | `Sfx.StopMusic(0.4)`, then `Sfx.Play("Podium", { volume = 0.8 })` | Fallback while `Podium` is missing: `Sting` at pitch 1.0, then `Sting` at pitch 1.335 after 0.6 s, both at volume 0.7. |
| Cycle restart (5:08) | `Sfx.PlayMusic("Calm", { volume = 0.3, fade = 1.5 })` | |
| Results hub (between games) | Calm continues. If REQUEST 1 lands, dip it to volume 0.2 so the Fossil count-up ticks read. | The hub is per player, while the cycle is server-wide. If the cycle reaches Rampage while a player is in the hub, they get Rampage too, which is the bait to press PLAY AGAIN. |
| **Game 1 rule** | If the gameplay-engineer hides the server Rex for a game-1 client (the rater's two-Rexes fix), that client **stays on Calm** during Rampage and doesn't hear the Rampage-start roar. Their private Rex Echo uses its own sounds. | Music never announces a monster the player can't see. |

## Sound effects

### Upload budget and priority
The group key's monthly audio upload limit is unknown. There are **20 distinct files** in 3 tiers. Upload them in
the order below and stop at the first quota error. Every SHOULD and COULD sound has a **fallback built from MUST
sounds**, so the game sounds complete with only the MUST tier. The code picks a fallback with `Sfx.Has(name)`.

- **MUST (10 files, including both music loops):** upload in this order: `Reveal`, `Ding`, `Flip`, `Calm`, `Catch`,
  `Drain`, `Roar`, `Potion`, `Sting`, `Rampage`.
- **SHOULD (5):** `Whoosh`, `Chime`, `Rumble`, `Podium`, `GameOver`.
- **COULD (5):** `SurgeRiser`, `Shimmer`, `EggCrack`, `Lantern`, `NewBest`.

**Pitch is PlaybackSpeed.** `Sfx.Play(name, { pitch = p })` sets `Sound.PlaybackSpeed`, so a sound at pitch p also
lasts length/p. The tonal sounds (`Ding`, `Chime`, `Catch`, `Reveal`, `Sting`) only use whole semitone steps, so
they stay in tune with the music and with each other. Bell layers on rewards lean toward D major (D plus F#) on
purpose. The noisy sounds (`Flip`, `Roar`, `Rumble`, `Potion`, `Whoosh`, `Drain`) use free values. 0.5 = -12 st, 0.667 = -7 st, 0.749 = -5,
0.841 = -3, 0.891 = -2, 0.944 = -1, 1.06 = +1, 1.122 = +2, 1.189 = +3, 1.26 = +4, 1.335 = +5, 1.498 = +7, 2.0 = +12, 2.245 = +14, 2.378 = +15, 2.52 = +16, 2.997 = +19, 4.0 = +24.

### The asset table (one row per uploaded file)
`export()` normalises every file to -1 dBFS, so relative loudness is set only by the `volume` in the events table.

| Key | File | Length (s) | Character and synth recipe | Tier |
|-----|------|------------|----------------------------|------|
| `Calm` (Music) | `calm.ogg` | 45.0 | See Music | MUST |
| `Rampage` (Music) | `rampage.ogg` | 30.0 | See Music | MUST |
| `Reveal` | `reveal.ogg` | 0.9 | **The best second in the game.** A "POOF + wheee-OOO!" Recipe: 0-60 ms a `bandpass_noise(800, 4000)` puff plus a `drum("kick")` thump at 0.5; a ghost squeal of triangle + sine (detune 15) sliding A4 up to A5 (`slide=+12`) with vibrato (7 Hz, 0.4 st) over 0.5 s; from 0.2 s, a bell tail of sines on D6 and A6 decaying to 0.9 s. `reverb(0.3)`. Pitched per rarity tier (see the events table). | MUST |
| `Ding` | `ding.ogg` | 0.4 | The skull-bumper bell. A sine on D6 with a 2.76x inharmonic partial at 0.25 (a bell), a triangle on D5 at 0.3 for body, a 4 ms `highpass(noise, 3000)` click, and a 60 ms sine thump sliding 140 to 60 Hz. `a=0.001`, decay 0.3 s, `drive(1.5)`. It's also the game's all-purpose "tick" at high pitch. | MUST |
| `Flip` | `flip.ogg` | 0.2 | A bone "TOK" plus air. `sweep(260, 90, 0.12, "triangle", decay=30)`, an 8 ms `bandpass_noise(2000, 6000)` click, and a 120 ms `bandpass_noise(400, 1500)` with a sin² envelope at 0.3. Also used for the catapult ratchet, the UI click and cracks. | MUST |
| `Catch` | `catch.ogg` | 0.7 | "Ghost in a jar." A 60 ms sine "fwip" sliding D7 down to D6 (suction), then a square (duty 0.25) arpeggio D5-F5-A5-D6 at 35 ms per note, then sine bells on D6 and A6 ringing to 0.7 s, plus 3 quiet `hat` sparkles. | MUST |
| `Drain` | `drain.ogg` | 1.1 | The Tar Pit "GLOOP." A sine sliding from 300 to 70 Hz with fast vibrato (14 Hz, 1 st, a bubbly wobble), a `lowpass(noise, 700)` splash with a fast decay, then two bubble plops (sine 200 to 500 Hz, 40 ms) at 0.6 s and 0.85 s. | MUST |
| `Roar` | `roar.ogg` | 1.4 | The Ghost Rex: a cartoon "ooo-ROAR." A saw sliding 110 to 70 Hz (`slide=-7`) with vibrato (9 Hz, 0.8 st), detune 25, lowpass 1200; `lowpass(noise, 600)` growl at 0.4; a 55 Hz sine sub; and a ghost overtone (triangle 440 to 330 Hz, vibrato, gain 0.2). Then `drive(3)`. Envelope: attack 0.08 s, hold 0.8 s, release 0.5 s. Spooky-cute, never gory. | MUST |
| `Potion` | `potion.ogg` | 1.0 | "Glug-glug-WHOOMP." Two bubble blips (sine sliding up 300 to 600 Hz, 50 ms) at 0 and 0.12 s, then a 0.7 s swell: a saw sweeping 150 to 600 Hz with a 6 Hz vibrato wobble, lowpass 1500, plus noise. **One file for both potions:** pitch 0.749 is a deep GIANT "WHOOMP", and pitch 1.498 is a chipmunk "wheep" for SHRINK. | MUST |
| `Sting` | `sting.ogg` | 1.6 | The big-win sting. A **D-major** brass stab (D5+F#5+A5, saw, detune 12, lowpass 2500, a=0.01) with a `drum("kick", 1.2)` and a `drum("crash")`, then a sparkle cascade of square (duty 0.125) notes D6-F#6-A6-D7 at 40 ms per note, then the chord rings out. `reverb(0.3)`. | MUST |
| `Whoosh` | `whoosh.ogg` | 0.9 | The Spine Ramp ride through the skull's jaws. A noise band sweeping upward (crossfaded `bandpass_noise` layers: 400-1200, 1200-3000 and 3000-7000) under a sin² envelope peaking at 0.35 s, a hollow sine "ooo" sliding 300 to 600 Hz at gain 0.2, then a short `delay(0.09, 0.3, 0.25)` "throat" echo. | SHOULD |
| `Chime` | `chime.ogg` | 0.6 | The rollover chime: three bells D6, F6 and A6 at 60 ms apart (sine plus a 2.76x partial), with a soft `hat` shimmer. | SHOULD |
| `Rumble` | `rumble.ogg` | 2.0 | The Rex is near (the hint ladder's danger cue). Two stomp thumps (`drum("tom", pitch=45)`) at 0.0 and 0.9 s, a 38 + 55 Hz sine bed with slow amplitude modulation, and **a 150-300 Hz `bandpass_noise` "debris rattle" so phone speakers can hear it** (phones can't play 40 Hz). Fades in over 0.2 s and out over 0.4 s, so re-triggers overlap smoothly. | SHOULD |
| `Podium` | `podium.ogg` | 5.5 | See Music | SHOULD |
| `GameOver` | `gameover.ogg` | 2.0 | See Music | SHOULD |
| `SurgeRiser` | `surge.ogg` | 2.0 | A detuned saw sweeping 110 to 880 Hz under a snare roll accelerating from 8ths to 32nds, ending on a crash and a ghost "OOO" (sine, vibrato). | COULD |
| `Shimmer` | `shimmer.ogg` | 0.8 | Footprints in the fog: an airy whisper. `highpass(noise, 5000)` with a slow 3 Hz amplitude wobble and a very quiet sine on A6 with wide vibrato. Soft attack (0.2 s). | COULD |
| `EggCrack` | `eggcrack.ogg` | 0.35 | Two sharp cracks (`bandpass_noise(1500, 6000)`, 5 ms) 60 ms apart, then a shell rattle (three 20 ms noise ticks). | COULD |
| `Lantern` | `lantern.ogg` | 1.2 | "FWOOM, light." A low sine swell (D3) under a bell bloom D5-A5-D6 and a soft upward noise whoosh. | COULD |
| `NewBest` | `newbest.ogg` | 2.2 | The hook motif in **D major** as a fast square-lead jingle (`D5 F#5 A5 . G5 F#5 A5 _ D6`), with a crash and a sparkle arpeggio. | COULD |

### The events table (every moment, with exact pitch, volume, 2D/3D and fallback)
Volumes are `Sound.Volume` (the lib default is 0.6). **2D** means no `parent` (SoundService). **3D** means
`parent = <part>`. "+0.1 s" means `task.delay(0.1, ...)`. The pitch "rnd 0.97-1.03" means a random value in that range
on every play. The fallback is used when the named SHOULD/COULD sound isn't uploaded or approved (`Sfx.Has` is false).

**Launch and table (your own ball: always 2D)**

| Moment | Sound(s): pitch, volume | Fallback if missing |
|--------|-------------------------|---------------------|
| Launch charge (while held) | `Flip` every 0.1 s, pitch rising linearly from 0.6 to 1.2 across the meter, volume 0.3: a catapult ratchet | - |
| Charge enters the green window | `Ding` pitch 2.0, volume 0.4 (once per entry) | - |
| Launch release | `Flip` pitch 0.7, volume 0.8; `Whoosh` pitch 1.335, volume 0.5 | Drop the Whoosh |
| SKILL SHOT | `Chime` pitch 1.498, volume 0.8; `Catch` pitch 1.335, volume 0.6 at +0.1 s | `Ding` pitches 2.0, 2.378 and 2.997 at 60 ms steps, volume 0.5, plus the Catch |
| Bumper hit (normal size) | `Ding`: left skull pitch 1.0, middle skull 1.189, right skull 1.498 (the D-minor triad, so a bumper combo plays an arpeggio). Volume 0.55 | - |
| Bumper hit while GIANT | The same pitches x 0.749 (-5 st), volume 0.8, plus `Flip` pitch 0.6, volume 0.4 for weight | - |
| Bumper hit while tiny | The same pitches x 1.498, volume 0.4 | - |
| Rib slingshot | `Flip` pitch 1.3, volume 0.5; `Ding` pitch 0.667, volume 0.35 | - |
| Flipper swing | `Flip` pitch rnd 0.97-1.03, volume 0.5 | - |
| **PERFECT FLIP** | `Flip` pitch 1.0, volume 0.6; `Ding` pitch 2.0, volume 0.45; `Ding` pitch 2.997, volume 0.35 at +0.05 s (a bright "ting-ting!") | - |
| R-O-A-R rollover lane lit | `Chime` pitch by letter: R 1.0, O 1.122, A 1.189, R 1.335. Volume 0.55 | `Ding` pitch 2.0, 2.245, 2.378 or 2.997 by letter, volume 0.45 |
| R-O-A-R complete / multiplier up | `Chime` pitch 1.0, then `Chime` pitch 1.498 at +0.12 s, both volume 0.7; `Catch` pitch by new multiplier (x2 1.0, x3 1.122, x4 1.26, x5 1.335), volume 0.7 at +0.25 s | `Ding` 2.0, 2.378, 2.997 and 4.0 at 70 ms steps, volume 0.5, plus the Catch |
| Spine Ramp entry | `Whoosh` pitch 1.0, volume 0.75 | `Potion` pitch 1.122, volume 0.3 |
| Spine Ramp exit / ramp combo | `Ding` pitch 1.498, volume 0.5 (combo: also `Chime` pitch 1.335, volume 0.6) | Combo: `Ding` pitch 2.0 extra |
| Outlane kickback | `Flip` pitch 0.6, volume 0.7; `Ding` pitch 1.0, volume 0.3 | - |
| Ball save | `Chime` pitch 0.749, volume 0.6; `Flip` pitch 0.6, volume 0.5 | `Ding` pitch 1.498 then 2.0 at +0.08 s, volume 0.45 |
| Tar Pit drain | `Drain` pitch 1.0, volume 0.8 | - |
| Game over (ball 3 drained) | `Drain` pitch 0.749, volume 0.8; `GameOver` pitch 1.0, volume 0.7 at +0.3 s | Drain only |
| NEW BEST (the moment you pass it, and on the hub) | `NewBest` pitch 1.0, volume 0.85 | `Sting` pitch 1.122, volume 0.85 |

**Ghosts: the reveal ladder (the rater's top priority)**

The reveal is graded on three axes at once: the pitch of the squeal rises with the tier, extra bell layers arrive
from Rare upward, and Golden and Shadow add the `Sting` 0.12 s later, so the squeal reads first and then the boom
lands. **Shadow breaks the ladder on purpose:** its squeal drops deep and eerie (pitch 0.667) under a darker sting
and a sub growl. After five tiers of "higher means better", the rarest ghost sounds *different*. That's the
"what was THAT?" moment players clip.

| Tier | `Reveal` pitch / volume | Extra layers | Fallback |
|------|-------------------------|--------------|----------|
| Common (Fog) | 0.841 / 0.45 | none | - |
| Uncommon (Moss) | 0.944 / 0.5 | none | - |
| Rare (Bone) | 1.0 / 0.6 | `Ding` pitch 2.0, volume 0.3 at +0.05 s | - |
| Epic (Moon) | 1.122 / 0.7 | `Ding` pitch 2.0 and 2.52 at +0.05 and +0.1 s, volume 0.35. The 0.2 s slow-motion doesn't change the sound | - |
| Legendary (Ember) | 1.26 / 0.8 | The Epic bells plus `Ding` pitch 2.997, volume 0.4 at +0.15 s | - |
| Golden | 1.498 / 0.9 | `Sting` pitch 1.0, volume 0.9 at +0.12 s | - |
| Mythic (Shadow) | **0.667** / 1.0 | `Sting` pitch 0.749, volume 1.0 at +0.12 s; `Roar` pitch 0.6, volume 0.35 (a sub growl) | - |

| Moment | Sound(s): pitch, volume, 2D/3D | Fallback |
|--------|--------------------------------|----------|
| Your ball reveals a ghost | The ladder above, **2D** | - |
| Another ball reveals a ghost within 60 studs of you | `Reveal` at the tier pitch, volume x 0.5, **3D on the ghost**. No extra layers. | - |
| Footprints first come within 45 studs of you (once per ghost) | `Shimmer` pitch 1.0 (plain) or 1.26 (warm), volume 0.25, **3D on the footprint trail** | Silent: the footprints are visual only |
| Catch (yours) | `Catch` pitch by tier: Fog 0.891, Moss 0.944, Bone 1.0, Moon 1.06, Ember 1.122, Golden 1.26, Shadow 1.335. Volume 0.7, 2D | - |
| ASSIST | `Catch` pitch 1.498, volume 0.4, 2D (a lighter "you too!" ping) | - |
| Companion reaction (graded per the rater) | Species-only match: silent sparkle. Tier match: `Catch` pitch 2.0, volume 0.25 (the chirp). **SQUAD MATCH**: `Catch` pitch 2.0, volume 0.4, then `Chime` pitch 1.498, volume 0.6 at +0.1 s | SQUAD MATCH: `Ding` 2.0 + 2.997 instead of the Chime |
| Golden or Shadow server banner (everyone else) | `Sting` pitch 1.0 (Golden) or 0.749 (Shadow), volume 0.45, 2D | - |
| LANTERN used | `Lantern` pitch 1.0, volume 0.7 | `Potion` pitch 1.0, volume 0.4, plus `Ding` pitch 1.498, volume 0.4 |

**The Ghost Rex**

| Moment | Sound(s): pitch, volume, 2D/3D | Fallback |
|--------|--------------------------------|----------|
| Rex rumble (hint ladder: the Rex within the rumble range, 30 studs in the pitch; the range grows in Rising) | The client re-triggers `Rumble` **every 1.5 s** while in range. With `c = 1 - distance / range`: volume = 0.15 + 0.75·c, pitch = 0.9 + 0.2·c. 2D (it's "the ground under you"), in step with the camera shake. | `Roar` pitch 0.45, volume 0.1 + 0.35·c, every 2.5 s |
| Rex reveals next to a normal or tiny ball: **GULPED** | `Roar` pitch 1.0, volume 0.9; `Drain` pitch 1.498, volume 0.6 at +0.15 s (the gulp) | - |
| Spat out (after 1.5 s) | `Whoosh` pitch 0.749, volume 0.7; `Flip` pitch 0.6, volume 0.5 | `Potion` pitch 1.335, volume 0.4, plus the Flip |
| **REX BONK / JACKPOT** (and the tutorial Rex Echo) | `Ding` pitch 0.5, volume 1.0 (a huge BONK); `Roar` pitch 1.4, volume 0.7 (a cartoon yelp); `Sting` pitch 1.0, volume 1.0 at +0.15 s. During Rampage the jackpot pays double: add `Sting` pitch 1.498, volume 0.7 at +0.5 s | - |
| Jackpot banner for other players | `Sting` pitch 1.0, volume 0.4, 2D | - |

**Potions and the Egg Nest**

| Moment | Sound(s): pitch, volume | Fallback |
|--------|-------------------------|----------|
| GROW | `Potion` pitch 0.749, volume 0.85 | - |
| MEGA GROW (egg reward) | `Potion` pitch 0.6, volume 1.0; `Ding` pitch 0.749, volume 0.5 | - |
| SHRINK | `Potion` pitch 1.498, volume 0.7 | - |
| Potion wearing off (last 2 s) | `Ding` pitch 2.0, volume 0.25, every 0.5 s | - |
| Potion ends | `Flip` pitch 0.6, volume 0.4 (a "pop") | - |
| GIANT shove (you shove another ball) | `Ding` pitch 0.5, volume 0.5; the victim hears the same 3D at 0.4 | - |
| Egg cracks | `EggCrack` pitch rnd 0.95-1.05, volume 0.7, then the reward sound at +0.3 s | `Flip` pitch 1.6 then 1.3 at +0.06 s, volume 0.6 |
| Egg reward: +25 Fossils / +1 LANTERN / +1 ball | `Catch` pitch 1.0 / `Ding` 1.498 + 2.0 / `Catch` pitch 1.26 + `Ding` pitch 2.0. Volume 0.7 | - |

**Haunt Cycle, crown and meta**

| Moment | Sound(s): pitch, volume | Fallback |
|--------|-------------------------|----------|
| Ghost Surge starts (2:00) | `SurgeRiser` pitch 1.0, volume 0.7; music speed 1.122 (REQUEST 1) | `Reveal` pitch 0.749, volume 0.6, plus `Whoosh` pitch 0.6, volume 0.6 if Whoosh exists |
| Rampage warning (4:25) | `Rumble` pitch 0.8, volume 0.6 for everyone (not game-1 clients) | `Roar` pitch 0.6, volume 0.4 |
| REX RAMPAGE starts (4:30) | `Roar` pitch 0.85, volume 1.0; music switches to `Rampage` | - |
| Cycle Medal earned | Bronze `Chime` 0.841, Silver `Chime` 1.0, Gold `Chime` 1.26 plus `Sting` 1.26 at 0.6. Volume 0.75 | `Catch` at the same pitch |
| Podium | See "How the music follows the game" | - |
| CROWN STEAL (the stealer) | `Ding` pitch 0.5, volume 0.9; `Sting` pitch 0.891, volume 0.9 at +0.1 s | - |
| Crown stolen (the victim) | `Drain` pitch 1.335, volume 0.5 (a "bloop"); shield on: `Ding` pitch 1.498, volume 0.3 | - |
| Crown steal (everyone else) | `Ding` pitch 0.5, volume 0.5, 3D on the victim's orb | - |
| Crown passes to you | `Ding` 1.0, then 1.498 at +0.08 s, volume 0.35 | - |
| Fossil count-up tick (hub) | `Ding` pitch rising from 2.0 to 3.0 over the count, volume 0.15, at most one per 0.05 s | - |
| Challenge tick slide-in | `Ding` pitch 2.52, volume 0.3 | - |
| Mastery star | `Catch` pitch 1.26, volume 0.6 | - |
| Friend Boost slide-in | `Catch` pitch 1.122, volume 0.4 | - |
| Purchase (Bone Shop) | `Catch` pitch 0.841, volume 0.7; `Ding` pitch 2.0, volume 0.4 at +0.1 s | - |
| Streak chest opens | `Flip` pitch 0.7, volume 0.6 (the lid); `Catch` pitch 1.0, volume 0.7 at +0.15 s | - |
| UI click (every button) | `Flip` pitch 1.8, volume 0.3 (a small bone click) | - |

## Mix notes

**Levels.** Music sits under everything: Calm at 0.3, Rampage at 0.38. Frequent table sounds stay at 0.3-0.55, so the
rare moments (reveal Epic+, Sting, jackpot at 0.85-1.0) clearly jump out. Loudness tracks rarity on purpose: the
loudest thing you ever hear is a Shadow reveal or a Rex Jackpot.

**Twelve balls without noise.**
1. **Only your own ball's table sounds play** (bumpers, flips, slings, rollovers, drains and launches), always 2D.
   Every client runs its own table sim, so other players' table hits aren't heard at all. Their orbs, trails and
   bumper flashes carry the life of the table. If other players' bumper flashes are replicated anyway, the
   gameplay-engineer may play their `Ding` 3D on the bumper part at volume 0.18 (at most one per 0.15 s across all
   other players). Don't add a remote just for that.
2. **Shared world events are 3D and quieter:** another ball's ghost reveal (volume x 0.5, on the ghost), a crown
   steal (on the victim's orb) and a GIANT shove. Server-wide announcements (Golden/Shadow banner, jackpot banner)
   are 2D at 0.4-0.45.
3. **3D rolloff:** set `RollOffMode = InverseTapered`, `RollOffMinDistance = 15` and `RollOffMaxDistance = 120` on
   3D sounds. The table is about 180 x 320 studs, so far events fade out (REQUEST 1).
4. **Per-sound caps** in the client audio wrapper: at most 3 overlapping `Ding`, 2 `Flip` and 2 `Reveal`; a 50 ms
   minimum gap per sound name (`Flip` 60 ms); at most 16 voices in total.

**Ducking** (REQUEST 1). On `Sting` and on Epic+ reveals, duck the music to 40% for 1.5 s, then fade it back over 0.5 s.
On game over, duck it to 50% until the hub appears. On the results hub, hold the music at 0.2. Without REQUEST 1
nothing ducks, and the levels above are set so the game still reads.

**Silent-safe.** Every call goes through `lib/Sfx`, so an ID of 0 or one still in moderation plays nothing. The
game must work completely without sound: the camera shake carries the rumble, the visuals carry the reveal.

**Phase 4 listening checks.** Notes stay in D minor (Rampage also allows Eb), and wins resolve to D major. The loop
seams must be inaudible (render twice back to back and listen at the join). There must be no clipping before
normalisation (keep the summed peak under about 1.5 before `export`). The rumble must be audible on a phone-like
band (play it through `highpass(x, 150)` and check it still reads).

## Code dependencies (REQUEST 1, routed by the Producer)
The plan works with `lib/Sfx` as it is. These small additions make it better, and every one degrades to "nothing
happens" when it's missing:
- `Sfx.SetMusic({ speed: number?, volume: number?, fade: number? })` tweens the current music's `PlaybackSpeed` and
  `Volume`. It's used for the Ghost Surge (speed 1.122), ducking and the hub dip. Today `PlayMusic` returns early for the
  same track, so neither can be changed without it.
- `Sfx.Play` should set the 3D rolloff (`InverseTapered`, min 15, max 120) when `parent` is a BasePart.
- A client audio wrapper (gameplay-engineer or ui-engineer, in `src/client`) applies the per-sound caps, the minimum
  gaps, the `Sfx.Has` fallbacks and the rumble re-trigger loop from this document.

## Upload log
Nothing is uploaded yet: Phase 4 uploads in the tier order above.

| Name | File | Asset ID | Status |
|------|------|----------|--------|
| Reveal | `audio/reveal.ogg` | 0 | Not uploaded (Phase 4) |
| Ding | `audio/ding.ogg` | 0 | Not uploaded (Phase 4) |
| Flip | `audio/flip.ogg` | 0 | Not uploaded (Phase 4) |
| Calm (Music) | `audio/calm.ogg` | 0 | Not uploaded (Phase 4) |
| Catch | `audio/catch.ogg` | 0 | Not uploaded (Phase 4) |
| Drain | `audio/drain.ogg` | 0 | Not uploaded (Phase 4) |
| Roar | `audio/roar.ogg` | 0 | Not uploaded (Phase 4) |
| Potion | `audio/potion.ogg` | 0 | Not uploaded (Phase 4) |
| Sting | `audio/sting.ogg` | 0 | Not uploaded (Phase 4) |
| Rampage (Music) | `audio/rampage.ogg` | 0 | Not uploaded (Phase 4) |
| Whoosh | `audio/whoosh.ogg` | 0 | Not uploaded (Phase 4, SHOULD) |
| Chime | `audio/chime.ogg` | 0 | Not uploaded (Phase 4, SHOULD) |
| Rumble | `audio/rumble.ogg` | 0 | Not uploaded (Phase 4, SHOULD) |
| Podium | `audio/podium.ogg` | 0 | Not uploaded (Phase 4, SHOULD) |
| GameOver | `audio/gameover.ogg` | 0 | Not uploaded (Phase 4, SHOULD) |
| SurgeRiser | `audio/surge.ogg` | 0 | Not uploaded (Phase 4, COULD) |
| Shimmer | `audio/shimmer.ogg` | 0 | Not uploaded (Phase 4, COULD) |
| EggCrack | `audio/eggcrack.ogg` | 0 | Not uploaded (Phase 4, COULD) |
| Lantern | `audio/lantern.ogg` | 0 | Not uploaded (Phase 4, COULD) |
| NewBest | `audio/newbest.ogg` | 0 | Not uploaded (Phase 4, COULD) |
