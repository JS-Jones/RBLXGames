# Standard Game Kit (`ReplicatedStorage.Lib.Kit`)

**Status: Kit v2 BUILT** (2026-12-12). 90/90 real-server tests pass (`scripts/kitdemo/tests`, 16 files, slot 5,
place version 47): the 65 v1 tests plus 25 for the v2 modules. Kit v1 was BUILT on 2026-12-09 (65/65, version 13).
Kit v2 adds what game 002 (Mega Ball Drop) proved, generalised: Robux, offers, progression, social, server events,
a HUD layout manager and world booths. See "Kit v2" below.
- `Lib.Kit.Server`: `init` (Start, Test, bindEntryPad), Rounds, Lives, Score, Currency, Shop, Collection, Rarity, Podium,
  Daily, Social, NextGoal, Net, RateLimit, Store, Handles, Clock, Hooks
- `Lib.Kit.Shared`: Protocol (the wire format and the Test API, in its header), Theme, Content
- `Lib.Kit.UI`: Client, RoundHud, Results, Shop, Collection, Leaderboard, Feedback, Daily, Widgets, Format (pure);
  `lib/HudKit` gained the feedback helpers
- `Lib.Kit.World`: Lobby (anchors Spawn, ShopStand, CollectionStand, EntryPad, BoardWall.BoardFace, PodiumAnchor), NeonSign, Util,
  Booth (v2)
- v2 server: Robux, Offers, Milestones, Prestige, Stations, Events, Invites, Boards, Announce (+ Kit.count, Kit.boost)
- v2 UI: HudLayout, Tooltip, Feed, Tags, ProgressMap, BoardWall, Robux, Goals, Invite

**Known gaps:**
- The UI has no `Kit.UI.Start` wiring module yet, and the kitdemo client is still an empty bootstrap. Each game wires
  the UI modules itself for now.
- Headless tests cover the pure UI parts only (`UI.Format`, `UI.HudLayout`, `UI.ProgressMap.place`). The v2 panels
  (Robux, Goals, Invite, Feed, Tags, Tooltip, ProgressMap, BoardWall) are generalised from game 002's client, which
  ran on real clients, but these kit versions have not run on a real client yet: the first game that uses one must
  playtest it (Gate C) and fix the kit, not fork it.
- The kitdemo's Robux ids (8001.., 9001..) are fake on purpose: the demo is a test place. Real games create real
  products with `scripts/create_products.py`.

Require the parts directly: there is no `Lib.Kit` init.

Every game gets these for free: configure them, don't rebuild them. Every piece is optional. The look comes from
the game's `Theme`, and the text from its `Content`.

## Server (`Lib.Kit.Server`)
| Module | What it gives you | Main settings |
|---|---|---|
| `Rounds` | Lobby → countdown → round (default 300 s) → results → lobby. Join and leave mid-round; ends early when everyone is out. Phase and time left are replicated as attributes. | lengths, minimum players, early-end rule |
| `Lives` | Server-authoritative lives (a player attribute plus a leaderstat). `LoseLife` can't double-count. 0 lives = OUT for the round. | lives per round (or off) |
| `Score` | Round score and best score, leaderstats, the live round board, an all-time top 10 (an OrderedDataStore) | which stats are shown |
| `Currency` | Earned every round (score-based plus a minimum payout) and saved (via `lib/Data`) | name, rate, minimum |
| `Shop` | A catalog of skins, trails and abilities. Buy, own and equip, all server-validated. No Robux. | the item list (id, kind, price, look) |
| `Collection` | Collectibles with rarity tiers, a found/total count and N equip slots (for example companions) | tiers, odds, slots |
| `Podium` | The top 3 as avatars at the round's end | anchor position |
| `Daily` (optional) | A 7-day login streak and 3 daily challenges | rewards, challenge pool |
| `Social` (optional) | A friend bonus | percent per friend, cap |
| `NextGoal` (optional) | Always exactly one "next goal" for the results screen | goal sources |
| `Net` | Remotes created from a spec, with type and range validation and rate limits | the remote list |

## Client UI (`Lib.Kit.UI`)
- **RoundHud:** a big countdown, phase banners, lives and score.
- **Results:** the winner podium, currency earned line by line, "next goal", and Play Again.
- **Shop:** tabs for skins, trails and abilities; buy and equip.
- **Collection:** owned versus silhouettes, rarity colours and equip slots.
- **Leaderboard:** the live round board.
- **Feedback:** toasts, floating numbers, shake and flashes (merged into `lib/HudKit`).

## World (`Lib.Kit.World`)
- **Lobby builder:** a spawn area, shop stand, round entry pad and leaderboard wall.
- **Neon sign builder:** "aim here" signs that light up when worth it.

## Tests
A sample game built only from the kit (`scripts/kitdemo`) runs on real servers. It covers:
- a full round
- lives going 3 → 0, then OUT
- buying and equipping something, with it persisting
- the leaderboard updating


## Kit v2 (2026-12-12): generalised from game 002

Every module is optional: set its `Kit.Start` key and it runs; leave it out and it costs nothing. Full API in each
module header; the wire format (actions, events, attributes) is in `Lib.Kit.Shared.Protocol` ("KIT v2"). The words
are in `Lib.Kit.Shared.Content` (Robux, Milestones, Prestige, Events, Invite, Stations, Feed tables). A complete,
tested configuration of every v2 module is `scripts/kitdemo/src/shared/Config.luau` + `src/server/Demo/init.luau`.

### Server (`Lib.Kit.Server`)
| Module (cfg key) | What it gives you | Main settings |
|---|---|---|
| `Robux` (`robux`) | Game passes and developer products. `ProcessReceipt` with an idempotent ledger (the blob keeps the last 100 PurchaseIds; a receipt DataStore claim; a synchronous durable save before `PurchaseGranted`, never a revert). Pass checks on join (in a task, retried), mid-session pass grants, `KitPass_<Key>` attributes, pass items and multipliers. Prompts only on a click: KitAction `RobuxBuy`, or a world prompt with `KitPass` / `KitProduct`. Quotes snapshot scaling amounts for 5 min. | `products = { Key = { id, robux, amount \| grant } }`, `passes = { Key = { id, robux, mult?, items?, onGrant? } }`, `receiptStore` |
| `Offers` (`offers`) | Starter / early-bird bundle (24 h from the first join, once per account, boost + items); a real server-tracked Daily Deal (one pack per UTC day, +50%); the guardrailed "can't afford -> smallest covering pack" (only after the player's own Buy click, at most once per 60 s, 5-min cooldown per item after a decline, never in a new account's first 2 minutes). The kit's own Buy calls it on "funds". | `starter`, `deal`, `afford = { packs, costOf, busy }` |
| `Milestones` (`milestones`) | The quest / milestone board: one next step per track, progress, reward, idempotent CLAIM; finite or unlimited steps; info rows; a badge count. | `tracks = { { id, stat \| value, steps \| step(i), reward } }` |
| `Prestige` (`prestige`) | Unlimited prestige (rebirth / Supersize): cost curve, spend-all, the game's own reset hook, permanent multiplier, `KitPrestige` attribute and leaderstat. | `base`, `growth`, `bonus`, `curve` ("linear" / "pow": factor^level, game 005), `factor`, `cap`, `reset(h, data)`, `busy(h)` |
| `Stations` (`stations`) | AFK training stations: server-paced reps, one player per station, stop on move / death / leave, prompts by attribute. | `kinds = { Kind = { every, reward(h, id, reps) } }`, `reach` |
| `Events` (`events`) | Rotating server events on a real schedule (workspace attributes for late joiners), a co-op hype meter -> FEVER, paid / admin FEVER that stacks. Independent of Rounds. | `order`, `length`, `gap`, `hype = { perPlayer, fever }`, `feverMult` |
| `Invites` (`invites`) | Invite rewards with an anti-alt rule (new accounts only, stay N s AND do N acts), the inviter paid here / on their server (MessagingService) / at next join, a daily cap, a permanent +% per friend (added to `Social.bonusPercent`). | `gift`, `reward`, `stay`, `acts`, `actStat`, `perFriend`, `cap` |
| `Boards` (`boards`) | Extra all-time top-10 boards (richest, prestige ...) as `KitState.Board_<id>` JSON, int64-safe, current or max mode. | `boards = { { id, store, value(h), mode } }` |
| `Announce` (always) | Server-wide "Ann hit a JACKPOT!" toasts + chat lines, with a per-key cooldown; per-player toasts. | - |
| `Kit.count(h, stat, n, mode?)` | One call feeds Daily challenges AND lifetime counters (Milestones, Invites). The kit counts rounds, wins, score, coins. | - |
| `Kit.boost(h)` | The stacked multiplier: prestige x passes x starter boost x (1 + friends% + invites%) x FEVER. | - |
| `Store` (v2 additions) | `Store.saveNow(h)` (synchronous durable save), `Store.isNew(h)` (a brand-new account), `Store.failSaves(n)` (tests). `Daily` gained `scale` (rewards that grow with progress). | - |

### Client UI (`Lib.Kit.UI`)
- **HudLayout:** anchored slots (TL, TC, TR, L, R, BL, BC, BR), button rows, phone sizes, safe-area insets, touch
  zones kept clear, mutually exclusive modes overlaid. `HudLayout.check(slots)` is pure: put it in your QA tests so
  phone, small phone, tablet, laptop and desktop are all checked for overlaps on every build.
- **Tooltip:** hover / tap descriptions that stay until dismissed.
- **Feed:** the toast feed and system chat lines for `Announce`.
- **Tags:** overhead chips from attributes (VIP and prestige by default).
- **ProgressMap:** the side height / progress map with ticks, locked costs, YOU and other players (`place` is pure).
- **BoardWall:** a multi-column all-time leaderboard wall (kit Top + `Board_<id>` columns).
- **Robux:** the Robux store panel (Offers / Passes / Packs tabs, server prices and timers, KitEvent Offer toasts).
- **Goals:** the milestone board panel with CLAIM and a badge.
- **Invite:** the invite button, bonus badge and reward toasts.

### World (`Lib.Kit.World.Booth`)
- `Booth.sign` (a standing purchase sign), `Booth.stand` (a market booth with item tiles; each tile prompts its pass
  or product, the counter opens the store), `Booth.station` (an AFK station pad for `Kit.Stations.bindFolder`).
- Plaza layout helpers: `Booth.row`, `Booth.ring`, `Booth.grid` return CFrames for stands around a plaza.

### Products: `scripts/create_products.py`
Write `games/NNN-slug/store/products.json` (passes and products: key, name, desc, robux, icon) and the icons in
`store/products/`, run `python3 scripts/create_products.py games/NNN-slug --dry-run`, then without `--dry-run`. It
reuses anything that already exists by name and writes the ids into the game's Config (`Key = { id = N`). Ids stay 0
("SOON": never prompted) until then, so the game works before the products exist.

### Tests (v2)
`100_robux` (passes, retries, receipts, ledger across servers, durable-save failure, quotes, prompts),
`110_offers` (starter window, boost, Daily Deal, every can't-afford guardrail, the Buy hook),
`120_progression` (milestones, prestige, Kit.count, Kit.boost), `130_world_systems` (stations, events, hype/FEVER,
invites anti-alt, boards, announce), `140_kit_v2_pure` (HudLayout on 5 devices, ProgressMap, Booth, Content words).
Run: `scripts/check.sh scripts/kitdemo && python3 scripts/publish.py scripts/kitdemo --saved --slot 3` then
`python3 scripts/luau_test.py scripts/kitdemo --slot 3 --version N scripts/kitdemo/tests/*.luau`.

## Save safety (2026-12-25, opt-in; games that don't opt in behave exactly as before)
`Kit.Start{ saveOptions = { sessionLock = true, loadFail = "kick" } }` passes options to `Lib.Data.new(name, defaults, opts)`.
- **Session lock:** every load and save is an `UpdateAsync`; the blob carries `_lock = { j = JobId, s = session, t }`
  beside the normal keys, so old code still reads a locked save and new code reads an old one. The autosave (60 s) is
  the heartbeat. A load finding another server's live lock retries every 2 s and **takes over after 15 s** (that server's
  session is ending; we load the newest data in the store); a lock older than 150 s (a crashed server) is taken at once.
  A lock taken over makes the old server's saves refuse (it never writes again) and kicks that player there. DataStore
  errors / throttling retry until 25 s, then the load fails: defaults, never saved (`loadFail = "kick"`: "please
  rejoin" instead, not in Studio). A quick rejoin on the same server waits for its own leave save.
- **Shutdown:** with `sessionLock` (or `closeWait = true`) BindToClose runs every player's final save in parallel and
  waits until all finish or 25 s, instead of a fixed 2 s; a leave save already running isn't repeated.
- **Tests:** `Data.memoryStore(latency?)` is a fake DataStore (`:fail(n)`, `:raw(key)`); two `Data.new(..., { store =
  mem, jobId = "A" | "B", now, wait })` are two servers. `Store.sessionBackend(ds)` sends kit fakes through the real lock
  code, `Store.shutdown()` is the BindToClose path, `Store.crashFake(h)` drops a fake with no save. Kitdemo test
  `170_session_lock` (hop, hop while saving, crash, takeover, errors, same-server rejoin, 12-player shutdown,
  both-ways reads, a real-DataStore probe on the test store `KitTest_SessionLock_v1`). First user: game 006.
