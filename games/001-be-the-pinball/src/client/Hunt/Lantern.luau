--!strict
-- Hunt/Lantern: the private 5 s look (GDD 15; design/contract.md 4.4). On the own `LanternUse` the server includes
-- tiers for every ghost within 60 in this client's frames; Hunt/Ghosts and Hunt/Rex render them with the Lantern
-- overlay (Theme.Lantern) until `untilT`. It reveals nothing for anyone else.
local Lantern = {}

local ctx: any = nil

function Lantern.Step(_dt: number) end

function Lantern.Start(c: any)
	ctx = c
	c.on("LanternUse", function(p)
		local untilT = if type(p.untilT) == "number" then p.untilT else c.serverNow() + c.Config.Lantern.Duration
		ctx.lanternUntil = untilT
		-- Seed the tiers we were told about, so the look appears on this frame.
		if type(p.ghosts) == "table" then
			for _, g in p.ghosts do
				local e = type(g) == "table" and type(g.id) == "number" and c.entities[g.id]
				if e and type(g.tier) == "number" then
					e.tier = g.tier
					local code = table.find(c.Config.SpeciesOrder, g.species)
					if code then
						e.species = code
					end
				end
			end
		end
	end)
	c.on("GameOver", function()
		ctx.lanternUntil = 0
	end)
end

return Lantern
