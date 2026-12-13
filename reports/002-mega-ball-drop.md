# Game 002: Mega Ball Drop

**Link:** https://www.roblox.com/games/135138318039747 (slot 2, universe 10782016481)
**Status:** Published version 65 is live. The store page is complete: name, description, icon, 3 thumbnails and 12 Robux items. **Visibility is still PRIVATE** until you finish one Creator Hub step; see "Needs you".

## The idea
- **Your idea is the core:** a giant drop machine. Carry balls up, drop them, watch the fall, land on multiplier bins, upgrade, train Strength and Speed, prestige.
- **Earlier concepts:** two random-roll concepts were replaced ("Egg vs Pinball", then "Flipside Museum").
- **The pitch:** "Pegfall", built from your idea with a spice roll. It became Mega Ball Drop after three of your playtests.

## How to play
1. **Climb:** grab balls at the Ball Pile and carry them overhead in a stack. Strength adds balls without limit. Climb the stairs on either side; Speed makes you faster.
2. **Pour:** ride the always-moving rail on your floor and hold DROP. Balls pour every 0.2 s while you keep sliding.
3. **The fall:** every peg, bumper, spinner, splitter, portal and vortex pays Tickets. The bins multiply the total.
4. **The rings:** each floor has a moving gem ring (Golden → Rainbow). Every ring a ball threads adds ×1. Your floor's HOME ring pays ×3. Threading rings gives a chance at the ×1,000 jackpot cup.
5. **Going down:** ride the slide down, or SKIP.
6. **Progress:**
   - spend Tickets on upgrades, abilities, ball skins and trails
   - buy the next floor, from Tippy Toes to Star Summit in space
   - train AFK on treadmills and benches
   - Supersize (unlimited prestige)
   - claim goals on the GOALS board
7. **Co-op:** the Hype Meter starts FEVER, rotating server events every 5 minutes (Golden Hour, Ball Rain, Ring Rush), invites and a daily streak.

## Scores and rounds
- **Idea:** 8/10 (try 2 of the Pegfall pitch).
- **Build:** 7.5 at first, 8/10 after the one re-rate (popularity 7.5, addictiveness 8). That's below the 8.5 bar, so it shipped with its known gaps.
- **Rubric:** 3.88, re-scored to **4.0** after the fix list. No BLOCKERs.
- **Testing:** 4 QA rounds plus a final run of **128/128** real-server tests on the shipped build.
- **Advisor:** 6 calls (tech plan, twist escalation, redesign, 4B plan, monetization, rev 8 plan).

## What was built and reused
- **Server:**
  - a deterministic 2D path sim, with clients replaying compact path events (Wire rev 5)
  - weighted representative balls for unlimited stacks
  - 10 floors with dense pegs and 8 element types
  - moving rings, jackpot dash and roll
  - Ticket-bought floors, unlimited Supersize, AFK stations
  - a saved milestone/quest board, rotating events and invites
  - an idempotent Robux receipt ledger
- **Client:**
  - the fall camera, tally and VFX ladder
  - skins and trails visible to everyone
  - a height map, GOALS panel and tooltips
  - environment by height: clouds, the sky darkening, space
  - player tags and 3 leaderboards
- **Kit:** saving, currency, shop, rounds (events), Daily, Social and Net.
- **From game 001:** the sim and collide core, plus scenery helpers.
- **Assets:** 37 original sound effects plus the music, and 12 product icons. All are group-owned and approved.

## Known issues
- **Build gaps:** the rater's remaining gaps are per-floor peg tints and plainer buildings around the plaza.
- **Aim:** a well-timed pour pays 1.37× on average; floor 3 is the weakest at 1.25×.
- **Pacing:**
  - The first Supersize comes at about 27 minutes (target 35-50).
  - Early floors come fast because of the tutorial jackpot. These are accepted decisions.
- **Untested on a live client:** the new HUD has only run in headless tests. A 5-minute live check is recommended.
- **Product prices:** prices on Roblox match Config. If you change them in Creator Hub, tell me so the in-game display matches.

## Needs you
1. **Make it Public:** in Creator Hub → Mega Ball Drop → **Maturity & Compliance questionnaire**, complete it, then set Privacy to Public. Our API call returns success, but Roblox keeps the game Private until the questionnaire is done. Afterwards, you can rerun `python3 scripts/store_page.py 002-mega-ball-drop` (it now checks the result) or flip it yourself.
2. **Optional:** a 5-minute live check of version 65. Do 3 trips, buy Treetops, open GOALS, try the (i) tooltips, watch the height map.

## Update, 2026-12-11: owner patches 1-2 (Saved v83, NOT published)
The owner asked for Saved uploads only. The live Published version is still **v65**. To ship v83, publish it from Studio or run `python3 scripts/publish.py 002-mega-ball-drop`.

**Tests:** 145/145 real-server tests pass on v83.

**Save states:** branch `save/002-v65-shipped` (the published build) and branch `save/002-v83`.

### Patch 1
- **Solid pegs:** every peg is solid. A 0.15 s "ghost" window on peg tops was removed, and spinners now have round colliders. A new test checks every visible part against the physics.
- **Plaza:** fuller, with shops, houses, trees, benches, a fountain and a skyline. Brightness, saturation and bloom are turned down. The stations are spread around the plaza instead of crowded on the left.

### Patch 2
- **Monetization works end to end.** All 7 passes are checked at join, on a join retry and on a mid-session purchase, and all 6 products grant exactly once. These were tested with stubbed ownership and fake receipts; a real purchase hasn't been tested. Flying Carpet passes end to end.
- **Auto-Pour removed:** gone from the game, and the pass is off sale on Roblox but not deleted.
- **New products:**
  - **All Floors** pass (999 R$, id 2116640319): unlocks every floor.
  - **Starter Bundle** (79 R$, id 3743199659): one-time, during the player's first 24 h.
  - **Daily Deal:** +50% on one Ticket pack per UTC day, with a real expiry.
- **Spending prompts:**
  - interactive plaza purchase signs and booths
  - a guardrailed "Not enough Tickets" prompt that offers the smallest covering pack, at most once per 60 s, with a 5-min cooldown after a decline and nothing in the first 2 min or during a fall
- **UI layout:** no overlaps at 1920×1080, 1366×768, 1024×768, 844×390 and 932×430. Very narrow phones (667×375) still overlap a little. Nothing was restyled.
- **Height map:** flush to the right edge, centred vertically.
- **Supersize:** in the player list and above every player's head.
- **Pacing (minutes):**

  | | F2 | F3 | F4 | F5 | F6 | F7 | 1st Supersize |
  |---|---|---|---|---|---|---|---|
  | v76 | 0.4 | 0.9 | 1.9 | 5.0 | 13.4 | never | 26.9 |
  | v83 | 0.4 | 0.9 | 2.4 | 6.7 | 15.1 | 35.8 | 13.4 |

### Known limits
- **No combined review round** was run on the patch-2 UI and monetization changes.
- **Never on a live client:** nothing has run on a real Roblox client, purchases included.
- **Aim:** a 1.29× ratio is accepted, slightly down because of the solid pegs.
- **Not yet Public:** the Maturity & Compliance questionnaire is still pending in Creator Hub.

## Update, 2026-12-11: patch 3 and the owner's plaza layout (Saved v94, NOT published)
- **Real balls:** drop N and see N, up to 75 per pour (≤ 6 s). Above 75, or when the server is busy, it falls back to weighted balls. Load test: 8 players × 96 balls on F10 gives p95 0.18 s and about 7 KB/s.
- **Rings double:** ×2, ×4, ×8 … ×1,024. The Home Ring's ×4 stacks on top.
- **Flying Carpet:** the button always sits under the coil buttons, and it launches from any grounded spot.
- **Other players' balls** are hidden on your screen while your own drop falls.
- **Jackpot chat:** every jackpot posts a chat message to everyone.
- **Plaza:** the layout matches the owner's model 132075481274623 and screenshots, with all purchase anchors moved.
- **Tests:** 151/151 real-server tests, run per file.
- **Accepted:** the aim ratio is measured on a 16-ball pour (mean ≥ 1.28).

## Update: patch 4, owner's last-minute changes (2026-12-13)
Saved **v108** on slot 2. The live Published version is still v65 (owner: Saved only). Save branch: `save/002-v108`.
- **Tutorial chain:** drop 1 → ground arrows to Strength training (sign "Strength N / 5") → arrows to the Pile for drop 2 → an on-screen arrow at UPGRADES until the menu opens → once affordable, arrows to the Supersize pad → done ("You're a pro now!"). Saved per player.
- **First Supersize:** Supersize.Base 1.8e9 → 2e6 (×5 per tier). Measured by the pacing bot following the tutorial: 6.3 / 7.6 / 8.2 min.
- **Rewards ×0.25:** daily streak and challenges, Goals milestones, and quest top-ups (`Config.RewardCut`). Invites and packs are unchanged.
- **Prices raised:**
  - Upgrades: ×5-10 at level 1, over ×100 at high levels.
  - Skins: up to 5e13 (Black Hole).
  - Trails: up to 1e12.
  - Abilities: 50K to 5e10.
  - Floors are unchanged.
- **Can't afford:** the Robux pack prompt fires on every click on an unaffordable upgrade, floor, skin, trail, ability or Supersize. The only exceptions are while your own balls are falling and the remote's 2/s rate limit.
- **Phone HUD:** smaller, with DAILY/GOALS/STARTER in a row under STORE/INVITE, the right column kept out of the centre and no hover effects on touch/small screens. The overlap and centre-clear test covers 667x375, 740x360, 800x360, 844x390, 896x414 and 932x430.
- **"Spend your jackpot! Try BUY MAX!"** is removed. The objective bar has no background and hides when it's empty.
- **Pass promo:** a card slides down after every 10 min of non-dropping time: Flying Carpet first, then random unowned passes, with the description, R$ price, BUY NOW and X; it auto-hides after 15 s.
- **Tests:**
  - Full suite on v107: 162/165. The 3 failures were the new phone cases run against the pre-fix layout.
  - Test 90 on v108: 15/15.
  - check.sh: 0 errors, 0 warnings.
- **Not verified:** none of the client UI (the guide arrows, promo card, phone layout) has run on a real device; it can't run headless.
- **Side effect:** with higher prices and no Supersize, floor 7 isn't reached in 60 min. With Supersize it's about 50 min. I accepted that as "late game".
