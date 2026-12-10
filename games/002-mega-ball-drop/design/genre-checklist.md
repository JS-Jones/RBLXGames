# Genre checklist: simulator / incremental (Mega Ball Drop, rev 8)
Copied from `studio/genres/simulator.md`. Section numbers refer to `design/gdd.md` rev 8.

## Core conventions
- [x] First upgrade within the first minute: trip 1 pays 60, Ball Value 2 costs 50 (§5.8, §17).
- [x] Always one next goal: the HUD next-goal line and the height map's pulsing next floor (§13.3, §9).
- [x] Short loop: 9-48 s trips, payout at the slam (§2, §3).
- [x] Trainable stats that change play: Strength = balls (unlimited), Speed = visibly faster walk (§6).
- [x] Prestige clarity: Supersize cost, resets/keeps, ×(1 + 0.5S), bigger ball, badge (§13.5).
- [x] Tier unlocks: 10 named floors bought with Tickets, each with a ring, a new element, an environment beat and a celebration (§4, §8).
- [x] Cosmetics: 12 skins and 7 trails, visible to everyone on dropped balls (§11).
- [x] AFK training: Treadmills and Weight Benches (§6).
- [x] Abilities to save for: 5, from 5K to 50M (§10).

## Feedback and readability
- [x] Big numbers formatted to Qi (§1).
- [x] HUD: Tickets, 2 stat bars, height map, next goal, Hype, event chip, ability cooldown (§6, §9, §12).
- [x] Every reward has a sound and a number: plinks, element sounds, ring chimes, bin chords, slam, jackpot, level-ups, unlocks (§8).
- [x] Upgrade panel: now → next, cost, BUY / BUY MAX; bins show their live value (§5.7, §5.8).
- [x] Readable luck: opaque moving rings with lane markers, gold balls, jackpot odds rising per ring (§5.3, §7).
- [x] Tooltips stay until dismissed for abilities, events, upgrades, floors and elements (§13.2).
- [x] One GOALS board: daily quests, streak and every milestone with its reward and CLAIM (§13.1).

## Difficulty and fail states
- [x] Pacing targets for QA (§2) from the EV sim (§14).
- [x] Exponential costs vs growing balls, floors, rings and Supersize (§4, §5.8, §14).
- [x] Jackpot rare per drop: one roll, p = min(0.06, 0.005 × sum of rings), boosted cap 0.12 (§7).
- N/A Fail states: the owner ruled out hazards, PvP and lives; tension is the sweep timing and the jackpot chase.

## Multiplayer in this genre
- [x] Saving on leave + every 60 s; landed balls credited on leave (§15, §16).
- [x] AFK-safe: stations, auto-pour on the rail, no player collision (§6, §15).
- [x] Others visible: all balls with their skins and trails, height-map dots, jackpot fountain, unlock toasts (§9, §11).
- [x] Shared events: FEVER, 3 rotating server events, co-op abilities (§10, §12).
- [x] Mobile: DROP, ability, UPGRADES, GOALS and SHOP buttons; tap tooltips; auto pick-up (§5, §13).
