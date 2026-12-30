# Contract, first playable (three packages in parallel; file-disjoint)

## Table space (shared by everyone)
Units are studs, in the table's own frame: `x` = across, `z` = along, top surface = `y 0`. Side 1 sits at z = -12 facing +z; side 2 at z = +12 facing -z.
`Config.Table = { HalfWidth = 5, HalfLength = 10, SeatZ = 12, PlateZ = 7.5, Reach = 16, ReachMin = 3, PivotZ = 11, PivotY = 2 }`
The cake starts at (0, 0). Side 1 scores at z <= -PlateZ, side 2 at z >= PlateZ. |x| > HalfWidth or |z| > HalfLength = splat.
World: `tableModel.PrimaryPart` ("Origin") has its CFrame at the centre of the top surface; world = Origin.CFrame * Vector3.new(x, y, z).

## `src/shared/Duel/Sim.luau` (gameplay-engineer): pure, fixed step 1/60, no services
`Sim.new(cfg?, seed?)`, `Sim.setInput(s, side, x, z, hold)`, `Sim.step(s)`, `Sim.takeEvents(s)`, `Sim.snapshot(s)`,
`Sim.predictFork(fork, input, dt)` (the client uses it for its own fork).
Snapshot: `{ t, phase, clock, score = {n, n}, cake = { x, z, vx, vz, rot, kind }, forks = { [1|2] = { x, z, down, hooked, grip (0..1), stun } } }`
Phases: "waiting" | "countdown" | "play" | "point" | "over". Events: Hook, Unhook {reason: release | grip | knock}, Knock, Tug, Slide, Splat, Score {side}, Timeout, MatchOver {side}.

## Remotes (`ReplicatedStorage.Remotes`, made by the server)
- `DuelInput` (UnreliableRemoteEvent, client to server, up to 30/s): seq, x, z, hold. Clamped and rate limited on the server.
- `DuelState` (UnreliableRemoteEvent, server to client, 30/s): tableId, snapshot, last input seq. To the two seats and people nearby.
- `DuelEvent` (RemoteEvent): tableId, event.
- `DuelAction` (RemoteEvent, client to server): "rematch" | "leave".
Table model attributes: `TableId`, `Phase`, `Name1`, `Name2`, `Bot1`, `Bot2`, `Score1`, `Score2`. Player attribute: `Wins`, `DuelTable`, `DuelSide`.

## World (world-builder)
`src/server/World/init.luau`: `World.Build()` (idempotent) makes `workspace.World` with 6 models `Tables.Table1..6`, each with PrimaryPart `Origin`, two `Seat`s named `Seat1` and `Seat2`, and `Plate1`, `Plate2`; plus a SpawnLocation.
`src/shared/Models/Fork.luau`: `Fork.build(skin?) -> Model` (anchored, part fallback) and `Fork.pose(model, pivotCFrame, tipWorld: Vector3, down: number)`; the shaft telescopes. `src/shared/Models/Cake.luau`: `Cake.build(kind) -> Model`, pivot at the centre of its base.

## Owners
- gameplay-engineer: `src/shared/Duel/*`, `src/shared/Config.luau`, `src/server/*` except World, `default.project.json`, `tests/0*`, `tests/1*`
- ui-engineer: `src/client/*`, `src/shared/Content.luau`, `tests/2*`
- world-builder: `src/server/World/*`, `src/shared/Models/*`, `src/shared/Theme.luau`, `assets/*`, `tests/3*`
Need a change to this file? Ask the Producer.
