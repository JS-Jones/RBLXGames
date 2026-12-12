# Advisor log: game 003

## #1 Contract review (high-stakes, before production; 2026-12-12)
**Verdict: FAIL as written, then GO.** The architecture is right: a kinematic server root, a client-drawn Nozzle,
a node graph, the Kit for rounds and Robux. But 4 BLOCKERs would ship broken. Apply items 1-17 to `contract.md`
word for word and production can start with no re-review. Owner of every item: gameplay-engineer, unless the item names another owner.

### Must-fix before M1 code
1. **BLOCKER: impulses on real characters (§3.3 bonk, §7 pull, §4 Shove).** The server can't push a client-owned
   character with velocity, and `SetNetworkOwner(nil)` hitches on handoff. Also, once the Motor6Ds are off, every limb
   becomes its own assembly. The rule: at CharacterAdded the server pre-builds disabled BallSockets, one per Motor6D
   (generic, so it works for R6 and R15), and sets `RequiresNeck=false` and `BreakJointsOnDeath=false`. To bonk, the
   server disables the motors, enables the sockets and sets the attributes `Ragdoll` (until) and `Knock` (Vector3).
   For a shove it sets `Shove`; for a pull it sets `Pull*`. The owning client applies the effect:
   `ChangeState(Physics)` + `ApplyImpulse`, then `GettingUp` at the end, with pull and shove as a per-frame velocity
   add. Never take ownership. Server timers stay authoritative for every rule. Client part owner: ui-engineer.
2. **BLOCKER: sizing.** Drop `ApplyDescription` (it yields, can't be cancelled, and leaves Rthro bodies ~7 studs
   tall at scale 1, which can't fit 3.6 gaps at 0.6). Measure the body height once per character at scale 1
   (from the Head top to the lowest leg or foot bottom, skipping Accessory descendants) and store it as `BaseHeight`.
   Then call `ScaleTo(target/BaseHeight)` with targets Normal 5, Small 3, Tiny 1.75 and Bin 1.5. This fixes R6
   avatars, bundles and failures, with no yields. Test: measure 2 Mannequin rigs of different heights.
3. **MAJOR: binned avatars.** At capture the server calls ScaleTo, anchors the character and PivotTo's it **once**,
   then sets the `BinSlot` attribute. Each client PivotTo's binned characters every RenderStepped into
   `Geometry.bin` of *its own smoothed* Nozzle. If the server PivotTo's every Heartbeat, the updates arrive
   unsmoothed, so the avatars jitter outside the glass. The server writes again only at release.
4. **MAJOR: stuck chases.** (a) Drop PathfindingService. GDD §5.6 asks for a graph, and the tests only run the
   graph, so live play would otherwise use untested code. (b) A target is *reachable* if it isn't in a gap volume
   and a node within 14 studs has a clear cast to it. HUNT re-picks the nearest reachable target. If there is none,
   he PROWLs to the node nearest the target and faces it, and SNIFF covers the rest. (c) `stuck` counts only when
   the goal is reachable and > 4 studs away. (d) A HOP lands on a node at least 1 link away from the current
   nearest node; otherwise it hops in place forever.
5. **MAJOR: steering geometry.** His body is ~9.2 W x 16.3 L, and the floor head sits 9.4 ahead of the pivot.
   Cast from `pivot + LookVector*1.25` at y floor+4.6 (a sphere at y 0 hits the floor or rug), radius 4.5, with a
   look-ahead of `4 + speed*dt` (this covers the head and stops tunnelling at the sim's dt 0.25). `DenSolid`
   excludes the floor, rug, baseboards, zone pads and popcorn. Spherecast ignores parts it starts inside, so after
   any HOP or snap, check `GetPartBoundsInRadius` against DenSolid and re-snap.
6. **MAJOR: hits.** "0.1 s grace" (GDD) must favour the dodger; the contract inverts it. Hit = inside at impact
   **and** at impact-0.1. Slip = inside at impact-0.3 and not hit. Keep a 0.6 s position ring buffer per actor.
   Punches and suction also need a clear ray from the glove or floor head to the target's root through DenSolid.
   Otherwise suction pulls through the sofa and the gaps mean nothing. Only SNIFF ignores walls.
7. **MAJOR: tell timing (client).** Drive the poses from `TellEndsAt - workspace:GetServerTimeNow()`, not from
   when the attribute arrives. Otherwise ping eats 0.15-0.3 s of a 0.5 s jab tell. The server sets Attack and
   TellEndsAt before State, and calls SetAttribute only when a value changes.
8. **MAJOR: reset escape.** Resetting while pulled respawns you with protection, which beats being binned. The
   client sets `SetCore("ResetButtonCallback", false)` while `KitInRound` (pcall + retry). The server treats a
   death while Pull or Ragdoll is active as `Bin.capture` on respawn.
9. **MAJOR: M1 OUT is undefined** (Dust Bunnies are M2). An OUT actor is ignored by every system and refused for
   Action and Shove. Its character goes to the Locker Room with a "You're out, watch the fight" card until Results.
10. **Headless safety.** Gameplay code uses no `task.wait` or `task.delay`: ragdoll getup, the stepped ScaleTo, HOP
    and tips are all Clock checks inside step functions. Guard collision groups with `IsCollisionGroupRegistered`.
    `boot` must never double-connect signals. Sims run at dt 0.25 with ≤ 10 seeds per test file, using
    `--per-file --jobs 3`.
11. **Nav/world tests (qa + world-builder).** Every link is clear by spherecast (r 4.5 at y 4.6), the graph is
    connected, no node is inside a gap, and the patrol loop is closed. Add a **pocket audit**: every floor cell
    a Normal player can stand on is within 14 studs (with line of sight) of a node, or inside a gap volume.
    Check the strip behind the armchairs (backs ~z -49.5, wall z -55): if it's ~5.5 wide, it is an unreachable
    Normal camp.
12. **Bot realism (risk 4).** Reaction 0.35-0.7 s (human + ping + smoothing); bot moves are blocked by the same
    casts (no side-steps through furniture). Two policies: `mixed` must land 40-55% at 4 players, and `novice`
    (no role coordination, 25% wrong-way dodges) must stay ≥ 15%. Treat the band as a regression alarm, not
    the truth. Add AnalyticsService round-end events (reason, knockdowns, captures) for live tuning.
13. **Project file.** Add `StarterPlayer.CharacterUseJumpPower: true` (JumpBySize writes JumpPower) and
    `Players.RespawnTime: 2`.

### Must-fix in the contract now (M2 build)
14. **BLOCKER: grant fns must always return true.** `false` means NotProcessedYet, which retries forever while the
    player has paid (`lib/Kit/Server/Robux.luau:286-293`). SelfEject: if valid (binned, not used this round, no
    knockdown, > 3 s left), eject. Otherwise bank a saved `ejectCredit` that the EJECT button uses next time
    ("EJECT (1 owned)"). **The grant is the only real gate**: the kit's `RobuxBuy` action can prompt SelfEject
    from anywhere, bypassing `EjectBuy`. A second receipt in the same round goes to credit. PopcornParty: if one
    is already set, queue it for the round after.
15. **BLOCKER: StarterBundle.** `grant` overrides `amount` (Robux.luau:286), so the 3,000 Popcorn vanish. Use
    `amount = 3000, mult = false` with no grant. Give the Day One title in `Hooks.on("Purchase")`. The Offers
    starter config gives the boost and the Rookie Robe.
16. **MAJOR: Extra Life.** `onEnter` also fires on a mid-round rejoin, so leaving and rejoining stacks +1 up to
    the kit cap of 4. Track per round which UserIds have had the bonus.
17. **MAJOR: kit `wins` = the round's top scorer** (`lib/Kit/Server/init.luau:291-309`). Use game stat names
    (`fightW`, `teamWins`) for Milestones, Daily and Boards. The Results headline comes from `reason`
    (teamWin / allOut / timeout), not from the kit's `winner`.
18. MINOR: the kit's starter boost counts down while the player is in the game, not only in a round. Make the
    GDD and Content text match. MINOR: drop `Bin.openAll` cause "bell" (GDD §16: binned players stay binned).

### Nice-to-haves
- Each client adds a local-only invisible collider on the smoothed Nozzle (a group that collides only with
  Players), so nobody runs through him. Server cost is zero.
- Risk 2 is already solved: `store/scene.luau` + `render_map.py --setup` places a posed `Models.Nozzle` at
  NozzleStart with Mannequins in the bin. Add a pose-sheet scene (all 13 poses): with the gates waived, it is the
  only check that NozzleRig works.
- Anti-teleport: refuse crank or rescue if the HRP moved > 30 studs/s over 0.5 s outside ragdoll, pull and shove
  windows. Anti-pull-ignore: a ragdolled, pulled player whose distance doesn't shrink by ≥ 40% of the expected
  amount is captured.
- M1 build order, with tests at each step: (1) Nozzle PATROL/HUNT/WINDUP/Jab/GASSED + hit/slip; (2) suction, bin,
  timer, lives, OUT; (3) glove 1 + teamWin + payout; (4) latch/clutch/steer, shrink, gaps, Doors, SNIFF, shove,
  popcorn; (5) bots + sims. Keep the client thin and put the pose, smoothing, pull and steer math in pure shared
  modules with headless tests.

**On the questions asked:** The server cost is fine after items 3 and 4: one CFrame write per Heartbeat, a 10 Hz
brain, ≤ 8 rays at 4 Hz, ~60 casts/s, under 0.5 ms per frame. M1 is playable end to end (lobby → bells →
knockdown or timeout → payout) once item 9 is in; it's large, so use the build order. Monetization reuse is
correct apart from items 14-17.
**Outcome:** pending (the engineer amends the contract).
