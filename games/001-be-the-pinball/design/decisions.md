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

## 2026-12-08: Owner playtest redesign (creative-director; the owner's feedback overrides every earlier ruling it conflicts with)
Diagnosis accepted: most of what the owner missed exists, but game 1 hid it (every drain saved, the Rex hidden, shop/Index/cycle locked). The fix is structure, not new systems. Reuse Cycle, Podium, Rim, Shop, Index, Potions, Rex and Juice.

**1. Rounds: the Haunt Cycle IS the round.**
- One shared server round: 20 s intermission in the lobby → 300 s round → 12 s results → back to the lobby. `Cycle.Length` 308 → 332. The phases stay inside the round: Calm 0–120, Surge 120–140, Rising 140–265, Rampage warning 265, Rampage 270–300.
- The round ends at 300 s, or early when every player in it is out (results right away).
- A big top-centre countdown (M:SS, 2× the score's text size). It pulses red and ticks in the last 10 s, and shows the phase name under it. It replaces the cycle bar.
- Everyone in the lobby at round start is dropped into the launch lane with 3 balls. Players idle for over 60 s stay in the lobby. A player who joins mid-round, or presses PLAY in the lobby, enters at once if ≥ 90 s remain; otherwise they wait for the next round.
- Round score = the existing cycle points. Medals stay (the solo goal). Best score = best round score.
- **Game-1 onboarding is reduced to prompts.** Cut: save-every-drain, unlimited and game-1 kickbacks, the private Rex Echo and the 25,000 Echo jackpot, hiding the server Rex from new players, the game-1 "no best" rule, the 240 s fallback, and the hub stages 1–3 (the lobby shows everything from the start).
- Kept, first round ever only: the contextual one-time prompts (launch/skill shot, FLIP, "Footprints = a ghost, roll into it", "GIANT! Bonk the Rex"), a 15 s save on the first ball only (normal 8 s after that), the wider skill-shot window, and the first catch is guaranteed Rare+ (the existing bad-luck counter, seeded).

**2. Lives.**
- `Balls` is a server-owned leaderstat plus a player attribute, set to 3 at round entry. The server decrements it on every validated drain or Rex loss, unless the server-timed ball save is active. The HUD shows 3 orb icons and the one lost pops and greys out.
- 0 = OUT until the round ends. The banner reads "OUT! Final: N". The camera stays on the table (spectating) with the live board, plus a LOBBY button to go shop. The Egg Nest extra ball still adds +1 (cap 4).
- Lives are per round, so they are not saved in the DataStore. The owner's leaderstat suggestion is adopted; the DataStore part isn't needed.
- **Required real-server test:** drain 3 times → Balls 3 → 2 → 1 → 0 and the player is Out. A drain inside the ball save leaves Balls unchanged. A second player keeps 3. Also verify on a published server that a normal game's count visibly drops (the owner's bug report).

**3. Lobby: the Rim terrace** (`Rim.TERRACE_Y` 104, behind the top rail). It already holds the boards, the Podium spots and the jackpot board, and it overlooks the table, so lobby players watch the live round for free.
- Add:
  - a SpawnLocation (avatars walk normally here);
  - a SHOP kiosk and a SQUAD kiosk (ProximityPrompts that open the existing Shop and Index panels);
  - a big countdown sign "NEXT ROUND 0:20" / "ROUND LIVE 3:12";
  - a PLAY pad for a late join.
- The HUD also shows SHOP and SQUAD buttons in the lobby and on the results screen (mobile).
- Flow: lobby → (round start) orb in the launch lane → (round end or OUT + LOBBY) results card → avatar back on the terrace.

**4. Shop.**
- The 15 orbs and trails stay. Fossils are paid every round (existing Economy, a minimum of 20 a round) and saved.
- Add 3 abilities: bought once, **1 equipped per round**, fair and never score multipliers.
  - **Ghost Sense** (1,500): your footprint tint range 60 → 85 studs.
  - **Long Save** (2,500): your ball save 8 → 12 s.
  - **Iron Shell** (2,000): knockback you take from rivals −30%.
- Round winners get +50 / +30 / +15 Fossils for 1st / 2nd / 3rd, with 2+ players only.

**5. PvP.**
- **Collisions:** each client's sim treats rival orbs (replicated positions) as moving circles. An elastic push on its own ball, restitution 0.9, mass ∝ radius² (so a GIANT hits 3.2× harder), minimum separation speed 40.
- **Server validation:** the client reports `Bump{other, t}`. The server checks the tracked distance ≤ rA + rB + PosSlack, with a rate of ≤ 4/s per pair.
- **KNOCKOUT:** if a ball is lost (a drain or a Rex loss) within 3 s of its last rival bump, the bumper gets **+5,000 KNOCKOUT** in round points, not multiplied. There's 1 credit per lost ball, none inside the victim's first 3 s after launch, and none if the ball save catches it. Both players get a banner ("KNOCKOUT! you bonked Name" / "Name knocked you out!"), a bonk sound and a shake.
- **Live round board:** a HUD mini-board (top 3 + you, round points, the crown icon on #1). It is the 6th always-on HUD item; the owner's competition point beats the 5-item budget.
- **The winner is celebrated:** the existing Podium plus a "WINNER: Name" banner for everyone, confetti and the crown pillar on the winner's avatar on the terrace. Solo players get "ROUND COMPLETE" with their medal and best instead. The crown steal stays as is.

**6. Harder table** (WP-Table + WP-Server; tune with the bot).
- Flippers 2 studs shorter, pivots unchanged, so the rest tips go from about ±8 to about ±10 and the centre gap from 16 to 20.
- Remove both one-way outlane gates (T2 reverted). This overrides the 0.40–0.55 outlane target.
- Add a 4th bumper, **BumperC: a small fossil skull at (0, 165), r 8**. It sits below the triangle and sends balls back down the middle. WP-Table checks clearance from the flipper up-arcs and the ghost waypoints.
- Targets: Competent meanLife **40–55 s** (from 73), None ≤ 10 s, and the ramp still 8–25% of Competent balls.
- **The Rex is always visible and present.**
  - No hiding, no reveal and no Rex footprints. The rumble stays as close-range audio.
  - It stalks the nearest non-GIANT ball within 70 studs. Wander speed: Calm 12 → 18, Rising 16 → 22.
  - LungeTimeCalm 1.0 → 2.0 (so Calm lunges can bite), CalmMinY 88 → 70, MinWaypointY 120 → 90.
  - **A gulp costs the ball** (spat into the Tar Pit), unless the ball save is on or a GIANT bonks the Rex within the 1.5 s hold (the existing RexRescue).
  - Gulp immunity stays 10 s after launch. Target: about 1 in 3 lost balls is the Rex.
- **Where the twist moves:** the ghost dinos stay invisible until close, but their prints are now a map of value. Hunting means choosing which prints to chase across a table where a visible Rex hunts you. The decision every few seconds is "go for the gold prints past the Rex, or play safe".

**7. Ghost readability.**
- Prints for Rare and up show their tier colour at any range. Common and Uncommon prints stay plain until within TintRange (60), then show their tint. That keeps a little mystery.
- Legendary, Golden and Mythic ghosts get a tier-coloured light beacon (a Beam pillar) while unrevealed. A HUD callout on spawn goes to everyone: "LEGENDARY nearby!" / "GOLDEN ghost!" / "MYTHIC ghost!".
- RevealRange 25 → 32. FadeAfterReveal 8 → 16 s. Ghost count unchanged.

**8. Potions.** Potion.RespawnTime 12 → 40 s, at most 2 potions on the table at once. GROW orb scale 3× → **1.8×** (8 → 14.4 studs); MegaGrow (egg) 2.2×. Bonk and catch rules scale from the radius as before.

**9. Neon signs** (environment-artist; SurfaceGui text on Neon blocks).
- **R-O-A-R:** a sign of 4 letter panels over the top lanes. A letter lights when its lane is lit, unlit letters blink slowly, and the whole sign flashes when all 4 are lit.
- **REX JACKPOT:** a sign on the Skull Gate with the live value. It pulses gold while any player is GIANT.
- **Ramp:** an arrow "RAMP 2,500" over the mouth that flashes when a ramp combo is lit.

**10. Every hit scores.**
- Post 25 (all `Post` circles: sling posts, separators, ramp posts), Sling 50, Bumper 100 (BumperC included), NestSkull 250. All are multiplied by R-O-A-R. Walls, gates and flippers don't score.
- Each hit gets a ding (pitch by kind) and a Juice.Float number.
- Server: per-element cooldown on the claim's t with slack (the QA-16 pattern), and a combined cap of 15/s.

**11. Cut or defer to keep it shippable.**
- Cut: the Glowing variant, the Hunter Level, the Rex Echo, the staged hubs, the warm/plain gamble, EchoFallbackGameCap 150, and the 0.40–0.55 outlane target.
- Kept as built, with no new work: dailies, streak, Lantern, Nest, medals, crown, companions, Mastery.
- Round-2 Gap-1 visual items already built stay. Unbuilt ones are deferred; the Neon signs take their place.

**Rejected, with reasons:**
- **A separate lobby place or teleport.** The terrace overlooks the table, so the lobby doubles as spectating, and it saves a whole place and its data hand-off.
- **Score-boosting abilities.** The leaderboards stay skill-based, per the try-2 ruling.
- **Saving lives in the DataStore.** Lives are per round; a leaderstat covers the owner's intent.
- **Ending the round when the leader goes out.** The round runs until the timer ends or everyone is out, so late comebacks stay possible.
- Producer confirms the game-designer's gap fills in gdd.md 26 (Lure-based Rare+ first catch, GulpArmDelay 0, Rex Stalk/Lunge keys, PodiumFossils 50/30/15, Crown.MinGamesPlayed 0, AssistRange 32, NestSkull 250, the ramp rejects GIANT).
- Harder table (owner-first ruling, Producer): the owner explicitly asked for a wider flipper gap and an easier table to die on, so the 55–70 s table-only band was too generous. Final: **Flipper.Length 25** (gap 16→18) **with outlane gates 130/87** (table-only Competent ~45 s, outlanes ~0.44, ramp ~14.5%; v53 was ~73 s). With Rex gulps on top, real ball life lands around 30–35 s. Bot-None target relaxed to ≤ 13 s (≤ 10 was unreachable in every configuration). Approved: widen the left orbit to ~15.5 (RampWallL/RampPostL to x ≈ −72.5) so a GIANT doesn't wedge; re-check the ramp window (≥ 6) at Length 25.
- GIANT at r 7.2 can drain between the flippers only while they're held up (13/15 centre drops; 0/15 with flippers down); MegaGrow r 8.8 never drains. Accepted: the harder table the owner asked for, and holding the flippers up is the player's choice. No GIANT-only rule. Launch grace: rivals are ignored for 2 s after your own launch and while a rival is in the launch lane.
