# Story: Be the Pinball: Ghost Rex

Owner: narrative-designer. Phase 2, 2026-12-07. Built from `design/pitch.md` (Revisions 2-3 and all Producer reviews),
`design/decisions.md`, the try-3 section of `design/idea-rating.md` and `design/gdd.md` (the mechanics truth). Every string
lives in `src/shared/Content.luau`. This document explains the tone, the characters, where text goes, and which key belongs
to which GDD event.

## The world in 3 sentences
Long ago a meteor ended the dinosaurs of **Rumbletooth Valley**, but their ghosts never left: they still roam the misty
valley floor, invisible and giggly, leaving glowing footprints in the fog. The valley itself became a giant haunted
pinball table: fossil tails for flippers, skulls for bumpers and a bubbling Tar Pit at the bottom. You are a glowing orb
fired from the Bone Catapult, and every ghost you roll into is caught, except the Ghost Rex, who gulps you like a
gumball, spits you out, and can only be bonked by a ball that has drunk a GROW potion.

## Tone
**Spooky-cute arcade.** Pinball energy (loud, punchy, ALL-CAPS wins) wrapped around a cosy haunted valley where the
monsters are more silly than scary. Grey-green fog and moonlight, but every ghost has a goofy voice.

**Two voices, text only (no models):**
| Voice | Where | Style | Example |
|-------|-------|-------|---------|
| **The Marquee** (the table itself) | banners, prompts, buttons, boards | Short, shouty, CAPS on the key word, one "!" | "BONK! REX JACKPOT +61,500" |
| **Ranger Pip** (the valley's never-seen park ranger) | 4 world signs, signed "- Ranger Pip" | Polite, cosy, a little worried, dry jokes | "Do NOT feed the Rex. / It spits." |

**Word list (family friendly, consistent):**
| Use | Never |
|-----|-------|
| caught, catch | trapped, captured |
| gulped, spat out, PTOO! | eaten, swallowed whole, chewed, killed |
| bonk, BONK! | hit, hurt, kill, defeat (too harsh for a cartoon Rex) |
| drain, Tar Pit, BALL SAVED | die, dead, lives |
| squad (player-facing word for companions) | pets, companions (code name only) |
| GIANT, TINY | big, small (as state names) |
| Fossils (currency), Fossil Shop | coins, cash, Bone Shop |

## Characters
All three dinos are non-solid ghost models made of blocks, balls and wedges (GDD 4.5 sizes). The art-director owns the
tier colours, materials, Highlights and particles; the shapes below are the same for every tier. Eyes are always two
Neon balls: that's what makes them cute.

### The Ghost Rex (one per server, not collectible; also the private Rex Echo in game 1)
- **Look (~22 long, ~18 tall):** a big box head that's a third of its body, with a **hinged wedge lower jaw** that drops
  open for the gulp; a row of short, **blunt, rounded white tooth wedges** (cartoon, not sharp); two big Neon eyes under a
  heavy brow block; a chunky leaning body block, two thick legs, and a long tail of 3 tapering wedges.
  **Signature: comically tiny arms** (two tiny blocks that wave during Rampage). Translucent green glow.
- **Personality:** dramatic, always hungry, a show-off. Thinks the orbs are gumballs. Hates being bonked on the snoot.
  The cartoon "ooo-ROAR" from `audio.md` is its voice.
- **Lines** (`Content.Rex`, speech pops above it):
  - Roar: "RAAAWR!", "ooo-ROAR!", "*sniff sniff*"
  - Gulp: "Mmm, gumball!" / Spit: "BLEH! Too bouncy!"
  - Bonked: "OOF! My snoot!" / Rampage: "SNACK TIME!"
- **Modeler cues:** the jaw opens on `Gulp` and the orb shows inside the mouth for 1.5 s; on `GulpSpit` the jaw snaps and
  the head jerks forward; on `RexBonk` the head tilts and 3 small Neon stars (balls) circle it briefly.

### Ghost Raptor (65% of spawns)
- **Look (~10 long):** a slim forward-leaning body block, a long wedge snout, two big Neon eyes, two chunky legs with big
  wedge feet, tiny arms, and a tail of 2-3 tapering wedges. **Signature: a 3-spike crest** (three small wedges standing up on
  its head).
- **Personality:** quick, giggly, a show-off dodger. Flees in a zig-zag.
- **Reveal shrieks by tier** (`Content.Species.Raptor.Shrieks`): "eep!", "eek!", "EEK!", "SKREE!", "SKRAAAW!",
  "SKREE-HEE!", and the Shadow's deep "...boo."
- **Caught:** "Aww, you got me!", "Hee hee! Again!", "No fair!"

### Ghost Trike (35% of spawns, 1.5x points)
- **Look (~14 long):** a wide, low body block, four stumpy leg blocks, a short wedge beak, two sleepy half-lidded Neon eyes.
  **Signature: a big round frill** (a flattened cylinder or disc behind the head) with **3 horn wedges** (two long, one
  short on the nose).
- **Personality:** slow, sleepy, grumpy-cute. Honks instead of shrieking.
- **Reveal honks by tier:** "honk?", "honk!", "HONK!", "HOOONK!", "HOOOONK!!", "HONK-A-DOO!", and the Shadow's "...honk."
- **Caught:** "Hmph. Fine.", "Five more minutes...", "Oof. You win."

### Squad (companions)
The same Raptor and Trike at 0.25 scale, orbiting the orb. On `CompanionChirp` a tiny "chirp!" pops over that companion.
Nothing else is new.

### Ranger Pip (unseen)
Never modelled. Pip only exists as the signature on 4 world signs and the Egg Nest lore sign. The running joke for the
lore-curious: Pip seems to know an awful lot about ghosts (see Secret lore).

### You, the orb
Your own avatar, upright inside a glowing glass orb (GDD 5.12). No extra character text.

## Intro (`Content.Intro`, during the 4 s swoop)
Title card **"BE THE PINBALL!"** with "Ghost Rex" under it, then three lines fading in about 1 s apart:
1. "You ARE the pinball!"
2. "Catch the invisible ghost dinos."
3. "Get the HIGHEST score!"

That's 12 words, readable in about 4 s, well inside 15 s. It says who you are, the twist and the goal. GROW and the Rex
are left for the prompts, where they're shown rather than told. "Tap to skip" appears after 3.0 s. Returning players get
the 2 s swoop with "Welcome back, NAME!".

## Onboarding

### Game 1: exactly 5 prompts (`Content.Onboarding.Game1[1..5]`)
| # | Idea (GDD 18) | Trigger (GDD 18.2 beat) | Text | Id (`Game1Ids`) |
|---|---------------|-------------------------|------|-----------------|
| 1 | Launch + skill shot | ball in the plunger | "HOLD... let go in the GREEN!" (desktop "HOLD SPACE...", gamepad "HOLD A...") | `Launch` |
| 2 | Flip | ball first comes down near a flipper | "TAP to FLIP!" (desktop "PRESS SPACE to FLIP!", gamepad "PRESS A to FLIP!") | `Flip` |
| 3 | Footprints → reveal → catch | tutorial Bone Raptor's prints appear | "Footprints = INVISIBLE ghost! Roll in!" | `Footprints` |
| 4 | GROW | the private GROW flask appears | "Grab the GROW potion!" | `Potion` (new id) |
| 5 | Rex Echo bonk | the ball turns GIANT (the Echo arrives 1 s later) | "GIANT! Now BONK the Ghost Rex!" | `Giant` |

The GDD's working text had four prompts and an id list without a potion step. Splitting "grab the potion" from "bonk the
Rex" gives each of the five ideas exactly one prompt, as GDD 18.1 requires. Each prompt stays up until its beat completes
(or 6 s), slides out, and never stacks with another.

### Game 1 text policy (what may appear besides the 5 prompts)
Allowed, because it's feedback rather than teaching: the intro card; score floats ("+100"); SKILL SHOT; PERFECT FLIP; the
reveal nameplate ("RARE! Bone Raptor") and the shriek pop; CAUGHT!; GIANT! / TINY! / MEGA GIANT!; BALL SAVED!; "BONK! REX
JACKPOT +25,000"; the Egg Nest's "SECRET EGG NEST!", the egg points pop `Nest.Crack` ("CRACK! +2,000") and only the MEGA GROW and +1 BALL reward pops (no TapHint); `Banners.Game1LastBall` ("LAST BALL! Go for a HIGH score!") right after the Echo bonk banner; GAME OVER.
**Not in game 1 (round-1 review):** "BALL 1 OF 3". Game 1 is one long ball (every drain before the bonk is saved, and the
bonk sets Balls to 1), so "OF 3" would promise balls that never come.
**Hidden in game 1:** everything in `Content.Toasts`, all `Banners.Server`, `Cycle` announcements, Crown, Medals, Podium,
`Reveal.NewEntry`, Fossil amounts, `NewBest`, the LANTERN, the streak and challenges (GDD 18.1). The Egg Nest's Fossils and LANTERN rewards are granted silently (GDD 11.3 rev 1): `Nest.Rewards.Fossils`, `Nest.Rewards.Lantern`, `Nest.LanternOverflow` and `Nest.ExtraBallOverflow` are hidden. LANTERN charges earned in games 1-3 are saved, but the button stays hidden until the hub after game 3. The game-1 kickback is silent.

### Game 1 rules the text must match (GDD rev 2, checked in review round 1)
- **Every drain before the Echo bonk is saved** ("BALL SAVED!"), and both kickbacks fire without limit (silently).
- **At the Echo bonk** (or the server's Echo fallback) the unlimited saves and kickbacks stop, Balls drops to 1 and the
  **next drain ends game 1**. `Banners.Game1LastBall` warns the player once, after the bonk banner.
- **Game 1 sets no best score:** no NEW BEST, no "BEST" slide-in, no "X from your best"; the hub's Next Goal is the Shop
  line ("Pearl Orb: 40 Fossils to go"). The first best comes from game 2.
- **A refused beat re-arms** (the server says no to a catch, GROW or bonk): the beat's prompt shows again and no reward
  text (CAUGHT!, GIANT!, BONK! REX JACKPOT) is shown until the server accepts it.

### Later stages (GDD 17.5, 18.1)
| When | Key | Text |
|------|-----|------|
| Hub after game 1 (INDEX glows) | `Onboarding.Hub1Index` | "1/14! Add Bone Raptor to your squad!" |
| First Index open | `Onboarding.Hub1IndexTap` | "Tap a ghost to add it to your squad!" |
| Game 2, first launch | `Onboarding.Game2Cycle` | "Every 5 min: REX RAMPAGE! Earn medals!" |
| First crown sighting (game 2+) | `Onboarding.CrownIntro` | "GIANTS can steal the leader's CROWN!" |
| Hub after game 2 | `Onboarding.Hub2Shop` | "The FOSSIL SHOP is open!" (plus NextGoal "You can buy Pearl Orb! Open SHOP") |
| Hub after game 3 | `Onboarding.Hub3Challenges`, `Hub3Lantern`, `Hub3LanternHow` | "Daily challenges unlocked!" / "Free LANTERN! It shows hidden ghosts." / "Tap LANTERN to see ghosts for 5 s!" |

## Text placement rules (for the ui-engineer)
- **Never cover the flippers.** Prompts, toasts and banners live in the **top third** of the screen. Big banners sit at
  about 30% height and must not reach below 45%. The FLIP button's own label is the only text in the bottom right.
- The reveal nameplate slams in near the ghost, then moves to top-centre (GDD 10.5). The Golden/Shadow centre card
  (`Reveal.Card`) shows for 1.2-1.5 s and never covers the ball for more than 0.4 s.
- One banner at a time (queue them, 0.8-1.2 s each); toasts stack at most 2.
- Rex, shriek and "chirp!" pops are small world-space BillboardGui text (or `HudKit.floatText`), at most one per ghost.
- **Player names** are truncated to 12 characters + "…" before `string.format`.
- **Numbers:** every `%s` number is passed pre-formatted with thousands commas ("25,000"). `%d` is for small counts.
- **Limits checked:** all banners, toasts and announcements are ≤ 40 characters with typical values and 12-character
  names; all buttons are ≤ 12; signs are ≤ 3 lines. `Content.luau` passes Selene with 0 errors.

## In-world text (`Content.Signs`, `Content.Boards`)
| Key | Lines | Where |
|-----|-------|-------|
| `ValleyArch` | RUMBLETOOTH VALLEY / Home of the Ghost Rex | an arch on the cliff rim, seen in the intro swoop |
| `Marquee` | BE THE PINBALL! / Ghost Rex | the big marquee above the cliff boards |
| `Catapult` | BONE CATAPULT / Hold... and FLING! | beside the launch lane |
| `TarPit` | TAR PIT / No swimming! / FLIP to escape. | on the left rail's inner face just above the Tar Pit (y ≈ 8-20), never on or between the flippers. It's flavour, so it's fine if the phone camera crops it |
| `SpineRamp` | SPINE RAMP / Ride the backbone! | at the ramp channel mouth |
| `NestSkull` | Tiny visitors only. | carved on the Nest Skull's brow, above the eye tunnels (the SHRINK hint) |
| `RoarLanes` | R / O / A / R | the 4 rollover lanes |
| `PotionGrow` / `PotionShrink` | GROW / SHRINK | a tag on each flask |
| `PipFeed` | Do NOT feed the Rex. / It spits. / - Ranger Pip | cliff rim, left |
| `PipPrints` | See footprints? / Something's there... / - Ranger Pip | cliff rim, right |
| `PipPotions` | GROW = GIANT / SHRINK = TINY / - Ranger Pip | cliff rim, by the potion side |
| `EggNest` | SECRET EGG NEST / Shh! Crack them all! | inside the Nest room |
| `EggNestLore` | Whose eggs are these? / Not the Rex's. Probably. / - Ranger Pip | a Nest room wall |

**Cliff boards:** `Boards.Live` "THIS CYCLE" (Player / Cycle / Best), `Boards.Global` "ALL-TIME TOP 10" ("Be the first!" when
empty), `Boards.Jackpot` "REX JACKPOT" with "Go GIANT and BONK the Rex!" (and "x2 DURING RAMPAGE!"), `Boards.Cycle` "HAUNT
CYCLE", and the podium `Podium.Title` "HAUNT CYCLE CHAMPS". Leaderstats are "Best" and "Cycle".

## Event → Content key map (GDD section 20)
| Event | Key(s) |
|-------|--------|
| `IntroSwoop` | `Intro.*` |
| `BallReady` | `Banners.BallNumber` (+ `LastBall` on the final ball); game 1 first ball: `Onboarding.Game1[1]` |
| `ChargeStart` | `Buttons.Hold` on the FLIP button; idle 8 s: `Onboarding.PlungerIdle` |
| `SkillShot` | `Banners.SkillShot` |
| `PerfectFlip` | `Banners.PerfectFlip` |
| `LaneLit` | `Signs.RoarLanes` light up; score float only |
| `RoarComplete` | `Banners.Roar`, `Toasts.KickbackReady` |
| `RampRun` | `Banners.Ramp` / `Banners.RampCombo` |
| `KickbackFire` | `Toasts.Kickback` (silent in game 1) |
| `BallSave` | `Banners.BallSaved` |
| `ExtraBall` | `Banners.ExtraBall` |
| `BallRescue` | `Toasts.BallRescue` |
| `GameOver` | `Banners.GameOver`, `Banners.FinalScore` |
| `NewBest` | `Banners.NewBest` (from game 2) |
| `GhostReveal` | `Reveal.Nameplate` with `Tiers[t].RarityCaps` and `EntryName`; `Species.*.Shrieks[t]`; `Reveal.Card[6/7]` |
| `GhostFade` | `Reveal.Fade` (revealers only) |
| `GhostCatch` | `Reveal.CatchPoints`, `Reveal.Caught`, `Species.*.Caught` |
| `Assist` | `Reveal.Assist` |
| `IndexNew` | `Reveal.NewEntry` (queued to the hub in game 1) |
| `CompanionChirp` / `SquadMatch` | `Squad.Chirp` / `Toasts.SquadMatch` |
| `MasteryStar` | `Toasts.MasteryStar` with `Index.StarCaps[n]` |
| `LureSpawn` | `Toasts.Lure[kind]` |
| `ServerBanner` | `Banners.Server[kind]` |
| `RexReveal`, `RexEchoAppear` | `Reveal.Rex`, `Rex.Roar` |
| `Gulp` / `GulpSpit` | `Banners.Gulped` + `GulpedSub`, `Rex.Gulp` / `Banners.Spit`, `Rex.Spit` |
| `RexBonk` / `RexEchoBonk` | `Banners.RexBonk` (or `RexBonkDouble`), `Rex.Bonk` |
| `RexRescue` | `Toasts.RexRescuer` / `Toasts.RexRescued` |
| `RexRespawn` | `Rex.Respawn` (only if someone sees it) |
| `PotionGrow` / `PotionShrink` / `PotionMegaGrow` | `Banners.Giant` / `Tiny` / `MegaGiant`; flask tags `Signs.PotionGrow/Shrink` |
| `PotionDenied`, `SizeEnd` | `Toasts.PotionDenied`, `Toasts.SizeEnd` |
| `GiantShove` / `Shoved` | `Toasts.Shove` / `Toasts.Shoved` |
| `EyeEnter`, `EggCrack` | `Nest.Enter`, `Nest.TapHint`, `Nest.Crack`, `Nest.Rewards[reward]`, overflow lines |
| `CyclePhase` | `Cycle.Phases`, `Cycle.Bar[phase]`, `Cycle.Countdown`, `Cycle.NextMedal` / `AllMedals` |
| `SurgeStart` / `SurgeEnd` | `Cycle.SurgeStart` / `Cycle.SurgeEnd` |
| `RampageWarning` / `RampageStart` / `RampageEnd` | `Cycle.RampageWarning` / `RampageStart` (+ `Rex.Rampage`) / `RampageEnd` |
| `MedalEarned` | `Banners.Medal` with `Medals[id].Caps` |
| `CycleEnd` | `Cycle.CycleEnd`, `Cycle.YourPoints`, solo `Cycle.SoloBest`, or `Medals.None` |
| `Podium` | `Podium.*`, own place `Podium.Reward` |
| `CrownAppear` / `CrownGain` / `CrownLost` | `Crown.Intro` (first time) / `Crown.Gain` / `Crown.Lost` |
| `CrownSteal` / `CrownShield` | `Crown.Steal` (thief), `Crown.Stolen` (victim) / `Crown.Shield` |
| `FriendBoost` | `Toasts.FriendBoost` |
| `JackpotUpdate` | `Hud.Jackpot`, `Boards.Jackpot` |
| `FossilsEarned` | `Hub.Lines.*`, `Hub.Lines.Balance` |
| `ShopUnlocked` / `ShopBuy` / `Equip` | `Onboarding.Hub2Shop` / `Toasts.Bought` / `Toasts.Equipped` |
| `CompanionEquip` | `Toasts.SquadJoined`; full: `Index.SquadFull` |
| `IndexSkinUnlocked` | `Toasts.IndexSkin` |
| `StreakClaim` | `Streak.*` |
| `ChallengeTick` / `ChallengeDone` / `ChallengesAllDone` | `Toasts.ChallengeTick` with `Challenges[id].Name` / `Toasts.ChallengeDone` / `Toasts.ChallengesAllDone` |
| `LanternGain` / `LanternUse` | `Toasts.LanternGain` / `Toasts.LanternLit`, `Toasts.LanternWait`, `Toasts.LanternFull` |
| `NextGoal` | `NextGoal.*` (the server formats; the client shows `Hub.NextGoalTitle` above it) |
| `InviteOpened` | `Buttons.Invite`, `Hub.InviteLabel`; failure `Errors.InviteUnavailable` |
| `AfkOn` | `Toasts.AfkWarn`, `Hud.Afk`; game ended `Toasts.AfkEnded` |
| `TutorialPrompt` | `Onboarding.Game1[i]` via `Onboarding.Game1Ids` |
| `FirstGameBonus` / `WelcomeBonus` | `Hub.Lines.FirstGame` / `Hub.Lines.Welcome` |
| Data load failure | `Errors.DataNotSaved` (always visible on the hub) |

## Daily challenge text changes (round 1, F13)
| Id | Name | Hint | Why |
|----|------|------|-----|
| `RAMP_1` (Hard; was `RAMP_3` Easy) | "Ride the Spine Ramp" | "Late flip from the left!" ("Flip it up the bone spine!" if F03's ramp retune lands) | One ramp run is already a Hard ask; 3 took about 15 games. |
| `OTHERS_GAME` (was `FRIEND_GAME`) | "Play a game with others" | "Join a busy server, or bring a friend!" | Any finished game with 2+ active players counts, so solo players can finish it too. |

## Renames (for the Producer to sync into the GDD and pitch; all ids unchanged)
| Was (working text) | Now | Why |
|--------------------|-----|-----|
| **Bone Shop** (the shop panel) | **Fossil Shop** | "Bone" is the Rare tier name (the tutorial Bone Raptor), so "Bone Shop" repeats the clash the rater flagged. "Fossil Shop" also teaches that Fossils are spent there. Affects the pitch's Roblox description ("...new orbs and trails in the Fossil Shop"). |
| Ivory Orb (`orb_ivory`) | **Pearl Orb** | Friendlier for kids than ivory, same white look. The game-1 Next Goal becomes "Pearl Orb: 40 Fossils to go". |
| Volcano Smoke Trail (`trail_smoke`) | **Volcano Trail** | Shorter for a phone shop card. |
| Glacier Orb (`orb_glacier`) | **Ice Age Orb** | A dinosaur-world joke. |
| "Companions earned you +N" and other player-facing "companion" text | **"Squad earned you +N"**, "ADD TO SQUAD", "YOUR SQUAD" | One word everywhere, matching "SQUAD MATCH!" and "Squad bonus". Code keeps "companion". |
| "You can afford {item}! Open SHOP" | "You can buy {item}! Open SHOP" | Simpler word, and it fits 40 characters with the longest item name. |
| "Index {n}/14: find a {entry}!" | "Index {n}/14: find {entry}!" | Avoids "a Ember Raptor". |
| "{entry} {silver} star: {k} more catches" | "{entry} {Silver star}: catch {k} more" | Fits 40 characters with "Golden Raptor". |
| Tutorial prompt "Footprints = an INVISIBLE ghost. Roll into it!" | "Footprints = INVISIBLE ghost! Roll in!" | 46 → 38 characters. |
| "HOLD to launch" pulse on the FLIP button | the button reads "HOLD"; the hint "HOLD, then let go!" goes above it | Buttons ≤ 12 characters. |
| TutorialPrompt ids `Launch, Flip, Footprints, Giant` | `Launch, Flip, Footprints, Potion, Giant` | Five ideas, five prompts. |

Kept as written: the tier names (Fog, Moss, Bone, Moon, Ember, Golden, Shadow), the species names, Swamp Glass, Mist, Lava
Lamp, Firefly, Spark, Storm, Meteor, Aurora, Starfall, Great Comet, Magma Heart, Night-Glass, Fern, Wisp and Spectral. None
of the 20 cosmetic names contains Fog, Moss, Bone(s), Moon, Ember, Gold(en), Shadow, Fossil(s), Raptor, Trike, Rex or Crown.

## Secret or easter-egg lore
- **The Egg Nest** is the Rex's secret stash, though Ranger Pip insists the eggs are "Not the Rex's. Probably." That's why the
  Rex is so grumpy about orbs in the valley, and why "Tiny visitors only." is carved over the eye tunnels.
- **Ranger Pip** signs everything but is never seen. Pip knows suspiciously much about ghosts, can never be found by
  daylight, and writes "- Ranger Pip" in exactly the ghost-green the footprints glow. Nobody says it out loud.
- **The Meteor Orb** ("The dinos' least favorite rock.") is the valley's one origin joke: the meteor is why everyone here is
  a ghost.
- **The Shadow tier** is the only ghost that doesn't shriek. It just says "...boo." (Raptor) or "...honk." (Trike), which
  makes the 1-in-1,000 reveal feel eerie instead of loud.
