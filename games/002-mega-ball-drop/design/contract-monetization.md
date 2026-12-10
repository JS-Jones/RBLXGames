# Tech contract: Robux store, server events, invites (rev 7; owner: gameplay-engineer)
The main contract (`contract.md`) stays the source for everything else; this file covers GDD §16-18 and the advisor's
plan check #5 (12 must-fixes). Real money: the server is the only authority, every grant is idempotent.

## 1. Files and owners
| Path | Owner | Purpose |
|---|---|---|
| `src/server/Game/Robux.luau` **new** | gameplay-engineer | ProcessReceipt, receipt ledger, `saveNow`, pass cache, toggles, quotes, ticket boost, carry mult |
| `src/server/Game/Tools.luau` **new** | gameplay-engineer | Speed/Jump Coil numbers, Flying Carpet flight, Auto-Pour rule |
| `src/server/Game/Invites.luau` **new** | gameplay-engineer | Join data, first-day stay, pending rewards (`MBD_Invites_v1`), MessagingService |
| `src/server/Game/Events.luau` | gameplay-engineer | Rotation Golden Hour → Ball Rain → Ring Rush; FEVER queue |
| `src/shared/Config.luau` `Monetization`, `Tools`, `Invite`, `Events` | gameplay-engineer | IDs (0 = not created yet), prices, numbers |
| `src/shared/Motion.luau` | gameplay-engineer | Event window, Ring Rush piecewise warp, `carpetPos` |
| `tools/create_products.py` **new** | gameplay-engineer | Creates the 7 passes + 5 products by Open Cloud, writes IDs into Config |
| `src/client/*` (Store UI, Pass Stand UI, INVITE, event HUD, Carpet picker, toggles, VIP tag) | ui-engineer | §6 |
| `store/products/*.png` | art-director | Pass and product icons (already there) |
| `Content.Robux`, `Content.Invite`, `Content.Events` | game-designer | Strings (already there) |

## 2. Config (shared, read by the client too)
```lua
Config.Monetization = {
	Products = { -- key = Content.Robux.Products key; id 0 = not created yet (UI shows "Soon", server ignores)
		TicketHandful = { id = 0, robux = 19, base = 2e3, avg = 10 },   -- grants max(base, avg x last-10 average)
		TicketBucket  = { id = 0, robux = 79, base = 10e3, avg = 50 },
		TicketCrate   = { id = 0, robux = 249, base = 50e3, avg = 200 },
		TicketVault   = { id = 0, robux = 699, base = 250e3, avg = 700 },
		ServerFever   = { id = 0, robux = 49 },
	},
	Passes = { DoubleTickets = { id = 0, robux = 399 }, DoubleBalls = { id = 0, robux = 349 },
		SpeedCoil = { id = 0, robux = 99 }, JumpCoil = { id = 0, robux = 99 }, FlyingCarpet = { id = 0, robux = 299 },
		AutoPour = { id = 0, robux = 149 }, Vip = { id = 0, robux = 199 } },
	QuoteTtl = 300, PassRetry = 60, Ledger = 100, ReceiptStore = "MBD_Receipts_v1",
	VipBonus = 0.10, CarryMax = 8, -- carry multiplier cap (Ball Rain x Ball Burst x x2 Balls)
}
Config.Tools = { SpeedMult = 1.25, SpeedCap = 62, JumpMult = 1.5, BaseJumpHeight = 7.2, SuperJumpBonus = 1,
	CarpetTime = 3, CarpetCooldown = 8, CarpetArc = 12, AutoPourAfter = 4 }
Config.Invite = { Base = 25e3, AvgMult = 100, Gift = 5e3, PerFriend = 5, Cap = 25, Stay = 180, Window = 86400,
	DailyCap = 10, Store = "MBD_Invites_v1", Topic = "MBD_Invite" }
Config.Events = { Order = { "GoldenHour", "BallRain", "RingRush" }, RainBalls = 2, RushSpeed = 0.5, RushScale = 1.25 }
```
`tools/create_products.py` fills the `id`s (idempotent: skips anything that exists by name). Until then everything
paid is inert and the store shows the items as "Soon".

## 3. Remotes (added to `KitConfig`; validated by Kit Net)
| Remote | Kind | Args | Rate | Returns / effect |
|---|---|---|---|---|
| `StoreQuote` | function | enum product key | 2/s, burst 4 | `{ amount, expires }`; snapshots the pack amount for 5 min |
| `Tool` | event | enum `SpeedCoil`/`JumpCoil`/`AutoPour`, bool | 2/s, burst 4 | toggles an owned pass effect (saved) |
| `Carpet` | function | int 1..#Floors | 1/s, burst 2 | `{ ok, reason? }`; reasons below |
Purchases are prompted by the CLIENT (`MarketplaceService:PromptProductPurchase` / `PromptGamePassPurchase` with the
Config id). Invites: the client calls `SocialService:PromptGameInvite(player, opts)` with
`ExperienceInviteOptions.LaunchData = HttpService:JSONEncode({ inviter = UserId })`, and hides INVITE when
`SocialService:CanSendGameInviteAsync(player)` is false. No other new remotes.
Carpet reasons: `pass` `locked` (floor above topFloor) `where` (not at the Pile or a landing pad) `busy` (jumping,
sliding, at a station, on a deck, flying, a drop open) `cooldown` `empty` (no balls and not at the Pile).

## 4. Replicated state
**Player attributes:** `Pass_<Key>` (bool, every owned pass), `Tool_SpeedCoil`/`Tool_JumpCoil`/`Tool_AutoPour` (bool,
the toggle), `VIP` (bool: draw the gold tag), `CarpetT0` (0 = not flying), `CarpetTo` (floor), `CarpetFrom` (Vector3),
`CarpetDest` (Vector3), `InviteBonus` (percent). The owning client flies its HRP by `Motion.carpetPos(from, dest, dt)`;
the server pivots it to `CarpetDest` at `CarpetT0 + Tools.CarpetTime` and puts it on the rail (`Deck` attribute).
**Workspace attributes (the event schedule; replaces GoldenFrom/GoldenUntil):** `EventKind` (the current or NEXT
window: `GoldenHour` | `BallRain` | `RingRush`), `EventFrom`, `EventUntil` (server time), `EventActive` (bool),
`EventCount` (results counter), `RushLost` (folded Ring Rush time). Legacy `GoldenFrom`/`GoldenUntil`/`GoldenHour` are
still mirrored ONLY for Golden Hour windows until the client moves to `Event*`; nothing on the server reads them.
`FeverEndsAt` unchanged (Server FEVER extends it).
**GameState additions:** `passes = { [Key]: true }`, `tools = { SpeedCoil, JumpCoil, AutoPour }` (bools),
`boost` (the ticket multiplier from passes + invites), `invites = { count, bonus }`, `carpetReadyAt`.
**Events (Fx to all / GameEvent to one):**
- Fx `EventStart { kind, untilT }`, Fx `EventEnd { kind, count }` (`GoldenEnd { jackpots }` still fires for Golden).
- Fx `ServerFever { name, endsAt }` ("Sam started FEVER for everyone!"), then the usual Fx `Fever { endsAt }`.
- GameEvent `Purchase { key, amount? }` (pack credited / pass active), `Toast` keys `Invite.Joined` `{ name, amount }`,
  `Invite.Welcome` `{ amount }`, GameEvent `Carpet { to, t0 }` and `CarpetLanded { floor }`.

## 5. Server design (the 12 must-fixes)
1. **Durable save** `Robux.saveNow(h): boolean`: requires `Store.isLoaded(h)` and `Store.canSave(h)`; real players:
   `GetDataStore("MegaBallDrop_v1"):SetAsync(tostring(UserId), Store.get(h))` in pcall, 3 tries; fakes: `Store.save(h)`
   (synchronous memory backend). `Robux.failSaves(n)` makes the next n saves fail (tests). lib/ is not edited
   (`design/kit-requests.md` #1, #2).
2. **ProcessReceipt** (`Robux.process(info)` → `Robux.processCore(h, key, purchaseId)`):
   not present / not loaded / can't save / unknown product → `NotProcessedYet`. A per-PurchaseId in-flight lock (a
   second call while one runs → `NotProcessedYet`). Ledger = `data.game.receipts` (last 100 ids, in the blob).
   - Ledger hit → `saveNow` → mark the receipt store → `PurchaseGranted` (any failure → `NotProcessedYet`).
   - Else read+claim `MBD_Receipts_v1/<PurchaseId>` with `UpdateAsync` (fails → `NotProcessedYet`; `done` → `PurchaseGranted`).
   - Grant in memory + ledger entry → `saveNow` (fails → `NotProcessedYet`, NO revert; the retry hits the ledger) →
     mark `done` (fails → `NotProcessedYet`) → `PurchaseGranted`.
3. **Pack amount**: the quote snapshot if < 5 min old, else `max(base, avg x mean(last10))`; credited RAW through
   `Ctx.credit` (no x2, no VIP, no invite bonus); packs never touch `last10`, Best or the boards.
4. **Server FEVER**: `Events.queueFever(name)`: `FeverEndsAt = max(now, FeverEndsAt) + Hype.Fever`; Hype is not
   reset by it. Goes through the ledger and `saveNow` like a pack.
5. **Passes**: `UserOwnsGamePassAsync` per pass with an id at join in a task (never blocks onJoin); a failed check
   retries every 60 s; `PromptGamePassPurchaseFinished(purchased = true)` grants live. Cached per session in `P.passes`.
   VIP grants `skin_vipgold` + `trail_golddust` (Kit Shop items, never buyable with Tickets).
6. **Stacking** `Robux.boost(P) = (DoubleTickets ? 2 : 1) x (Vip ? 1.1 : 1) x (1 + invitePct / 100)`, fixed per ball at
   release (`PayCtx.boost`, used by `Formula.mult` AND `Formula.pegPts`) and applied to first-visit and milestone
   rewards. Carry at pick-up: `n = balls(Strength)`, x Ball Burst, x Ball Rain (2), = `P.baseCarry`; x DoubleBalls
   (2); capped at `CarryMax x balls(Strength)`. Strength XP (climb, Super Jump, Carpet) uses `P.baseCarry`.
7. **Walk**: every WalkSpeed/JumpHeight write is `Players.applyWalk(P)`: `min(SpeedCap, walk x 1.25)` with the
   Speed Coil on, `JumpHeight = 7.2 x 1.5` with the Jump Coil on. `Players.walkSpeed(P)` is the effective value; the
   climb cap in `Trips.sample` uses it.
8. **Jump Coil Super Jump**: after the UnlockSpeed check, `to = min(from + jumpFloors + 1, topFloor)`.
9. **Carpet**: validated as in §3; the flight stops `Trips.sample` (poll skips a flier); landing pivots onto the rail
   end nearest the start side, sets `tripMaxY`, `climbed = max(climbed + gain, deck Y)`, credits Strength XP once
   (`strengthXp(gain, baseCarry) x Supersize bonus`, no Speed XP), then `Trips.enterDeck`. Death mid-flight clears it.
10. **Auto-Pour** (pass + toggle, tutorial done): on a deck with balls, pour while `Motion.lineRings` is non-empty,
    and always after 4 s on the rail.
11. **Invites**: on the invitee's join: `wasNew` (a blob that was never saved: no `rev`, no drops, no Tickets) and
    `ReferredByPlayerId` (trusted) or LaunchData `inviter` (only if `IsFriendsWith`), inviter ≠ self → `game.invite =
    { by, t0, secs }`. Stay counted while present, cumulative over the first 24 h; at 180 s: the gift (5K, raw), the
    invitee's `invite.paid`, then `UpdateAsync(MBD_Invites_v1/<inviter>)` `pending += 1` (+ the name, last 5). Then:
    inviter here → claim now; else MessagingService `MBD_Invite { inviter }` → the inviter's server claims; offline →
    claimed on their next join. Claim = `UpdateAsync` taking up to `DailyCap - today` pending; the inviter's server
    pays `max(25K, 100 x avg)` per friend (raw) and `game.invites += n` (bonus `min(25, 5 x invites)` %).
12. **Ring Rush** = a second piecewise time warp in `Motion.tau`: rate `RushSpeed` inside an active RingRush window,
    multiplied with Ring Slow (0.5 x 0.4 = 0.2): `tau = t - T0 - WarpLost - RushLost - (1-fs)·S(t) - (1-fr)·R(t) +
    (1-fs)(1-fr)·SR(t)`. A finished window is folded into `WarpLost` (Ring Slow) or `RushLost` (Rush) with its cross
    term, so tau stays continuous. Ring radius x1.25 during Rush (x1.5 Golden). Every reader uses `Motion.event(a, t)`.

## 6. Client (ui-engineer)
- **STORE** HUD button (Robux icon) → Passes / Tickets tabs from `Config.Monetization` + `Content.Robux`; pack rows
  call `StoreQuote` on open and show the exact amount; OWNED from `Pass_<Key>`; ids 0 → "Soon", no prompt.
- **Pass Stand** in the plaza (world-builder model `PassStand` with one `Pass_<Key>` display per pass, ProximityPrompt
  opens the store on that pass).
- **Toggles** (Speed Coil, Jump Coil, Auto-Pour) on the HUD when owned → `Tool` remote; **CARPET** button at the Pile
  or a landing → floor picker (unlocked floors only) → `Carpet(floor)`; fly the HRP by `Motion.carpetPos`.
- **INVITE** button (HUD + Pass Stand) as in §3; `InviteBonus` on the stat panel.
- **Event HUD**: from `EventKind/EventFrom/EventUntil` + `Content.Events` ("RING RUSH IN 3:42"); start banner on Fx
  `EventStart`, results on Fx `EventEnd`; ring visuals must use `Motion.ringRadius(a, t)` and `Motion.tau` (Rush).
- **Upsells**: client-side, one per session, never in the first 10 min, in a fall or the tutorial; always "No thanks".
- **VIP** name tag from the `VIP` attribute.

## 7. Test hooks (`Game.Test`, headless; no real purchases)
`Test.receipt(h, key, purchaseId) -> "PurchaseGranted" | "NotProcessedYet"` (the real core),
`Test.failSaves(n)`, `Test.failReceiptStore(n)`, `Test.quote(h, key)`, `Test.setPass(h, key, on)`,
`Test.tool(h, key, on)`, `Test.carpet(h, floor, where?)` (`where` = "pile" | "pad" for fakes without an HRP),
`Test.forceEvent(kind?, seconds?)` (nil = clear), `Test.invite(inviterH?, inviteeH, { inviter?, friend?, secs })`,
`Test.inviteStore()` (the memory backend), `Test.boost(h)`.
Tests (`tests/21_ge_monet.luau`): double receipt (same id twice, across rejoin) grants once; save failure → retry →
one grant; in-flight lock; quote vs fallback amount; Server FEVER extends; pass stacking in pay and pegPts; baseCarry
XP; coil walk cap and climb cap; Super Jump +1 clamped; Carpet validation, landing, XP once; Auto-Pour; rotation
order; Rush tau continuity across folds and stacking with Ring Slow; invite once, stay, cap, wasNew, pending claim.
