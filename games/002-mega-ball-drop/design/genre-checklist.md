# Genre checklist: simulator / incremental (Mega Ball Drop, rev 4)
Copied from `studio/genres/simulator.md`. Section numbers refer to `design/gdd.md`.

## Core conventions
- [x] First upgrade within the first minute: trip 1 pays 60, Ball Value 2 costs 50 (§5.9, §15).
- [x] Always one next goal: the HUD next-goal line (upgrade → floor → ability → Supersize → Best) (§10).
- [x] Short loop: 10-28 s trips, payout at the slam, teleport back (§3, §5.7).
- [x] Trainable stats that change play: Strength = balls (unlimited), Speed = walk + floors, Jump = floor skips (§6).
- [x] Prestige clarity: Supersize cost, resets/keeps list, "×2.5 TICKETS FOREVER", bigger ball, badge (§10).
- [x] Tier unlocks: 10 floors with names, rings, multipliers, first-visit rewards and celebrations (§4).
- [x] Cosmetics: 7 skins, 5 trails, Supersize size/colour (§10).
- [x] AFK training: Treadmill, Weight Bench, Jumping Jacks (§6).
- [x] Abilities to save for: 5, from 5K to 50M (§9).

## Feedback and readability
- [x] Big numbers formatted to Qi; the tally changes colour per suffix (§1, §10).
- [x] HUD: Tickets, 3 stat bars, next goal, Hype, FEVER/Golden Hour countdowns, ability cooldown (§6, §10).
- [x] Every reward has sound + number: plinks, ring chimes, bin chords, slam, jackpot, level and unlock fanfares (§11).
- [x] Upgrade panel: now → next, cost, BUY / BUY MAX; bins show their live value (§5.8, §5.9).
- [x] Readable luck: rings glow and move visibly, the drop line lights up over a ring, jackpot odds rise per ring (§7, §8).

## Difficulty and fail states
- [x] Pacing targets for QA (§2) from the EV sim (§13).
- [x] Exponential costs vs growing balls, floors, rings and Supersize (§5.9, §13).
- [x] Jackpot rare per drop: one roll, ≤ 10% (§8).
- N/A Fail states: the owner ruled out hazards, PvP and lives; tension is ring timing and the jackpot chase.

## Multiplayer in this genre
- [x] Saving on leave + every 60 s; landed balls credited on leave (§12, §14).
- [x] AFK-safe: stations, auto-pour on the rail, no player collision (§6, §12).
- [x] Others visible: all balls and ring bursts, jackpot fountain, floor/Supersize toasts, Biggest Drops wall (§11, §10).
- [x] Shared events: FEVER, Golden Hour, and the co-op abilities Ring Slow and Hype Spark (§7, §9, §10).
- [x] Mobile: DROP, SUPER JUMP, ability, UPGRADES and SHOP buttons; auto pick-up; prompts for stations (§5, §6).
