# Game design: Coo & Carry (at most 400 lines; keep design/sheet.md in sync)
Sources: pitch.md, decisions.md (overrides the pitch), owner-notes (binding), style.md + Theme.luau (layout, looks).
Tags: **[M1]** core build for Gate C, **[4B]** full build after Gate C, **[M2]** second milestone. Untagged = M1.
Numbers come from `design/economy.py` (run it after any change to sections 5-7, 12). Every number below lives in Config.

## 1. Kit configuration
- **No Kit Rounds, no Kit Lives.** It's a persistent open world (owner: Tradelands-style). The round-like beat is the
  **Big Order** (every 8 min: a countdown, a live tally, a podium, a winner), configured on `Kit.Events`.
- **Currency** `Coins` (Kit Currency, saved). **New profiles start with 30** (`Config.Start.Coins`, once). Earned from
  sales, letters, DODGE!, Big Orders. Never lost.
- **Shop** (Kit Shop with `shop.kinds` = `satchel`, `wings`, `roost`): the upgrade ladders in section 6, sold at Gus's
  **Post Office counter** in every town and on Roost Row (3 Kit booths). [4B] `skin` and `trail` kinds.
- **Kit UI:** HudLayout (every HUD slot), Tooltip (stays until dismissed), Feed (toasts), Tags (Fledgling, Ruffled,
  Postbird, Dizzy), Announce (Flash, Big Order), Feedback (floating "+14", shake). [4B] Daily, Milestones
  ("Postmaster's Jobs"), Boards, Invites, Offers, Robux, Stations, ProgressMap.
- **[4B] Boards:** Richest Courier (coins earned), Most Letters, Best Catches (crates caught in the air). No snatch board.
- **[4B] Milestones (Postmaster's Jobs):** deliver 5/25/100 letters, finish 1/3/5 arcs, sell 50/500/5,000 crates,
  10/50 DODGE!, 5/25 catches, 3 Big Order podiums. Rewards 100-3,000 coins.
- **[4B] AFK station:** the Sorting Desk at your roost (Kit Stations): 2 coins / 10 s, at most 240 per session. Small
  by design: the economy is flying.
- **[4B] Daily:** Kit 7-day streak 50/75/100/150/200/300/600 coins; 3 daily challenges from the Milestone pool.
- **[4B] Robux (all ids 0 = "SOON" until the owner approves; nothing sells power in PvP):**

| Item | Kind | Robux | Gives |
|---|---|---|---|
| VIP Postie | pass | 149 | gold cap badge, VIP tag, +10 % coins from sales and letters |
| Golden Leg Tube | pass | 199 | gold tube and seal; letter tips x2 |
| Plumage Pack | pass | 249 | 3 exclusive skins (Royal, Racing, Snowy) + a feather trail |
| Coin Pouch / Sack / Chest | product | 49 / 149 / 399 | 1,500 / 6,000 / 20,000 coins |
| Tea Party Bell | product | 99 | server-wide: Big Order pay x1.5 for the next order, buyer named in the toast |
| Starter Satchel (offer) | product | 49 | Satchel II + 300 coins, shown once in the first 20 min (Kit Offers) |

## 2. Difficulty targets (QA measures these)
- **High-sky danger:** at Satchel IV with average skill, **0.8-1.0 hawk dives per high-sky trip** (sim 0.84-0.90), and at
  least 1 crate lost on **15-40 %** of high-sky trips (sim 35 / 27 / 15 % for 25 / 50 / 75 % dodgers). A bot that never dodges loses **8-14 %** of its cargo value up there.
- **High sky is worth it, low sky still pays:** low-sky coins/min = **70-80 %** of high sky for an average dodger,
  hawks and estimated snatches included, no thermals (sim: 76-78 %).
- **Snatch:** a snatch on an alert target (dashes within 0.4 s of the glint) fails; vs a bot that reacts at
  0.25-0.6 s, success rate is **40-60 %**.
- **Big Order, solo:** the player alone + 3 NPC Postbirds fills it in **60-80 %** of orders the player joins.
- **Pacing (sim, trader):** Satchel II at **4-5 min**, Satchel III at **10-13**, Satchel IV at **25-35** (section 6).
  **Measured** on the real server by `tests/100_session.luau` (prints per policy: coins/min, minutes to each upgrade,
  dives, crates lost). Before the Dive it measured low = 125-144 % of high (a bird off a ribbon glided ~37 s down);
  re-measure after the Dive is tuned, together with test 066 for the dive rate. Until then section 6 is the sim.

## 3. World and coordinates (+Z = south, ground y 0; matches style.md)
| Place | Centre (x, y, z) | Safe Roof radius | Notes |
|---|---|---|---|
| Giant Scarecrow | (0, 0, 0) | none | 200 studs tall; every town sees it |
| Crumbsby | (0, 0, 850) | 220 | home town; Pip's clock tower faces Windy Hill |
| Roost Row + Post Office | (320, 10, 1050) | 200 | 12 roost plots, Gus's counter, HOME lands here |
| Windy Hill (intro) | (-100, 50, 1350) | 150 | Gus's cart and basket; 510 studs to Pip's window |
| Millwhistle | (-1000, 0, 250) | 220 | west, fields, windmill |
| Gullhaven | (1000, 0, 250) | 220 | east coast; the Sea from x 1,150 |
| Saucerton | (600, 0, -850) | 220 | north-east, teapot |
| Rindleford | (-650, 230, -800) | 300 | plateau above the Cloud Line; the slope inside the roof stays below y 180 until 250 out |
| Hawk Crag | (400, 0, -300) | none | 220 tall; hawks rest here |
- **Bounds:** x and z within ±1,450, ground ±1,500 (soft EdgePush wall, no invisible walls on routes), ceiling y 600. Sea: x > 1,150
  and outside the edge hills.
- **Giant Scarecrow** 200 studs tall. **Cloud Line y 180.** Below = **low sky** (safe from hawks and the Snatch). Above = **high sky**.
- **Safe Roofs:** inside the radius (any height) no hawk dives and no Snatch; HUD shows a green SAFE chip.
- **Tailwind ribbons:** 10 (one per town pair), two lanes 30 studs apart (one each way), y 200-280, covering the
  middle 75 % of the straight line. Inside a lane in its direction: speed x2.0, sink 0. Net high-sky gain x1.60.
- **[4B] Thermals:** 8 columns Ø 40 (sunflower patches) rising to y 280 at +25 studs/s, no stamina used.
- **Low-sky course [M1]:** per route 3-4 washing lines (gaps 14 wide; touching one = -6 speed for 1 s, no loss) and
  [4B] 2 chimney smoke puffs (Ø 30; -30 stamina) and crumb trails (+1 coin per 5 crumbs, 20 per trail).

**Route distances and flight times (Wings I, seconds, low / high sky; fill = load / capacity)**
| Route | Studs | Empty | Half | Full | Par (tip) | Postage (Rank I) |
|---|---|---|---|---|---|---|
| Millwhistle-Rindleford | 1,107 | 22 / 15 | 26 / 18 | 33 / 22 | 37 | 16 |
| Crumbsby-Millwhistle, Crumbsby-Gullhaven, Gullhaven-Saucerton | 1,166 | 23 / 16 | 27 / 19 | 35 / 23 | 39 | 17 |
| Saucerton-Rindleford | 1,251 | 24 / 17 | 29 / 20 | 37 / 24 | 41 | 18 |
| Crumbsby-Rindleford, Crumbsby-Saucerton | 1,773-1,803 | 35 / 23 | 42 / 27 | 53 / 33-34 | 53 | 24-25 |
| Millwhistle-Saucerton, Gullhaven-Rindleford, Millwhistle-Gullhaven | 1,942-2,000 | 38 / 25 | 46 / 29-30 | 58 / 36-37 | 57-58 | 26-27 |
| Windy Hill-Pip (intro) | 510 | 11 | | | | 8 |
A trip = flight + about 9 s in towns (perch, BUY, chute). Targets: low sky 45-70 s per trip (adjacent 44-52, far 60-70); high sky 32-46 s.

## 4. Flight (004 Flight.luau reused; only these numbers change)
- **Input.** Desktop: WASD/camera steer, hold Space = FLAP (climb), release = glide, Shift or double-tap W = DASH,
  H = HOME, E or click = interact. Mobile: stick, FLAP (hold), DASH, HOME buttons; BUY/TAKE buttons only while perched.
  Gamepad: stick, A flap, X dash, Y home.
- **Speed:** MaxH 55 (Wings I) x Wings x **fill factor (1 - 0.35 x fill)**: an empty bird 55, a full one 35.8.
  Speed depends on how **full** the satchel is, never its size, so every Satchel tier carries more at the same speed.
- Climb 30, flap impulse 18, **glide sink 6** (004: 16; open-world glides), TurnRate 300, Drift 10, Waddle 16.
- **Dash:** x2.5 for 0.3 s, cooldown by Wings (3.0 → 1.8 s), FOV kick. Dodges hawks, counters and lands snatches.
- **The Dive (decision 38, core):** pressing DASH still dashes at once. **Keep holding** it and the pigeon tucks its
  wings and dives: a steep, fast drop that gains forward speed. **Let go** to pull out in a swoop that keeps the extra
  speed for about 1 s. No stamina; works while the dash is on cooldown. A full tower dives faster but turns wider.
  Dive after a falling crate to catch it. Same control everywhere (hold DASH / Shift / X); hint "HOLD DASH TO DIVE".
  Starting points, **tuned in Config** (`Config.Dive`): hold > 0.3 s starts it, sink 90 studs/s, forward x1.4,
  full-tower sink x1.2 and turn x0.6, swoop 1 s. Sink 6 stays for calm glides. It's how a high-sky bird gets
  down to a town fast, which is what makes the high sky pay (target section 2).
- **Stamina [M1]:** 120 (+20 per Wings tier). Climbing drains 10/s x (1 + 0.5 x fill); refills 20/s when not climbing.
  At 0: "PUFFED!" (no climbing until 30). Check (no thermals in M1): a full Wings I bird climbing from ground y 3 to
  the ribbon floor y 200 takes 6.6 s x 15/s = 99 of 120, from every town and Roost Row (Rindleford sits at y 230).
- **Perch:** within 6 studs of a perch pad (stall, chute rim, Post Board) and under 8 studs/s = Perched (buttons appear).
  Take off any time; nothing freezes you.
- **Server Guard:** 004's token-bucket distance budget, using Flight.guardSpeed x 2.0 ribbon headroom.

## 5. Trading [M1]
| Good | Made in | Buy base B | Weight / unit | Pile max | Wanted by (sell base) | Notes |
|---|---|---|---|---|---|---|
| Crusts | Crumbsby | 5 | 1 | 120 | Millwhistle 9, Rindleford 12 | |
| Seeds | Millwhistle | 5 | 1 | 120 | Crumbsby 9, Gullhaven 12 | |
| Fish | Gullhaven | 6 | 1 | 110 | Saucerton 10, Millwhistle 13.5 | |
| Teacups | Saucerton | 7 | 1 | 100 | Gullhaven 12, Rindleford 12 | fragile: a falling teacup crate shatters on landing |
| Cheese | Rindleford | 12 | 2 | 60 | Saucerton 20, Crumbsby 27 | heavy wheel |
- **Far buyer pays x1.35** base (the diagonal town, 1,770+ studs). Bubble max per wanted good: Crusts/Seeds 90, Fish 80,
  Teacups 75, Cheese 45 units.
- **Pile price:** `buy = round(B x (1.5 - 0.7 x pile / pileMax))`, per unit, the pile drops 1 per unit. A full pile = x0.8
  (cheap), empty = x1.5. Buying at 0 is impossible ("SOLD OUT").
- **Bubble price:** `sell = round(V x (0.5 + 0.7 x bubble / bubbleMax))`, per unit, the bubble drops 1 per unit.
  Full = x1.2, empty = x0.5. The bubble's size and pulse show it.
- **Regrowth:** piles refill linearly from empty to max in **180 s**, bubbles in **150 s**.
- **Price-impact cap:** one player moves a shared pile or bubble by at most **30 units per rolling 60 s**. Over the
  cap, your units trade at the current shared price without moving it, so a big bird can't crash a town for everyone.
  [4B] personal impact: over-cap units change **your own** price for **60 s** (you can't dodge your own impact).
- **BUY:** perched at the stall, one tap **FILL** ("Fill: 6 Crusts for 24") or +1. Prices are shown per unit before
  you tap. Server: perched, in town, coins, room, pile. You can hold mixed goods (tower tints mix).
- **SELL:** perch on the **Post Chute**: every unit the town wants slides down one by one (0.12 s each) with a "+11"
  pop and a ka-ching. Fly off and the rest stays in your satchel. Unwanted goods stay.
- **Gold compass (best buyer):** for the goods you carry, the gold ring points to the town with the best total
  quote now (including Flash and Big Order). It shows "Millwhistle +62".
- **Market Flash [M1]:** every 90-120 s a bell rings: one (town, wanted good) pair, never the same twice in a row,
  never the Big Order's town. For **60 s** its bubble refills to max and pays **x2** on your first **20 weight**.
  Toast: "Gullhaven is OUT of seeds! x2". The bubble rim turns gold.

## 6. Upgrades and pacing [M1]
| Tier | Satchel (capacity, tube slots) | Cost | Wings (speed, stamina, dash cd) | Cost | Roost | Cost |
|---|---|---|---|---|---|---|
| I | 6 weight, 1 tube | 0 | x1.00, 120, 3.0 s | 0 | Twig | 0 |
| II | 10, 1 | 300 | x1.08, 140, 2.7 | 1,200 | Nest (M1: the look; [4B] a Home Letter waits at your roost) | 800 |
| III | 15, **2 tubes** | 1,000 | x1.16, 160, 2.4 | 4,000 | Loft: letter pay +15 % | 3,500 |
| IV | 22, 2 | 2,800 | x1.24, 180, 2.1 | 11,000 | Dovecote: Big Order pay +10 % ([4B] weathervane on everyone's compass) | 12,000 |
| V | 32, **3 tubes** | 7,500 | x1.32, 200, 1.8 | 28,000 | | |
| VI | 45, 3 | 20,000 | | | | |
- Bought at any town's Post Office counter or on Roost Row. The roost model and the tower show it to everyone.
- **Post Rank:** postage and tips x (1 + 0.25 per Satchel tier above I) (I x1.0 ... VI x2.25). The bag is your rank.
- **Worked proof that each Satchel tier pays on its own** (Crumbsby → Millwhistle Crusts, fresh market, Wings I, low sky):

| Satchel | Units | Cost | Chute | Profit | Trip (s) | Coins/min | High sky |
|---|---|---|---|---|---|---|---|
| I | 6 | 24 | 65 | 41 | 43.8 | 56 | 77 |
| II | 10 | 40 | 105 | 65 | 44.6 | 87 | 119 |
| III | 15 | 60 | 155 | 95 | 45.6 | 125 | 168 |
| IV | 22 | 92 | 222 | 130 | 47.0 | 166 | 221 |
| V | 32 | 142 | 312 | 170 | 49.0 | 208 | 274 |
| VI | 45 | 207 | 429 | 222 | 51.6 | 258 | 335 |
  (Satchel VI chutes 429 in M1: over the 30-unit cap, units sell at the shared price; [4B] personal impact gives 417.)
  Trip time grows only 0.2 s per unit (BUY + chute) because speed depends on fill, not size. Profit per unit falls
  (your own pile and bubble impact: 6.8 → 4.7) but stays well positive, so each tier is +15 % to +59 % per minute.
- **Sim (economy.py, 8 seeds, solo + 3 NPC Postbirds, with Flash, Big Orders, hawks), coins/min by tier, low sky:**
  trader 76 / 122 / 175 / 241 / 316 / 363. Letters-first 97 / 145 / 177 / 222 / 266 / 321 (127 / 120 / 101 / 92 / 84 / 88 %).
  Mixed 91 / 141 / 210 / 271 / 359 / 427. Over a 90-min progression (low sky until Satchel III, then high): trader 340, letters-first 306 (**90 %**), mixed 422 (124 %).
  Deterministic: `python3 design/economy.py` (8 seeds) prints the same numbers every run.
- **Sky balance:** Satchel IV / Wings II: low 264, high 339 / 348 / 348 for 25 / 50 / 75 % dodgers (low = 78 / 76 / 76 %),
  counting hawks and an **estimated Snatch loss** (assumption: 1 attempt per 120 s of exposed high-sky time; it lands
  unless the target dashes, chance = dodge skill; 40 % caught back).
- **Pacing (sim median minutes, trader | letters-first | mixed):**

| Satchel II | III | Wings II | Satchel IV | Nest | Wings III | Satchel V | Loft | Wings IV | Satchel VI | Dovecote | Wings V |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 4.6 / 2.7 / 4.6 | 12.4 / 8.9 / 11.2 | 17.7 / 13.3 / 16.1 | 29 / 24 / 25 | 32 / 26 / 28 | 42 / 40 / 37 | 63 / 65 / 54 | 70 / 76 / 61 | 95 / 103 / 82 | 138 / 153 / 118 | 160 / 178 / 137 | 205 / 229 / 177 |
- **Busy server (8 players at Satchel IV / Wings II):** 217-337 coins/min each (solo low sky 267): shared markets thin
  profits a little, never to zero.

## 7. Mail: person to person [M1]
### 7.1 People and boards
- **12 recipients** (ids = Theme.Recipients keys; personality drives templates and reactions):

| Id | Name | Town / spot | Personality | Studs from town centre |
|---|---|---|---|---|
| GrannyPip | Granny Pip | Crumbsby, clock tower window | deadpan | 90 |
| BakerCrumble | Baker Crumble | Crumbsby, bakery window | boaster | 60 |
| PostmasterGus | Postmaster Gus | Roost Row, Post Office counter | worrier | (Roost Row) |
| Barnaby | Barnaby | Millwhistle, mill window | excitable | 80 |
| FarmerOats | Farmer Oats | Millwhistle, turnip field | worrier | 260 |
| BakerDough | Baker Dough | Millwhistle, mill bakery window | grumpy | 60 |
| CaptainFlounder | Captain Flounder | Gullhaven, moored boat | boaster | 150 |
| KeeperWick | Keeper Wick | Gullhaven, lighthouse balcony | gossip | 280 |
| Bess | Bess | Saucerton, teashop window | gossip | 60 |
| MadameBrew | Madame Brew | Saucerton, teapot balcony | fussy | 70 |
| MayorBrie | Mayor Brie | Rindleford, town hall window | fussy | 70 |
| ShepherdFennel | Shepherd Fennel | Rindleford, chalet balcony | grumpy | 240 |
- **Post Board** in each town (and Gus's counter on Roost Row). **Each player sees their own 3 offers** (no hogging,
  arcs per player). Perch to open it: 3 letter cards (from, to, town, pay, parcel line, "ON THE WAY +" chip,
  "STORY" or "NEW ARC!" ribbon). TAKE fills a tube slot. A taken slot refills after 15 s.
- **Offer pick:** destination ≥ 600 studs from the board, never the board's town. Each offer has a **75 %** chance to
  go to a town that **wants the board town's goods** (so mail and the cheap pile line up). If an arc letter is due
  here, it takes slot 1. **Parcel letters:** 1/3 of one-off offers; the good is the board town's own good 80 % of
  the time.
- **Two targets, one choice:** the compass shows the letter window (**red** diamond, pulsing beam) and the best buyer
  (**gold** ring). When the angle between them is under 25°, an "ON THE WAY +" chip lights.

### 7.2 Pay
- **Postage** = round((2 + distance / 80) x Post Rank) → 16-27 at Rank I, 36-61 at Rank VI.
- **Tip** = 60 % of postage if delivered within **par** = 12 s + distance / (55 x Wings x 0.79) from the moment you take
  it (par assumes a 60 %-full bird in the low sky). A full tower in the low sky misses par; the high sky makes it.
- **Parcel letter:** "send 5 Fish". Deliver the letter AND the units at the window: each unit pays **1.5 x the best
  current want price** for that good, from the bubbles only (no Flash or Big Order bonus), locked when offered and
  shown on the card. A partial parcel pays per unit delivered (your own units before NPC-tagged ones). Quantity = max(2, round(50 % of your
  capacity / weight)). Parcel units count toward your 30-unit impact cap in that town (no pump).
  Arriving without the units: the letter still pays postage + tip; the card says "no parcel".
- **Arc letters:** tip x2. An arc's **finale** pays +100 x Post Rank and the whole town cheers (confetti, bell).
- **Loft** +15 % on postage, tips and parcels. All pay goes to Coins.

### 7.3 The letter state machine (per player, per letter)
| State | How you get there | What happens / exits |
|---|---|---|
| OFFERED | on your board view | TAKE → IN_TUBE (needs a free slot). Leaves after 120 s untaken (slot rerolls); an arc letter in slot 1 never expires |
| IN_TUBE | TAKE, a reply, Gus's intro letter, [4B] Nest Home Letter | tube cap turns red; the red target shows. Touch the recipient's sill zone (r 8, any speed) → DELIVERED. RETURN on any board → gone (one-off) or back to OFFERED at its sender (arc). [4B] Snatched → FALLING |
| DELIVERED | sill touched with it in the tube | pay (7.2) at once; reading plays 4 s in a bubble + reaction even if you fly off; REPLY? → a new letter IN_TUBE (if a slot is free, else it waits on that town's board as slot 1) |
| [4B] FALLING | the Snatch knocks it out (hawks never take letters) | flutters at 6 studs/s with a white trail, catchable 8 s. Owner catches → IN_TUBE (par clock keeps running). Another bird catches → STOLEN (in their tube). Lands → LOST |
| [4B] STOLEN | someone else caught your letter | they can deliver it: **postage only**, no tip, no parcel, no story progress, and the recipient sniffs: "...why does this smell of a DIFFERENT pigeon?" |
| [4B] LOST | landed, or stolen | one-off: gone. Arc letter: a **SECOND COPY** appears at the sender's board 30 s later |
| [4B] SECOND COPY | arc letter lost or stolen | crosser text ("SECOND COPY. Be more CAREFUL."), **pays no postage** (tip, parcel and story progress only), so a pair can't be paid twice |
- **Replies:** one-offs 50 % (a reply goes from the recipient to someone ≥ 600 studs away, 75 % to a town that wants
  the recipient town's goods). Arc letters always reply until the finale.
- **Logout with a letter in the tube:** one-offs are dropped. Arc letters return to OFFERED at their sender's board;
  arc progress (step index) is saved. [4B] A STOLEN letter you carry is dropped; leaving while your arc letter is
  falling or stolen sets that arc's Second Copy flag before the leave save.
- **M1:** letters can't be snatched (M1 stealing takes crates only), so a bird carrying only letters is safe.
- **Can't-take:** a letter you RETURNED can't be retaken for 60 s. At most 1 arc letter in the tube per arc.

### 7.4 Content
- **9 handwritten arcs, 3-5 letters each, per player.** Wave 1 (M1): The Whistle (Pip and Barnaby, the tutorial arc, 4),
  The Crust Feud (Crumble and Dough, 5), Pen Pals (Oats and Wick, 4), Who Nicked the Big Wheel? (Mayor Brie's
  whodunnit, 5), The Tea Party (Madame Brew, 4). An arc unlocks when its parent arc's 2nd letter is delivered
  (Whistle → Crust Feud and Pen Pals; Pen Pals → Big Wheel; Crust Feud → Tea Party). **Wave 2** (`Wave = 2`, unlock
  after the first five): The Haunted Lighthouse (4), The Sheep Who Wanted to Fly (5), Vote for Mayor Brie! (4), The
  Birthday Surprise (4); Big Wheel → Ghost → Election, Tea Party → Mavis → Birthday. [4B] 3 more arcs.
- **One-offs from templates:** body by **sender personality** (12 + 4 parcel bodies each) x reaction by **recipient
  personality** (8 each), with slots {to} {from} {good} {qty} {town} {other}: 112 bodies x 56 reactions. [4B] letter
  stealing uses `Content.StolenBy` (one sniff per personality) and every arc row's Second Copy text (already written).

## 8. Loose items (shared by hawks, the Snatch and Big Order chaos)
- A popped **tower crate** (1 visible crate = up to 3 weight of the top good, `Theme.Tower.WeightPerCrate`) falls at
  20 studs/s, spinning, with a white outline and a 4 s ring. Fly through it (r 5) to catch: it snaps onto your tower.
- **Head start:** only the victim can catch it for the first 1 s (cyan "yours" chevron). Then anyone.
- **Lands or 4 s pass:** gone with a puff. Teacups shatter (shards, crash). Into the sea: gone with a splash.
- **Full satchel:** you can't catch ("FULL!" pop); it keeps falling for others.
- **Two birds, one crate:** the server takes the first valid touch it processes; same Heartbeat → the victim if within
  head start, else the closer bird. The other sees "MISSED!".
- Snatched-from-NPC crates are tagged and sell at **70 %**.

## 9. Hawks [M1]
- **Count:** 2 + 1 per 3 birds in the high sky, max 6. They rest on Hawk Crag and hunt the **whole high sky**.
- **Targets:** any bird above the Cloud Line, outside Safe Roofs, **carrying goods** (empty birds are ignored). No chase
  in M1: an assigned hawk appears behind and above you (off screen), then the telegraph starts. Rate per bird: 1 dive per **18 s** of high-sky time x (1 + load / 30) (decision 30; re-measured with test 066 after the Dive). At least 12 s between dives on one bird.
  Fledglings: no dives in their first 3 min of play.
- **Telegraph 1.5 s:** screech + the hawk's shadow sliding onto you, a **white ring with an ink outline** shrinking from
  Ø 14 to Ø 5 round your bird, flashing faster, and a white "!" edge arrow if the hawk is off screen.
- **DODGE:** DASH in the last 0.6 s (server window impact -0.7 s to +0.1 s) → "DODGE!" +5 coins, feather puff from the
  hawk. Dashing earlier wastes the dash.
- **Hit:** the top tower crate pops (2 crates if your tower shows 8+, i.e. 24+ weight); you're knocked 20 studs down.
  Never coins, upgrades or letters.
- **First minute:** at about 1:00 a new player sees a hawk hit an NPC Postbird over Crumbsby from inside the Safe Roof
  (a scripted dive on the nearest bot; once per player, at most once per 60 s per server).

## 10. The Snatch [M1] (owner: stealing allowed, light form)
- **Where:** above the Cloud Line and outside Safe Roofs. [4B] during a Big Order also in the bell town's **approach
  lane** (220-450 studs from its centre, any height).
- **Who:** both birds non-Fledgling (Fledgling = until Satchel II **and** 10 min played). The snatcher must carry at
  least 3 weight (so it has something to lose). The target carries 3+ weight of goods ([4B] or a letter) and isn't Ruffled.
  Pair cooldown **5 min** one way (A→B); B can snatch back at once (revenge is fun). One player can snatch a given
  NPC Postbird once per 5 min.
- **Readable:** an eligible snatcher within 40 studs shows a **shifty-eye** icon over its head to the target.
- **Input:** when an eligible target is within 30 studs and 35° ahead, your DASH button turns into **SNATCH** (beak
  icon). Press: a 0.4 s homing lunge. The target sees a **white glint** + "ting" + edge arrow at the start.
- **Counter:** if the target DASHES during the lunge (server window **0.42 s** + latency grace, decision 31: 57 % success vs average reactions), **even with the dash on
  cooldown** (it still spends the dash) → "DODGED!": the snatcher is
  **Dizzy** 2 s (no flap or dash, x0.5 speed) and **its own top crate pops** (target has the head start).
- **Miss** (the target moved away, out of 10 studs at lunge end): the snatcher's next dash cooldown doubles.
- **Hit:** the target loses **1 thing**: its top tower crate ([4B] or its letter if it carries no crates). It falls (section 8).
  The target becomes **Ruffled** 45 s (immune to every snatcher, feather poof); a Ruffled bird that snatches loses it.
- **Reward:** what you catch is yours and sells normally. Stats: Snatches, Snatches Dodged, Catches. No snatch board.
- Never coins, upgrades or anything at the roost. [M2] masks, WANTED, bounties, the Scarecrow's Pocket fence.

## 11. NPC Postbirds [M1]
- 3 bots (2 at 7-10 players, 1 at 11+). 004 Plain looks, Cream cap, "Postbird" tag. Satchel III (15), Wings I.
- **Trade only:** they buy from the real piles and sell into the real bubbles with the same formulas (no goods from
  nothing), pause 10 s per stall, fly the high sky on half their trips (so hawks hit them in view). No letters, no
  snatching. Hawks dive on them like players; their lost crates are catchable (tagged 70 %).
- In a Big Order they each deliver one load of 4 units, arriving 60-150 s in (solo competition on the tally).

## 12. Big Order [M1]
- **Every 8 min, 3:00 long.** Town T and a good it wants (not the active Flash pair). Announce: "Saucerton's Tea
  Party needs 30 Fish! 3:00". A gold beacon rises from T; the bell board shows the live race tally ("Ana 7, you 5").
- **Need** = 12 + 6 x players (humans, capped at 8): 1 → 18, 2 → 24, 3 → 30, 4 → 36, 5 → 42, 6 → 48, 7 → 54, 8 → 60.
- **Deliver:** perch on T's chute with the good: each unit pays **2 x T's sell base** (not the bubble, which isn't
  moved). The first delivery of the order pays x1.5. When the need is met: "FILLED!", the order closes, extra units
  sell normally. Pays only for delivered units.
- **End:** podium (Kit Podium in the bell town, top 3 by units): +25 % / +15 % / +10 % of your order pay. If filled,
  everyone who delivered gets +20 %. Not filled: "The party fizzled!", delivered pay stays. Dovecote +10 %.
  Players who left before the end forfeit the podium and fill bonuses (their delivered pay stays).
- **Joining mid-order:** you appear on the tally at 0 and can deliver. Leaving: your delivered units stay counted (no end bonuses).

## 13. HOME and Roost Row [M1]
- **HOME** (button/H): only with an **empty satchel and an empty tube** (homing pigeons fly home light). 3 s "Homing..."
  (a hawk hit or snatch cancels), then a whoosh to your roost perch. Cooldown 30 s.
- **Roost Row:** 12 plots, assigned on join (first free; your saved tier builds there). Twig → Nest → Loft → Dovecote are
  visible to everyone with your name post. Gus's counter sells all upgrades; [4B] the board here carries the Home Letter.
- **Ending a session:** fly HOME (no reward, a "Rest well, {name}!" toast). Leaving anywhere is also safe.

## 14. Players
- **Solo:** 3 NPC Postbirds trade (prices move) and get hit by hawks; Flash and the Big Order run on the clock; letters
  and arcs need no crowd. The Snatch is the only PvP and needs 2+ players or a bot target.
- **Multiplayer:** shared piles and bubbles (everyone sees prices move), the Snatch, Big Order race, visible towers
  and roosts. Max 12 players per server (12 roost plots).
- **Joining:** first join → the basket intro (section 15). Rejoin → your roost with your saved cargo, tiers, arcs.
- **Leaving:** cargo is saved; letters per 7.3; Big Order units stay counted; loose items already falling stay falling.
- **AFK:** no income except [4B] the capped Sorting Desk. An idle bird in a town is safe. Roblox's idle kick applies.
- **Everyone out:** N/A (nobody is eliminated; danger costs cargo).

## 15. Story and onboarding [M1]
- **Intro (≤ 15 s of text, 3 lines):** the basket lid pops on Windy Hill. Gus: "Pigeons only fly HOME, so we carry you
  out!" / "Fly through the rings to Crumbsby." / "Take this to Granny Pip!" A letter clicks into your tube.
- **0:05** 3 cyan rings point to the clock tower (hints: HOLD FLAP, LET GO TO GLIDE). **0:20-0:25** Pip's sill:
  her letter from Barnaby ("He's learned to whistle."). Deadpan beat, then her **flat-face hold + dots glyph** (the
  joke works without reading: she slowly lowers her glasses). +8 postage + tip; a reply for Barnaby (Millwhistle).
- **0:35** perch at the Crusts stall: the pile is huge, the compass glows gold to Millwhistle, the red diamond is also
  Millwhistle: "ON THE WAY +". One tap: Fill 6 Crusts. **~1:00** the scripted hawk hits an NPC Postbird overhead
  (crates tumble; "Hawks hunt above the clouds!"). **~1:20** Millwhistle: Barnaby's reaction + the chute pays.
- **By ~4:30** Satchel II ("Buy it at any Post Office"). At 10 min with Satchel II the sprout falls off: "The high
  sky is open now. Guard your tower!"
- Just-in-time hints (each once): first Flash, first Big Order, first parcel, first high sky, first snatch-eye.
- Characters: part-built toy figures (style.md). Gus: walrus moustache, PostBlue cap, worrier ("one in six birds gets
  lost, you know. Not you, I'm sure!").

## 16. Edge cases
- **Falling in the sea:** "SPLOOSH!": the top crate sinks, you're bounced up 40 studs with full stamina. Letters are
  waterproof. No respawn.
- **Reset / character respawn (Humanoid died only):** your cargo drops as loose items where you were (anyone after 1 s), letters stay, you
  respawn at your roost after 3 s. (No cargo-teleport via reset.) Leaving the game never drops cargo: it stays saved.
- **Full satchel:** FILL greys "FULL"; can't catch crates; a parcel letter can still be taken (you need the room later).
- **Two birds, one crate:** section 8. **Two snatchers, one target, same tick:** the first resolved wins; Ruffled stops
  the second.
- **Snatch during Homing:** cancels Homing. **Ruffled + hawk:** hawks still dive (Ruffled is PvP only).
- **Joining mid-event:** Flash and Big Order show their remaining time; the tally adds you at 0.
- **Market at 0:** SOLD OUT on the stall; the chute skips a good whose bubble is 0 ("FULL UP!").
- **Price edge:** every unit pays at least 1 coin. Personal impact never goes below 0 or above max.
- **Out of bounds:** soft push back at ±1,450; ceiling y 600.
- **Letter to a recipient while their reading plays for someone else:** both bubbles queue; pay is instant anyway.
- **Server shutdown:** Kit Data saves on BindToClose (cargo included).

## 17. Saved data (beyond Kit currency, owned items, bests)
Kit Store blob `CooCarry_v1`; tiers (Satchel, Wings, Roost) are Kit Shop owned items (one source). `data.game =
{ v = 1, cargo = {}, arcs = { [arcId] = { step, done, second } }, playSeconds = 0, fledged = false, introDone = false,
plot = 0, hintsSeen = {}, stats = { lettersDelivered, unitsSold, catches, dodges, snatches, snatchDodges,
bigOrderPodiums, arcsDone } }`. Not saved: tube letters (7.3), offers, loose items, prices, Ruffled/Dizzy.
Clamped on load (unknown goods/arcs dropped, cargo trimmed to capacity from the top, coins ≥ 0).

## 18. Tunables for Config (all numbers above; names for the programmer)
- `Flight`: MaxH 55, Climb 30, FlapImpulse 18, Sink 6, TurnRate 300, FillSlow 0.35, Ceiling 600, Bounds 1450, GroundHalf 1500.
- `Dash`: Mult 2.5, Time 0.3, Cooldown by Wings {3.0, 2.7, 2.4, 2.1, 1.8}, Tolerance 0.15.
- `Dive` (tuned in Config): HoldToDive 0.3, Sink 90, ForwardMult 1.4, FullSinkMult 1.2, FullTurnMult 0.6, Swoop 1.0.
- `Start`: Coins 30.
- `Stamina`: Max {120, 140, 160, 180, 200}, Drain 10, FillDrain 0.5, Regen 20, PuffedResume 30; [4B] Smoke 30.
- `Sky`: CloudLineY 180, RibbonMult 2.0, RibbonY {200, 280}, RibbonCover 0.75, RibbonGap 30, RibbonWidth 10; [4B] ThermalLift 25, ThermalTop 280.
- `World`: towns, Safe Roof radii, Roost Row, Windy Hill, Hawk Crag (section 3).
- `Goods`: B, V, weight, pileMax, bubbleMax, FarPremium 1.35, BuyMult {1.5, 0.7}, SellMult {0.5, 0.7},
  PileRefill 180, BubbleRefill 150, ImpactCap 30, ImpactWindow 60, ChuteStep 0.12; [4B] PersonalStick 60.
- `Flash`: Gap {90, 120}, Length 60, Mult 2, CapWeight 20.
- `Satchel`/`Wings`/`Roost`: capacities, tube slots, costs, perks (section 6); RankStep 0.25.
- `Letters`: PostageBase 2, PostagePer 1/80, TipShare 0.6, ParBase 12, ParFill 0.6, ParcelChance 1/3,
  ParcelLocal 0.8, ParcelShare 0.5, ParcelMult 1.5, OnWay 0.75, MinDistance 600, ReplyChance 0.5, ArcTipMult 2,
  ArcFinale 100, SecondCopyDelay 30, OfferRefill 15, OfferLife 120, ReturnLock 60, SillRadius 8, ReadSeconds 4.
- `Loose`: CrateFall 20, LetterFall 6, CatchRadius 5, CrateWindow 4, LetterWindow 8, HeadStart 1, NpcSellMult 0.7.
- `Hawks`: Base 2, PerHighBirds 3, Max 6, Gap 18, LoadRef 30, MinGap 12, Telegraph 1.5, DodgeWindow {-0.7, 0.1},
  ReentryBack (appear behind + above, off screen), LagCap, FledgeSafe 180, KnockDown 20, PopsBig 24, DodgeCoins 5.
- `Snatch`: LockRange 30, LockCone 35, EyeRange 40, Lunge 0.4, CounterWindow 0.42, HitRange 10, Dizzy 2, DizzySpeed 0.5,
  Ruffled 45, PairCooldown 300, MinCarry 3, MissCooldownMult 2, FledgeSeconds 600, LagCap, CounterIgnoresCooldown true; [4B] LaneInner 220, LaneOuter 450.
- `Npc`: Count {3, 2, 1} by players, Satchel 15, Pause 10, HighShare 0.5, BigOrderUnits 4.
- `BigOrder`: Gap 480, Length 180, NeedBase 12, NeedPer 6, NeedCapPlayers 8, Mult 2, First 1.5, Podium {0.25, 0.15, 0.10}, Fill 0.2.
- `Home`: Channel 3, Cooldown 30. `Sea`: Bounce 40. `Respawn`: 3.

## 19. Milestones
- **M1 (Gate C):** sections 3-16, Content M1 rows, Kit Currency/Shop/Tags/Feed/Announce/Tooltip/HudLayout/Podium/Events.
- **4B:** letter stealing (FALLING / STOLEN / Second Copy), the approach-lane Snatch, personal price impact, smoke
  puffs and thermals, the Nest Home Letter, the Dovecote weathervane, music and SFX, skins and trails, Boards, Milestones, Daily, Invites, Robux (ids 0), Sorting Desk, crumb trails,
  3 more arcs, 4 more recipients, store page. (Audio moved forward to now, decision 32.)
- **M2 (in order):** Pigeongrams between players (preset phrases + stamps, roost inbox), bandit careers and bounties,
  black-and-white storm cells, Pigeon Parliament votes, the stamp album, a hired flock, agencies, new towns.
