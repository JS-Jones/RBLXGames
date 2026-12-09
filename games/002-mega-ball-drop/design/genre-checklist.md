# Genre checklist: simulator / incremental (Mega Ball Drop)
Copied from `studio/genres/simulator.md`. Section numbers refer to `design/gdd.md`.

## Core conventions
- [x] First upgrade within the first minute: trip 1 pays 90 (scripted gold ball), Ball Value 2 costs 75 (§5.6, §14).
- [x] Always one next goal: kit NextGoal with game sources (cheapest upgrade → next deck → Supersize %) (§9); tutorial arrows (§14).
- [x] Short loop: 15-25 s trip, payout at the total slam (§3, §2).
- [x] Trainable stats that change play: Strength = balls carried, Speed = WalkSpeed and deck unlocks (§6).
- [x] Prestige clarity: Supersize cost 2.5M × 4^S, confirm dialog lists resets/keeps, +50% Tickets and XP, bigger ball + tier colour + "S3" badge (§7).
- [x] Tier unlocks: Mid and Top decks at Speed 5 / 12, shown as labelled neon bars (§4).
- [x] Cosmetics: ball skins, ball trails, Supersize size/colour (§7, §9).

## Feedback and readability
- [x] Big numbers formatted by kit `UI.Format` (§1).
- [x] HUD: Tickets, Strength and Speed levels + XP bars, Hype Meter, event countdowns (§6, §8.4, §9).
- [x] Every reward has sound + number: peg plink chain + "+N", bin chords, slam "ka-chunk", jackpot fanfare, level-up chimes (§10, §6).
- [x] Upgrade panel shows now → next, cost, pulsing BUY (§5.6).
- [x] Readable luck: drop line, gold guide line under the ring, "LINED UP!" cue, visible bin values, cup visible from spawn (§5.3, §8.2).

## Difficulty and fail states
- [x] Pacing targets for QA (§2) from the EV sim (§12).
- [x] Exponential costs (×2.0-3.0 per level) vs additive/multiplicative growth + Strength + decks + Supersize (§5.6, §12).
- [x] Jackpot rare per trip: 1 gold ball per drop (§8.1).
- N/A Fail states: the owner ruled out hazards, PvP and lives (owner-notes); tension comes from the timing choice.

## Multiplayer in this genre
- [x] Saving: kit Store on leave + every 60 s; landed balls credited if you leave mid-drop (§11, §13).
- [x] AFK-safe: auto-pour after 20 s on the rail; no player collisions so nobody blocks the stairs (§5.3, §4).
- [x] Others visible: everyone's balls on the shared board with quiet plinks, jackpot banner + fountain, Supersize toasts, Biggest Drops board (§10, §7).
- [x] Shared events: Hype Meter → FEVER, Golden Hour every 5 min (§8.4, §9).
- [x] Mobile: big DROP button, TRAIN and UPGRADES buttons, auto pick-up, auto slide (§5).
