# Advisor notes (game 004)

## #1 Tech plan review (contract v1, 2026-12-13)

**Verdict: GO WITH CHANGES.** The architecture is right: client-owned flight, server pellets, pure Rules/Flight
shared with bots. As written, though, the plan repeats game 003's mistake. M1 is about 30 modules, and the first real-server
build comes at step 8 of 8, so the make-or-break part (flight feel) is the last thing anyone touches. Reorder the build
so a flyable Saved build exists in step 2, and cut what the Producer's M1 line doesn't name.

### Must-fix (contract edits, gameplay-engineer unless noted)
1. **BLOCKER: build order.** §12 puts the StarterCharacter on a real server last. Flight can't be tested headless,
   so it must be first. Use the step list below.
2. **BLOCKER: Guard rubber-band.** A 0.5 s displacement window false-flags laggy or mobile clients. Their replication
   arrives in bursts after a hitch, and a 300 ms ping puts the launch "within 15 of the arc at time t" check out of
   bounds. Replace it with a **distance budget** (token bucket): budget += `cap * 1.5 * dt`, capped at 2 s of travel;
   spend the buffered displacement; snap only when the budget is < 0 **on 2 consecutive checks**. During `launch`,
   check the distance to the arc **polyline** (any t), not the arc at time t. Ship Guard **log-only** (`stats.guard`,
   no snap) until one live session shows 0 false flags, then enforce. Every snap fires own `GameEvent snap {pos}`,
   and Pilot resets its Body (pos and vel = 0). Otherwise the client's LinearVelocity keeps pushing and it
   re-violates in a loop (server `AssemblyLinearVelocity = 0` does nothing on a client-owned part). After a
   teleport, skip Guard until the server sees the root within 10 of the target or 1.5 s has passed, not a flat 0.5 s.
3. **MAJOR: one controller in the round. No Humanoid walk/fly switching.** From `launch` until the round ends, keep
   `PlatformStand = true` with LinearVelocity and AlignOrientation always on. "Grounded" = a client raycast down
   (roofs included). Flight already has the waddle (target 16 h, small -vy). The Humanoid walks only in the lobby.
   That removes landing trips (FallingDown/GettingUp), HipHeight pops and AutoRotate snaps. Still, on CharacterAdded
   (client): `SetStateEnabled` false for FallingDown, Ragdoll, GettingUp, Climbing, Swimming, Seated. On the rig:
   `RequiresNeck = false` (no Head), `BreakJointsOnDeath = false`, root friction 0 (CustomPhysicalProperties) so
   wall scrapes slide. In `launch`, Pilot sets `LinearVelocity.Enabled = false` and drives CFrame plus
   `AssemblyLinearVelocity` = the arc velocity (others interpolate smoothly). It starts at
   `t = GetServerTimeNow() - LaunchAt`, only once `root.Anchored == false`. Each frame Pilot reads
   `b.pos = root.Position` (physics is the truth; never integrate its own pos on the client). Pilot rebinds
   everything on every CharacterAdded. Server: `pcall(root.SetNetworkOwner, root, player)` only after `Anchored = false`.
4. **MAJOR: hit fairness.** The server's copy of a pigeon trails its owner by about half a ping (3-6 studs at 42/s,
   along the flight path). With +0.8 tolerance the owner gets hit by pellets they saw pass behind them, which kills
   the juke fantasy. Test the sphere at `pos + vel * clamp(ownerLag, 0, 0.15)`, where ownerLag is the one-way estimate
   from `player:GetNetworkPing()` (print it once live to confirm whether it's RTT; halve it if so). Use tolerance
   **+0.5**, with assist +1.0 (human turret only). SNOWCONE's `Rules.lead` uses the same extrapolated pos.
   Bots/fakes: lag 0.
5. **MAJOR: stuck minigun.** `TurretAim` is unreliable, so "send on change" can drop the `firing=false` packet and
   the gun fires forever. The client sends at a steady 15 Hz while seated (changed or not), and the server sets
   `firing = false` if no packet arrives for 0.3 s. The AFK takeover compares values, not packet arrival.
6. **MAJOR: pellet pop-in and turret feel.** Spawns arrive half a ping late, so drawing at `now - t0` pops pellets in
   10-30 studs from the muzzle. PelletView draws from the muzzle and eases the time offset to the true one over
   0.15 s. The turret client plays the muzzle flash, spin-up and barrel recoil **locally on input** (instant), and
   hits and ruffles come from the server.
7. **MAJOR: flight feel has two owners** (`Flight` = gameplay-engineer, `Pilot`/`Cam` = ui-engineer). Tuning the
   feel needs both. The Producer should give Pilot and the pigeon Cam to the same session that writes Flight (or
   have ui-engineer own Flight too).
8. **Kit fixes.** K1: use the default `nil` path, which must equal today's `rank == 1 and score > 0` exactly. `qualifies` is
   optional in `payout` ctx, and `you.won` is additive. `won` runs inside the kit's payout loop *before*
   `onRoundEnd` (lib/Kit/Server/init.luau:283 vs :329), so it must read turret/side state that isn't cleared yet.
   Clear round state in `onRoundEnd` only. K2: `Handles.setStat` finds the IntValue **by key name**
   (Handles.luau:171-173). Renaming the IntValue to "Crumbs" would silently freeze the stat. Keep a key→label map and
   create the IntValue with `Name = label`, with setStat looking up the label. 003 uses `{ "Coins", "Score" }`, so it
   must be byte-identical with no labels. K3 is M2: don't touch Shop in 4A. Verify: the **full** kitdemo suite (not
   only 150), plus `check.sh` for 002, 003 and kitdemo.

### Cut from M1 (not in the Producer's M1 line; to M2 or after the first playable upload)
`TurretOptOut` remote and opt-out UI · pigeon AFK (`Active` remote, 45 s, AFK-qualifies). Keep the turret takeover
on leave or 20 s idle. · Taunts · lobby demo sweep · Snowfall · Onboarding beyond one first-flight hint ("FLY
THROUGH THE CARD") · AnalyticsService · the "flown ≥ 1 round" seat rule, replaced by: fewest turns, then random, never the
same player twice in a row · need growth on join (need set at round start, shrinks on leave) · band sims (aimer,
juke, straight, 10 seeds) move until after the first playable upload. M1 keeps pure tests, the `card` and `novice`
bots and one no-softlock `simulateRound`. Hero meshes never block: fallbacks first, swap when Status flips.

### Corrected build order (each step ends with a Saved upload or green tests)
1. **Pure core.** Config, Rules and Flight with their tests (numbers §9: climb to y 40 < 2 s, caps, glide, drift,
   ceiling, edge). K1 and K2 with the full kitdemo suite. *Check:* luau_test green, 002/003 build.
2. **Flyable build (Saved v1).** StarterCharacter (Game.Start), collision groups, the Blockout world if World isn't
   ready, Waves (silo hold → launch → `fly`), Guard log-only, plus client Pilot, Cam, FLAP/POOP touch buttons and
   PigeonView fallback. FLAP hold: track the InputObject from the button's InputBegan to UIS.InputEnded, so the
   thumbstick release doesn't end the flap. *Check:* tests prove launch, protection and wave wait on fakes. Publish
   Saved and ask the Producer for a **2-min live flight check** (desktop + phone): takeoff, climb, glide, turn, wall
   scrape, relaunch.
3. **Objective loop (Saved v2).** Cards (pads, pickup, carry, drop 8 s), Vault (need, slot, open, malfunction),
   Loaf (grab, fumble, return, home → `endNow("loaf")`), Scoring and Kit Rounds/Score/Currency, the HUD minimum
   (timer, vault %, feathers, card arrow). *Check:* loaf-home and timeout tests; a `card` bot slots ≤ 30 s.
4. **The threat (Saved v3, the 30-s loop for a solo player).** Pellets (fix 4), PelletView (fix 6), SNOWCONE (tiers,
   laser and lock visuals from attrs, LOST YOU / DODGED +5), feathers, poof → drop → wave. *This is the build the
   owner can judge alone*, because the human turret needs 2 accounts. *Check:* protected pigeons pass through, 3 hits
   poof, a zero-hit burst gives +5, a `novice` sim, a no-softlock simulateRound.
5. **Human turret (Saved v4).** Seat (simplified), Cab anchoring, TurretAim (fix 5), heat and overheat, Cam turret
   mode, TurretControls with assist and lead dot, takeover on leave/idle. *Check:* the refusal tests, plus a
   2-account live check of aim and firing.
6. **Poop, splat and jam.** *Check:* cooldown, blind 1.5 s, the 5th splat jams, wiped doesn't count.
7. **Guard enforce** (if the step-2/4 logs show 0 false flags), band sims and tuning, then the mesh swap → core gate.

**Watch out for:** (a) client-created constraints die with the character, so rebind on every CharacterAdded;
(b) the default touch Jump button only hides if JumpPower is 0 *on the live Humanoid*, so verify on the phone
check that it's gone and doesn't double up with FLAP; (c) every client module Start is pcall'd, and Pilot errors
must fall back to a plain hover (vy = 0), never a frozen pigeon.

Lessons: A client-owned mover's server check must be a burst-tolerant distance budget plus a client reset event,
never a short-window speed snap. Order the core build so the untestable-headless part (feel) is uploaded first.

## #2 v3 contract (2026-12-14): no separate advisor review
The v3 contract keeps the architecture advisor #1 reviewed (flight, Guard, shots, kit fixes) and only swaps the rules layer. Producer skipped a 2nd plan review to reach a flyable build fast; the advisor reviews at the M1 gate.

## #3 M1 gate (2026-12-15, Saved v28): FAIL (close)
The loop is sound and has no softlocks. Not playtest-ready: the balance sim is untrustworthy and the phone tap-to-shoot can't hit. Full list in reviews/m1-gate.md.
Must-fix: (1) Bots.step order: pigeons first, then the turret; per-bot shell-id dodge (hash order made aim stale and skipped dodges); (2) QA-05 relative-motion hit test; (3) touch tap-to-shoot auto-leads via a shared Rules.intercept; (4) advance the shell by the turret's lag + `near` telemetry; (5) 16 paired seeds per cell, a P(poof | alive) metric, bots pick usable cards; (6) DESIGN: catch-up (shields + 4-card offer) keyed to the ALIVE count at each Draft, not the starting flock. That fixes the inverted flock-size shape. (7) Restate the straight-bot metric; (8) pcall Aim RenderStepped.
Lessons: Never iterate actor tables keyed by negative fake ids when order matters (aimer vs movers). Wipe % is set by the survivors' endgame, so catch-up must key on alive count.
