# Tech contract: <Name>

## Kit configuration (reuse first)
The `Kit.Start` keys this game sets (v1: rounds, lives, score, currency, shop, collection, podium, daily, social;
v2: robux, offers, milestones, prestige, stations, events, invites, boards) with their values or a pointer to
`KitConfig.luau`, the Kit UI modules used (and the `HudSlots` table), and the catalog elements adapted (with paths).
Only then: what's new.

## File tree and owners
| Path | Owner | Purpose |
|------|-------|---------|
## Module APIs
For each module: its public functions with Luau types.
## Remotes
| Name | Direction | Args (types) | Server validation |
|------|-----------|--------------|-------------------|
## Replicated state
Attributes or Values the client reads.
## World anchors
The parts or attributes `World.Build()` must provide, named exactly.
## Test hooks
The functions QA calls headlessly, for example `Game.SimulateRound(fakeParticipants)`.
