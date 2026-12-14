---
name: resetdata
description: Reset the saved data (DataStores) of the owner's two test accounts, thedragonstriker25 and EphemeralOne1, in Mega Ball Drop (game 002) so they can replay from scratch (tutorial included). Only those two players; everyone else is untouched. Use when the owner says /resetdata, "reset my data", "reset data stores for my accounts" or similar.
---

# resetdata

Resets ONLY these players' saved data in game 002 (Mega Ball Drop):
- thedragonstriker25
- EphemeralOne1

Everyone else's data is left alone. It is NOT a full wipe; for "reset ALL player stats" bump the store versions instead (see `design/decisions.md`).

## Steps
1. From the repo root, preview the stores the script will clear (it reads the current names from the game's source):
   `python3 scripts/reset_players.py --dry-run`
2. Run it:
   `python3 scripts/reset_players.py`
   For other accounts or a different game: `--users name1,name2` / `--game NNN-slug`.
3. Check that every test line is PASS. Each user prints their userId and, per store, "removed" or "was empty".
   - "no such user" = a typo or a renamed account: tell the owner, don't guess.
   - Roblox 429s just retry.
4. Log it in the game's log: `python3 scripts/status.py 002-mega-ball-drop --log "resetdata: <users> reset"`, then commit and push.
5. Tell the owner, in plain words:
   - which accounts were reset
   - that Robux purchase records (receipts) and game passes are kept
   - to leave the game first or rejoin after: a server that still has the old data loaded can save it back when they leave. If that happened, run this again while they're out.

## What it clears
- the main save store: `storeName` in `src/server/Game/KitConfig.luau`. It holds Tickets, floors, upgrades, skins, trails, shapes, Supersize, tutorial progress and the offers' first-join time.
- the Best Drop / Tickets / Supersize leaderboard entries
- the invites store

Receipt stores (`MBD_Receipts_*`) are never touched; the script refuses to.
