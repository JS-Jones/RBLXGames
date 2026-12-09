--!strict
--[[
	World/Machine: assembles workspace.World.Machine from the Models builders (owner: world-builder).
	Anchors (contract §5): Machine.Pegs.Peg_<id>, Machine.Kickers.Kicker_<id>, Machine.Bins.Bin_<1..11>
	(+ Bins.Dividers), Machine.JackpotBin (PrimaryPart Cup), Machine.GoldRing (PrimaryPart Ring, child RingGuide),
	Machine.Glass, Machine.Decks.Deck_<1..3>, Machine.Decks.Lock_<2..3>, Machine.Signs.TitleSign / JackpotSign,
	Machine.Fountain. Everything anchored.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models") :: ModuleScript)

local MachineWorld = {}

local ANCHORED = { anchored = true }

-- moves every child of `from` into `to` (keeps welds; everything is anchored anyway)
local function lift(from: Instance, to: Instance)
	for _, child in from:GetChildren() do
		child.Parent = to
	end
	from:Destroy()
end

function MachineWorld.Build(parent: Instance): Model
	local machine = Instance.new("Model")
	machine.Name = "Machine"

	local cabinet = Models.buildCabinet(ANCHORED)
	local base = cabinet.PrimaryPart
	cabinet.PrimaryPart = nil
	lift(cabinet, machine)
	machine.PrimaryPart = base

	Models.buildPegs(ANCHORED).Parent = machine
	Models.buildKickers(ANCHORED).Parent = machine
	Models.buildBins(ANCHORED).Parent = machine
	Models.buildJackpotBin(ANCHORED).Parent = machine
	Models.buildGoldRing(ANCHORED).Parent = machine

	local decks = Instance.new("Model")
	decks.Name = "Decks"
	for d = 1, 3 do
		local rail = Models.buildDropRail(d, ANCHORED)
		rail.PrimaryPart = nil
		lift(rail, decks)
	end
	decks.Parent = machine

	machine.Parent = parent
	return machine
end

return MachineWorld
