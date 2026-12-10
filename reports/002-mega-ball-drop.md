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
