--!strict
--[[
	World/Machine rev 4: assembles workspace.World.Machine from the Models builders (owner: world-builder).
	Anchors (contract §5): Machine.Pegs.Peg_<id>, Machine.Kickers.Kicker_<id>, Machine.Bins.Bin_<1..11>
	(+ Dividers, BinLabels), Machine.JackpotBin (PrimaryPart Cup), Machine.Rings.Ring_<1..10> (PrimaryPart Ring),
	Machine.RingTracks, Machine.Glass, Machine.Decks.Deck_<1..10> (+ Edge, Barrier, ...), Machine.Decks.Lock_<k>_<W|E>,
	Machine.Signs.TitleSign / JackpotSign / FloorSign_<k>_<W|E>, Machine.FloorBands, Machine.Fountain. All anchored.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models") :: ModuleScript)

local MachineWorld = {}

local ANCHORED = { anchored = true }

-- moves every child of `from` into `to` and destroys `from` (everything is anchored)
local function lift(from: Instance, to: Instance)
	for _, child in from:GetChildren() do
		child.Parent = to
	end
	from:Destroy()
end

local function folder(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function MachineWorld.Build(parent: Instance): Model
	local machine = Instance.new("Model")
	machine.Name = "Machine"

	local cabinet = Models.buildCabinet(ANCHORED)
	local base = cabinet.PrimaryPart
	cabinet.PrimaryPart = nil
	lift(cabinet, machine)
	machine.PrimaryPart = base
	local signs = machine:FindFirstChild("Signs") :: Instance

	Models.buildPegs(ANCHORED).Parent = machine
	Models.buildKickers(ANCHORED).Parent = machine
	Models.buildBins(ANCHORED).Parent = machine
	Models.buildJackpotBin(ANCHORED).Parent = machine

	local rings = folder(machine, "Rings")
	local decks = folder(machine, "Decks")
	local bands = folder(machine, "FloorBands")
	for k = 1, Models.Geo.FloorCount do
		Models.buildGemRing(k, ANCHORED).Parent = rings
		local rail = Models.buildDropRail(k, ANCHORED)
		rail.PrimaryPart = nil
		lift(rail, decks)
		Models.buildFloorBand(k, ANCHORED).Parent = bands
		local banner = Models.buildFloorBanner(k, ANCHORED)
		banner.PrimaryPart = nil
		for _, child in banner:GetChildren() do
			if string.sub(child.Name, 1, 5) == "Lock_" then
				child.Parent = decks
			else
				child.Parent = signs
			end
		end
		banner:Destroy()
	end

	machine.Parent = parent
	return machine
end

return MachineWorld
