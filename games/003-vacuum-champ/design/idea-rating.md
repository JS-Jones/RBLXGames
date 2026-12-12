# Idea rating: Blast the Vacuum Champ (game 003, concept v2)

Rated 2026-12-12 against `design/pitch.md` v2, **with the Producer review applied**: the gun style is MIX, there's no timer and no lives, the boss is always present, and getting hit only costs time. Also checked against the newest owner note (the redesign: "simple is best, more damage = more money = better guns"). The survival concept's 8.5 (`rejected/v1-survival/idea-rating.md`) does not carry over, because this is a different game.

## Compared with what's on the charts
- **The format is proven:** hit a big target, earn currency, buy a bigger weapon, repeat. Weapon Fighting Simulator-style boss ladders, "shoot/punch the wall" simulators, raid-boss games (Raid Boss Fights, Boss Battle Sandbox) and the boss raids in anime simulators all run on it. Kids know the loop instantly. That helps popularity, but it hurts originality.
- **What those games have that v2 lacks:**
  - **Variable rewards:** drops, crates and rare spawns.
  - **A recurring "event" beat** that pulls the whole server together, such as raid timers or world-boss spawns.
  - **Visible power on your avatar**, the thing kids show off.
  - **Something that resets** so new joiners aren't useless.
- **What v2 has that they don't:**
  - **A meme-tier villain.** The "thing + famous boxer" pun-hybrid format is the owner's own comedy reference.
  - **A boss that fights back with readable tells:** the rear-up punch, the suction, and the GASSED crit window. Most gun or punch simulators have a target that just stands there.

## Scores

| Axis | Score | Evidence |
|------|-------|----------|
| **Popularity potential** | **7.5** | The thumbnail shows a giant crawling boxer-vacuum and a server of tracers, which reads in 2 s, and "Blast" says shooter. The format is proven and broad: guns, a boss, cash, mobile-friendly. Friends help without being required. The show-off is weak: a gun in your hand is small, and nothing marks a veteran except the MVP crown. There's moderation risk from the caricature (the owner accepted it). |
| **Addictiveness** | **7.0** | The 30 s loop is strong: every hit pops "$", the NextGoal bar is always close, GASSED crits are the burst moment, and the KO cash burst is the payoff. The gun ladder (about 1.8x DPS against about 3.5x price) gives a clean goal gradient. But it's **fully deterministic**: there are no variable rewards. With no timer, no lives and no cost to getting hit, there's **no "one more round" tension**. An endless level climb has no finish line, and the owner's own [USER] lesson says endless play with no structure feels unfinished. The levels compound at HP x1.4, so a new player who joins a Level-15 server with the Pop Pistol does nothing visible. |
| **Originality** | **6.0** | Mechanically, it's a me-too of buy-bigger-guns boss simulators. The freshness is all in the villain: the boxer-vacuum caricature and its moves (rear-up haymaker, suction into the bin, GASSED vent, ref count, getting up BIGGER). Those are real mechanics, not just a skin, which is why it isn't a 5. |
| **Overall** | **7.0** | Weighted 40/40/20. It's a solid, readable, buildable simulator with a great villain. It loses the most to a ladder with no surprises and to a loop with no arc. Both fixes below are simple. |

**Verdict:** approve the direction. The Producer's simplifications are right for the owner's rule, but cutting the 5-minute Fight also cut the only structure. Change 2 gives it back without a timer or lives.

**Highest-rated candidate:** this pick. The pitch's rejected options (private bosses, PvP, loot crates, multiple arenas, attachments) would each score lower or add complexity. No swap is suggested.

## What would make it a 10: top 5 changes, ranked by impact (all simple)

1. **"Hot Gun" drops (variable reward plus a taste of the next gun).**
   - Every 45-60 s, and on every KO, a glowing gun case thumps onto the rug at a random spot.
   - The first player to touch it fires the **next 1-2 tiers up** for 20 s, with a big rainbow-outline timer.
   - **Why:** it adds the missing variable reward and a short footrace between players (the PvP-lite moment). It also sells the next gun better than any shop text: "I NEED that shotgun." It reuses the gun definitions, so there's no new economy.
   - **Owners:** game-designer (rate, duration, tier offset), gameplay-engineer.
2. **A Title Fight arc instead of endless levels (structure without a timer).**
   - Every **10th level** is a "TITLE FIGHT" with the belt glowing, the music up and double payout.
   - When it's KO'd, the server sees a **"NEW CHAMPS!" results screen** with the top 3 on a podium and the belt-KO hitter named. Each player's **Belts** stat goes +1 (saved, on a board).
   - Then Nozzle resets to Level 1. Each Title Fight takes about 6-10 minutes.
   - In the same change, **cash per point of damage scales with the boss level**, so a Pop Pistol still earns real money at Level 9.
   - **Why:** it fixes the late-joiner problem, the missing finish line and the [USER] round/results rule in one rule.
   - **Owners:** game-designer (HP curve tuned so a 4-player server with mid guns reaches L10 in about 8 min), Producer (confirm this is fine against "no timer").
3. **Final Blow.**
   - Below 10% HP, the bar flashes "ONE MORE HIT!" and the hit that lands the KO gets the **name banner across every screen** plus a +50% bonus.
   - **Why:** it turns every KO into a skill race, the shareable "I got the KO!" moment, and the "one more level" pull. It costs one rule and one banner. Keep the MVP crown for top damage, so both play styles win.
   - **Owners:** game-designer, ui-designer.
4. **Make power visible.**
   - Your gun shows on your avatar to everyone, at third-person scale. Its tracer color and thickness match its tier.
   - Nozzle **reacts by tier**: low guns make him flinch, and the top 4 knock him back a step with a dust puff and a dent wobble.
   - **Why:** kids play these games to look strong in front of others. A Title Belt Cannon beam visibly staggering the boss is the brag and the thumbnail. It's VFX on the existing guns, not a system.
   - **Owners:** art-director, gameplay-engineer.
5. **One-thumb mobile shooting and readable danger.**
   - Hold to fire, with soft aim-assist that snaps to the nearest body or weak spot within a cone. The gold tooth and the GASSED vent glow so phones can aim at them.
   - Telegraphs become **floor decals** (a red glove-shaped strike zone, a suction cone) that also read on a small screen.
   - **Why:** most of the audience is on phones, and a shooter that's fiddly on touch loses them in the first minute. It also keeps the "danger is real and visible" [USER] rule honest now that hits only cost time.
   - **Owners:** ui-designer, gameplay-engineer.

**Not asking for:** rebirth, gun upgrades, crates or pets. The ladder plus changes 1-2 is enough at launch. Rebirth stays the M2 option if the 10 guns finish too fast.

## Lessons
1. A deterministic buy ladder needs **one** variable-reward source, and the cheapest kind is a timed taste of the next tier. It drives both the surprise and the purchase.
2. "Simple, no rounds" still needs a **finish line**. A recurring milestone that resets (a Title Fight every N levels) gives results, podiums and late-joiner fairness without timers or lives.
3. In boss-damage games, the **last hit** is the social moment. Name the KO-er on every screen.
