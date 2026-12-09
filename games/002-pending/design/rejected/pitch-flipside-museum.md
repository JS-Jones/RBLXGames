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

## The pick: Flipside Museum (revised after idea rating 6.5)
- **Hook:** "The museum's silly paper exhibits escape at night, and every 30 seconds the whole room flips upside down and they RAIN down on you!"
- **Core loop (30 s):** Spot a rarity glow, platform to it, and net it (tap CATCH within 6 studs). Each catch stacks visibly on your back ("+30 in stack"). Stack value turns into score only when you bank it at the **Return Desk**, which sits on the room's pivot so it's central on both sides. The desk has a 6-stud bonk-free ring, so nobody can camp it. Then the ring says FLIP IN 5 and the real choice arrives: **bank now, or ride the flip?**
- **The flip is the jackpot (every 30 s, at 0:30, 1:00 ... 3:30, so 7 per round):**
  - **Telegraph:** a 5 s ring countdown, the room creaks, and ghost outlines of the ceiling layout appear.
  - **The tumble (1.5 s):** the room rotates 180°. Every loose exhibit, plus the top catch of every unbanked stack, flies up and **rains down** across the hall. A catch made mid-fall is a **FLIP CATCH** worth ×2. The 5 s countdown is a scramble to get under the best target.
  - **Ride or bank:** a stack carried through a flip is **RIDDEN**, and its whole bank value doubles (×2, it doesn't stack further). The price: its top catch is thrown loose for anyone to grab.
  - **One shared camera moment:** the camera pulls out to the whole hall for the tumble, then snaps back to you with a bright ring under your character. The hall is about 2 phone screens wide (about 120 x 40 studs), so you never lose yourself.
- **Exhibits with personality (20; 12 common, 5 rare, 2 epic, 1 legendary):** each has a name, an idle gag and a catch squeak. Examples:
  - **Pharaoh Purrkins** (common), a mummy cat that naps standing up
  - **Sir Stegosnore** (rare), a knight-armoured stegosaurus that sleepwalks and hops away
  - **Mona Lizard** (epic), who flies out of her frame
  - **The Golden T-Rex** (legendary). Catching it triggers a server-wide shout on every screen: "MIA CAUGHT THE GOLDEN T-REX!"
- **Values (counted when banked):** common 10, rare 30, epic 100, legendary 500. A FLIP CATCH counts ×2, and a RIDDEN stack ×2 on top. Bonk and stomp pay +25 at once. Every action gets a popup and a paper-rip sound.
- **Steals are loud (PvP):** CATCH on a rival is a **bonk**. If their top catch is rare or better, it jumps straight into YOUR stack: "MIA STOLE SIR STEGOSNORE!", with a callout for both players. A common pops loose and flees instead. Landing on a rival's head after a flip is a **STOMP** that does the same. Bonk cooldown 3 s; you get a 2 s shield after being bonked. The leader wears a crown, and their stack glows gold from across the hall.
- **Danger and lives (3 paper hearts, server-authoritative, shown on the HUD and over your head):**
  - **The guard's searchlight** sweeps in a visible cone. Getting caught costs 1 heart and throws your top catch loose.
  - **Shredder strips** on both faces glow red, and the ghost outlines show them before you land. Landing on one costs 1 heart.
  - **At 0 hearts:** "CONFISCATED". Your whole stack scatters, and you're back at the entrance within 3 s with 3 hearts. Never benched.
- **Random event every minute (at the flips at 1:00, 2:00 and 3:00):** a card is drawn from only 3:
  - **LEGEND LOOSE:** the Golden T-Rex rains down in that flip, with a gold beam. It's the only way it appears.
  - **LIGHTS OUT:** only the rarity glows and the searchlight show until the next flip.
  - **STAMPEDE:** 8 commons rain down in that flip.
- **Rare power-ups (at 0:45, 1:45 and 2:45; 3 per round, at most 1 on the map):**
  - **Glue Boots:** you stay on your side through one flip, your stack counts as RIDDEN, and you lose no catch.
  - **Big Net:** double catch range for 8 s.
- **Readable hidden info:** rarity reads from across the hall. Common is a white paper card, rare has a cyan Neon rim, epic a magenta rim with sparkles, legendary is gold with a beam. Rarer exhibits flee faster, so a catch is aimed.
- **Paper cut-out (parts only):** each object is a 0.2-stud card on a larger black outline card, with an offset dark shadow card. Parallax backdrop planes (night sky, arched windows, case silhouettes), Cardboard/SmoothPlastic materials, warm spotlight cones and a navy Atmosphere. Thumbnail: navy against hot yellow, cyan and magenta.
- **Elements dropped:** **Spectators bet fake coins.** Nobody is benched, so there are no spectators. It would also add a second UI and economy (game 001's bloat) and gambling optics for kids. The crown keeps the "who's winning" spectacle.
- **First 60 seconds:**
  - 0:00 You spawn in the hall. Pharaoh Purrkins naps past and "CATCH!" pulses. Net it: "+10 in stack", squeak.
  - 0:10 Chase Sir Stegosnore over the cases and catch him: stack value 40.
  - 0:25 FLIP IN 5. You choose to ride. The room tumbles, exhibits rain, and you FLIP CATCH a common (+20). Stegosnore flies loose, and you grab him back.
  - 0:40 "MIA STOLE SIR STEGOSNORE!" You bonk her back (+25, he jumps back into your stack), then dodge the searchlight.
  - 0:50 You bank a RIDDEN stack: (10 + 20 + 30) ×2 = **+120**.
  - 1:00 Flip and event card: **LEGEND LOOSE**. A gold T-rex falls, and everyone dives.
- **Kit usage:**
  - **Rounds:** 4 min with a visible countdown, a 10 s lobby, and results with a winner (most points) and the Podium. Late joiners spawn straight in.
  - **Lives:** 3 hearts that refill instead of OUT.
  - **Currency:** Ticket Stubs, paid every round.
  - **Shop:** net skins, paper trails.
  - **Collection:** the museum catalogue, 20 exhibits, found/total. Equip 1 as a paper companion: your show-off.
  - **Leaderboards:** best score, exhibits found, and NextGoal ("2 rares left: Mona Lizard...").
  - No new long-term systems.
- **Why it's popular:** the room flips and the exhibits rain down every 30 s, so everyone gets the same clip moment at once. Named exhibits and "who stole my Stegosnore" give kids something to tell their friends.
- **Why it's addictive:** every flip is a ride-or-bank gamble with a jackpot rain. The catalogue shows its gaps, and the Golden T-Rex shout makes everyone want to be next.
- **Roblox description:** At midnight the museum's silly paper exhibits come alive, and every 30 seconds the WHOLE ROOM FLIPS UPSIDE DOWN! Everything rains down: catch exhibits mid-fall for DOUBLE points. Net Pharaoh Purrkins, Sir Stegosnore, Mona Lizard and the legendary Golden T-Rex. Rarer ones glow brighter and run faster. Bank your stack at the Return Desk, or ride the flip to double it, if you dare! Bonk rivals to steal their best catch. Dodge the guard's searchlight and the shredders. Random events every minute: LEGEND LOOSE, LIGHTS OUT, STAMPEDE. Win the round, earn Ticket Stubs for nets and trails, and complete the museum catalogue. Play solo or with friends!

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
- **Try 2 review:** approved for re-rating. The numbers check out: 7 flips in 4 min, events at 1:00/2:00/3:00, and power-ups at 0:45/1:45/2:45. The most one catch can be multiplied is ×4 (FLIP CATCH ×2 and RIDDEN ×2), which is fine. Phase 2 balance check: the score gap between banking and riding a flip must keep both choices viable.
