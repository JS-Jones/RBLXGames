# Genre checklist: boss shooter (game 003, Knock Out the Vacuum)

Copied from `studio/genres/boss-shooter.md`. Each item: covered (where in `design/gdd.md`) or N/A (why).

## Core conventions
- [x] One huge boss, silhouette in < 2 s: K.O. Nozzle, high-poly mesh, 25.4 L x 19.6 H, ~28 H reared up (§5, style.md)
- [x] Damage = reward, live: every hit pays Cash = damage x boost (§7)
- [x] Straight gun ladder ~1.8x DPS, next price on the NextGoal bar (§8, §12.4)
- [x] First upgrade ~2 min, top gun ~3.5 h total (§8 time column; QA band §3)
- [x] HP scales with player count and best-owned-gun DPS; rescale keeps % (§5 HP)
- [x] Clear end: KO (team win) or the 4:00 bell "THE CHAMP RETAINS!" (§2, §7)
- [x] KO pool split by damage share + MVP + Final Blow (§7)
- [x] Break between fights: results 8 s + break 12 s, shop open (§2, §9)
- [x] Weak spots (tooth, vent, floor head) and the GASSED 3x/1.5x window (§5, §5.4)
- [x] Safe Corner with the shop, unreachable by the boss; guns holstered there (§6)
- [x] Gun visible on your avatar; tracers grow with tier; flinch by tier (§8, §5.4)
- [x] Variable reward: Hot Gun drops, M2 (§8.1)

## Feedback and readability
- [x] Floating "$" numbers, colours for CRIT / x3 / BLOCKED (§7)
- [x] Big HP bar with % and "ONE MORE HIT!" at ≤ 5% (§12.4, §9)
- [x] Pose + sound + floor decal = hitbox on every attack (§5.2, §5.3 rule 1)
- [x] One-shot tells ≥ 0.8 s, ragdoll tells may be shorter; off-screen edge arrow (§5.3 rules 1 and 6)
- [x] Target shown: red vignette for the target, red marker for everyone (§5.1 twist)
- [x] Crosshair red over boss / gold over weak spot; recoil, flash, tracers, sparks (§12.2, art/style.md)
- [x] Formatted big numbers; ticking Cash counter with sound (§7; kit Format)
- [x] KO moment: ref count, cash burst, MVP crown, Final Blow banner (§5.1 KO, §7)
- [x] Results card: damage, rank, payout lines, next gun (kit Results + §7)

## Difficulty and fail states
- [x] Genuinely dangerous: 4 of 7 moves one-shot, the rest ragdoll; respawn 4-6 s (§5.2, §6)
- [x] Fairness: dodger-favoured hit check, no chains, one killer at a time (§5.3)
- [x] Spawn protection 3 s; the Corner is never hit (§5.3 rule 5)
- [x] Bot-measured targets: team KO rate by count, fight length, times KO'd, fairness bot (§3)
- [x] Solo winnable but hard: crowd 0.7, respawn 4 s, KO rate 45-60% (§15)
- [x] Unstick hop (§15)

## Multiplayer in this genre
- [x] Co-op: all damage hits one boss; no friendly fire (§1, §8)
- [x] Competition: live damage board, MVP, Final Blow, all-time Damage / KOs / MVPs boards (§10.2)
- [x] Mid-fight join instant, leave safe (§15)
- [x] PvP-lite: Hot Gun footrace, Final Blow race, aggro baiting (§8.1, §7, §5.1)
- [x] Server-authoritative shots (§12.3)
- [x] Mobile hold-to-fire + bullet magnetism, glowing weak spots (§12.1, §12.2)
- [x] AFK players excluded from HP and targeting; Heavy Bags as the AFK option (§9, §10.4)
- [x] Server-wide boost credited by name: Ring the Bell (§11)
- [x] Honest monetization: packs, multipliers, cosmetics; no Robux-only damage (§11)

## From the simulator checklist ([USER] rules)
- [x] AFK training stations: Heavy Bags (§10.4)
- [x] Buy-to-unlock goal ladder ("reach the top"): the 10 guns (§8)
- [x] Quests/Goals board with CLAIM; daily streak (§10.3)
- [x] Cosmetics others can see: gun skins and trails (§10.1)
- [ ] Rebirth/prestige: N/A at launch (owner: simple is best; the rater's M2 option if the ladder ends too fast)
- [ ] Progress map: N/A (no height or areas; the NextGoal bar and the GUNS panel show the ladder)
