# Advisor log: game 006

## 2026-12-24, contract review before the build (event: high-stakes review). Verdict: GO WITH FIXES. Outcome: all accepted
### Must-fixes
1. **Leaving duplicates cargo.** Only `Humanoid.Died` drops cargo, removed in the same `Store.update`. PlayerRemoving/CharacterRemoving never spawns loose items; cargo stays saved. Test 030: leave with cargo -> 0 loose items, rejoin restores it.
2. **Latency grace.** Snatch counter window `[t0, t0 + CounterWindow + min(2 x lag(b), Snatch.LagCap)]` (round trip). Hawk dodge window `[impactAt + W1, impactAt + W2 + min(lag, Hawks.LagCap)]`: never shift the early edge; resolve at the late edge.
3. **SNATCH button.** The server pushes only non-geometric eligibility for birds within EyeRange + 60. The client shows SNATCH from rendered positions and starts the lunge locally; the server re-checks with rewind and slack; a refusal sends `snatchEnd{result="refused"}` and the Pilot aborts.
4. **Hawks** are eligible everywhere in the high sky outside Safe Roofs. No pursuit in M1: assign -> appear at ReentryBack behind and above (off screen) -> telegraph. Delete SpeedApproach, MaxApproach, ApproachMax. Update GDD section 9.
5. **Bounds ±1,450, ground ±1,500** (Windy Hill at z 1,350 sat on the edge wall).
6. **Streaming.** World.Ribbons Persistent (one anchor part per lane, Beam segments <= 100 studs). The Big Order beacon is client-side from `Layout.Towns[T].bell`. `World.Towns.<TownId>` uses ModelStreamingMode Default; only small functional models are Atomic.
7. **Crate rules in `Config.Tower`** (WeightPerCrate, MaxCrates), not Theme. Same good and NPC tag merge; crates per stack = ceil(weight / WeightPerCrate); popCrate takes max(1, floor(WeightPerCrate / unit weight)) units; encoding compresses from the bottom above MaxCrates.
8. **Popped items fly away:** `Loose.PopSpeed` (about 25) sideways, away from the attacker, plus `PopUp`; the knock goes along the attacker's direction. Test 050: a `still` victim recatches <= 20 %.
9. **Session lock:** the reload mitigation can't be built on Lib.Data. M1 accepts the short stale-load window; an UpdateAsync session lock in the kit is required before 4B ships.
10. **serverSize 12** in game.json. A 13th player gets plot 0: HOME lands at the Post Office, and `Profile.ready` never waits for a plot.
11. **G1 doesn't wait for G0.** G1 depends on W1a only; G0 moves into G2.
12. **Leaving with an arc letter falling or stolen** sets `arcs[id].second = true` before the leave save (4B, with letter stealing).
### Should-fixes
- `Sky.RibbonWidth`; GDD section 17 matches the contract's saved format; `canBuy` checks the server-side position, never the prompt.
- Parcel price locks from the bubble only (no Flash or Order bonus). A partial parcel pays per unit delivered, non-NPC units first. Arc slot 1 never expires.
- Big Order leavers forfeit podium and fill bonuses. `Guard.Enforce` on before the Gate C upload. Drop the server stamina shadow. Lib.Data's BindToClose waits only 2 s for 12 saves (kit request).
### Kit
- **K7:** init.luau about line 577: `if config.rounds ~= false then` around `Rounds.Start`; `Rounds.reset()` returns early when never started. Test: 900 s with `rounds = false` -> no KitPhase, no podium, also after Test.reset.
- **K8:** Shop Settings `canBuy(h, item)` before `Currency.spend`, and `onBuy(h, item)` (pcall) after the owned write. Both nil = today's path.
- **K9:** no change; `Podium.show` reads the anchor when it runs. The game moves the anchor, calls show at EventEnd and clear at the next EventStart.
### Build order
G1a + W1a -> flyable upload; G1b + U1 + W1b; G0 + G2 with W2/U2; G3 with W3/U3; G4 with W4/U4; G5 with W5/U5 -> test 100, Enforce on, Gate C.

## 2026-12-25, core-game gate (event: high-stakes review; v121). Verdict: FIX FIRST, no rethink. Outcome: accepted (decisions 46-52)
### Must-fixes
1. **Client raycasts hit other birds** (gameplay-engineer). Pilot's ground and dive probes and the camera ray only exclude your own character. Set `rayParams.CollisionGroup = "Birds"` in Control/Pilot.luau and Control/Cam.luau; ease the camera's pull-back after a hit (fast in, about 0.3 s out). Test: a second root 3 studs under the bird -> grounded = false, camera free.
2. **No target in the world** (ui-engineer). A SealRed neon beam at the recipient's sill, an always-on-top billboard with envelope, name and distance, a pulsing ring and glowing shutters within 60 studs. The same in gold for the best buyer's chute inside that town. Client-side from Layout data.
3. **Countryside and world edge** (world-builder). Rolling edge hills and sea cliffs beyond +-1,450 with haze so the edge never shows; one mid-route set piece per route from existing meshes, inside the triangle budget.
### Should-fixes
- Guard: ribbon headroom only when `Sky.lane(pos, vel)` says so (1 s grace); dive headroom only for downward movement; cap the distance per check. `Strikes = 2` at 10 Hz may rubber-band bad connections: log flags and client FPS.
- Reset button -> Unstuck: nearest plaza pad, cargo kept, 60 s cooldown, refused under a dive or glint.
- `Character.buildStarter()` before `buildWorld` (Game/init.luau:282), or the first player can spawn as a default avatar.
- The SNATCH touch button never calls `Input.dashBegin`, so you can't hold it to dive.
- Preload pigeon, crates, hawk and the Crumbsby kit during the intro. Check moderation of all 64 audio ids before ship.
### Five improvements
World beacons; the Big Order approach-lane Snatch now; crumb trails and thermals now; the countryside and edge pass; mail addressed to real players.
