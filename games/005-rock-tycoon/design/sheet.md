# Game sheet: Rock Tycoon, rev 1 (1 page; most agents read only this. Details: design/gdd.md)

- **Hook:** Mine rocks, smelt them into balls, and drop them down your own mountain cliff to make $1 TRILLION.
- **Single player:** one player per server; the whole edge is yours. Tycoon: no rounds, no lives, no PvP.
- **Opening (exact):** spawn by the Ball Platform holding 3 Starter balls → pick up → Drop Ledge → hold DROP → 3 peg
  rows, 3 bins (×1 ×2 ×1), pays ≥ $30 (seeded) → pads glow: **Wooden Pickaxe $5 → Rock Tank $8 → Furnace + Conveyor
  $12** → mine a 3-rock Stone vein at The Edge (70 studs) → walk onto the tank → 1 ball per 3 s rides the belt to the
  platform → drop again → Rinse Gate $12, Backpack 5 $14 … Quarry at ~3 min, $1K at ~4.6 min.
- **Core loop (30 s):** mine (hold click / MINE button) → backpack → tank (auto-load) → furnace (one rock at a time)
  → belt through multiplier gates → platform → carry the whole stack → Drop Ledge → hold DROP (0.2 s per ball,
  16 reps) → plinks, tally, slam → step on the next glowing pad.
- **Twist as a rule:** rocks are FINITE and never regrow; each area is a longer trek (70 / 200 / 290 / 380 / 480
  studs). Every pad price is derived so a stage's rocks alone (at stage-start multipliers, unaimed) pay ≥ 1.24× all
  its pads: any purchase order can reach the next area. Safety net (3 Starter balls) only when you have nothing.
- **Areas:** The Edge (Stone $5, 45 rocks) · Quarry Ledge (Iron $25, 800) · Crystal Cave (Gold $500 / Crystal $3.5K,
  896) · Magma Vent (Magma $12K, 1,248) · Diamond Core (Diamond $150K, 1,248) · Elemental row at the core (Water Well
  400K, Fire Brazier 2M, Lightning Coil 10M, Void Rift 50M base; 0.5 balls/s each, no rocks).
- **Pay per ball:** `V × (1 + pegRate × points) × bin × binBoost × splits × comets × 2^rebirths × boosts`;
  V = rock base × gates passed (×1.5 ×1.5 ×1.5 ×1.5 ×2 ×2 ×2 ×2.5). Each hit pops "+$"; bins multiply at the slam.
- **Board:** cliff face 120 wide, 16 row slots (y = 236 − 13(k−1)), rows fill downward; peg types: bumper 3, gold 5,
  spinner 2, bounce pad, splitter, portal 4, comet ×1.5, vortex 10. **Bins always at the bottom:** split 3 → 5 → 7 → 9 →
  11 → 13 → 15 (centre ×100 JACKPOT cup); Bin Boost ×1.25 → ×3. Best-lane glow on the ledge (aimed ≥ 1.2×).
- **Pads:** 81 + Rebirth, 7 stages, chains Gear / Factory / Belt / Board / Bins / Area, each next to what it upgrades;
  gate pad after the rest of its stage. Prices: stage 1 $12-$40, stage 2 $600-$24K, stage 3 $220K-$8.5M, stage 4
  $5.7M-$380M, stage 5 $1.6B-$17B, stage 6 $39B-$1T (full table: GDD §7).
- **Late automation:** Cliff Belt pad ($130M, stage 4): the platform auto-pours via a sliding chute (toggle).
- **Rebirth:** $1T (× 3^n) → Cash ×2 per rebirth (compounding), veins refill, pads/areas/Cash reset; keeps shop,
  goals, streak, Best Drop.
- **Targets (QA):** $1K 4-6 · $1M 25-38 · $1B 60-80 · $1T 110-135 min (model 4.6 / 31.9 / 69 / 121; Rebirth 125);
  median pad gap ≤ 100 s, longest ≤ 6 min; safety net 0 fires (model and careless bot).
- **Extras:** GOALS board, Daily streak + quests, solo events every 5 min (Rich Rocks, Double Smelt, Gold Hour) +
  FEVER, global boards (Best Drop, Richest, Rebirths), Shop (trails, pickaxe skins, Rock Magnet, Sprint; Cash).
- **Monetization (ids 0 until the owner approves):** passes x2 Cash 299, Big Backpack 199, Fast Furnace 149, Golden
  Pickaxe 199, Auto Carry 249, VIP 199; Cash packs 19/79/249/699, Rich Rocks Boost 49; Starter Bundle 79; Daily Deal.
- **M1:** opening + stages 1-2 (pads 1-28), Edge + Quarry, the full drop feel, saving. **M2:** stages 3-6, rest.
- **Look:** rugged, toy-chunky, marble and gold (style.md). Landmarks per area visible from the plot.
