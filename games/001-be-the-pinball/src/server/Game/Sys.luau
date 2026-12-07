--!strict
-- Sys (private to Game): late-bound references to the peer systems, filled by Game/init before anything runs.
-- Modules call `Sys.Score.add(...)` at run time instead of requiring each other, so there are no require cycles.
-- Also holds the shared server RNG and the error log used by Game.Test.
local Sys: { [string]: any } = {
	rng = Random.new(),
	errors = {} :: { string },
	shuttingDown = false,
	dayOffset = 0, -- tests shift the UTC day
}
return Sys
