# Contract: 009 cake-reach, physics prototype (gameplay engineer)

Scope: the core-feel prototype in plain shapes (Phase 4A). Single player, server size 1. The art pass swaps prop and
body builders for real models without touching anything else.

## Architecture
- **The room lives on the player's client.** `Shared.Sim.Session` builds every prop locally in `workspace.Play`, so the
  player's machine owns and simulates every body (Roblox rigid-body physics, full 3D tumbling, no network lag).
  The server sets gravity, turns the avatar off, registers the collision groups and saves progress.
- **Remotes** (`ReplicatedStorage.Remotes`, made by `Server/Game/Progress`): `LevelResult` client -> server
  `(level: int 1..Levels.Count, medals: { served=true, tidy, steady, sneaky: boolean }, pulls: int 0..500)`, refused
  unless the player is loaded, the level is open, and 2 s have passed since the last report; `Progress` server -> client
  `{ unlocked, levels = { ["n"] = { served, tidy, steady, sneaky, bestPulls } } }` on load and after each result
  (client -> server with no args asks again). Saved with the kit's `Store` (session lock) under `game.progress`.
- **One play plane** (decision 9, `Sim/Plane`): every playable body has a PlaneConstraint to z = `Config.PlaneZ` and a
  rigid PrimaryAxisParallel AlignOrientation; the hand too; the cursor ray meets that plane. Shards: group `CakeShard`,
  collide with the room (`CakeRoom`) only, not grabbable.
- **Levels** (`Sim/Levels`): `Levels.List` = `{ id, name, par, items, sneaky, stamp }`; `Session:LoadLevel(n)`;
  `Levels.Medals(n, attempt)` on a win (`s.medals`). Winning opens and loads the next level (`App.LoadLevel(n)` for the
  picker, `App.progress`, `App.onProgress`).
- **Looks** (`Sim/Looks`): the one plug-in slot for visible models. `Looks.props[kind](model, pivot)` returns a welded
  skin; `Looks.body(name, parent)` replaces Bodies. Physics shapes never change. Pokes: `onEvent("poke", { part, pos })`.
- **Headless test servers do not step physics** (`RunService:IsRunning()` is false and `workspace:StepPhysics` needs
  plugin capability). Tests cover logic and geometry on real servers; physics behaviour is proven in Studio with
  the tune panel's **Run proofs** button (scripted hands, `Shared.Sim.Proofs`).
- Reuse: no kit modules yet (no rounds, data or shop in the prototype). The tune panel is adapted from
  `games/007-spud-gets-up/src/client/TunePanel.luau`.

## Files and owners
| Path | Owner |
|---|---|
| `src/shared/Config.luau` (every feel and rule number) | gameplay engineer |
| `src/shared/Sim/Props.luau` (one builder per prop name) | gameplay engineer; art pass replaces builder bodies |
| `src/shared/Sim/Layout.luau`, `Session.luau`, `Rig.luau`, `IK.luau`, `Smash.luau`, `Driver.luau`, `Proofs.luau` | gameplay engineer |
| `src/shared/Sim/Bodies.luau` (visible characters on the shared rig) | gameplay engineer; art pass adds bodies |
| `src/shared/CamMath.luau`, `src/shared/InputMap.luau` | gameplay engineer |
| `src/client/*` (App, Input, TunePanel, Main) | gameplay engineer |
| `src/server/*` | gameplay engineer |
| `src/shared/Theme.luau` | art director |

## Props (Props.Build(name, cframe, parent) -> Model)
Pivot = base centre. Model attributes: `Kind` = name; `Grab` = `Rigid` | `Long` | `Drag`; `Breakable` = true for china.
Real models must keep roughly the same size and mass (set CustomPhysicalProperties) and keep these part names:
`Room` (Floor, BackWall, LeftWall, Beam; anchored), `Chair` (anchored), `Rug` (Drag), `Trolley` (Drag; part `Top`,
part `Handle` on the far side), `Plate` (Rigid, Breakable), `Cake` (Rigid; part `Cake`), `Teacup`, `Saucer`,
`Teapot` (Rigid, Breakable), `Crate` (Drag), `Book` (Rigid), `Lamp` (Drag; anchored `Hook`, rope, `Shade`),
`Fork` (Long; 10 studs along local +X; parts `Grip`, `Shaft`, `Neck`, `Tines`; every part's X axis along the fork),
`Shard` (Rigid).

## Layout (ours)
Character in a barrel chair on the right, facing -X. Tea trolley with the cake far left, standing on the far end of
a long rug that slides on a polished floor. Crate of crockery toward the camera by the rug's near end; books by the
chair and the crate; a lamp hangs on a cord over the gap; the 10-stud fork lies along the back wall, half behind
the chair. Floor top y = 0; camera looks toward -Z.

## Shared rig (every character; characters never change physics)
`Rig.new(parent, cfg, ignore)`: a physical sphere hand on an AlignPosition spring (HandForce, HandResponse,
HandMaxSpeed). `rig:SetTarget(p)` clamps with `IK.clampTarget` (reach from a leaning torso, above the floor,
outside the belly, not behind the chair). `rig:Candidate()`, `rig:Grab()`, `rig:Release()` (a moving release throws),
`rig:Held()`, `rig:ArmDir()`, `rig:Pose(look)`. Grab modes: Rigid = welded; Long = ball joint where grabbed plus a
torque-limited AlignOrientation pointing the long axis along the arm (heavy tip sags and swings); Drag = free ball
joint. `IK.solve(rig, hand, look)` gives the body pose and the mouth.
`Bodies.Build(name, parent)` returns `{ model, mouth, Pose(pose) }`; unknown names fall back to `StandIn` (chubby).

## Rules (Session)
- Win: the cake within `MouthReach` of the mouth (in hand, on the fork, or flung).
- Lose: the cake touches the floor or the rug, or leaves the room; `LoseBeat` later the room rebuilds (playable
  again within `ResetTime`). Reset button, R key, gamepad Y.
- Smash: a breakable whose velocity changes by `SmashSpeed` in one frame breaks into `ShardsPerPiece` shards (the piece in the hand is exempt; throw it) (stay,
  grabbable, capped at `MaxShards`); nothing smashes for `SmashGrace` after a reset.
- Spear: the fork's tines poking the cake along the fork at `SpearSpeed` or more weld it on (a weld that tears off
  when the tines accelerate harder than `SpearBreakAccel`); grabbing the cake with the hand pulls it off.

## Ways to win (designed; proven in Studio by Run proofs)
1. **Rug**: drag the rug in strokes from its near edge; the trolley rides along until the cake is in reach (2-3 strokes).
2. **Hook**: fork held at the grip, tines over and behind the trolley's far handle, draw the trolley in.
3. **Spear and flick**: spear the cake, lift, flick the fork toward the face; the cake tears off and flies at the mouth.

## Input and camera
One screen cursor for all devices (`InputMap`): mouse = cursor, hold left button; touch = relative drag anywhere,
hold GRAB (a second finger is ignored); gamepad = left stick, hold R2 or A. The hand target is the cursor ray on a
camera-facing plane whose depth eases to the prop under the cursor. `CamMath.frame(aspect, fov)` fits the set for
any aspect; `CamMath.pushIn` slowly pushes toward the mouth when the cake is near. Default avatar, core GUI and
touch controls are off.

## Test hooks
`Session.new(workspace, Config)`, `s:Step(dt)` (no physics needed for rules), `s:Reset()`, `s:Find(kind)`,
`s:CakeOnFloor()`, `s:TrySpear(tine, cake)`, `s.smash:Break(m)` / `s.smash:Step(dt, now)`, `Driver.new(session)`
(scripted hand: `moveTo`, `grab`, `release`, `wait`, `waitUntil`, all time-limited), `Proofs.Run(driver, name)`.
Tests: `tests/01_build` (props by name, no spawn overlaps, cake support), `02_resets` (50 resets, no leftovers),
`03_smash`, `04_rules`, `05_grab`, `06_reach` (reach and the geometry of each way to win), `07_input_camera`.
