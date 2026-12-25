# Learnings: gameplay-engineer

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Characters can take a moment to load after PlayerAdded: use CharacterAdded and WaitForChild("Humanoid") rather than assuming player.Character exists.
- RemoteEvent arguments can be anything an exploiter sends: type-check, range-check and rate-limit them on the server.
- Never yield inside a round loop without a timeout; a stuck round is a BLOCKER.
- Per-player state (owned items, collection, daily) goes only to its owner (an event push plus a Sync pull on load), never into replicated values or attributes everyone can see.
- Fake test players (UserId < 0) must never reach a real DataStore or OrderedDataStore; give the store an injectable memory backend.
- lib/Data puts the defaults in its cache before the load finishes: reject every player action until the game's own onLoaded setup is done, or early purchases are lost.
- Run every timer (rounds, rate limits, cooldowns, daily) through one Clock, so headless tests can step whole rounds in seconds without task.wait.
- Validate an argument before recording a dedup/event id, or a rejected call uses the id up. When a payout is capped, cap the itemised lines too (add a negative line), not just the total.
- (006, advisor) When a client-owned character leaves, never spawn loose items from its saved inventory (dupe); drop only on Died. When the server sends a cue and waits for the client's answer, the grace is the round trip (2 x one-way lag).
- (006) Danger rates tuned in a paper sim missed by half on the server: faster travel shortens exposure. Measure exposed seconds per trip on the real map before setting a "one per N seconds" rate. Slot uploads can report an old version for minutes: always test with an explicit --version.
- (006) New games opt in to the kit's session lock (KitConfig saveOptions, kit README "Save safety"): hop, crash and shutdown safe, nobody waits more than 25 s.
- (006, advisor) Client raycasts must set RaycastParams.CollisionGroup to the character's group, or other players' invisible root parts act as ground and block the camera.
