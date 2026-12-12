# Kit requests: game 003

1. **Rounds: a `teamWin` end reason** passed to `Rounds.endNow` (GDD: three knockdowns end the round early as a team win). The gameplay-engineer checks whether Kit v2's `Rounds.endNow` already accepts a custom reason. If it doesn't, handle it in the game layer for now and promote it to the kit later.
