# Game 005 plan: Rock Tycoon (version 2, your redesign; for you to approve)

**Your design is the core.** This plan spells it out and fills in the numbers. A single-player tycoon: you live on the
edge of a mountain, mine rocks, smelt them into balls, and drop the balls down your own cliff board into the bins at
the bottom. The goal is **$1 trillion in about 2 hours**, then **Rebirth**. It's meant to be challenging.

**Update (your note):** veins never grow back, and you trek rocks from far areas back to the tank. Elemental balls are
the late game, built at the core.

## 1. The pitch
- **Name:** Rock Tycoon
- **One-liner:** "Mine rocks, smelt them into balls, and drop them down your mountain to make a trillion."
- **The fantasy:** you turn a bare cliff edge into a roaring ball factory and a giant peg board, one button at a time.
- **Look:** a chunky low-poly mountain edge. The board is the cliff face itself, with gold pegs and big multiplier bins
  far below. Simple, readable, slightly muted.
- **One player per server:** the whole edge is yours. Global leaderboards rank you against everyone.

## 2. The first 2 minutes (exactly your opening)
1. You spawn next to the **Ball Platform**, which holds **3 balls**. An arrow (002's first-time guide) points at it.
2. Pick up the balls (002's overhead carry), walk to the **Drop Point** on the cliff edge, and drop them.
3. The camera follows them down a few basic pegs **all the way to the bottom**. The bins pay out (about $30).
4. The first step-on buttons light up: **Pickaxe → Tank → Furnace**. Buying the Furnace builds the long **conveyor**
   from the furnace to the Ball Platform.
5. Mine the small **rock vein** at the edge with the pickaxe. It breaks into **3 rocks**. Your backpack holds 3 at the start.
6. Put the rocks in the **Tank**. It feeds them **one at a time** into the **Furnace**, and each rock comes out as a ball
   that rides the conveyor to the Platform. Carry the balls to the cliff, drop them, and buy the next button.

## 3. The core loops
- **30 seconds:** mine a vein, fill the backpack, empty it into the tank, then the balls roll to the platform. Carry them
  to the edge, drop, and watch them bounce down to the bins.
- **5 minutes:** buy the next button, either a conveyor multiplier, a board upgrade or a factory upgrade. Every button
  makes the next drop visibly bigger.
- **Session (about 2 hours):** unlock new mining areas, build the board up to its full size, and push the money from $30
  to **$1T**, then **Rebirth**.

## 4. How money is made (the value chain)
**Ball value** = rock type base × conveyor multipliers × (1 + value per peg hit) × the bin it lands in × rebirth bonus.
- **Rock type** depends on the area: Stone, Iron, Gold, Crystal, Magma, Diamond. Each tier makes a ball worth far more,
  and the balls look different (a stone ball, an iron ball and so on), so you can see the upgrade.
- **Conveyor multipliers:** gates bought along the belt (×1.5, ×2, ×3, and so on). Each ball lights up as it passes through.
- **The board:** more pegs, rows and peg types (bumpers, spinners, splitters, portals) mean more hits and more value per drop.
- **The bins, always at the bottom:** upgrades raise each bin's multiplier and **split bins into more**, from 3 wide
  bins at the start to 15+ narrow ones with a big centre jackpot. Values are shown on the bins (002).

## 5. The button order (tycoon pads, bought one at a time)
| Stage | Unlocks (in order, about 6-10 pads each) | Rough target |
|---|---|---|
| 1. The Edge | Pickaxe, Tank, Furnace (+ conveyor), Backpack 5, peg row, Bin ×2, Conveyor ×1.5 | $1K at about 5 min |
| 2. Quarry Ledge (new area) | more veins + Iron, Pickaxe II, Tank size, bumpers, bin split (5 bins), Conveyor ×2 | $1M at about 30 min |
| 3. Crystal Cave | Gold and Crystal veins, Furnace speed, spinners, Backpack 10, bin split (9 bins), Conveyor ×3 | $1B at about 70 min |
| 4. Magma Vent | Magma veins, Pickaxe III, splitters, portals, jackpot bin, Conveyor ×5 | $10B at about 95 min |
| 5. Diamond Core | Diamond veins, final pads (max pegs, 15+ bins) | about $100B at 110 min |
| 6. Elemental (late game, at the core) | **Water Well → water balls**, then Fire, Lightning and Void producers by the furnace. Steady new ball sources, each with its own look and multiplier, once the rocks run thin. **REBIRTH** pad | **$1T at about 2 h** |

**Why it's challenging (your rules):**
- **Rocks are finite.** Every area has a fixed number of veins that **never grow back**. When an area is mined out,
  the only way forward is the next area.
- **The trek:** each new area is further from the tank (down ledges, into the cave, across the magma vent), so you carry
  your rocks back on foot. Backpack upgrades (3 → 5 → 10 → 20 → 40) and pickaxe upgrades (faster, then more rocks per
  vein, then able to break the harder rock of deeper areas) are what make a long trek worth it.
- **Every rock counts:** better rocks in far areas are worth much more, so it's a real choice whether to spend on the
  board, the belt or the backpack before you trek.
- Prices climb steeply.
- The 2-hour target is measured with a test bot (as in 002), with checkpoints at $1K, $1M, $1B and $1T.

## 6. Rebirth
At $1T, step on REBIRTH. Your money, buttons and areas reset. You keep a **permanent cash multiplier** (for example ×2
per rebirth) and a rebirth badge, plus your cosmetics. The next goal is shown (Rebirth 2 costs more).
This uses Kit Prestige.

## 7. Single-player extras (all from the Kit)
- **Goals:** a Goals / milestones board.
- **Daily:** a 7-day Daily streak.
- **Solo events every few minutes:** Rich Rocks (mined rocks are worth ×2 for 2 min; veins still never regrow), Double Smelt and Gold Hour.
- **Global leaderboards:** Total Money, Rebirths and Best Drop, shown on a board at your plot, with your rank.

## 8. Monetization (002's honest setup, already in Kit v2)
- **Passes:**
  - ×2 Money
  - Bigger Backpack
  - Faster Furnace
  - Golden Pickaxe
  - VIP
  - Auto-Carry (balls go straight from the platform to the drop)
- **Products:** Money packs and an instant vein refill.
- **How we sell:** a Starter Bundle, a Daily Deal, purchase signs, and the guardrailed can't-afford prompt.
- **Products get created only with your go-ahead.** Until then they show "Soon".

## 9. What's reused, and what's new
- **Forked from game 002:**
  - the ball sim (every peg collides) and the peg types
  - the bins with their values shown, and the jackpot bin
  - the overhead ball carry, the pour and the fall camera
  - the hit sounds, the tally and the slam
  - the first-time arrow guide, the monetization client and the HUD layout (no overlaps on any device)
- **From Kit v2:** Prestige (Rebirth), Robux, Offers, Milestones, Events, Boards, Daily, Shop, tooltips and booths.
- **New:**
  - the tycoon pads and their build-in animation
  - finite veins, the backpack, the tank, the furnace and the conveyor with multiplier gates
  - the elemental ball producers (late game)
  - mining areas that unlock
  - bin upgrades and splitting
  - the mountain edge world

## 10. Build milestones
- **M1 (core, for your playtest):** the opening exactly as in section 2, Stages 1-2 (veins, backpack, tank → furnace →
  conveyor → platform, multiplier gates, board and bin upgrades, the Quarry area), money saving, and the drop feel.
- **M2 (full build):**
  - Stages 3-5, the elemental producers and Rebirth, with the 2-hour pacing measured
  - events, leaderboards, Shop, Goals, Daily and monetization
  - audio and polish
  - the store page, then publish Public on slot 3

## 11. Open questions (my recommendation first)
1. **Running out (softlock):** with finite rocks, a player could spend everything and get stuck with no rocks and too
   little money for the next area. Recommended: the rock budget per area is tuned so the next area is always affordable,
   plus a safety net (the platform refills 3 starter balls whenever you have no rocks, no balls and can't afford
   anything). Or no safety net, for a harder game?
2. **Automation later on:** recommended, a late belt from the platform straight to the cliff (after about $1B) and the
   elemental producers. Mining and trekking stay by hand. Or should it stay fully manual?
3. **Ride the Drop** (jumping down the board with your balls) isn't in your design. Should we drop it (recommended), or
   keep it as a late fun extra?
4. **Rebirth reward:** a permanent ×2 money per rebirth (recommended), or something else, such as new rock types?
5. **Products:** we design them now and create them at ship with your go-ahead (recommended), or will you set them up yourself?

**On Rebirth** the veins refill, so every run starts with full mountains.

**Needs you early:** the Maturity & Compliance questionnaire for the slot 3 experience in Creator Hub, or Roblox keeps
the game Private.
