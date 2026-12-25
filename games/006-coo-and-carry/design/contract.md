# Tech contract: Coo & Carry (game 006)

Owner: gameplay-engineer. Binding, in order: `owner-notes.md` (current block), `decisions.md`, `gdd.md`, `style.md`
(models, layout), `sheet.md`; `advice.md` + decisions 15-21 win where they differ. Every number lives in `src/shared/Config.luau` under the GDD §18 names (`Config.Sky.RibbonMult`,
`Config.Hawks.Gap`, ...); this contract names numbers, it never fixes them. Strings: `Content.luau`; looks: `Theme.luau`.
"§n" = GDD section. **M1** = core build (Phase 4A, Gate C), **4B** = full build, **M2** = second milestone.

## 1. Reuse first
### 1.1 Kit v2 (configured only in `Game/KitConfig.luau`, from Config; pattern `scripts/kitdemo`)
| Kit | Use | M |
|---|---|---|
| `Rounds`, `Lives`, `Score.top`, `Podium` default, `NextGoal` | **off** (persistent world). Rounds needs K7 below | - |
| `Currency` | `name "Coins"`; earned only via `Currency.credit(h, n, reason)` from `Game/Pay` (sales, postage, tips, parcels, DODGE!, Big Order). `currency.boost = Kit.boost` stays off in M1 | M1 |
| `Score` | `leaderstats { "Coins" }`, `top = false` | M1 |
| `Shop` | `kinds { "satchel", "wings", "roost" }`; items `satchel2..6`, `wings2..5`, `roost2..4` (price = Config tier costs); tier = highest owned; K8 `canBuy` enforces order + "perched at a Post Office counter". Booth tiles at Roost Row via `Kit.World.Booth.stand`. 4B: `skin`, `trail` | M1 |
| `Events` | `order { "BigOrder" }`, `length = Config.BigOrder.Length`, `gap = Config.BigOrder.Gap - Length`; hooks EventStart/EventEnd drive `Game/Orders`. Market Flash is game-side (own schedule) | M1 |
| `Podium` | `anchor = "PodiumAnchor"` (a World part Game moves to the bell town before `show`); top 3 by Big Order units | M1 |
| `Announce` | Flash, Big Order start/filled/fizzled, arc finales (keys = Content ids) | M1 |
| `Net`, `RateLimit`, `Clock`, `Hooks`, `Handles`, `Store`, `Test` | every remote (§9), one Clock for every timer, fakes for tests | M1 |
| UI: `HudLayout` (every always-on slot), `Feed`, `Tooltip`, `Tags` (Fledgling, Ruffled, Postbird, Dizzy), `Feedback`, `Shop` | ui-engineer | M1 |
| `Boards`, `Milestones`, `Daily`, `Stations` (Sorting Desk), `Robux`/`Offers` (ids 0), `Invites`, `BoardWall`, `Goals` | §1 GDD tables; fed by `Kit.count` from `Game/Pay` and `Game/Stats` | 4B |
| `lib/Sfx` (AudioIds names, 0 = silent), `lib/Build`, `lib/HudKit`, `lib/Data` (through Kit Store) | everywhere | M1 |

**Kit requests** (gameplay-engineer in G0, part of G2; kitdemo tests, full kitdemo suite + `check.sh` 002/004/005):
- **K7** `rounds = false`: `if config.rounds ~= false then Rounds.Start(..)` (init ~577); `Rounds.reset()` returns early
  when never started. Test: 900 s with `rounds = false` → no KitPhase, no podium, also after `Test.reset`.
- **K8** Shop `canBuy(h, item) -> (boolean, reason?)` before `Currency.spend` and `onBuy(h, item)` (pcall) after the owned
  write; both nil = today's path. `canBuy` checks the SERVER-side position (PerchAt), never the prompt.
- **K9** none: `Podium.show` reads the anchor when it runs; Game moves the anchor, shows at EventEnd, clears at EventStart.
- **Before 4B ships:** an UpdateAsync session lock in Kit Store; Lib.Data BindToClose waits only 2 s for 12 saves.

### 1.2 Game 004 files (copied, never edited in place; 004 path → 006 path)
| 004 source | 006 | Changes |
|---|---|---|
| `shared/Flight.luau` | `shared/Flight.luau` | Mods gain `fill` (speed x (1 - FillSlow x fill)), `ribbon` (maxH x RibbonMult, sink 0 in a lane), `stamina`/`puffed` (no climb). Zones: `free` + soft world box (`Bounds`, `Ceiling`, EdgePush); sealed/goal/netted/cards removed. `Flight.live` reads 006 attrs (§4.2). All numbers from Config |
| `shared/Rules.luau` (`dashUse`) | `shared/Rules.luau` | single-charge dash with Wings cooldown; + snatch/hawk/loose pure rules (§5-8) |
| `server/Game/Actors`, `Guard`, `Character`, `Assets`, `Ctx`, `Bots` | same names | Actors keeps a 1 s position ring (Heartbeat samples) for swept tests and lag rewind; Guard headroom = `Config.Sky.RibbonMult` (x2.0); Character dresses cap/satchel/tubes/sprout; Assets loads Pigeon, PigeonPlain, Hawk; Bots = fake-player policies + session sims |
| `client/Control/{init,Pilot,Input,Cam,Buttons}` | same | Pilot: stamina, ribbons, lunge homing, knock/sea bounce, perch slow-down; Cam pull-back by tower height; Buttons FLAP / DASH⇄SNATCH / HOME; no turret/aim |
| `character/Animate.client`, `Health.server` | same | empty overrides, unchanged |
| `shared/Models/{Pigeon,Mesh,Looks,Birds,Util}`, `assets/meshlib.py`, `MeshIds.Pigeon*` | world-builder copies | + cap, satchel, leg tubes, sprout; hawk mesh via `assets/hawk/build.py` |
| `client/View/{PigeonView,Fx,Mood}` | ui-engineer copies | + Perch/Strain poses, Ruffled/Dizzy; Mood = HighSky/Delivery/BigOrder layers |
Catalog: 002 `World/Sky` clouds and `client/App` pcall-start pattern, 002 HudLayout slot table, 005 coalesced saves and
clamp-on-load, 005 `design/economy.py` bot-proof method (§11 test 100). Everything else below is new.

## 2. File tree and owners (exactly one owner per file)
| Path | Owner | Purpose |
|---|---|---|
| `default.project.json`, `src/server/Main.server.luau`, `src/client/Main.client.luau` | gameplay-engineer | Rojo map; thin bootstraps (client: pcall Control, View, UI `Start()` in that order) |
| `src/character/*` | gameplay-engineer | empty Animate/Health overrides |
| `src/shared/Config.luau` | gameplay-engineer | every number (§12 sections) |
| `src/shared/{Flight,Sky,Market,Cargo,MailRules,Rules}.luau` | gameplay-engineer | PURE shared rules (client quotes and server use the same code) |
| `src/server/Game/init.luau`, `KitConfig`, `Ctx` | gameplay-engineer | wiring, tick, `Game.Test`; kit cfg; shared state |
| `src/server/Game/{Actors,Guard,Character,Assets,Birds}` | gameplay-engineer | positions, movement check, rig, meshes, per-bird state (tiers, cargo, perch, zone, stamina shadow, sea, HOME, respawn, Fledgling) |
| `src/server/Game/{Market,Mail,Loose,Hawks,Snatch,Npcs,Orders,Intro,Pay,Profile,Stream,Bots}` | gameplay-engineer | §5-§8 systems; Pay = every coin + stats; Profile = save/clamp; Stream = actor snapshots |
| `src/client/Control/*` | gameplay-engineer | flight controller, input, camera, FLAP/DASH/SNATCH/HOME buttons |
| `src/client/UI/*` (incl. `HudSlots.luau`) | ui-engineer | HUD, compass (red/gold, ON THE WAY +), trade panel, board cards, tube, chips, altimeter, Flash/Order banners + tally, hints, intro text, shop panel |
| `src/client/View/*` | ui-engineer | PigeonView, **TowerView**, ActorView (hawks + Postbirds from Stream), LooseView, MarkerView (beams), DeliveryView (shutters, bubble, reaction, coin arc), MarketView (pile scale, bubble throb), TelegraphView (ring, glint, edge arrows), Fx, Mood |
| `src/shared/Layout.luau` | world-builder | THE World/Game interface: every anchor as data (§6) |
| `src/shared/MeshIds.luau`, `src/shared/Models/*`, `assets/*` | world-builder | mesh ids; every style.md model; hawk generator |
| `src/server/World/*` | world-builder | `World.Build(opts?)` idempotent; places models at Layout positions; streaming modes |
| `src/shared/Content.luau` / `Theme.luau`, `ImageIds.luau` / `AudioIds.luau`, `audio/*` | game-designer / art-director / audio-composer | text / looks / audio (4B) |
| `tests/*.luau` | qa-playtester | headless suite from §11 |

## 3. Server architecture
`Game.Start(opts?: { manual: boolean?, seed: number? })`, idempotent: `World.Build()` → `Character.buildStarter()` →
`Kit.Start(KitConfig.build())` → systems `Start` → Heartbeat `Game.tick(dt)` (tests: `Game.Test.run`). Fixed order, each
in a pcall (an error counts `Ctx.stats.errors`, logs once per key, never stops the tick):
**Actors** (sample every root, 60 Hz) → **Guard** (10 Hz) → **Birds** (20 Hz: zone, perch, sill/sea/bounds, stamina shadow,
homing) → **Market** (regrowth 2 Hz, chute steps) → **Mail** (swept sill checks, offer timers) → **Loose** (30 Hz catches)
→ **Snatch** → **Hawks** → **Npcs** → **Orders** (Flash, Big Order) → **Stream** (10 Hz) → **Profile** (coalesced dirty saves).
No system yields; every wait is a Clock deadline checked in the tick. `Ctx`: `now()` (Kit Clock), `rng(stream): Random`
(seeded from `seed` + stream name), `emit(h, kind, data)` / `emitAll`, `attr(h, k, v)`, `wattr(k, v)`, `stats`, `npc(key)`.
Every player action is rejected until `Profile.ready(h)` (after Store load + clamp + plot assigned).

## 4. The bird: physics ownership and the Guard
### 4.1 Character (copy of 004)
StarterCharacter = invisible root (2.6 cube) + Humanoid (no limbs, PlatformStand flight, states disabled) + `Look`
(`Models.Pigeon.build({ postie = true })`: cap, satchel, tube R; tube L at Satchel III, 3rd tube at V as a satchel pocket;
sprout while Fledgling). `game.json` serverSize 12; a 13th bird gets plot 0 (HOME lands at the Post Office;
`Profile.ready` never waits for a plot). Collision groups `Birds` (no bird-bird), `Solid`, `Look`. **The client owns the root**
(`SetNetworkOwner(player)` after every un-anchor); the server never moves it except by teleport (`Actors.setPos` +
`Guard.teleported`) or by asking the client (`GameEvent knock {dir, dist}` → Pilot applies, Guard `allow(dist)`).
RespawnTime = `Config.Respawn`; CharacterAdded → dress + place at the roost perch. **Only `Humanoid.Died` drops cargo**
(loose items spawned and cargo cleared in ONE `Store.update`); PlayerRemoving/CharacterRemoving never spawn items, the
cargo stays saved (no duplication by leaving).

### 4.2 Flight (Pilot on the client, Bots/Npcs on the server, same `Flight` code)
`Flight.live(get, now, pos)` builds Mods from public attrs: `SpeedMult` (Wings, server-set), `Fill` (load / cap,
server-set), `DizzyUntil` (no flap/dash, x DizzySpeed), `PuffedUntil`, plus `Sky.at(pos, heading)` →
`{ ribbon: number (1 or RibbonMult), washing: boolean, high: boolean, safe: string? }` (4B: `lift` thermals, `smoke`).
`Sky` is pure: ribbons = for each town pair two lanes (`Sky.ribbons(): { { a, b, dir, y0, y1, width } }`) over the middle
`RibbonCover` of the line between `Layout.Towns` centres, offset ±15, `Sky.RibbonWidth` wide; 4B thermals = `Layout.Thermals`. The world-builder
DRAWS `Sky.ribbons()` (Beams); nobody hand-places a lane. Stamina is client-simulated with `Config.Stamina` (no server shadow; accepted risk: it only speeds the climb).
Perch: the Pilot eases below `Config.Perch.Speed` within `Config.Perch.Radius` of a Layout pad (feels like landing).

### 4.3 Guard (004 token bucket, retuned)
`budget += guardSpeed(mods) x Config.Guard.Slack x dt`, cap `Config.Guard.CapSeconds` of travel, where `guardSpeed =
sqrt((maxH x RibbonMult)^2 + climb^2)` **always** (headroom x2.0 everywhere; no lane test), so a
Wings V bird at ~145 studs/s in a ribbon never trips it. A valid Dash adds `maxH x RibbonMult x Dash.Mult x Dash.GuardTime`;
knocks and sea bounces add via `Guard.allow`. Budget < 0 on `Strikes` consecutive checks = flag (`stats.guard`), snap to
the last good position only when `Config.Guard.Enforce` (log-only through G4; ON before the Gate C upload).
Outside `Config.World.Bounds` + slack or above `Ceiling` + slack: always snap. A flag in the last `SuspectSecs` voids a
catch, a snatch and a Big Order delivery. Teleports (HOME, respawn, intro) skip until near the target or `TeleportGrace`.

## 5. Systems
### 5.1 Birds and cargo (`Game/Birds`, pure `Shared/Cargo`)
Cargo = ordered stacks bottom→top `{ { g: GoodId, n: int, npc: boolean } }` (buy order; mixed goods). `Cargo.weight`,
`Cargo.add(c, g, n, npc)`, `Cargo.popCrate(c, perCrate) -> (g, n, npc)` (top visible crate = up to `Tower.WeightPerCrate`
units of the top good: max(1, floor(`Config.Tower.WeightPerCrate` / unit weight))), `Cargo.add` merges into the top stack
when good and NPC tag match; crates per stack = ceil(weight / WeightPerCrate). `Cargo.encode(c): string` = one char per
crate, bottom→top: `C S F T H` (Crusts, Seeds, Fish, Teacups, cHeese), lowercase = NPC-tagged; above `Config.Tower.MaxCrates`
the bottom crates are dropped from the string (the top stays exact). Public attr `Tower` = that string,
`Load`, `Cap`. `Birds.zone(h)`: "safe" (inside a Safe Roof), "low", "high" (y > Sky.CloudLineY) → attr `Zone`.
`Birds.perch(h)`: pad id within `Perch.Radius` + `Perch.Slack` and speed < `Perch.Speed` + slack → attr `PerchAt`
("" none; ids `Crumbsby.Stall`, `.Chute`, `.Board`, `Roost.Counter`, `Roost.Board`). Sea (`Layout.isSea(pos)`): SPLOOSH,
top crate gone, knock up `Sea.Bounce`, stamina refilled. HOME: `Home()` → checks empty satchel + empty tube + cooldown →
`HomingUntil` (`Home.Channel`); a hawk hit or a snatch cancels it; at the end `RequestStreamAroundAsync`
(task + pcall) then teleport to `Layout.Roost.plots[plot].perch`. Fledgling = until Satchel II **and** `Snatch.FledgeSeconds`. Bounds ±1,450 (soft push), ground ±1,500.

### 5.2 Market (`Game/Market`, pure `Shared/Market`)
Pure: `Market.buyPrice(good, pile)`, `sellPrice(town, good, bubble, far)`, `quoteBuy(good, pile, n, impact)`,
`quoteSell(town, cargo, bubbles, impact, flash, order) -> { lines, total }`, `bestBuyer(cargo, state, impact) -> (town, total)`.
Server state: `pile[good]`, `bubble[town][good]` (floats; regrowth per `Goods.PileRefill`/`BubbleRefill`), per-player
`moved[h][key]` rolling window (`ImpactCap` units per `ImpactWindow`) and `personal[h][key] = { units, until }`.
4B: over the cap a unit moves only a personal offset (sticks `PersonalStick`); M1: the shared cap only. **BUY** `Buy(n)`: PerchAt is a Stall,
n = 0 means FILL; clamps to room, coins and pile; prices per unit, each ≥ 1. **SELL** is automatic while `PerchAt` is a
Chute: one unit per `ChuteStep` for wanted goods (Big Order units first at order pay (leavers forfeit podium and fill bonuses), then Flash on the first `Flash.CapWeight`
weight, then the bubble); leaving the pad stops it; a bubble at 0 skips that good. Parcel units count in `moved` (no pump).
**Replication (cheap):** workspace attrs `Pile_<Good>` and `Bubble_<Town>_<Good>` (ints, 15 total), written at most
`Config.Net.PriceHz` (2 Hz) and only when the int changes; the owner's personal offsets go privately as `GameEvent impact`
(4B; on change, ≤ 2 Hz). Clients compute every quote and the gold compass with the same `Shared/Market` code.

### 5.3 Market Flash and Big Order (`Game/Orders`)
Flash: own schedule `Flash.Gap` random (Ctx.rng "flash"), never the same pair twice, never the order town; attrs
`FlashTown`, `FlashGood`, `FlashUntil`, `FlashNextAt`; the bubble refills to max at start. Big Order: on Kit
EventStart pick (town, good) ≠ Flash pair; attrs `OrderTown`, `OrderGood`, `OrderNeed` (humans capped), `OrderGot`,
`OrderUntil`, `OrderTally` (JSON top 5 `{ {id, name, n} }`, ≤ 1 Hz); first delivery x`First`; filled closes it; EventEnd
→ podium (Game moves `World.PodiumAnchor` to `Layout.Towns[T].podium`) + bonus lines via `Pay`. Leavers keep their units.
Client-side beacon from `Layout.Towns[T].bell`. 4B: the order approach lane is snatchable (`Rules.snatchZone`).

### 5.4 Mail (`Game/Mail`, pure `Shared/MailRules`)
Letter = `{ uid: int, kind: "oneoff" | "arc" | "second" | "intro" | "home", arc: string?, step: int?, from: RecipientId,
to: RecipientId, town: TownId, dist: number, postage: int, parcel: { good, qty, price }?, takenAt: number?, par: number,
owner: number (UserId), carrier: number?, state: "OFFERED" | "IN_TUBE" | "FALLING" | "STOLEN" }` (DELIVERED/LOST are exits).
Pure: `MailRules.postage(dist, rank)`, `par(dist, wings)`, `tip`, `parcelQty(cap, weight)`, `pickOffers(boardTown, arcsDue,
rng, wants) -> { spec }`, `fill(template, params)`, `transition(letter, event) -> (letter?, effects)` (the §7.3 table as
data; every row tested). Per player: `boards[boardId] = { slots[3] = { letter?, refillAt, expireAt } }` generated lazily on
first perch, `tube[1..slots]`, `returnLock[uid]`, `arcs` (saved, §7). **Arc letters are derived, never stored:** an arc
with `step = k` (next letter index) and no live copy is OFFERED in slot 1 of its sender's town board (Second Copy when
`arcs[id].second`, after `SecondCopyDelay`). So logout = drop one-offs, arcs reappear from saved progress.
Parcel price locks from the bubble only (no Flash/Order bonus); a partial parcel pays per unit delivered, non-NPC units
first. Arc slot 1 never expires. Delivery: Mail tests the swept segment (Actors ring, last tick → now) against `Layout.Recipients[to].sill` radius
`Letters.SillRadius`; pays at once via `Pay`; `GameEvent delivered { uid, to, text key, react, coins, reply? }` to the
carrier and `GameEvent reading { to, key }` to players within 200 studs (DeliveryView queues readings per recipient).
Replies go into a free tube slot or the recipient town's board slot 1. Remotes: `TakeLetter(slot)`, `ReturnLetter(tube)`.
Private state goes to the owner only: `GameEvent mail { tube, boards[PerchAt], arcs }` on change + `GameSync`.
4B: letter stealing (FALLING/STOLEN, sniff, Second Copy from loss; a leave with an arc letter falling or stolen sets
`arcs[id].second = true` before the save), Nest Home Letter. Public: attr `Tubes` = "10" style (1 = a letter inside; caps turn red for everyone), `LetterTo` is **not** public.

### 5.5 Loose items (`Game/Loose`, pure `Rules.loosePos`)
Item = `{ id, kind: "crate" | "letter", g?, n?, npc?, uid?, p0: Vector3, v0: Vector3, t0: number, victim: number?,
headUntil, expireAt }`. Path is deterministic: `Rules.loosePos(item, t)` (horizontal v0 decays, fall `Loose.CrateFall` /
`LetterFall` zigzag; a popped crate leaves sideways at `Loose.PopSpeed`, away from the attacker, plus `Tower.PopUp`;
the victim's knock follows the attacker's direction), so the network carries only `GameEvent loose { item }` (all) and `looseEnd { id, how, by }`.
Catch test at 30 Hz per bird: swept segment of the bird (Actors ring) vs the item at `t - Actors.lag(h)` (lag rewind,
capped `Loose.LagCap`), radius `CatchRadius + min(relSpeed x Loose.SlackPerSpeed, Loose.SlackCap)`, so a 145 + dash bird
cannot tunnel. Head start: only `victim` until `headUntil`; same tick → victim in head start, else the closer bird.
Full satchel: "FULL!" to that bird, item keeps falling. Ground (`Layout.groundY`), sea or `expireAt` → gone (teacups shatter
event). Max live items `Loose.Max` (oldest expires first). LooseView may hide an item optimistically on a local pass and
restores it if no `looseEnd` within 0.5 s.

### 5.6 Hawks (`Game/Hawks`; server state, client visuals)
Count = `Base + floor(highBirds / PerHighBirds)`, ≤ `Max`. Hawk = `{ key, state: "rest" | "telegraph" | "dive" | "leave",
pos, target?, impactAt? }`. Scheduling is **per bird**: each eligible bird (high sky anywhere outside Safe Roofs, carrying
goods, not a fresh Fledgling) accrues `dt / Gap x (1 + load / LoadRef)`; at ≥ 1 (and `MinGap` since its last dive) a free
hawk is assigned. **No pursuit in M1:** it appears `Hawks.ReentryBack` behind-above the target (off screen), then
`telegraph` (fixed `impactAt = now + Telegraph`; `GameEvent dive { key, target, impactAt }` to all); the client draws
shadow/ring/arrow and flies the hawk on a curve ending at the target's LIVE position, so speed never matters. **Dodge:** a
Dash received in `[impactAt + DodgeWindow[1], impactAt + DodgeWindow[2] + min(lag, Hawks.LagCap)]` (the early edge never
shifts); resolve at the late edge. DODGE! (+`DodgeCoins`), else hit: `Birds.popTop(h, 1 or 2)` → Loose, knock down
`KnockDown`, cancel Homing. Never letters or coins. Idle hawks circle the Crag (Stream). Scripted first-minute dive: `Intro`
calls `Hawks.forceDive(npcKey)` over Crumbsby (once per player, ≤ 1 per `Intro.ScriptedGap` per server).

### 5.7 The Snatch (`Game/Snatch`, pure `Rules.canSnatch`; M1 = crates only)
`Rules.canSnatch(a, b, ctx) -> (ok, reason)`: both non-Fledgling, both high and not safe, a carries ≥ `MinCarry`, b carries
≥ `MinCarry` weight (letters-only birds can't be snatched in M1), b not Ruffled, a's Ruffled ends if it snatches, pair lock
(a→b) free, NPC lock per player. **Button:** the server pushes only the NON-geometric eligibility of birds within
`EyeRange + 60` (`GameEvent snatchable { ids }` to a, `eyes { ids }` to b, on change); the client shows SNATCH from
rendered positions (`LockRange`, `LockCone`) and starts the lunge locally. `Snatch(target)` ("p<UserId>" / "n<k>"): the
server re-checks with both lags rewound, range `LockRange + slack(relSpeed)`, cone `+ Snatch.ConeSlack`; a refusal sends
`snatchEnd { result = "refused" }` and the Pilot aborts. Accept → `lunge { a, b, t0 }`, attr `LungeAt`, `glint { from, t0 }`
to b at once. **Counter:** b's Dash counts if received in `[t0, t0 + CounterWindow + min(2 x lag(b), Snatch.LagCap)]`
(round trip), **even on cooldown** (it still spends the dash; decision 18): a Dizzy + a's top crate pops (b's head start),
"DODGED!". Resolve at the window end: min distance a↔b over the lunge (Actors ring) ≤ `HitRange + min(relSpeed x
Snatch.SlackPerSpeed, Snatch.SlackCap)` → b's top crate → Loose, b Ruffled, pair lock; else miss: a's next dash cooldown
x`MissCooldownMult`. NPCs counter only when their seeded reaction (`Npc.React`) beats the window. Two snatchers, one
target: first resolved wins, Ruffled stops the second.

### 5.8 NPC Postbirds (`Game/Npcs`)
`Npc.Count` by humans; each `{ key = "n1".., look, body: Flight.Body, cargo, plan }`, stepped server-side with `Flight.step`
over Layout waypoints at the route's altitude (low y `Npc.LowY` or high y `Npc.HighY`, `HighShare` seeded per trip;
Rindleford's plateau via its approach waypoints). They buy and sell through the same `Market` functions as players (impact
cap applies), pause `Pause` per stall, get hawk dives through the same scheduler, can be snatched, deliver `BigOrderUnits`
once per order at a seeded time. Public attrs live on a server Folder `workspace.Npcs.<key>` (no parts): `Tower`, `Name`.

### 5.9 Stream (`Game/Stream`): hawks and Postbirds as data
Unreliable remote `Actors`, 10 Hz, one `buffer` per send: per entity `u8 id, u8 kind|state, 3 x f32 pos, i16 yaw (deg x 100),
i16 vy`. 9 entities ≈ 150 B/send ≈ 1.5 KB/s. ActorView interpolates 100 ms behind, renders meshes from a pool, hides
beyond `Theme`/Config `Net.ActorDrawRange`. Late joiners get full state on the next send (no deltas).

### 5.10 Intro and onboarding (`Game/Intro`)
First join (`introDone` false): place at `Layout.Intro.basket`, `GameEvent intro {}`; Gus hands `Whistle1` (kind "intro")
into the tube; `Layout.Intro.rings` passes tracked by Birds (swept); scripted dive at ~`Intro.HawkAt`; hint triggers
(`hintsSeen`) are server-decided "first time" events (`GameEvent hint { id }`), the UI shows them. Skip = `IntroDone()`.

### 5.11 Pay and stats (`Game/Pay`)
`Pay.credit(h, reason, lines: { { key, amount } })`: one Currency.credit with the itemised lines (`GameEvent pay`), Loft
+15 % and Dovecote +10 % as their own lines, capped lines when capped (learned). Stats saved in `data.game.stats` +
`Kit.count` (4B boards/milestones read them).

## 6. World/Game interface: `Shared/Layout.luau` (world-builder) and anchors
Streaming means the client may not have a sill, pad or chute instance, so **no gameplay or marker code looks up world
instances**. Everything reads `Layout` (pure data, same on server and client); `World.Build` places models at those
positions. QA test 015 checks each Layout anchor against the built part (≤ 0.5 studs).
```lua
Layout.Towns[TownId] = { center: Vector3, stall: CFrame, chute: CFrame, board: CFrame, bell: CFrame, pile: CFrame,
    bubbles: { [GoodId]: Vector3 }, podium: CFrame, approach: { Vector3 } }       -- pads = stall/chute/board positions
Layout.Recipients[RecipientId] = { sill: Vector3, spot: CFrame, town: TownId }
Layout.Roost = { center: Vector3, counter: CFrame, board: CFrame, plots: { { cframe: CFrame, perch: Vector3 } } } -- 12
Layout.Intro = { basket: CFrame, rings: { CFrame } }        Layout.Crag = { top: Vector3, perches: { Vector3 } }
Layout.Scarecrow: CFrame   Layout.Thermals: { Vector3 }   Layout.Washing: { { a: Vector3, b: Vector3 } }
Layout.Smoke: { { pos: Vector3, r: number } }   Layout.isSea(pos): boolean   Layout.groundY(x, z): number (±2 studs of the build)
Layout.Waypoints[TownId][TownId]: { Vector3 }   -- NPC and bot routes (low line; high = same xz at Npc.HighY)
```
Radii and speeds (Safe Roof, perch, sill, bounds, Cloud Line) are Config, not Layout. **workspace.World** must contain:
`World.PodiumAnchor` (invisible Part), `World.Solid` (Folder: ground, buildings, landmarks: raycast set), `World.Sea`
(Part, top at sea level), `World.Impostors` (Persistent), `World.Towns.<TownId>` (Model, ModelStreamingMode Default), `World.Roost.Plot<i>`
(Model; Game calls `Models.Roost.tier(n)` into it on tier change, M1), `World.Ribbons` (Persistent: one anchor part per lane, Beam segments ≤ 100 studs), 4B `World.Thermals`. Model names and
builders exactly as style.md "Model list" (`Models.Pigeon.build`, `Models.Hawk.build/fallback`, `Models.Goods.crate`,
`Models.Mail.loose`, `Models.Townsfolk.build/spot`, `Models.Market.*`, `Models.Roost.tier`, ...). World never requires Game.

**Streaming plan:** `StreamingEnabled` true, `StreamingMinRadius 256`, `StreamingTargetRadius 1024`,
`StreamOutBehavior Opportunistic`. Persistent: ground slabs + sea (no fall-through, the high-sky quilt view), the
Scarecrow, Crag, Cheese Mountain, 5 town impostors, ribbon anchors (≈ 580 parts). Atomic: only small functional models
(stall, chute, board, recipient spot, roost plot); the Big Order beacon is client-side from `Layout.Towns[T].bell`. At 145 studs/s the min radius is ~1.7 s and the target radius ~7 s ahead; when a
bird crosses `Net.PrefetchRange` of a town on a closing course, the server calls `RequestStreamAroundAsync(town)` (task,
pcall, ≤ 1 per town per 20 s). Pilot uses `Layout.groundY` when its down-ray misses (never falls through). Markers, beams
and compass are client-local parts built from Layout (MarkerView), so targets show before the town streams in.

## 7. Saving (Kit Store blob; `Game/Profile`)
`storeName "CooCarry_v1"`, `saveDefaults.game = { v = 1, cargo = {}, arcs = {}, playSeconds = 0, fledged = false,
introDone = false, plot = 0, hintsSeen = {}, stats = { lettersDelivered, unitsSold, catches, dodges, snatches,
snatchDodges, bigOrderPodiums, arcsDone } }`; tiers = Kit Shop owned items (one source). `arcs[id] = { step, done,
second }`. Not saved: tube letters, offers, loose items, prices, Ruffled/Dizzy. **Clamp on load:** unknown goods and arcs
dropped, n integer ≥ 1, cargo trimmed from the top to capacity, step in range, coins ≥ 0. Cargo changes mark the blob
dirty; Profile coalesces (`Store.update` immediately, Lib.Data autosave 60 s + leave + BindToClose). Fakes (id < 0) use the
memory backend only. A failed load = play with defaults, never saved (Lib.Data). Leaving mid-catch: falling items stay.
Session lock ON (`saveOptions = { sessionLock = true, loadFail = "kick" }`, kit README "Save safety"): a hop loads the newest save; takeover after 15 s; parallel BindToClose saves (030).

## 8. Tower visuals for 12 players + 3 Postbirds on phones (ui-engineer, `View/TowerView`)
Input: attr `Tower` (characters; `workspace.Npcs.*` + Stream pos for bots). Crates are client-only Parts from a pool
(`Models.Goods.crate`, CanCollide/Query/Touch false, anchored), moved in ONE RenderStepped with `workspace:BulkMoveTo`.
LOD by camera distance: own bird and ≤ `View.TowerWobbleRange` full wobble (style formula + lag spring); to
`TowerStaticRange` a rigid stack updated at 15 Hz; beyond, hidden. Rebuild only when the string changes (diff top-down so a
pop animates the top crate). Budget ≤ 15 x 15 = 225 crates live, ~ 0.3 ms/frame. Cam pulls back by `CameraPullPerStud x
height` (Control/Cam reads `Tower` length).

## 9. Remotes (Kit `Net`, created by the server in `ReplicatedStorage.Remotes`; inbound need `Profile.ready`)
| Name | Dir | Args | Rate | Server validation |
|---|---|---|---|---|
| `Dash` | C→S event | `dir vec3` (flat; zero = heading) | 4/s, burst 4 | not Dizzy; `Rules.dashUse` (Wings cooldown, x2 after a miss) with `Dash.Tolerance`; sets `DashAt`, Guard bonus; feeds hawk dodge + snatch counter |
| `Snatch` | C→S event | `target id` ("p123", "n2") | 2/s, burst 2 | §5.7 eligibility + range/cone; also uses the dash cooldown |
| `Buy` | C→S event | `n int 0..64` (0 = FILL) | 4/s, burst 6 | PerchAt = a Stall; room, coins, pile > 0 |
| `TakeLetter` | C→S event | `slot int 1..3` | 3/s, burst 3 | PerchAt = a Board; offer exists; free tube; return lock; 1 per arc |
| `ReturnLetter` | C→S event | `tube int 1..3` | 2/s, burst 2 | PerchAt = any Board; tube holds a letter |
| `Dive` | C→S event | `on bool` | 6/s, burst 8 | bool only; sets public attr `Diving` + the Guard's dive headroom (decision 38) |
| `Home` | C→S event | - | 1/s | empty satchel + tube, cooldown, not homing, not in the intro |
| `IntroDone` | C→S event | - | 1/s | intro running → finish (gives the intro letter if not yet) |
| `HintSeen` | C→S event | `id id` (Content.Hints key) | 2/s, burst 6 | known key; set once |
| `GameSync` | C→S function | - | 1/s, burst 3 | returns the private snapshot (tube, boards seen, arcs, impact, eyes, stats) |
| KitAction `Buy` (Shop) | kit | `itemId` | kit | K8 canBuy: next tier only, PerchAt `*.Board`/`Roost.Counter` or a Post Office booth prompt |
| `GameEvent` | S→C event | `kind str, data table` | - | own or all; kinds below |
| `Actors` | S→C unreliable | `buffer` | 10 Hz | §5.9 |
GameEvent kinds: `snap {pos}`, `knock {dir, dist}`, `impact {..}`, `mail {..}`, `delivered {..}`, `reading {..}`,
`pay {reason, lines, total}`, `loose {item}`, `looseEnd {id, how, by}`, `dive {key, target, impactAt}`,
`diveEnd {key, result}`, `glint {from, t0}`, `snatchEnd {a, b, result}`, `snatchable {ids}`, `eyes {ids}`, `sold {good,
coins, total, left}`, `soldDone {units, total}`, `bought {good, n, cost, prices}`, `upgraded {id, kind}`, `flashEnd {town, good}`, `full {}`, `hint {id}`, `intro {lines, letter, rings}`, `introRing {i, of}`, `introEnd {}`, `cargo {cargo}` (own exact stacks), `buyFail {reason}`, `homing {until}`, `sploosh {}`, `flash {..}`, `order {..}`, `finale {arc}`.

## 10. Replicated state
**workspace attrs:** `Pile_<Good>`, `Bubble_<Town>_<Good>`, `FlashTown/FlashGood/FlashUntil/FlashNextAt/FlashId`,
`OrderTown/OrderGood/OrderNeed/OrderGot/OrderUntil/OrderTally`, Kit `KitEvent*`, `HawkCount`, `ServerSeed`.
**Player attrs (public):** `Tower`, `Load`, `Cap`, `Satchel`, `Wings`, `Roost`, `Plot`, `Tubes`, `SpeedMult`, `Fill`,
`StaminaMax`, `DashCd`, `DashAt`, `DashNextAt`, `LungeAt`, `LungeTarget`, `Zone`, `PerchAt`, `Fledgling`, `RuffledUntil`,
`DizzyUntil`, `HomingUntil`, `HomeNextAt`, `Diving` (decision 38), `Ready`. **Private** (GameEvent + GameSync only): letters, offers, arcs, personal impact,
eyes/snatchable lists, pair locks, stats, hints. Kit: `KitCoins`, Shop state.

## 11. Test hooks (`Game.Test`; headless, no server script runs, stepped Kit Clock, seeded Random)
```lua
Game.Test.boot(seed: number?) -- World.Build({ meshes = false }) + Game.Start({ manual = true, seed }) + Kit.Test.reset
Game.Test.add(name, opts: { pos: Vector3?, satchel: number?, wings: number?, coins: number?, cargo: { any }?,
    fledged: boolean?, introDone: boolean? }?): Handle     remove(h)    rejoin(id): Handle   (memory backend)
Game.Test.run(seconds, dt: number?)   now(): number   events(h, kind?): { any }   clear(h)
Game.Test.place(h, pos, vel?, heading?)   pos(h)   fly(h, input, seconds, opts?)   flyUntil(h, input, cond, max)
Game.Test.seedCargo(h, cargo)   setTier(h, kind, n)   stamina(h)   mods(h, pos?, heading?)   world()   -- G1a
Game.Test.flyTo(h, pos, opts: { alt: number?, ribbon: boolean? }?): number   -- bot route; returns seconds
Game.Test.perch(h, padId): boolean   -- place at the pad, step until PerchAt == padId
-- exact remote paths (Kit.Test.remote / Kit.Test.action):
Game.Test.dash(h, dir?)  snatch(h, target)  buy(h, n)  take(h, slot)  returnLetter(h, tube)  home(h)  upgrade(h, itemId)
Game.Test.state(h): { coins, satchel, wings, roost, cargo, tower: string, load, cap, tube: { Letter }, zone, perch,
    fledgling: boolean, ruffledUntil, dizzyUntil, arcs, stats }
Game.Test.market(): { piles, bubbles, flash, order }   impact(h)   setPile(good, n)   setBubble(town, good, n)
Game.Test.offer(h, boardId, spec): Letter   offers(h, boardId): { Letter? }   deliver(h, tube): { pay }
Game.Test.popTop(h, cause): Loose?   loose(): { Loose }   spawnLoose(spec): Loose
Game.Test.hawks(): { Hawk }   forceDive(targetKey): number (impactAt)   npcs(): { Npc }   bot(h, policy)
Game.Test.forceFlash(town, good)   forceOrder(town, good)   order(): OrderState
Game.Test.guard(h, displacement: Vector3, dt): number   stats(): { guard, snaps, errors, rejected, puffCheat }
Game.Test.simulateTrip(h, from: TownId, to: TownId, opts: { sky: "low"|"high", letter: boolean?, dodge: number? }?)
    : { seconds, coins, dives, cratesLost }
Game.Test.simulateSession(names, seed, opts: { minutes, policy: "trader"|"letters"|"mixed", sky, dodge, react }?)
    : { players: { [name]: { coinsPerMin, tierAt: { [string]: number }, dives, cratesLost, snatches } },
        orders: { started, filled }, flags: { guard: number } }
```
Bot policies (`Game/Bots`, on virtual bodies): `still`, `route` (trader loop), `letters`, `mixed`, `snatcher`, `dodger(p)`.
**M1 must-pass** (qa-playtester files): 010 flight numbers (climb, glide sink, fill slow, stamina/PUFFED, ribbon x2.0,
ceiling/bounds) · 011 Guard (2x mover flags; Wings V ribbon + dash + knock doesn't) · 015 Layout vs World · 020 market
formulas, shared cap, regrowth, FILL, chute order, Flash · 030 profile (cargo + arcs persist via rejoin, clamp; leave with cargo → 0 loose items) ·
040 every M1 §7.3 row, parcels, replies, Second Copy pays no postage, (4B: stolen = postage only) · 050 loose (head start, ties, full,
tunnel at 360 studs/s, `still` victim recatches ≤ 20 %) · 060 hawks (rate, MinGap, re-entry, dodge window ± lag, empty birds ignored) · 070 snatch (every
refusal, counter, miss, Ruffled, pair lock) · 080 NPCs (no goods from nothing) · 090 Big Order (need, first x1.5, podium,
filled, leaver) · 095 HOME + sea + respawn drop · 100 session sim vs `economy.py` (±15 % coins/min, pacing table, §2
targets) · 110 `HudLayout.check(UI.HudSlots.slots)` empty.

## 12. Config sections (written in the build phase; names = GDD §18)
`Flight`, `Dash`, `Stamina`, `Sky`, `World` (towns, Safe Roofs, bounds, Cloud Line), `Perch` (Radius, Speed, Slack),
`Goods`, `Flash`, `Satchel`/`Wings`/`Roost` (+ RankStep), `Letters`, `Loose` (+ PopSpeed, LagCap, SlackPerSpeed, SlackCap, Max), `Tower` (WeightPerCrate, MaxCrates, PopUp),
`Hawks` (+ ReentryBack, LagCap, CircleRadius/Speed), `Snatch` (+ ConeSlack,
LagCap, SlackPerSpeed, SlackCap), `Npc` (+ LowY, HighY, React), `BigOrder`, `Home`, `Sea`, `Respawn`, `Intro`
(HawkAt, ScriptedGap), `Guard` (Hz, Slack, CapSeconds, Strikes, Enforce, TeleportGrace, SuspectSecs), `Net` (PriceHz,
StreamHz, ActorDrawRange, PrefetchRange), `View` (TowerWobbleRange, TowerStaticRange), `Kit` (store name, shop items).

## 13. M1 build order (work packages; owner, depends, done when)
| WP | Owner | Depends | Contents | Done when |
|---|---|---|---|---|
| **W1a** | world | contract | `Layout.luau` (§6 schema), ground + sea (Persistent), Windy Hill, Crumbsby, `Models.Pigeon` postie, `Models.Goods.crate` | `World.Build()` idempotent |
| **G1a** | gameplay | W1a (guards if missing) | all of Config, Flight, Sky, Rules.dashUse, Cargo, Character, Assets, Actors, Guard (log-only), Birds (zone, perch, sea, bounds, cargo attrs), Control/*, stamina, `Test.add/fly/place/guard/seedCargo` | **first flyable Saved upload**; 010/011 pass |
| **G1b/W1b** | gameplay / world | G1a | Pilot feel pass on touch; Scarecrow, impostors, ribbons drawn from `Sky`, streaming modes | ribbons x2.0 felt in play; 015 passes |
| **U1** | ui | W1a | PigeonView (+Perch/Strain), TowerView (§8), HudSlots (FLAP/DASH/HOME, coins, load chip, altimeter, compass strip stub), Mood HighSky | the G1 build shows the tower for self and another player |
| **G2** | gameplay | G1a | G0 (K7, K8 + kitdemo tests), Market, Orders.Flash, Pay, Profile, Buy, chute, price attrs | kitdemo green; 020, 030 pass; a trip Crumbsby → Millwhistle earns the §6 table's coins ±1 |
| **W2/U2** | world / ui | W1 / G2 | 5 towns (stall, chute, pile, bubbles, board, bell, Safe Roof ring), landmarks / trade panel, gold compass, MarketView, Flash banner | perch → FILL → chute pays live |
| **G3** | gameplay | G2 | MailRules, Mail, Intro (letter, rings), HintSeen, GameSync | 040 passes; intro letter → Pip → reply → Barnaby end to end |
| **W3/U3** | world / ui | W2 / G3 | 12 recipients + spots, Post Boards, Windy Hill basket + rings / board panel, tube, red target, ON THE WAY +, DeliveryView, intro text, hints | Gate C first-minute script plays |
| **G4** | gameplay | G2 | Loose, Hawks, Snatch, Npcs, Stream, scripted dive | 050-080 pass; 3 Postbirds trade solo |
| **W4/U4** | world / ui | W1 / G4 | Hawk mesh + fallback, Crag, clouds, washing lines / ActorView, LooseView, TelegraphView, Tags | a dive and a snatch read on a phone |
| **G5** | gameplay | G3, G4 | Orders.BigOrder, Podium, HOME, upgrades via Shop (K8), roost tiers, Fledgling, Bots sims | 090, 095, 100 pass; `Guard.Enforce` on |
| **W5/U5** | world / ui | W2 / G5 | Roost Row + Post Office + plots + tiers, PodiumAnchor / Big Order banner + tally, shop panel, HOME button states | Gate C build: §19 M1 list complete, 110 passes |
**4B:** audio (AudioIds), skins/trails (Shop kinds), Boards, Milestones, Daily, Robux/Offers (ids 0), Sorting Desk
(Stations), crumb trails, letter stealing, order-lane Snatch, personal impact, smoke + thermals, Home Letter, weathervane, 7 arcs, 4 recipients, Urgent if the sim allows, store page. **M2:** Pigeongrams, bandits/bounties,
storms (black and white), Parliament votes, album, flock, agencies, towns.

## 14. Risks (highest first, each with a fallback)
1. **Client flight at ~145 studs/s (+dash bursts) with streaming:** pop-in, missing pads. Fallback: Persistent ground/
   landmarks, Layout-driven gameplay and markers, prefetch; if phones still hitch, `StreamingTargetRadius` 768 and the
   impostors carry the far view.
2. **Counter/dodge windows on high ping (glint arrives late):** grace = min(lag, LagCap) on both; `stats` log the margin per
   event; if QA finds > 20 % "felt unfair" fails at 200 ms, widen `Snatch.CounterWindow`/`Hawks.DodgeWindow` in Config.
3. **Catch tunnelling and disputed catches at speed:** swept + rewind + speed slack; fallback a `Catch(id)` claim remote
   validated within `CatchRadius + 8` of the rewound path.
4. **Mail state machine bugs (replies, arcs, Second Copy, logout):** pure `MailRules.transition`, a row-per-test suite;
   letter stealing waits for 4B, so M1 has no FALLING/STOLEN rows.
5. **Phone frame time (12 towers, hawk meshes, beams, particles):** pools, LOD ranges in Config, BulkMoveTo; fallback
   others' towers capped at 8 crates and hawks as the 18-part fallback beyond 300 studs.
6. **DataStore without a session lock (stale load on a fast server hop):** M1 accepts the short window; the kit gets an
   UpdateAsync session lock before 4B ships (`REQUEST for kit`). Leaving never drops cargo (test 030).
7. **Kit gaps K7/K8 slip:** fallbacks in §1.1 (queue/minPlayers 99; `Upgrade(kind)` remote).
8. **Hawk dive rate vs the §2 targets** (decision 30: `Hawks.Gap` 18): test 100 reports it; no pursuit, so speed can't dodge it.
9. **NPC Postbirds clipping Cheese Mountain / towns:** Layout waypoints with clearance; server raycast guard lifts them.
10. **Kit v2 UI panels never ran on a real client:** Gate C live check; fix in the kit, not forked.
11. **Hawk mesh late or moderated:** 18-part fallback with the same nodes from day one.

## 15. Budgets (phones first)
- **Parts:** world ≤ 5,100 of 6,000 (style.md tally); client-local ≤ 450 (towers 225, markers 12, loose ≤ 20 x 3, hawks
  6 x 5 MeshParts, Postbirds 3 x 15, ring/glint UI). No per-frame `Instance.new`; pools for crates, loose, hawks, fx.
- **Streamed working set on a phone:** ≈ 1,800 parts within 1,024 studs (one town + scenery + Persistent 560).
- **Scripts:** one server Heartbeat (`Game.tick`); client: Pilot RenderStepped, one View RenderStepped (towers, actors,
  loose, markers), UI on events. Server tick ≤ 2 ms at 12 players + 6 hawks + 3 NPCs + 20 loose.
- **Network down per client (custom):** Stream 1.5 KB/s, price attrs ≤ 15 ints x 2 Hz, GameEvents ≤ 1 KB/s typical,
  attrs on change only → **≤ 4 KB/s** on top of Roblox's 12-character replication. **Up:** remotes ≤ 10/s, ≤ 0.3 KB/s.
- **Server writes:** workspace attrs ≤ 40/s total; player attrs only on change; DataStore ≤ 1 save per player per 60 s
  + leave + close.

## 16. Project file
`default.project.json`: name `CooAndCarry`; `src/shared` → `ReplicatedStorage.Shared`, `../../lib` → `ReplicatedStorage.Lib`,
`src/server` → `ServerScriptService.Server`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`, `src/character`
→ `StarterCharacterScripts`; Workspace streaming per §6; Lighting `Future` (Theme); Players `CharacterAutoLoads`, `RespawnTime 3`;
StarterPlayer as 004 (no appearance, no jump, no auto-jump, no mouse-lock option). Builds with `scripts/check.sh`.
