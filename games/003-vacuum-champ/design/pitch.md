# Pitch v2: Blast the Vacuum Champ

## Source
- **Owner redesign (core, verbatim, 2026-12-12):** "Make it a shooter, different guns. Make a high poly model that resembles the photos i gave you. Simple is best --> more damge you do, the more money you make to buy better guns. Make sure the gun models also look good."
- **Still binding:** the caricature rulings in `owner-notes.md`. No real name, no brands, no real incidents. KOs only: no gore, no "kill".
- **Inspiration:** `inspiration/003/owner-reference-grid.webp` (the vacuum panel). We take the crawling boxer-vacuum silhouette as a high-poly MeshPart, plus the golden-hour den.
- **Kept from v1** (`rejected/v1-survival/`): the K.O. Nozzle character bible, the den arena and the memorabilia wall, the telegraphed rear-up punch, suction into the clear bin, GASSED, the ref count, and the ring-announcer gags.
- **Roll:** the survival build used it. Only the brass villain colors and titles remain (MVP titles). The owner's redesign overrides the rest.

## The pick: Blast the Vacuum Champ
- **Name:** "Escape" is gone, but "Vacuum Champ" is searchable and already on the store art, so it stays. "Blast" says shooter in a thumbnail. **Villain: K.O. NOZZLE** stays: an established, original pun.
- **Hook:** "Everyone in the server blasts ONE giant boxer-vacuum. Every hit is cash, cash buys bigger guns, and every KO he comes back BIGGER."
- **Format:** one shared co-op boss per server, in the den. A **Fight** is a 5-minute kit round with a visible timer. The boss levels up inside a Fight. The results screen shows the levels KO'd, the MVP and the podium. The next Fight restarts at Level 1, but your guns and cash are saved, so each Fight goes further.
- **Core loop (30 s):**
  - Pick a spot and fire. Every hit pops a floating "$12" and the cash counter ticks.
  - Nozzle rears up on his wheels with his glove glowing red. Strafe out of the strike zone or you're ragdolled across the rug.
  - His floor head starts to whine and pull: sprint sideways or get sucked into his clear bin. A friend shoots the bin latch to free you ("CLUTCH SAVE!").
  - After a combo he's **GASSED** for 3 s: steam vents and his canister glows. Hits on the glow are **3x CRIT**, the burst window everyone waits for.
  - The HP bar drains, "ONE MORE HIT!" shows, and then **K.O.!** The loop works on its own: dodge, punish, payout.
- **Simple depth (no new systems):**
  - **Weak spots:** the gold tooth and the dust-bin vent take 2x damage (big yellow numbers). Aim pays.
  - **Combo meter:** damage without being hit raises the cash multiplier from x1 to x2. Getting hit resets it, so the danger costs you money.
  - **Lives:** 3 per Fight (kit Lives). A punch or a bin-out with no rescue costs 1. At 0 you're out until the next Fight and cheer from the ropes. If everyone is out, Nozzle wins on points.
- **KO and level-up:**
  - At HP 0: he flops over, the ref counts "1-2-3", and a **cash burst** of coins sprays out and magnets to you.
  - Payout = KO bonus x level, shared by damage %. The **MVP** (top damage) gets a gold crown for the next level and +25%.
  - He gets up **BIGGER**: Level +1, HP x1.4 (scaled by player count), size +6%, and the music gets faster.
  - New moves unlock with the levels:
    - L1: jab and haymaker
    - L3: floor-head sweep
    - L5: gallop charge
    - L7: launching uppercut
    - L10: "Championship" red glow and a Dust Storm
    - Every 5th level: a gold-belt "Title Defense" level with double payout
- **Gun ladder (10 guns; chunky sci-fi/arcade, bright plastic and chrome, glowing parts, each with its own sound and impact):**
  1. **Pop Pistol** (free): a stubby orange blaster that fires ping-pong pellets. Single shot.
  2. **Static Jab** ($500): a blue coil pistol with fast zaps and a crackle.
  3. **Fizz Rattler** ($2.5K): a soda-can SMG that sprays bubbles.
  4. **Haymaker** ($10K): a fat drum shotgun that fires a spread of mini glove-pellets. Big close-range punch.
  5. **Ice Jab** ($35K): a frost ray that slows Nozzle while held, so friends love you.
  6. **Straight Right** ($120K): a charge-up rail gun with a piercing beam. Crit sniper.
  7. **Bell Ringer** ($400K): a tesla blaster whose arcs chain between his weak spots. Every hit goes DING.
  8. **Uppercut Launcher** ($1.3M): fires spring-glove rockets with a splash.
  9. **Flurry** ($4M): a triple-barrel gold minigun that spins up.
  10. **Title Belt Cannon** ($15M): a gold championship-belt cannon with a huge beam and screen shake.
  - Each gun is roughly 1.8x the DPS of the last. Every gun is earnable; there are no Robux-only guns.
  - Every gun has a viewmodel, recoil, a muzzle flash, tracers and hit sparks. Only the top 4 guns shake the screen.
- **First 60 seconds:**
  - 0-10 s: you spawn in the den. Nozzle is crawling on the rug and people are already firing. You hold the Pop Pistol and the hint says "CLICK TO BLAST".
  - 10-25 s: your first hits show "$8 $8 $8" and the cash counter climbs. A NextGoal bar says "Static Jab: $412/$500".
  - 25-40 s: he rears up and the red glove tell shows. You dodge ("SLIPPED!"). He's GASSED, and your crits show 3x.
  - 40-60 s: K.O.! The cash burst hits and the MVP crown drops on someone. "LEVEL 2: HE'S BIGGER!" You buy the Static Jab at the Trophy Case gun rack (one tap), and he's already getting up.
- **Competition:**
  - A live damage board on the HUD, and the MVP crown on each KO.
  - At the end of a Fight: a podium for the top 3.
  - All-time boards for Total Damage and Highest Level KO'd. Titles: "MVP x10", "Belt Taker".
  - Co-op: Ice Jab support, clutch bin saves, and everyone's tracers converging on the GASSED glow.
- **Kit usage:**
  - Rounds: a 5 min Fight, a 10 s intermission, and Results.
  - Lives: 3. Score = damage.
  - **Currency: Cash** (live from damage, saved).
  - Shop: the 10 guns (kind "weapon", which needs a small kit extension), skins and trails.
  - Collection: off. Podium, Daily, Social friend bonus and NextGoal are on.
  - Robux, Offers, Boards, Announce.
- **Monetization (honest, like 002):**
  - Passes: VIP (x1.5 Cash, gold nameplate), 2x Cash, +1 Life.
  - Products: 3 Cash packs, Instant Revive (once per Fight), and a **"Ring the Bell"** server boost (everyone gets 2x cash for 60 s, credited by name: a social purchase).
  - **Starter Offer** (one time, cheap): Cash plus an exclusive gun skin.
  - **Can't afford → pack prompt:** tapping a locked gun offers the smallest pack that covers the shortfall.
  - No loot boxes, no Robux-only power.
- **Why popular:** an absurd boss that reads in one thumbnail, the proven Roblox "shoot the giant boss, buy bigger guns" format, and a full server of tracers aimed at one target.
- **Why addictive:** the cash counter never stops ticking and the next gun is always close. Levels go "one more KO", and MVP and podium bragging pull you back.
- **Thumbnail:** Nozzle reared up, huge, in the sunset den with the gold belt flashing. Five avatars with glowing blasters fire tracers into him, under a "K.O.!" stamp and "$" numbers.
- **Roblox description:**
  "DING DING! The undefeated Heavyweight Vacuum Champion, K.O. NOZZLE, has crawled into the den, and the whole server has to take him down! Grab a blaster and BLAST him: every hit earns Cash. Dodge his giant haymakers, don't get sucked into his dust bin, and when he runs out of gas, hit the glowing vent for 3x CRITS! Knock him out and he explodes in a shower of Cash... then gets back up BIGGER and STRONGER. Use your Cash to unlock 10 awesome blasters, from the Pop Pistol to the Fizz Rattler, the Bell Ringer and the legendary Title Belt Cannon. Top the damage board, wear the MVP crown and see how many levels your server can KO! Play with friends on mobile, PC or console!"

## Considered and rejected
- **Per-player private bosses:** they lose the shared-server spectacle and the social moments.
- **PvP shooting between players:** the owner asked for shooting the boss. Co-op plus a damage race is enough competition.
- **Gun rarity or loot crates:** a straight buy ladder is the owner's "simple is best", and it's honest.
- **Multiple arenas or bosses:** one den. The variety comes from levels and moves.
- **Real-firearm models:** stylised blasters keep the rating low and read better at Roblox scale.
- **Gun upgrades or attachments:** a second economy. The ladder is the progression.
- **Rebirth or prestige at launch:** an M2 option if the ladder ends too soon.

## Producer review

**Approved with simplifications (Producer, 2026-12-12).** The owner said "simple is best" and "more damage = more money = better guns", so:
- **Gun style: OWNER CHOSE "MIX".** The early guns are realistic-shaped (pistol, SMG, shotgun, rifle silhouettes; no real brands or model names). The late guns become over-the-top sci-fi cannons, ending with the Title Belt Cannon. Keep the boxing-pun names.
- **No 5-minute Fight timer and no lives.** The boss is ALWAYS there. HP 0 → KO → payout burst + MVP → he gets up one level stronger. Getting punched or sucked up only ragdolls you or spits you out (2-3 s out of action, then respawn at the den edge). There's nothing to lose but time. This is the simplest loop that keeps the danger visible.
- **Cut for the core:** the dodge cash multiplier, the bin-latch rescue (suction spits you out on its own after 3 s), lives and the Revive product. GASSED crits and weak spots stay (the gold tooth takes 2x damage); they're cheap and add aim skill.
- **Keep:** 10 guns at about 1.8x DPS each, live floating damage numbers, the damage board, MVP crown, Title Defense every 5th level, and the monetization list minus Revive.
- **Kit:** the Shop needs a "weapon" kind. That's a kit request (design/kit-requests.md); the game does it in its own layer until the kit adds it.

**OWNER APPROVED concept v2 (2026-12-12, in chat: "Approve").** Idea rating: 7.0 (pop 7.5, addictive 7.0, originality 6.0). **The Producer adopts all 5 of the rater's simple fixes:**
1. **Hot Gun drops:** a case lands every 45-60 s and on each KO. The first to grab it fires a gun 1-2 tiers up for 20 s.
2. **Title Fight every 10th level:** double payout, a podium results screen, a saved **Belts** stat, then a reset to Level 1. This is the finish line; still no timer. Cash per hit scales with the boss level, so new joiners still earn.
3. **Final Blow:** the KO hitter's name on every screen, plus 50%. The MVP crown (top damage) stays.
4. **Visible power:** your gun shows on your avatar, tracers grow with tier, and bigger guns make him flinch harder.
5. **Mobile:** hold to fire with soft aim assist, glowing weak spots, and red floor telegraphs.
