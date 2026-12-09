# Standard Game Kit (`ReplicatedStorage.Lib.Kit`)

**Status: BUILT** (2026-12-09). 65/65 real-server tests pass (`scripts/kitdemo/tests`, slot 5, version 13).
- `Lib.Kit.Server`: `init` (Start, Test, bindEntryPad), Rounds, Lives, Score, Currency, Shop, Collection, Rarity, Podium,
  Daily, Social, NextGoal, Net, RateLimit, Store, Handles, Clock, Hooks
- `Lib.Kit.Shared`: Protocol (the wire format and the Test API, in its header), Theme, Content
- `Lib.Kit.UI`: Client, RoundHud, Results, Shop, Collection, Leaderboard, Feedback, Daily, Widgets, Format (pure);
  `lib/HudKit` gained the feedback helpers
- `Lib.Kit.World`: Lobby (anchors Spawn, ShopStand, CollectionStand, EntryPad, BoardWall.BoardFace, PodiumAnchor), NeonSign, Util

**Known gaps:**
- The UI has no `Kit.UI.Start` wiring module yet, and the kitdemo client is still an empty bootstrap. Each game wires
  the UI modules itself for now.
- Only `UI.Format` is tested headlessly. The UI panels have never run on a real client.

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
