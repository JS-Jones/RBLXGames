# Game 005: Rock Tycoon (cycle report, 2026-12-18)

**Status:** Published (live version 50) on slot 3, with the full store page. **Still PRIVATE**: Roblox keeps it Private
until the owner completes the experience's Maturity & Compliance questionnaire in Creator Hub. The questionnaire is
the only blocker; after it, rerun `python3 scripts/publish.py 005-rock-tycoon` (or set Public in Creator Hub).
Link: https://www.roblox.com/games/89042303107060

## What it is
**Rock Tycoon:** "Mine. Smelt. Drop. Make $1 TRILLION." It's a single-player tycoon built on the owner's design.
- **The opening:** you spawn next to 3 balls, carry them to the cliff and drop them. Then you buy the Pickaxe, Tank and Furnace.
- **The factory:** you mine rocks into a limited backpack and carry them to the Tank. The Furnace turns them into balls, which ride a conveyor through multiplier gates to the platform.
- **The drop:** you carry the balls to the edge and drop them down your own marble-and-gold cliff board, using game 002's drop sounds, camera and effects plus a new "plunge" stage. The bins always stay at the bottom, and upgrades split them and raise their multipliers.
- **Areas:** rocks never grow back. You push out through the Edge, Quarry Ledge, Crystal Cave, Magma Vent and Diamond Core.
- **Late game:** elemental ball makers (Water, Fire, Lightning, Void) and an optional auto belt.
- **Rebirth:** at $1T, ×2 cash forever, and the veins refill.
- **Extras:** events with FEVER, Goals, Daily, global leaderboards, a shop (trails, pickaxe skins), and music plus 23 original sounds.

## Numbers
- **Tests:** 95/95 on real Roblox servers (Saved v50).
- **Pacing (real-server bot):** $1B at 59 min, $1T at 121 min, Rebirth at 122.5 min, with 0 safety nets. A skilled hand-aiming player is about 13% faster.
- **Scores:**
  - **Idea:** 8/10.
  - **Review rubric:** 3.75/5 (review round 1, with 0 blockers).
  - **Build rating:** not run, because the owner asked to ship ASAP.
- **World:** about 3,200 parts (limit 6,000). One player per server (serverSize 1, read back OK).

## Needs the owner
1. **Maturity & Compliance questionnaire** for the slot 3 experience (universe 10782016553). The game can't go Public without it.
2. **Robux products:**
   - Passes and products are designed in `games/005-rock-tycoon/store/products.json`, but not created (owner rule).
   - Until then the Robux booths, STORE tab and offers are hidden, so nothing shows "SOON".
   - Say "go" to create them with `create_products.py`. The UI then switches on automatically.

## Known gaps (cut for speed, post-launch polish)
- **Never run on a real client:** no human has played the client. Headless servers can't run it, so the HUD, camera and effects are code-checked only. The client error beacon is live: errors from the first players are logged to the `RT_ClientErrors_v1` DataStore.
- **Live-only checks not done:** pressing a pad's Buy prompt, and seeing trail and skin visuals on dropped balls.
- **Rocks:** the Quarry and Cave use 37-38% of their rocks by the next gate against a 45-70% target, so they feel less scarce than intended. The longest wait between purchases is 8 min (target 6.5).
- **Review items cut:**
  - a "poster" render (the store art is painted over renders instead)
  - backdrop mountain peaks (the old "box" look was mostly a render-tool bug, since fixed)
  - ghost-row visibility
  - a cheaper rebirth curve for later runs (run 3 measured 54 min, which is fine)
- **Audio:** 19 duplicate audio uploads from one mistake sit unused in the group.

## Timeline
- **Dec 17:**
  - **Gate A:** two owner redesigns: single player, then Rock Tycoon.
  - **Gates B and C:** waived.
  - **Pre-production:** done.
  - **Core build:** green on v35, 48/48.
- **Dec 17-18:** usage limits stalled work for about 20 h (the weekly limit) plus several 5-hour windows.
- **Dec 18:**
  - **Full build:** 3 economy retunes.
  - **QA:** rounds 3-4.
  - **Review:** round 1.
  - **Owner:** "ship ASAP".
  - **Release:** published v50.
