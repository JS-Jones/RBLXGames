# Element catalog: every game's parts, for reuse

One file per game lists every element: systems, world pieces, models, UI, audio and image asset IDs, and tests.
Each element has a path, what it does, and a reuse tag:
- **Kit**: in `lib/Kit` already, so use the kit version.
- **Adaptable**: copy it into the new game and adjust it.
- **Game-specific**: only for reference.

**Check here before building anything new.** The tech plan, the model list and the audio plan must list what they reuse.
Uploaded audio and images are group-owned, so a later game can use the same asset ID.

The Producer writes each game's file in Phase 8: run `python3 scripts/catalog.py games/NNN-slug > studio/catalog/NNN-slug.md`, then tag it.

| Game | Genre | Notable reusable elements |
|---|---|---|
| [001 Be the Pinball](001-be-the-pinball.md) | Pinball + collection | 2D pinball sim and bot, ball PvP and knockouts, hidden-enemy reveal with rarity tiers, size potions, crown steal, neon signs, 20 original audio tracks, primitive dinosaur models |
| [002 Mega Ball Drop](002-mega-ball-drop.md) | Co-op simulator / incremental (owner idea) | Path-replay drop sim (server simulates, clients replay) + `Wire` buffer stream; weighted-representative pours (unlimited balls, capped cost); moving rings and cup on a shared clock (`Motion`); fall juice and pitch-chain audio; Robux receipt ledger (idempotent ProcessReceipt); invites with anti-alt rewards; right-edge height map; GOALS board with claims; client environment-by-height (clouds, dark sky, space); sticky hover/tap tooltips; AFK stations, overhead carry pose, buy-to-unlock floor ladder, 37 original audio assets (music + SFX) |

## The Standard Game Kit (`lib/Kit`, BUILT)

Check the kit first; it replaces the "Kit" rows in each game's file. The full API is in each module's header, and the
wire format and Test API are in `lib/Kit/Shared/Protocol.luau`. A working example is `scripts/kitdemo` (65 real-server tests).

| Part | Modules | Use it for |
|---|---|---|
| `Lib.Kit.Server` | Rounds, Lives, Score, Currency, Shop, Collection, Rarity, Podium, Daily, Social, NextGoal, Net, RateLimit, Store, Handles, Clock | Lobby → countdown → round → results loop; lives and OUT; leaderstats, round board, top 10; coins with a minimum payout and cap; skins, trails and abilities; rarity collection with equip slots; podium; daily streak; friend bonus; validated, rate-limited remotes (add the game's own with `Net.define`); fake handles and a stepped clock for headless tests |
| `Lib.Kit.Shared` | Protocol, Theme, Content | Remote, action, event and attribute names; default look and text to override |
| `Lib.Kit.UI` | Client, RoundHud, Results, Shop, Collection, Leaderboard, Feedback, Daily, Widgets, Format | Client state cache and actions; HUD, results card, shop and collection panels, live board (HUD and lobby SurfaceGui), juice. No `Start` wiring module yet |
| `Lib.Kit.World` | Lobby, NeonSign, Util | Lobby with named anchors (Spawn, ShopStand, CollectionStand, EntryPad, BoardWall.BoardFace, PodiumAnchor, podium steps); "aim here" neon signs |
