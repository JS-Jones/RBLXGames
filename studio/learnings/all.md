# Learnings: whole team

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- [USER] Game ideas start from the random roll (or the owner's queued idea). Odd combinations are the point; lean into them. The creative director may drop elements that would hurt the game. The Producer challenges each drop (would it have made the game more unique, addictive or original?) and can veto concepts.
- [USER] The goal is 10/10 for popularity and addictiveness. The game-rater scores every idea and every build; keep improving toward 10.
- [USER] Ship complete: published, Public, with name, description, icon and thumbnails. The owner should never need to edit anything.
- [USER] Owner ideas in `ideas/queue.md` go through every pre-planning step, like rolled ideas. Owner inspiration files guide pre-production and production.
- [USER] Every agent may veto what hurts the game in its area; the creative director settles disagreements. Production reports design problems to the Producer, who sends them back to pre-production to refine.
- [USER] Grow the idea table every cycle with novel options and game modes that worked.
- [USER] Generic, safe ideas are "lame". Every game needs a hook that's surprising in the first minute.
- A Roblox player decides in about 10 seconds whether to stay: show the goal and something moving straight away.
- Without third-party assets, visual quality comes from a tight palette, Neon accents, lighting/Atmosphere, and chunky readable silhouettes. It doesn't come from detail.
- Headless test servers (Luau Execution) don't run server scripts: tests must call World.Build() and the game hooks themselves.
- [USER] Tokens are limited: core mechanics and loop first, audio and polish after. Lean prompts, short finish messages, no re-running unchanged work. Everyone at medium effort on Opus 5.5.
- [USER] The owner starts each cycle and approves the concept (Gate A) and pre-production (Gate B). Production onward is fully independent.
- [USER] An advisor (Opus 5.5, high effort) is called only on events: plan checks before intensive tasks, problems, high-stakes reviews. Never running continuously. Use whatever reviewer saves tokens at the same quality.
- [USER] When agents struggle, escalate effort or model (the specialist at high, then the advisor at xhigh; never Fable, Opus 5.5 only) for that fix only, or find a simpler alternative. Don't burn rounds.
- [USER] Arcade/score games need a clear ROUND: a visible countdown (e.g. 5 min), a results screen and a winner. Endless play with no structure feels unfinished.
- [USER] Every game needs a lobby with a shop (skins, trails, abilities) and a saved currency earned every round.
- [USER] Lives/HP must be server-authoritative and visibly change; test that losing a life actually decrements it.
- [USER] Shared-space games need player-vs-player interaction (collisions, knockouts) and a competition aspect.
- [USER] Hidden information must stay readable: players should be able to aim intentionally (rarity visible from range, longer reveals). Random-feeling = bad.
- [USER] Every hit should score and give feedback (pinball rule: every bumper/post/sling scores).
- [USER] Power-ups should be rare enough to feel special; don't overtune their size or strength.
- [USER] Danger must be real: the game shouldn't be too easy to survive. Main threats are visible and present.
- [USER] The owner's own idea is the core: expand it, don't replace it. Listen for "simple is better".
- [USER] Not every shared game is a competition: co-op simulators (shared machine, co-op meters, seeing others' balls) are fine. Ask before forcing PvP.
- [USER] Simulators need AFK training stations, stats that visibly change you (speed actually faster), and a buy-to-unlock goal ladder ("reach the top").
- [USER] Keep the player moving during actions (no freezing while releasing); no invisible walls on paths; never make players jump on a climb.
- [USER] Show progress: a height/progress map, a clear Goals/quests board, and descriptions that stay on screen (hover/tap tooltips).
- [USER] Make the world immersive as you progress (environment changes by height/stage), and give cosmetics (skins/trails) that others can see.
- [USER] Monetization: the owner decides products; build a safe, idempotent receipt framework, and create products only with the owner's go-ahead.
- Real-server headless tests can't see the client: get a human (owner) live check of new HUD before ship; pcall-guard every client module.
- Roblox Glass hides semi-transparent parts behind it; keep gameplay parts solid behind glass panes.
- Making an experience Public needs the owner's Maturity & Compliance questionnaire; the API PATCH returns 200 but stays PRIVATE. Verify the field.
- (002, 2026-12-13) A string attribute cleared to "" is still truthy in Luau: test `type(v) == "string" and v ~= ""`, never `if GetAttribute(...)`. This bug hid the tutorial's train arrows for two rounds.
- (002, 2026-12-13) Kit.Shop only accepted skin/trail/ability kinds; a new shop kind needs shop.kinds (added, backward compatible). Run the FULL suite after any new shop item kind: one bad kind asserts in Shop.Start and breaks 80+ tests.
- (005) In a finite-resource tycoon, prove "no softlock" with a worst-order bot at real prices, not stage-start multipliers; otherwise most of the resource is dead reserve and scarcity isn't felt.
- (005) render_map.py drew WedgePart/CornerWedgePart as boxes until 2026-12-18; old renders of wedge-heavy scenery look boxier than the game.
