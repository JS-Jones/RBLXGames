# Round 1 design review: mechanics conformance (build v47)

**Reviewer:** game-designer. **Read:** `Config/*`, `TableRules`, `Rex`, `Ghosts` (stream and reveal), `Onboarding`,
`reviews/round-3-qa.md` and the 4B decisions.

**Verdict:** the build plays like the GDD.
- The core rules match the spec and the numbers are as decided: Perfect window 0.02 (0.12 in game 1), the outlane gate at
  87/130, and the Rex at CalmMinY 88, MinWaypointY 120, GulpArmDelay 1.0, LungeTimeCalm 1.0 and GulpImmunity 10.
- Game 1 works as designed: no best score, no `recentGames` entry, it ends after the Echo, and the kickback cap and
  no-score unlight are in.
- **The twist is mechanical:**
  - Ghost tiers and species go out on the wire only after a reveal or inside a LANTERN.
  - The server decides reveals, gulps and bonks from ball tracks.
  - The server Rex isn't flagged outside rumble range plus 25, and doesn't exist for game-1 balls.
  - In this build no input or HUD element shows a hidden ghost.
- Solo and multiplayer both work. The one exception is the daily challenge in item 2.

I've synced the GDD to every decision (rev 3: 2.1, 5.9, 10.6, 10.7, 17.2, 18.2, 24.2 and 24.3).

## Issues

| # | Severity | Owner | What's wrong | Fix |
|---|----------|-------|--------------|-----|
| D1 | **MAJOR** | WP-Server (`MetaTuning.Challenges`, `TableRules:387`) + narrative (`Content.luau:476`) | Daily `RAMP_3` (Easy, 3 ramps) no longer fits the ramp as a hard shot. At 5.5% of balls it's about 0.2 ramps a game, so this "Easy" daily takes about 15 games and blocks the all-3 bonus. | Use `{ id = "RAMP_1", target = 1, diff = "Hard" }` (GDD 17.2 rev 3); count `RAMP_1` on `RampRun`. Text: "Ride the Spine Ramp", hint "Late flip from the left!". The pools become Easy 4, Medium 4, Hard 4. |
| D2 | MINOR | WP-Server (`Daily`) + narrative | `FRIEND_GAME` is in the Easy pool, so a solo player who rolls it can't finish the day's set. | Reroll `FRIEND_GAME` out of the set for a player with no friend in the server when the set is picked, or count any finished game with 2 or more non-AFK players ("Play a game with others"). I prefer the second (cheaper, and it still gives a social push). |
| D3 | MINOR | WP-Server (`Ghosts.samplesFor`) | The `Warm` flag goes out for every ghost at any range. The GDD only tints prints within `Ghost.TintRange` (60). The client may hide it, but an exploiter can read warm or plain anywhere, which halves the gamble. | Set `F.Warm` only when the viewer's ball is within `TintRange + Validation.PosSlack` of the ghost, or when the ghost is revealed. |
| D4 | MINOR | game-designer (telemetry check, no code) | The Fossil pacing (16.3) and "about 5 catches per game" assumed 3-minute games. Games are now 3–6 min (meanLife 85 s), so pay per game rises and there are fewer minimum payouts per hour. | No change now. After launch, compare Fossils per minute against the 16.3 table and adjust `Economy.ScorePerFossil` only if the shop clears faster than about 12 h. |
| D5 | NOTE | none | In Calm, `LungeTimeCalm` (1.0) equals `GulpArmDelay` (1.0), so a Calm lunge never bites. Gulps come only from lingering near a revealed Rex. That's acceptable (the GDD now says the Calm lunge is a warning snap), but the RexLunge VFX/audio shouldn't promise a bite in Calm. | VFX/audio: keep the Calm lunge a short snap, and save the full chomp cue for Gulp. |

## Recommended design changes (from the real build)

1. **The ramp as a hard skill shot: keep it for launch, but it isn't really "skill".**
   - An 8 ms window is shorter than one frame at 60 fps (16.7 ms), and touch latency jitter is 30–50 ms. From a cradle,
     a human makes it by luck, not timing.
   - It's fine as a rare jackpot-feeling moment, because ghosts, not ramps, are the game's core. The RAMP_1 daily
     (D1) keeps it from feeling mandatory.
   - If live `RampRun` telemetry shows fewer than 1 ramp per 3 games, apply GDD 24.3 T4: move `RampPostR` to (−54, 140)
     and add a funnel lip (−54, 140) → (−58, 156). That leaves the left orbit untouched, which is what broke the tilted
     channel. Accept it only if the bot makes the ramp on 8–25% of balls.
2. **Longer ball life (Competent about 85 s): accept.**
   - Here a ball's time is hunting time (ghosts, potions, Rex), not just survival, so longer balls mean more reveals per
     minute of input. It also stops phone players from losing a ball every 40 s on outlanes they can't read.
   - The costs:
     - drains carry less tension;
     - a 3-ball game (4–5 min) now spans most of a Haunt Cycle, so "one more game" comes around more slowly;
     - pacing (D4).
   - These are acceptable while the cycle carries the escalation. If players' median game goes past 6 min, move
     `OutlaneGate.TipX` back toward 85 before touching anything else.
3. **Game 1 at a median of about 285 s:** good. The structural rule (first lost ball after the Echo ends it) is the
   right fix; don't put a wall-clock cap on a player who keeps a ball alive.
