# Catalog: 001-be-the-pinball

Roll: Get the highest score / A dinosaur valley / Pinball / Haunted grey-green / Enemies are invisible until they're close / Size-changing potions

Reuse tags: **Kit** (already in lib/Kit), **Adaptable** (copy and adjust), **Game-specific**.
Paths are relative to `games/001-be-the-pinball/`. "Kit" rows now live in `lib/Kit` (module named in the row): use the kit version, not this file.

**Highlights worth reusing:** a 2D pinball physics sim with a bot player and checks (`shared/Sim`), ball-to-ball PvP and knockouts (`server/Game/Pvp`), a hidden-enemy reveal system with rarity tiers (`server/Game/Ghosts`, `client/Hunt/*`), size potions (`server/Game/Potions`), a crown-steal mechanic (`server/Game/Crown`), neon "aim here" signs (`server/World/NeonSigns`), a full 20-track original audio set (IDs below), and creature models built from primitives (Raptor, Trike, Rex in `shared/Models/Ghosts`).

## Server systems

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Game/Boards.luau` | 100 | Boards: leaderstats (Best, Cycle), the global top 10 and the cycle best (GDD 14; design/contract.md 5.3, 7.5). | Kit (`Kit.Server.Score`) |
| `src/server/Game/Clock.luau` | 34 | Clock: the only server time source (design/contract.md 5.3). Real = workspace:GetServerTimeNow(); tests use a fake. | Kit (`Kit.Server.Clock`) |
| `src/server/Game/Collection.luau` | 185 | Collection: the Ghost Dino Index, Mastery stars, companions (squad), reactions and the bad-luck counters | Kit (`Kit.Server.Collection`) |
| `src/server/Game/Crown.luau` | 155 | Crown: the cycle leader's crown and the Crown Steal (GDD 12.4; design/contract.md 5.3). | Adaptable |
| `src/server/Game/Cycle.luau` | 605 | Cycle: the round (rev 4, gdd 26.1; design/contract.md 16.1), built on lib/Rounds: | Kit (`Kit.Server.Rounds`) |
| `src/server/Game/Daily.luau` | 189 | Daily: the 7-day login streak and the 3 daily challenges (GDD 17.1-17.2; design/contract.md 5.3). | Kit (`Kit.Server.Daily`) |
| `src/server/Game/Economy.luau` | 160 | Economy: Fossils (GDD 16.1; design/contract.md 5.3). | Kit (`Kit.Server.Currency`) |
| `src/server/Game/Geo.luau` | 307 | Geo (private to Game): the table geometry the server validators need, read from Shared.Layout (WP-Table, the single | Game-specific |
| `src/server/Game/Ghosts.luau` | 731 | Ghosts: invisible ghost dinos (GDD 10, 13.5; design/contract.md 5.3, 7.3). Server truth in table coordinates. | Game-specific |
| `src/server/Game/Hub.luau` | 166 | Hub (private to Game): the Hub remote's actions (design/contract.md 6.3), the ProfileView and the player | Adaptable |
| `src/server/Game/Lantern.luau` | 56 | Lantern: the private 5 s x-ray look (GDD 15; design/contract.md 5.3). It doesn't reveal anything for others. | Adaptable |
| `src/server/Game/Lobby.luau` | 80 | Lobby (rev 4, contract 16.2-16.3): wires the terrace props the environment-artist builds. | Kit (`Kit.World.Lobby + Kit.Server (prompt and entry pad wiring)`) |
| `src/server/Game/Nest.luau` | 157 | Nest: the eye tunnels and the Egg Nest (GDD 11.3; design/contract.md 5.3, 8.6). The client runs the 3.3 s | Game-specific |
| `src/server/Game/Net.luau` | 404 | Net: the remotes (design/contract.md 6), sends, and the generic validation every inbound message goes through. | Kit (`Kit.Server.Net`) |
| `src/server/Game/NextGoal.luau` | 116 | NextGoal (pure): always exactly one goal, never empty (GDD 17.3 with its overrides; design/contract.md 5.3). | Kit (`Kit.Server.NextGoal`) |
| `src/server/Game/Onboarding.luau` | 40 | Onboarding (rev 4, gdd 26.11): game 1 is reduced to one-time client prompts on the account's first round, a 15 s | Adaptable |
| `src/server/Game/Podium.luau` | 161 | Podium: the top-3 avatars on the cliff podium (GDD 12.3; design/contract.md 5.3). They stay until the next Podium. | Kit (`Kit.Server.Podium`) |
| `src/server/Game/Potions.luau` | 243 | Potions: flasks on the pedestals, sizes and their timers, GIANT shoves (GDD 11.1-11.2; design/contract.md 5.3). | Adaptable |
| `src/server/Game/Pvp.luau` | 180 | Pvp (rev 4, gdd 26.5; contract 16.4-16.5): rival bumps, KNOCKOUT and the live round board. | Adaptable |
| `src/server/Game/Rarity.luau` | 123 | Rarity (pure): rarity and species rolls, Index entry ids and the bad-luck counters (GDD 10.1, 13.5). | Kit (`Kit.Server.Rarity`) |
| `src/server/Game/RateLimit.luau` | 67 | RateLimit: per-player token buckets and sliding windows (design/contract.md 5.3, 6.1). | Kit (`Kit.Server.RateLimit`) |
| `src/server/Game/Registry.luau` | 534 | Registry: per-player server state (design/contract.md 5.2). Real players and headless fakes (id < 0, player = nil) | Adaptable |
| `src/server/Game/Rex.luau` | 523 | Rex: the one shared Ghost Rex (GDD 10.6, 12.1; design/contract.md 5.3, 7.3). | Game-specific |
| `src/server/Game/Save.luau` | 309 | Save: the saved data (GDD 22 + version), migration and the global best board (design/contract.md 5.3). | Kit (`Kit.Server.Store`) |
| `src/server/Game/Score.luau` | 118 | Score: every point goes through here (GDD 9, design/contract.md 5.3). The client never sends a point value. | Adaptable |
| `src/server/Game/Shop.luau` | 114 | Shop: the Fossil Shop (GDD 16.2; design/contract.md 5.3, 6.3). Cosmetic only; every rule checked on the server. | Kit (`Kit.Server.Shop`) |
| `src/server/Game/Social.luau` | 116 | Social: Friend Boost (GDD 14; design/contract.md 5.3). Friendships are checked once per pair in a pcall and cached. | Kit (`Kit.Server.Social`) |
| `src/server/Game/Sys.luau` | 11 | Sys (private to Game): late-bound references to the peer systems, filled by Game/init before anything runs. | Game-specific |
| `src/server/Game/TableRules.luau` | 761 | TableRules: one player's game on the server (GDD 5.6-5.10, 8, 9, 19; design/contract.md 5.3). | Game-specific |
| `src/server/Game/Track.luau` | 181 | Track: validates ball reports and keeps a short history per player (GDD 19, design/contract.md 5.3). | Adaptable |
| `src/server/Game/init.luau` | 648 | Game: every server system for Be the Pinball: Ghost Rex (design/contract.md 5, 12.4). Owner: gameplay-engineer WP-Server. | Game-specific |

## World and level

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/World/Haunts.luau` | 98 | World/Haunts: ambient ghosts lurking on the cliff ledges, watching the table (owner: environment-artist). | Adaptable |
| `src/server/World/Lamps.luau` | 138 | World/Lamps: lit table detail so the playfield never looks like flat green at rest (owner: environment-artist). | Adaptable |
| `src/server/World/Landmark.luau` | 181 | World/Landmark: "the Old Bones", a colossal fossil Rex skeleton sprawled over the north ridge of the far valley | Adaptable |
| `src/server/World/Lobby.luau` | 267 | World/Lobby: the Rim terrace lobby (GDD 26.3; owner: environment-artist). Avatars walk here, overlooking the table, | Kit (`Kit.World.Lobby`) |
| `src/server/World/NeonSigns.luau` | 204 | World/NeonSigns: the table's live Neon signs (GDD 26.9; owner: environment-artist). Built at their UNLIT resting | Kit (`Kit.World.NeonSign`) |
| `src/server/World/Rim.luau` | 250 | World/Rim: the back cliff behind the top rail (owner: environment-artist). | Adaptable |
| `src/server/World/Rooms.luau` | 297 | World/Rooms: the places no play camera sees (owner: environment-artist). | Adaptable |
| `src/server/World/Signs.luau` | 130 | World/Signs: world signs with Content.Signs text (owner: environment-artist). | Kit (`Kit.World.NeonSign`) |
| `src/server/World/Sky.luau` | 76 | World/Sky: applies Theme.Lighting.Base to Lighting (owner: environment-artist). | Adaptable |
| `src/server/World/Table.luau` | 628 | World/Table: the tilted pinball table on the GDD 4.3 geometry (owner: environment-artist). | Game-specific |
| `src/server/World/Util.luau` | 325 | World/Util: shared helpers for the World builders (owner: environment-artist). | Kit (`Kit.World.Util`) |
| `src/server/World/Valley.luau` | 544 | World/Valley: the canyon around the table (owner: environment-artist). | Game-specific |
| `src/server/World/init.luau` | 147 | World: builds Rumbletooth Valley and the Ghost Rex pinball table (owner: environment-artist). | Game-specific |

## Models

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/Models/GhostLook.luau` | 244 | Models/GhostLook: tier looks for ghosts, the Rex and companions. | Adaptable |
| `src/shared/Models/Ghosts.luau` | 333 | Models/Ghosts: the Ghost Raptor, Ghost Trike, Ghost Rex and the two squad companions. | Adaptable |
| `src/shared/Models/NestRoom.luau` | 115 | Models/NestRoom: the hidden Egg Nest room. WORLD-UPRIGHT, pivot at the floor centre (the room's inside floor at y 0; | Adaptable |
| `src/shared/Models/Orb.luau` | 346 | Models/Orb: the player orb, its skins and trails, the mannequin and the demo orb. | Adaptable |
| `src/shared/Models/Pickups.luau` | 127 | Models/Pickups: potion pad, flasks, eggs, footprints and the crown. Pivot at the base centre (y = 0), upright. | Adaptable |
| `src/shared/Models/Rim.luau` | 161 | Models/Rim: the Podium, the cliff boards and signs. WORLD-UPRIGHT, pivot at the base centre (y = 0), | Adaptable |
| `src/shared/Models/Scenery.luau` | 194 | Models/Scenery: the valley kit. WORLD-UPRIGHT, pivot at the base centre (y = 0), deterministic per seed. | Adaptable |
| `src/shared/Models/TableKit.luau` | 564 | Models/TableKit: the pinball table pieces, built in TABLE-LOCAL space: | Adaptable |
| `src/shared/Models/Util.luau` | 203 | Models/Util: shared helpers for the model builders (internal; other modules use Models/init). | Kit (`Kit.World.Util`) |
| `src/shared/Models/init.luau` | 92 | Models: every builder for Be the Pinball: Ghost Rex (owner: modeler). Contract section 10, style.md "Model list". | Game-specific |

## Shared logic, config and content

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/shared/AudioIds.luau` | 33 | Audio asset IDs for Be the Pinball: Ghost Rex (owner: audio-composer). 0 = not uploaded or approved yet; | Game-specific |
| `src/shared/CameraMath.luau` | 142 | CameraMath: the pure GDD 7 camera solve (design/contract.md 3.6). Owner: gameplay-engineer (WP-Table). | Adaptable |
| `src/shared/Config/MetaTuning.luau` | 357 | MetaTuning: ghosts, Rex, potions, eggs, cycle, crown, economy, collection, retention, onboarding, validation and | Adaptable |
| `src/shared/Config/TableTuning.luau` | 212 | TableTuning: the table, ball, physics, camera and per-ball rule numbers (GDD sections 2, 4, 5, 7, 8, 9 and 24). | Adaptable |
| `src/shared/Config/init.luau` | 62 | Config: every tunable number for Be the Pinball: Ghost Rex (GDD section 24; layout in design/contract.md). | Game-specific |
| `src/shared/Content.luau` | 659 | Content: every player-facing string in "Be the Pinball: Ghost Rex" (owner: narrative-designer). | Game-specific |
| `src/shared/HuntWire.luau` | 87 | HuntWire: the per-viewer ghost frame (design/contract.md 3.8). Owner: gameplay-engineer WP-Server. | Game-specific |
| `src/shared/Layout.luau` | 525 | Layout: all table geometry as data (GDD 4.3 and 4.4; design/contract.md 3.2 and 9). One source of truth for the | Adaptable |
| `src/shared/Protocol.luau` | 260 | Protocol: remote names, Play kinds, Hub actions, server event names and the shared payload types | Kit (`Kit.Shared.Protocol`) |
| `src/shared/Sim/Bot.luau` | 301 | Sim/Bot: the bot-play harness (design/contract.md 12.2; the Producer's M1 "feels good" proxy). | Adaptable |
| `src/shared/Sim/Checks.luau` | 1131 | Sim/Checks: the M1 table acceptance checks as functions (GDD 2.2; design/contract.md 12.1). | Adaptable |
| `src/shared/Sim/Collide.luau` | 274 | Sim/Collide: collision primitives and the broadphase for the 2D table sim (internal to Sim, also used by | Adaptable |
| `src/shared/Sim/init.luau` | 1179 | Sim: the pure, deterministic 2D pinball sim (GDD 5; design/contract.md 3.3). Owner: gameplay-engineer (WP-Table). | Adaptable |
| `src/shared/Theme.luau` | 1031 | Theme: every visual token for Be the Pinball: Ghost Rex (owner: art-director). | Adaptable |
| `src/shared/Wire.luau` | 233 | Wire: ball state codes, BallReport flags and the OrbStream frame format (design/contract.md 3.7). | Adaptable |

## Client and UI

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/client/Bus.luau` | 112 | Bus: the one client event bus (design/contract.md 4.1). Owner: gameplay-engineer (WP-Table). | Kit (`Kit.UI.Client`) |
| `src/client/Hunt/Flasks.luau` | 193 | Hunt/Flasks: the flasks on the potion pedestals (GDD 11.1; design/contract.md 4.4), built from the GameState | Game-specific |
| `src/client/Hunt/Ghosts.luau` | 397 | Hunt/Ghosts: revealed (and lantern-lit) ghost models, the world reveal burst, and the own ball's reveal and catch | Game-specific |
| `src/client/Hunt/Lantern.luau` | 35 | Hunt/Lantern: the private 5 s look (GDD 15; design/contract.md 4.4). On the own `LanternUse` the server includes | Game-specific |
| `src/client/Hunt/Prints.luau` | 189 | Hunt/Prints: the footprint trails (GDD 10.3; design/contract.md 4.4). Every entity leaves the same prints: the last | Game-specific |
| `src/client/Hunt/Rex.luau` | 153 | Hunt/Rex: the shared Ghost Rex on this client (GDD 10.6; design/contract.md 4.4). The rumble | Game-specific |
| `src/client/Hunt/Tutorial.luau` | 121 | Hunt/Tutorial (rev 4, gdd 26.11): one-time contextual prompts on the account's first round only (Player attribute | Adaptable |
| `src/client/Hunt/init.luau` | 535 | Hunt: the client mirror of the server's hunt systems (design/contract.md 4.4). Owner: gameplay-engineer WP-Server. | Game-specific |
| `src/client/Main.client.luau` | 19 | Client bootstrap (design/contract.md 4.6): Bus, then Table, then Hunt, then UI. Each Start returns quickly. | Game-specific |
| `src/client/Table/Camera.luau` | 464 | Table/Camera: the scripted camera (GDD 7; design/contract.md 4.2 step 7). Owner: gameplay-engineer (WP-Table). | Adaptable |
| `src/client/Table/Companions.luau` | 185 | Table/Companions: the squad companions orbiting every orb (design/contract.md 7.1; style.md). Owner: WP-Table. | Adaptable |
| `src/client/Table/Ctx.luau` | 202 | Table/Ctx: shared state of the client table runtime (design/contract.md 4.2). Owner: gameplay-engineer (WP-Table). | Game-specific |
| `src/client/Table/Flippers.luau` | 112 | Table/Flippers: moves the World's anchored FlipperL / FlipperR models from the local sim (design/contract.md 7.6). | Game-specific |
| `src/client/Table/Input.luau` | 227 | Table/Input: keyboard, mouse and gamepad input -> the sim (design/contract.md 4.2, frame order step 1). | Adaptable |
| `src/client/Table/Intro.luau` | 240 | Table/Intro: the intro swoop (GDD 18.2; design/contract.md 4.2, 8.1, 8.2). Owner: gameplay-engineer (WP-Table). | Game-specific |
| `src/client/Table/Nest.luau` | 283 | Table/Nest: the Egg Nest sequence on the owning client (GDD Nest; design/contract.md 4.2, 8.6). Owner: WP-Table. | Game-specific |
| `src/client/Table/Orbs.luau` | 1091 | Table/Orbs: every orb on this client, own and remote, with the avatar upright inside (design/contract.md 7.1, 7.2). | Game-specific |
| `src/client/Table/Props.luau` | 226 | Table/Props: the table's own-state visuals (design/contract.md 4.2 step 4, 7.6, 9). Owner: gameplay-engineer. | Game-specific |
| `src/client/Table/Reporter.luau` | 180 | Table/Reporter: publishes the local sim (design/contract.md 4.3). Owner: gameplay-engineer (WP-Table). | Game-specific |
| `src/client/Table/TouchControls.luau` | 270 | Table/TouchControls: the mobile controls (design/contract.md 4.2; GDD 8; Theme.UI.Sizes). Owner: gameplay-engineer. | Adaptable |
| `src/client/Table/init.luau` | 627 | TableClient: the table runtime on each client (design/contract.md 4.2). Owner: gameplay-engineer (WP-Table). | Game-specific |
| `src/client/UI/Ambient.luau` | 544 | UI.Ambient: the client loop for the ambient ghosts on the cliff ledges (environment-artist, round-1 F02). | Adaptable |
| `src/client/UI/Audio.luau` | 1084 | UI.Audio: the ONLY module that plays sound (contract 2.1, 4.5; design/audio.md). | Adaptable |
| `src/client/UI/Board.luau` | 155 | UI.Board: the live round mini-board (GDD 26.5; contract 16.5), the 6th always-on HUD item. | Kit (`Kit.UI.Leaderboard`) |
| `src/client/UI/Boards.luau` | 314 | UI.Boards: the cliff board displays (contract 4.5 and 9; story.md "Cliff boards"). One SurfaceGui per board in | Kit (`Kit.UI.Leaderboard`) |
| `src/client/UI/Ctx.luau` | 519 | UI.Ctx: shared state and plumbing for every UI module (client only). | Adaptable |
| `src/client/UI/Events.luau` | 857 | UI.Events: maps gameplay events to text and screen juice (story.md "Event -> Content key map", GDD 7 shake table). | Adaptable |
| `src/client/UI/Feed.luau` | 492 | UI.Feed: every transient text layer (style.md "Banners", story.md "Text placement rules"). | Kit (`Kit.UI.Feedback`) |
| `src/client/UI/Format.luau` | 86 | UI.Format: pure text helpers for the UI (no services, no LocalPlayer; safe on a headless server). | Kit (`Kit.UI.Format`) |
| `src/client/UI/Hub.luau` | 972 | UI.Hub: the results hub card (GDD 17.5, style.md "Results hub card"), by onboarding stage: | Kit (`Kit.UI.Results`) |
| `src/client/UI/Hud.luau` | 758 | UI.Hud: the always-on HUD (style.md "The mobile HUD: exactly 5 always-on items"). This module owns 3 of the 5: | Adaptable |
| `src/client/UI/Index.luau` | 434 | UI.Index: the Ghost Index panel (GDD 13.1-13.4, style.md "Index panel"): a modal 88% x 86%, 2 rows x 7 cards | Kit (`Kit.UI.Collection`) |
| `src/client/UI/Intro.luau` | 212 | UI.Intro: the title card over the intro swoop (story.md "Intro", GDD 18.2). Table/Intro owns the camera swoop and | Adaptable |
| `src/client/UI/Juice.luau` | 312 | UI.Juice: screen juice (contract 4.5). Camera effects go through TableClient (only Table/Camera writes the camera). | Kit (`Kit.UI.Feedback`) |
| `src/client/UI/Kit.luau` | 362 | UI.Kit: themed building blocks on top of Lib.HudKit, using only Theme.UI tokens (style.md "UI look"). | Kit (`Kit.UI.Widgets`) |
| `src/client/UI/LightingFx.luau` | 136 | UI.LightingFx: tweens Theme.Lighting.Phases on CyclePhase (style.md "Atmosphere, ColorCorrection, Bloom per phase"). | Adaptable |
| `src/client/UI/Reveal.luau` | 520 | UI.Reveal: the reveal escalation's screen side (GDD 10.5, style.md "Rarity nameplates" and "Reveal escalation | Adaptable |
| `src/client/UI/Round.luau` | 317 | UI.Round: the round UI (GDD 26.1-26.3, contract 16). Plain step 1; the results card polish comes later. | Kit (`Kit.UI.RoundHud`) |
| `src/client/UI/Shop.luau` | 445 | UI.Shop: the Fossil Shop panel (GDD 16.2, style.md "Fossil Shop panel"). ORBS and TRAILS tabs; each card has a 3D | Kit (`Kit.Server.Shop`) |
| `src/client/UI/Streak.luau` | 223 | UI.Streak: the daily chest popup (GDD 17.1). Shown on the hub (from stage 2) when ProfileView.streak.claimable. | Kit (`Kit.UI.Daily`) |
| `src/client/UI/init.luau` | 120 | UI: every screen-space UI, the cliff boards, screen juice, lighting phases and all sound (contract 4.5). | Adaptable |

## Server bootstrap

| Element | Lines | What it does | Reuse |
|---|---|---|---|
| `src/server/Main.server.luau` | 9 | Thin bootstrap (owner: gameplay-engineer WP-Server). The world first, then every game system. | Game-specific |

## Audio assets (group-owned, reusable by ID)

| Name | Asset ID |
|---|---|
| Calm | 84662087226994 |
| Rampage | 106904447210030 |
| Reveal | 117713843285912 |
| Anticipate | 131960590386947 |
| Ding | 124363942594324 |
| Flip | 79172735061189 |
| Catch | 104704472056606 |
| Drain | 112631394349226 |
| Roar | 111248337120372 |
| Potion | 106518026114393 |
| Sting | 106266442011568 |
| Rumble | 112621901332764 |
| Whoosh | 108235262990383 |
| Chime | 136979302623236 |
| Podium | 73919744059030 |
| GameOver | 133198584163784 |
| SurgeRiser | 79765977490101 |
| NewBest | 107465931343079 |
| EggCrack | 76793023060730 |
| Lantern | 123210377671192 |

## Tests

- `tests/00_boot.luau`: 00_boot: every shared and server Game/World module loads; World.Build() is idempotent and within budget.
- `tests/10_sim_checks.luau`: 10_sim_checks: the M1 table checks (contract 12.1), except the tunnel sweeps (11_sim_tunnel).
- `tests/11_sim_tunnel.luau`: 11_sim_tunnel: no tunnelling at radius 4, 7.2 (GROW), 8.8 (MegaGrow) and 1.6 (SHRINK): 10,000 balls each, 0 failures.
- `tests/12_sim_bot.luau`: 12_sim_bot: the bot-play harness vs the contract 12.2 targets.
- `tests/13_sim_kickback.luau`: 13_sim_kickback: a kickback shot must return the ball to the playfield (QA round 1). With game 1's unlimited
- `tests/20_server.luau`: 20_server: server table rules through Game.Test (contract 12.4, rev 4 section 16): claim validation, scoring, ball
- `tests/21_seam.luau`: 21_seam: the real client sim drives the real server rules through Wire.playFromEvent.
- `tests/22_hunt.luau`: 22_hunt: ghost reveal and catch scoring through Game.Test (contract 6.2 RevealRequest / GhostCatch), in a rev-4 round.
- `tests/23_round.luau`: 23_round: the rev-4 round loop (contract 16; redesign-plan "QA minimum", S1 items).
- `tests/24_s2.luau`: 24_s2: rev-4 S2 rules (contract 16.5; redesign-plan "QA minimum"): Rex loss, Bump/KNOCKOUT, every-hit scoring,

