# Decisions (creative-director rulings)

## 2026-12-07: Concept try 2 (responding to the 6/10 idea rating)
- **Companion bonus is +Fossils %, not +score %.** The leaderboards, Podium and crown must stay skill-based. Fossils are cosmetic progress, so a bonus there motivates without distorting competition.
- **The friend save is rejected.** A rescuer would have to be at the drain at the same moment, so it would rarely trigger. It would also lengthen every drain, and drain-to-relaunch time is where phone players quit.
- **"Send a haunt to the leader" (from candidate B) is rejected.** It overlaps with the Crown Steal, which already gives everyone a reason to chase the leader, and it would cost a second targeting system.
- **Ghost Surge is merged into one 5-minute Haunt Cycle:** Calm, Surge, Rising, Rex Rampage, Podium. Two independent timers would compete for attention; one escalating countdown builds anticipation.
- **The Rex is visible during Rex Rampage only.** A 30-second server-wide chase needs everyone to see the monster. The twist stays intact for the other 4.5 minutes.
- **Footprint tint is warm/plain at mid-range, and warm also covers the Rex.** It narrows the gamble without ending it; only the close-range rumble tells the Rex apart.
- **Rarity is rolled at spawn, on the server.** That makes the mid-range tint possible and keeps one shared truth for friends racing the same ghost.
- **The title is "Be the Pinball: Ghost Rex".** It leads with the hook, keeps the searchable words "pinball" and "ghost rex", and reads in 2 seconds.
- **Both daily hooks are kept, as tiny versions.** The streak is a day counter plus a reward table. The challenges are 12 counters on events the game already fires. Together they're the cheapest retention on Roblox.

## 2026-12-07: Concept try 3 (responding to the 7.5/10 try-2 rating)
- **Friend Boost and Catch Assists: adopted.** Friend Boost is +10% Fossils per Roblox friend in the server, up to +30%, checked with `IsFriendsWith`. Assists give Index credit, Mastery count, challenge credit and Fossils, but not points. Shared credit turns racing a friend for a rare ghost into a reason to roll together, and the score race stays fair.
- **Cycle Medals: adopted, and the Podium and crown need 2 or more players.** A crown nobody can steal and a podium you always win are hollow. Medals give solo players the same 5-minute goal.
- **Players are only crown-eligible from game 2.** Game 1 stays focused on the five core ideas. Their game-1 cycle points still count toward medals.
- **The Rex Echo jackpot counts to game score only, not cycle points.** A scripted tutorial bonk must not push a newcomer past veterans on the Podium.
- **Staged onboarding is fixed as specified in the pitch (game 1, then hubs 1-3).** One new idea per moment protects the hook. This beats introducing systems early.
- **The mobile HUD has 5 always-on items:** score with multiplier, balls, the cycle bar, FLIP and the stick. Everything else is contextual. The phone screen has to show the table first.
- **Mastery stars at 1/10/50 per entry: adopted, and prestige items go in the shop, which grows to 15 items.** I chose the shop over mastery-locked skins because it keeps Fossils meaningful after the 3-hour mark (one currency, one sink), while stars pay the Fossils and boost companions. Mastery-locked skins would leave Fossils with nothing to buy.
- **The Next Goal line is always shown on the results hub.** The game picks the nearest of: shop item, Mastery star, Index entry, medal tier. Shadow Trike stars make it effectively endless, and "Beat your best" is the fallback.
- **The companion reaction triggers on a species OR tier match and pays +1 Fossil.** Matching both would almost never fire, so it wouldn't be felt. It's a reaction, not an ability, which stays inside the scope guard.
- **Crown readability: adopted.** A gold Beam pillar on the crowned orb, and a HUD arrow while you're GIANT. GIANT lasts only 10 s, so a steal has to be findable to be learnable.
- **Store art: adopted as specified in the pitch.** The icon is the face in the orb plus the Rex jaws. The thumbnails show the hook, a Mythic reveal, and the Podium and crown steal.

## 2026-12-07: Producer decisions during M1 (owner waived gates)
- Game-1 Echo bonk: server fallback ends game 1 normally (no jackpot) if the bonk is 20 s overdue or the game passes 360 s (QA-05).
- Flipper.PerfectWindow re-tuned from 0.06 after QA showed the perfect rate too high; final value set from a human-like bot (QA-03).
- Kickback softlock defence: game-1 kickback capped per ball and a server no-score backstop, on top of the right-kickback aim fix (QA-08).
- Game 1 sets no best score and is skipped in recentGames (QA-11). Unlimited kickbacks end at the Echo bonk; EchoFallbackGameCap 240 s; game 1 target ≤ 5 min (advisor gate).
- Rex lunges outside Rampage stay out of the flipper zone (GDD 10.7). Calm gulp target ≤ 1 per 40 s.
- T1 gulp rate: ladder steps 1–3 kept (MinWaypointY 120, GulpArmDelay, GulpImmunity 10) reached 1 per 25 s; Producer chose step 5: Calm-only LungeTimeCalm 1.0 + GulpArmDelay 1.0 (Rising/Rampage keep the 2.5 s lunge).
- T1 accepted at Calm 1 per 39 s / Rising 1 per 30 s (within noise of target; real players can steer away). LungeTimeCalm 1.0, GulpArmDelay 1.0.
- Outlane gates (T2): TipX 87 / TopY 130 (outlanes 61%, Competent meanLife ~85 s accepted; bot None target ≤ 12.5 s for noise). No setting met both GDD targets.
- Spine Ramp: right flipper couldn't make it, left only on an 8 ms window. Applying WP-Table's layout: channel 22 wide, mouth (−62,140), top (−76,206); target ≥ 6 steps (25 ms) on the left.
- Spine Ramp: tilted channel reverted (closed the left orbit, stuck balls, ramp became near-automatic 182/200). Kept the original channel as a hard skill shot (left 8 ms window from a cradle; Competent bot 5.5% of balls). Revisit only if reviewers flag it.
- QA-13: game 1 ends on the first drain after the Echo bonk/fallback (no fresh 3 balls), to keep game 1 ≤ 5 min.

## 2026-12-07: Phase 6 round 1 rulings (creative-director)
- **Ramp T4 is applied now, not after launch telemetry (Fix F03).** An 8 ms window is below one frame at 60 fps, so the pitch's Spine Ramp is luck nobody can learn. T4 leaves the left orbit alone; accept only at rampWindow L ≥ 6 steps and a Competent ramp rate of 8-25% with no stuck balls, otherwise revert to the v47 geometry after one retune.
- **Ambient ghosts at rest (F02) and the Skull Gate rework (F04) both go in this round.** They're cheap Parts work for two owners in parallel, and both are in the hero shot that sells the game. The ambient-ghost item is reclassified from BLOCKER to MAJOR (the ghosts exist; nothing in the pitch is missing), but it is still mandatory before ship.
- **RAMP_3 becomes RAMP_1 (Hard), and FRIEND_GAME becomes "Play a game with others" (2+ non-AFK players).** Dailies must be finishable by a solo player in one session; the social push stays.
- Spine Ramp fixed (escalated, high effort): the right wall/post start at y 155 (side-open mouth), MakeY 180. Left window 8 steps (33 ms), Competent ramps ~21%. The advisor's energy diagnosis was wrong; the shots were blocked by RampPostR (aim).
- Outlane share is about 0.64 across 3 seeds (the 61% was a lucky seed). Accepted, slightly above the 40–60% band; revisit with live data.
- RAMP_1 stays Hard for launch (~0.7 ramps/game for the bot; humans who aim will do more). Re-tier with live data.

## 2026-12-08: Producer rulings on the round-2 rating (7.0)
- Gap 1 (bare world at rest): yes. Lit chevrons on the ramp and orbits, a bone-coloured Skull Gate, bigger ledge ghosts with soft light, and an attract-mode footprint trail on the client.
- Gap 2 (outlanes 58–69%): re-open. Target outlane share 0.40–0.55 with Competent meanLife ≤ 110 s and None ≤ 12.5 s.
- Gap 3 (first results screen too late): game 1 should reach its last ball by 150 s (EchoFallbackGameCap 240 → 150), with no ball save on the last ball. Target median ≤ 200 s.
- Gap 4: add a Glowing variant (1 in 40 catches), which doubles the Index with no new models. The game-designer specs it.
- Gap 5: Hunter Level as a badge only (nameplate, leaderboard). **No score bonus**: the leaderboards stay skill-based, per the try-2 ruling.
- The rarity word leads in the reveal title.
- A real multi-client session isn't possible with headless tests. It's listed as a known issue.
