# Owner feedback: 001 Be the Pinball (playtest of the draft, 2026-12-08)

Status: open. The Producer handles this before shipping 001 (Phase 10 → design loop → production → test → ship).

## Autonomy
- "Once you are done with this game, you can begin working on the next. No need for my approval on anything on the
  2nd one also. You have full reign and you should make best decisions at all times."
  → **Gates A and B are waived for game 002.** Start game 002 right after 001's report, with no approval stops.

## The owner's points (verbatim, then what they mean for the build)

1. "the player ball count never changes if you die. It either starts at 1/3 or 3/3, and just resets to that number
   even if you die. Maybe create a leaderstat or datastore value that keeps track of the lives left."
   → **BLOCKER bug.** Balls left must be server-authoritative state (a player attribute or leaderstat `Balls`). It
   decrements on every drain, the HUD reads it, and it reaches 0 → that player's round is over. Add a real-server
   test that drains 3 times and checks 3 → 2 → 1 → 0 and GameOver.

2. "lets consider multiplier [multiplayer] mechanics quickly. if all players are in the same board, i think it would
   be fun if they collided with each other. each controls the pegs [flippers] on their own client though. There
   needs to still be a competition aspect, so focus in on that"
   → **Ball-to-ball collisions** on the shared table: each client simulates its own ball and flippers, and
   collides against the other players' replicated balls (an elastic push, server-validated). Make it
   **competitive**:
   - knocking a rival's ball into the drain earns a "KNOCKOUT" bonus
   - a live round leaderboard
   - the round winner is celebrated

3. "it is very hard to die right now, so maybe lets open the gap between the pegs a tiny bit more, maybe have more
   gaps where they can fall out. and lets maybe have another peg somewhere else in the board. Maybe make the rex more
   prominent and more likely to get you. I dont think the Rex should be invisible, and it should be present at all
   times."
   → **Harder table:**
   - a slightly wider gap between the flippers
   - more drain gaps (outlanes)
   - one more bumper somewhere new
   - **the Ghost Rex is always visible and always present**, and roams more aggressively toward balls (more gulps)
   - target a noticeably shorter average ball life (tune it with the sim/bot tests)

4. "there still needs to be a round mechanism function, so start a 5 min countdown with a nice UI to show it. see how
   many points people can get in those 5 minutes or before they loose all 3 balls."
   → **Rounds:**
   - a 5-minute round with a big, good-looking countdown UI
   - score as many points as possible until time runs out or you lose all 3 balls
   - then results and a winner podium, then back to the lobby or the next round
   - the Haunt Cycle phases (Surge, Rampage) can live inside the round timeline

5. "we should have a lobby where players can buy skins, maybe abilities, trials [trails], etc. Make sure that players
   earn a currency (whether its fossils or points which they can use to buy stuff)"
   → **A lobby area** (players spawn there between rounds) with the shop: skins, trails, and a few **abilities**
   (small, fair round power-ups). Fossils are earned every round and saved in the DataStore.

6. "The powers feel like they appear too often, decrease the spawn rate of those and make the Giant ability less big."
   → Potions spawn noticeably less often; GROW is smaller than 3x (about 1.8x as a start).

7. "if we can have a neon sign over the ROAR or the jackpot lanes so people try to aim for it"
   → Neon signs over the R-O-A-R lanes and the jackpot targets, lit when they're worth aiming for.

8. "Right now it feels like im just randomly shooting and hoping I hit something, it would be better if the dinos were
   slightly more prominent, or their visibility lasted longer. For example I should know that there are legendary
   dinos or rare dinos more easily."
   → **Ghosts read better:**
   - they're more visible, and stay revealed longer
   - rarity can be read from a distance (rarity-coloured footprints or a beacon for Rare and above)
   - a HUD callout such as "LEGENDARY nearby!"

   Keep a bit of mystery, but aiming must feel intentional, not random.

9. "I like the idea of equipping the dinos you collect. lets make sure we have a UI for this stuff as well."
   → A proper Index and Equip UI: view your collection and equip up to 3 companions (in the lobby, and reachable from the results screen).

10. "whenever the pinball hits any of the studs in the center or bounce points it should also increase the score like
    how a normal pinball machine does."
    → **Every** bumper, post, stud, slingshot and bounce point scores, with a sound and a floating number.

## Lessons for every future game ([USER], copied into studio/learnings/all.md)
See the bottom of `studio/learnings/all.md`.
