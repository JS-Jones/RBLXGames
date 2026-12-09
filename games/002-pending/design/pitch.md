# Pitch: Flipside Museum

## Source
- **Roll:** Catch them all / A museum at night / Platformer / Paper cut-out (flat, layered) / Gravity flips every 30 seconds / A random event every minute / Spectators bet fake coins
- **Queued idea:** none
- **Inspiration used:** none listed. Rejected "Egg vs Pinball" (design/rejected/) is not reused. Its rater lessons are applied: no benching, constant credited PvP, loud thumbnail contrast, one-sentence hook.

## Candidates
1. **Flipside Museum** (pick). At midnight the paper exhibits come alive and run loose in a side-view museum hall. Every 30 s **the whole room turns upside down**: everything falls to the ceiling, you included. Net them, carry them, bank them, and bonk rivals to knock their catches loose.
   **Uses:** catch them all, museum, platformer, paper cut-out, gravity flip, random event (every 2nd flip draws an event card). **Drops:** spectator betting (reason below).
   **Loop:** chase a glowing exhibit, net it, dodge the guard's searchlight, get under the landing spot before the flip, bank the stack. **Risk:** the flip has to be smooth. Build it as the room rotating, not as character gravity.
2. **Night Guard.** Asymmetric. One player is the Night Guard and has to catch all the escaped exhibits. Everyone else plays an exhibit, platforming around the museum while gravity flips. Caught players watch and bet coins on which exhibit lasts longest.
   **Uses:** all seven. **Drops:** none.
   **Loop:** hide, flip, run. **Risk:** caught players sit on the bench, it's dead solo, and asymmetric balance is expensive. It repeats both rater lessons we just paid for.
3. **Pop-Up Wing Race.** A paper pop-up-book obby race through museum wings. Each gravity flip rebuilds the course, and you collect a sticker for every exhibit on your route. Finished players bet on who comes next.
   **Uses:** museum, platformer, paper, flip, catch-them-all as stickers, betting. **Drops:** random events (the flip is already the variation).
   **Loop:** run, flip, grab stickers. **Risk:** obby races feel solo, PvP is thin, and finishing early benches you.

## The pick: Flipside Museum
- **Hook:** "The museum's paper animals escape at night, and every 30 seconds the whole room flips upside down!"
- **Core loop (30 s):** Spot a rarity glow, platform to it, and net it (tap CATCH within 6 studs). Common exhibits stroll, rares hop and flee, epics fly. Each catch stacks visibly on your back. Bank the stack at the **Return Desk**, which sits on the room's pivot, so it's in the middle on both sides. A bigger bank scores more: ×1 for 1, ×2 for 5 or more. Meanwhile the countdown says FLIP IN 3... Fun on its own: chase, grab, and a greedy carry-or-bank decision every few seconds.
- **The twist as a rule:** The world is a long 2.5D hall with a locked side camera. Every 30 s the room **rotates 180°** in a 1.5 s tumble, so the ceiling's platforms become the floor and every loose exhibit falls too.
  - **Telegraph:** a big ring countdown from 5. The room creaks and dust falls. Ghost outlines show where the ceiling layout will land.
  - **What it changes:** where you stand when it flips. Get under a falling legendary (**FLIP CATCH +50**), don't land in a shredder strip, and decide whether to bank now or carry your stack through the tumble. A pit becomes a ledge, and the route you knew is gone.
- **Danger and lives (3 paper hearts, server-authoritative, shown on the HUD and as hearts over your head):**
  - **The guard's searchlight** sweeps the hall in a visible cone. Getting caught costs 1 heart and drops your top catch.
  - **Shredder strips** on both faces are lit red. Landing on one costs 1 heart.
  - **At 0 hearts:** "CONFISCATED". Your whole unbanked stack scatters, and you're back at the entrance within 3 s with full hearts. You're never benched.
- **Random event every minute (on every 2nd flip):** a card pops up. Only 3 events:
  - **LEGEND LOOSE:** a gold exhibit with a beam visible across the hall.
  - **LIGHTS OUT:** only the Neon rarity glows and the searchlight stay visible.
  - **STAMPEDE:** a herd of commons crosses the hall, a catch spree.
- **Elements dropped:** **Spectators bet fake coins.** Nobody is ever benched, so there are no spectators. A betting system would be a second UI and economy (exactly the bloat game 001 suffered from), and gambling-style mechanics for kids are a moderation risk. Its spirit lives on as the visible leader crown: everyone knows who to hunt.
- **Readable hidden info:** rarity reads from across the hall. Common is a white paper cut-out, rare has a cyan Neon rim, epic a magenta rim with sparkles, legendary is gold with a beam. Rarer exhibits move faster and dodge, so a catch is aimed, never a lottery.
- **Paper cut-out with parts only:** every object is a 0.2-stud flat card with a slightly larger black card behind it (the outline) and an offset dark "shadow" card. Layered parallax backdrop planes: navy night sky, arched windows, silhouette display cases. Cardboard and SmoothPlastic materials, warm spotlight cones, and a deep navy Atmosphere. Thumbnail palette: navy against hot yellow, cyan and magenta paper.
- **First 60 seconds:**
  - 0:00 You spawn in the hall at once. A paper mummy-cat strolls past. "CATCH!" pulses. Net it: +10.
  - 0:10 A cyan rabbit hops away. Chase it over display cases and catch it: +30. Your stack is 2.
  - 0:20 FLIP IN 5... Ghost outlines appear. The room tumbles, everyone yells, and you land on what was the ceiling.
  - 0:30 A rival bonks you: "MIA BONKED YOU! -Cyan Rabbit". It flees, and you net it back.
  - 0:45 You dodge the searchlight and bank 3 for +80. Bigger stacks pay ×2.
  - 0:50 Flip, plus an event card: **LEGEND LOOSE**. The race is on.
- **PvP / social moment:** CATCH on a rival is a **bonk**: +25, their top exhibit pops loose and flees, with a name callout for both players. Landing on a rival's head after a flip is a **STOMP** that does the same. The leader wears a crown and the tallest stack. Body bumps push people into the searchlight.
- **Every action scores:** catch +10/30/100/500 by rarity, flip catch +50, bonk/stomp +25, bank multiplier. Each one gets a number popup and a paper-rip sound.
- **Rare power-ups (about 1 every 45 s, at most 1 on the map):**
  - **Glue Boots:** you stay stuck to your side through one flip while everyone else falls.
  - **Big Net:** 8 s of double catch range.
- **Kit usage:**
  - **Rounds:** 4 min (8 flips) with a visible countdown, a 10 s lobby, and results with a winner (most banked points) and the Podium. Late joiners spawn straight in.
  - **Lives:** 3 hearts that refill instead of OUT (above).
  - **Currency:** Ticket Stubs, paid every round.
  - **Shop:** net skins, paper trails.
  - **Collection:** the museum catalogue, 20 exhibits (12 common, 5 rare, 2 epic, 1 legendary). Found/total, and you can equip 1 as a paper companion.
  - **Leaderboards:** best score, exhibits found, and NextGoal ("2 exhibits left in the Egypt wing").
  - **Size:** one hall, about 20 exhibit models, 3 events, 2 power-ups. No new long-term systems.
- **Why it's popular:** the thumbnail is an upside-down museum with a gold paper T-rex falling past kids with nets. It reads in one second, and "the room flips" is a clip moment every 30 s.
- **Why it's addictive:** a "gotta catch them all" catalogue with visible gaps, a carry-or-bank gamble, a flip that rerolls the map every 30 s, and a legend event every round.
- **Roblox description:** At midnight the museum's paper exhibits come alive, and every 30 seconds the WHOLE ROOM FLIPS UPSIDE DOWN! Jump, chase and net the escaped exhibits, from paper mummy-cats to the legendary Golden T-Rex. Rarer ones glow brighter and run faster. Stack your catches and bank them at the Return Desk for big multipliers, but watch out: rivals can bonk you and steal your top catch, the guard's searchlight is sweeping, and the shredders are waiting where you land. Get under a falling exhibit during the flip for a FLIP CATCH! Random events every minute: LEGEND LOOSE, LIGHTS OUT, STAMPEDE. Win the round, earn Ticket Stubs for nets and trails, and complete the museum catalogue. Play solo or with friends!

## Producer review
- **Drop challenged: "Spectators bet fake coins". The drop is upheld.** Done well, a betting layer adds a moment, but only when players are idle. Here nobody is ever benched (hearts refill), and the 10 s lobby is too short for a betting UI. It would bring back the second-economy bloat from game 001 and gambling-like optics for kids. The leader crown keeps the "who's winning" spectacle.
- **Generic?** No. A room that flips every 30 s is a clip moment that reshuffles the map, and the carry-or-bank stack with bonk steals gives constant, credited PvP. It's clearly different from game 001.
- **Checked against the [USER] lessons:**
  - round and countdown ✓
  - visible hearts ✓
  - PvP (bonk, stomp, crown) ✓
  - rarity readable from range ✓
  - every action scores ✓
  - rare power-ups ✓
  - real danger (searchlight, shredders, losing the stack) ✓
- **Watch in pre-production:**
  1. **The flip tech.** Rotating a whole room with players inside it is risky. The advisor checks the approach in Phase 3: the room rotates with players frozen or teleported, versus flipping the camera and gravity.
  2. **The platformer genre basics.** Coyote time, readable jumps, no blind drops after a flip; the ghost outlines help.
  3. **Bonk balance.** A cooldown, and a short shield after being bonked, so the leader can't be chain-farmed or chain-farm others.
  4. **Keep it to 3 events and 2 power-ups.**
- **Verdict:** approved for rating.
