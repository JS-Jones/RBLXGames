# Pitch: Egg vs Pinball

## Source
- **Roll:** Protect something fragile until the end / Inside a pinball machine / Endless runner / Ink wash with red accents / You can't fight / A zipline across the map / Story chapters
- **Queued idea:** none
- **Inspiration used:** none listed. 001 (Be the Pinball) is the thing to avoid: in 001 you were the ball. Here you run from the balls.

## Candidates
1. **Egg vs Pinball** (pick). You run UP a tilted pinball table carrying a fragile egg while giant ink-black pinballs roll DOWN at you and a black ink flood rises from the drain behind you. If you're out in front, you're the machine's gunner: every target you run over launches balls down at the players behind you.
   **Uses:** all seven. "Story chapters" becomes distance zones with scroll title cards (see the pick). **Drops:** none.
   **Loop:** dodge, grab rollovers, pick a lane, take a zipline shortcut, cross a gate. **Risk:** an uphill runner on default Roblox movement has to feel fast. Fix with a speed boost on rollovers and a launch from the plunger.
2. **Lantern Keepers.** Teams each guard a paper lantern at their end of a pinball arena, and one huge ball ricochets around. You can't touch the ball, but you can rotate bumpers and flippers to send it toward the other team's lantern.
   **Uses:** fragile, pinball, ink wash, can't fight, zipline (lets you swap sides). **Drops:** endless runner (it's an arena) and chapters (no room for them).
   **Loop:** read the ball's path, spin a bumper, cheer. **Risk:** too close to 001's ball physics, and players spend time waiting instead of running.
3. **Tilt Master.** Asymmetric: one player is the Machine and works the flippers and tilt from above, and everyone else runs the table carrying eggs. Roles swap every chapter.
   **Uses:** all seven. **Drops:** none. **Loop:** run and dodge, or play the machine and aim. **Risk:** it's dead solo or with 2 players, needs bots, and the asymmetric balance takes several rounds to tune. Too big for a lean cycle.

## The pick: Egg vs Pinball (revised after idea rating 6.5)
- **Hook:** "You carry a HUGE egg up a giant pinball machine while the pinballs roll down at you. Don't crack it!"
- **Core loop (30 s):** Run uphill at a fast base speed of 22 or more, on a gentle slope. Swerve around the balls you see coming: a ball that passes within 2 studs gives **CLOSE CALL +15** and a 1 s burst. Run over rollovers (+10 and a burst). Near misses and rollovers chain into a combo multiplier (×1 up to ×3), which resets when you take a crack. Hit a KICKER every 6-8 s. Beat the ink to the next gate. It's fun on its own: the threats come straight at you, a dodge is a skill that pays, and you never stop running.
- **The twist as a rule ("you can't fight"):** You have no attack. Your only weapon is the machine. A **KICKER** in every lane cluster (one every 6-8 s of running, with a 10 s cooldown per player) does two things:
  - It fires 2 balls down at everyone behind you. Victims see "SAM KICKED YOU!", and the kicker gets +50 for each rival cracked.
  - The kicked balls splash into the ink and push it back. That's the solo payoff, worth +50, and it helps everyone's survival too.
  Being ahead makes you the hunter. Being behind, you dodge everyone's balls.
- **Fragility is a movement choice:** Any drop from a height cracks the egg unless you land on a soft red rollover lane. That includes a bumper fling, a flipper swat, a zipline dismount or jumping off a ledge. The fast route is the risky route:
  - A zipline skips a drain gap, but you have to aim the dismount.
  - A bumper shortcut throws you up the table, but you might land hard.
- **Lives and the cost of breaking:** The egg has 3 cracks, server-authoritative, shown on the egg model (black seams and a red flash) and on the HUD egg. A ball hit, a hard landing or a swat costs 1 crack. The ink breaks the egg at once. When the egg breaks:
  - A yolk splat and "EGG BROKEN".
  - You lose 25% of your round score and your combo.
  - You lose the end-of-round ×2 for "unbroken to the end".
  - Within about 3 s the side-rail plunger re-launches you with a fresh egg just above the ink line, at the back of the pack.
  You're never benched, but every break hurts, and the HUD shows "Eggs broken: N".
- **Readable danger:** A bold red lane glows for 1.5 s before each launch. The ink is always visible, and the HUD gauge shows how far behind you it is. A gold rollover has a beam you can see from far away. The ink speeds up every minute.
- **Look (thumbnail first):**
  - **The egg:** comic and oversized (about torso-sized), cream with red spots.
  - **The balls:** about 3x player height, glossy black Metal with a Neon red ring.
  - **The table:** paper-white, with bold red lanes and red seal stamps on the gates.
  - **Ink wash:** in the backdrop only, black ink pillars and grey mountains in white fog. The contrast stays loud: black, white and red.
- **Elements used:** all seven, and nothing is dropped.
  - **Fragile thing:** the egg. It's now the movement rule too.
  - **Pinball interior:** the slope, bumpers, flippers, rollovers, plunger and drain.
  - **Endless runner:** authored chapter chunks streamed ahead of you.
  - **Ink wash with red:** as described above.
  - **Can't fight:** the KICKER.
  - **Zipline:** one risky shortcut per chapter.
  - **Story chapters:** distance zones opened by a red-ink scroll title card, 3 authored, then "Chapter ∞" repeats them faster.
- **First 60 seconds:**
  - 0:00 You join and you're in the plunger within 5 s, even mid-round. The plunger **fires you onto the table**.
  - 0:05 A red lane glows and a giant ball thunders down. You dodge it: CLOSE CALL +15, whoosh.
  - 0:15 Rollover +10, the combo goes to ×1.5, then a KICKER: +50 and the ink sinks.
  - 0:30 A bumper flings you, you land on a red lane, and the egg is safe.
  - 0:40 "MIA KICKED YOU!" The first crack.
  - 0:55 You aim the zipline dismount and reach the gate: "Chapter II".
- **PvP / social moment:** credited KICKER snipes, fights over the soft lanes, body bumps that nudge rivals into a lit lane, and the podium.
- **Kit usage:**
  - **Rounds:** 4 minutes, with a visible countdown and a 10 s lobby. Late joiners go straight to the plunger.
  - **Results:** the winner is the highest score. Score = distance + hits + near misses + kicks, ×2 if the egg is unbroken at the end.
  - **Lives:** 3 cracks per egg, with the break cost above. Breaking re-launches you instead of putting you OUT.
  - **Currency:** Yolk Coins.
  - **Shop:** egg skins and ink trails.
  - **Collection:** an egg-pattern roll after a round with your egg unbroken. You can equip 1.
  - **Leaderboards:** best score and best distance. Also Podium and NextGoal.
- **Why it's popular:** The thumbnail is a giant egg against a giant black ball. The names in the kick callouts make it a troll-your-friends game that clips well.
- **Why it's addictive:** You never stop playing, a near-miss combo is a skill you can master, "unbroken to the end" is a hard brag, and the egg-pattern roll is a variable reward.
- **Roblox description:** Carry your HUGE egg up a GIANT pinball machine! Pinballs roll down at you, bumpers fling you, and black ink rises from the drain. You can't fight, so dodge for CLOSE CALL points, land soft on the red lanes and ride the ziplines. Hit a KICKER to launch balls at the players behind you and push back the ink! Your egg cracks 3 times, then it breaks, and you lose points. Keep it in one piece until the timer ends for DOUBLE points and win the round. Earn Yolk Coins for egg skins and ink trails, and collect rare egg patterns. Play solo or troll your friends!

## Producer review
- **Drops:** none. All 7 rolled answers are used, so there's nothing to challenge. "Story chapters" as distance zones with title cards is the right lean reading: it adds variety without saved story state.
- **Generic?** No. "Carry an egg up a pinball machine while the balls roll down at you" is a fresh hook, and it's a clear break from 001 (you dodge the balls instead of being one).
- **Checked against the [USER] lessons:** round + countdown ✓, lives that visibly change (cracks on the model and the HUD) ✓, PvP (KICKER, body bumps, lane fights) ✓, readable danger (red telegraph lanes, the ink gauge) ✓, every hit scores ✓, rare power-ups (about 1 of each per chapter) ✓, real danger (try 1: the ink is an instant OUT; try 2: the ink breaks the egg for −25% score and the ×2 is lost) ✓.
- **Watch in pre-production:**
  1. Uphill running must feel fast: use the speed bursts and a short slope.
  2. Players can be far apart, so the KICKER must only target the players behind you, with a cap so the leader can't chain-snipe.
  3. Keep segment streaming simple: authored chapter chunks, not procedural generation.
  4. (Try 1 only, now replaced by the try-2 re-launch.) Spectating after OUT has to be short.
- **Verdict:** approved for rating.
- **Try 2 review:** approved for re-rating. One readability conflict to fix in pre-production: red marks both the *danger* (a lane glowing before a launch) and the *safe* soft-landing lanes. The safe pads need their own marking, for example a cushion shape or a gold/cream colour. The art-director and the game-designer settle it in Phase 2.
