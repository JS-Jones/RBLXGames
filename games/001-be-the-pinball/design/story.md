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

### The Ghost Rex (one per server, not collectible, always visible from rev 4)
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

## Rev 4 (GDD 26, owner redesign, 2026-12-08)
Play now happens in **shared 5-minute rounds** with **3 balls** each, **PvP KNOCKOUTs**, an always-visible Ghost Rex and a
lobby on the **Rim terrace**. The scripted game 1 (tutorial Raptor, private GROW flask, Rex Echo, saved drains), the hub
stages, the cycle bar and PLAY AGAIN are cut. Their keys stay in `Content.luau` marked `-- deprecated` until no code reads
them. The tone, characters and word list are unchanged. New words: **round**, **OUT**, **KNOCKOUT** (always "bonked",
never "killed"), **lobby**.

## Intro (`Content.Intro`, first visit, over the 2.0 s swoop to the terrace)
Title card **"BE THE PINBALL!"** with "Ghost Rex" under it, then three lines about 0.6 s apart:
1. "You ARE the pinball!"
2. "Catch ghost dinos. Dodge the Rex!"
3. "Top score this round WINS!"

That's 14 words, readable in about 3 s, well inside 15 s. It says who you are, the hunt, the danger and the goal (win the
round). Returning players get "Welcome back, NAME!".

## Rounds and PvP text (`Content.Round`, `Content.Pvp`, `Content.Callout`)
| Moment (GDD 26) | Key | Text |
|-----------------|-----|------|
| Intermission (HUD countdown and terrace sign) | `Round.NextRound` | "NEXT ROUND 0:20" |
| Round running (terrace sign) | `Round.Live` | "ROUND LIVE 3:12" |
| Countdown phase name | `Cycle.Phases[phase]` | GET READY / CALM / GHOST SURGE! / RISING / REX RAMPAGE! / RESULTS |
| Dropped into the launch lane | `Round.Joined` | "YOU'RE IN! 3 BALLS!" |
| Late entry refused (< 90 s left) | `Round.WaitNext` | "Next round in 1:05" |
| A ball lost, balls to spare | `Round.BallLost` | "BALL LOST! 2 LEFT" |
| One ball left | `Round.LastBall` | "LAST BALL!" |
| 0 balls | `Round.Out` | "OUT! Final: 23,450" |
| OUT, spectating the leader | `Round.Spectating` + `Round.SpectateHint` | "Watching NAME" / "Tap to switch" |
| Round end, 2+ players | `Round.Winner` / own `Round.YouWin` | "WINNER: NAME!" / "YOU WIN THE ROUND!" |
| Round end, solo | `Round.Complete` | "ROUND COMPLETE!" (medal and best under it) |
| Live round board | `Round.Board` | "ROUND", "x2" balls, "OUT" |
| KNOCKOUT (the bumper) | `Pvp.KnockoutBy` + `Pvp.KnockoutPoints` | "KNOCKOUT! You bonked NAME" / "+5,000" |
| KNOCKOUT (the victim) | `Pvp.KnockedOut` | "NAME knocked you out!" |
| Tier 5+ ghost spawns | `Callout.Legendary/Golden/Mythic` | "LEGENDARY nearby!" / "GOLDEN ghost!" / "MYTHIC ghost!" |
| Gulped (the 1.5 s hold) | `Banners.Gulped` + `GulpedSub` | "GULPED!" / "Only a GIANT can free you now!" |
| Gulp ends, ball lost | `Banners.RexLoss` | "SPAT IN THE TAR PIT!" |
| Gulped during the ball save | `Banners.Spit` | "PTOO!" |
| Results card | `Hub.Title`, `Hub.Place`, `Buttons.Shop/Squad` | "ROUND RESULTS", "#2 of 5" (no PLAY AGAIN) |
| OUT, back to the terrace | `Buttons.Lobby` | "LOBBY" |

**Reveal nameplate:** leads with the standard tier word, `Reveal.Nameplate` = "LEGENDARY! Ember Raptor" (`Tiers[t].RarityCaps`).

## Onboarding (GDD 26.11): the account's first round only
Four one-time prompts (`Content.Onboarding.Game1[1..4]`, ids `Game1Ids`). Each shows once and is gone after its beat or 6 s.
| # | Beat | Text | Id |
|---|------|------|----|
| 1 | ball in the plunger | "HOLD... let go in the GREEN!" (desktop "HOLD SPACE...", gamepad "HOLD A...") | `Launch` |
| 2 | ball first comes down near a flipper | "TAP to FLIP!" (device word) | `Flip` |
| 3 | prints first within 60 (the first-round Rare Lure first) | "Footprints = a ghost! Roll into it!" | `Footprints` |
| 4 | the first GROW | "GIANT! Bonk the Rex!" | `Giant` |

The old `Potion` prompt is cut. Everything else shows from the first round: toasts, server banners, medals, NEW BEST,
crown, challenges, Fossil amounts. The first round has a 15 s ball save on the first ball, and the text just says
"BALL SAVED!" as usual.

## Lobby (the Rim terrace, GDD 26.3)
| Thing | Key | Text |
|-------|-----|------|
| SHOP kiosk sign / prompt | `Signs.KioskShop`, `Kiosk.Shop` | "FOSSIL SHOP / Orbs, trails, abilities"; prompt "FOSSIL SHOP: Open" |
| SQUAD kiosk sign / prompt | `Signs.KioskSquad`, `Kiosk.Squad` | "GHOST SQUAD / Pick your ghost pals"; prompt "GHOST SQUAD: Open" |
| PLAY pad | `Signs.PlayPad` (`Kiosk.Play` if it gets a prompt) | "PLAY / Step on to jump in!" |
| Countdown sign | `Signs.RoundClock` + `Round.NextRound` / `Round.Live` | "ROUND CLOCK" over "NEXT ROUND 0:20" |
| Ranger Pip on the terrace rail | `Signs.PipRounds` | "Most points wins the round. / Mind the Rex. It's hungry. / - Ranger Pip" |
| HUD buttons | `Buttons.Shop`, `Buttons.Squad`, `Buttons.Play` | SHOP / SQUAD / PLAY |

**Abilities (Shop tab `Buttons.Abilities`, names and effects in `Shop.Items`):** Ghost Sense "See ghost colors from
farther away.", Iron Shell "Rival bumps push you 30% less.", Long Save "Ball save lasts 12 s instead of 8 s.". Help line
`Shop.AbilityHelp` "Equip one. Swap it in the lobby."; a mid-round swap shows `Shop.AbilityLocked` "Locked in for this round!".

**Neon table signs (GDD 26.9):** `Signs.RampArrow` "RAMP 2,500", `Signs.RampCombo` "COMBO 5,000", `Signs.JackpotSign`
"REX JACKPOT" over the live value; the R-O-A-R sign uses `Signs.RoarLanes`.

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

**Cliff boards:** `Boards.Live` "THIS ROUND" (Player / Round / Best), `Boards.Global` "ALL-TIME TOP 10" ("Be the first!" when
empty), `Boards.Jackpot` "REX JACKPOT" with "Go GIANT and BONK the Rex!" (and "x2 DURING RAMPAGE!"), `Boards.Cycle` "HAUNT
CYCLE", and the podium `Podium.Title` "ROUND CHAMPS". Leaderstats are "Points", "Balls" and "Best" (fixed server names).

## Event → Content key map (GDD section 20)
| Event | Key(s) |
|-------|--------|
| `IntroSwoop` | `Intro.*` |
| `BallReady` | `Banners.BallNumber` (+ `LastBall` on the final ball); first round's first ball: `Onboarding.Game1[1]` |
| `ChargeStart` | `Buttons.Hold` on the FLIP button; idle 8 s: `Onboarding.PlungerIdle` |
| `SkillShot` | `Banners.SkillShot` |
| `PerfectFlip` | `Banners.PerfectFlip` |
| `LaneLit` | `Signs.RoarLanes` light up; score float only |
| `RoarComplete` | `Banners.Roar`, `Toasts.KickbackReady` |
| `RampRun` | `Banners.Ramp` / `Banners.RampCombo` |
| `KickbackFire` | `Toasts.Kickback` |
| `BallSave` | `Banners.BallSaved` |
| `ExtraBall` | `Banners.ExtraBall` |
| `BallRescue` | `Toasts.BallRescue` |
| `GameOver` | `Banners.GameOver`, `Banners.FinalScore` |
| `NewBest` | `Banners.NewBest` (from game 2) |
| `GhostReveal` | `Reveal.Nameplate` with `Tiers[t].RarityCaps` and `EntryName`; `Species.*.Shrieks[t]`; `Reveal.Card[6/7]` |
| `GhostFade` | `Reveal.Fade` (revealers only) |
| `GhostCatch` | `Reveal.CatchPoints`, `Reveal.Caught`, `Species.*.Caught` |
| `Assist` | `Reveal.Assist` |
| `IndexNew` | `Reveal.NewEntry` |
| `CompanionChirp` / `SquadMatch` | `Squad.Chirp` / `Toasts.SquadMatch` |
| `MasteryStar` | `Toasts.MasteryStar` with `Index.StarCaps[n]` |
| `LureSpawn` | `Toasts.Lure[kind]` |
| `ServerBanner` | `Banners.Server[kind]` |
| `RexRespawn` (visible roar) | `Rex.Roar` (rev 4: no Rex reveal; `Reveal.Rex` deprecated) |
| `RexLoss` | `Banners.RexLoss` |
| `Knockout` | `Pvp.KnockoutBy` + `KnockoutPoints` / `Pvp.KnockedOut` |
| `GhostSpawn` (tier 5+) | `Callout.*` |
| Round start / end / Out | `Round.*` |
| `Gulp` / `GulpSpit` | `Banners.Gulped` + `GulpedSub`, `Rex.Gulp` / `Banners.Spit`, `Rex.Spit` |
| `RexBonk` | `Banners.RexBonk` (or `RexBonkDouble`), `Rex.Bonk` |
| `RexRescue` | `Toasts.RexRescuer` / `Toasts.RexRescued` |
| `RexRespawn` | `Rex.Respawn` (only if someone sees it) |
| `PotionGrow` / `PotionShrink` / `PotionMegaGrow` | `Banners.Giant` / `Tiny` / `MegaGiant`; flask tags `Signs.PotionGrow/Shrink` |
| `PotionDenied`, `SizeEnd` | `Toasts.PotionDenied`, `Toasts.SizeEnd` |
| `GiantShove` / `Shoved` | `Toasts.Shove` / `Toasts.Shoved` |
| `EyeEnter`, `EggCrack` | `Nest.Enter`, `Nest.TapHint`, `Nest.Crack`, `Nest.Rewards[reward]`, overflow lines |
| `CyclePhase` | `Cycle.Phases` under the round countdown (`Cycle.Countdown`; `Cycle.Bar` deprecated), `Cycle.NextMedal` / `AllMedals` |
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
| `ShopBuy` / `Equip` | `Toasts.Bought` / `Toasts.Equipped` |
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
| `RAMP_1` (Hard; was `RAMP_3` Easy) | "Ride the Spine Ramp" | "Flip it up the bone spine!" (F03's ramp retune landed) | One ramp run is already a Hard ask; 3 took about 15 games. |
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
