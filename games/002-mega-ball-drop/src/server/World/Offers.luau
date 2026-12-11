--!strict
--[[
	World/Offers: the rev 10 plaza purchase pieces (owner: world-builder; style.md "Plaza purchase signs"), placed at
	Models/Anchors.Offers. Each has ONE ProximityPrompt "BuyPrompt" (a tap, HoldDuration Theme.Offers.PromptHold, no
	line of sight needed) on its "Face"/"Counter"; purchases open only from that tap (client/Store). Prompt attributes:
	  every prompt      KitAction = "Passes" (client/Store opens the ROBUX store for it)
	  pass signs        Pass = PassKey = "<PassKey>"            (DoubleTickets, DoubleBalls, SpeedCoil, JumpCoil)
	  CarpetSign        Pass = PassKey = "FlyingCarpet"
	  VipRope           Pass = PassKey = "Vip"
	  PassSign_AllFloors (Anchors.Offers.AllFloorsSign)  Pass = PassKey = "AllFloors"
	  TicketBooth       Tab = "tickets"                          (the Ticket packs)
	  DealBoard         Tab = "tickets", Deal = true             (today's pack is the client's / server's to pick)
	  StarterKiosk      Pass = ProductKey = "StarterBundle", Starter = true (the client hides the kiosk outside the
	                    player's 24 h window or once bought)
	The models also carry the same attributes. workspace.World.Offers: PassSign_<Key> x4, TicketBooth, DealBoard,
	StarterKiosk, CarpetSign, VipRope.
	Offers.Build(world): Model
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)

local A = Models.Geo.Anchors.Offers
local R = Content.Robux
local ANCHORED = { anchored = true }

local Offers = {}

local function first(s: string): string
	return (string.split(s, "\n"))[1]
end

local function offer(root: Instance, m: Model, at: CFrame, objectText: string, attrs: { [string]: any })
	m:PivotTo(at)
	local host = m.PrimaryPart :: BasePart
	local p = Instance.new("ProximityPrompt")
	p.Name = "BuyPrompt"
	p.ActionText = R.Prompts.Buy
	p.ObjectText = objectText
	p.HoldDuration = Theme.Offers.PromptHold or 0
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p:SetAttribute("KitAction", "Passes")
	m:SetAttribute("KitAction", "Passes")
	for k, v in attrs do
		p:SetAttribute(k, v)
		m:SetAttribute(k, v)
	end
	p.Parent = host
	m.Parent = root
end

function Offers.Build(world: Model): Model
	local root = Instance.new("Model")
	root.Name = "Offers"
	for key, at in A.PassSigns do
		local info = R.Passes[key]
		offer(root, Models.buildPassSign(key, ANCHORED), at, info and info.Name or key, { Pass = key, PassKey = key })
	end
	offer(root, Models.buildCarpetSign(ANCHORED), A.CarpetSign, R.Passes.FlyingCarpet.Name, { Pass = "FlyingCarpet", PassKey = "FlyingCarpet" })
	offer(root, Models.buildPassSign("AllFloors", ANCHORED), A.AllFloorsSign, R.Passes.AllFloors.Name, { Pass = "AllFloors", PassKey = "AllFloors" })
	offer(root, Models.buildVipRope(ANCHORED), A.VipRope, R.Passes.Vip.Name, { Pass = "Vip", PassKey = "Vip" })
	offer(root, Models.buildTicketBooth(ANCHORED), A.TicketBooth, first(R.Signs.TicketBooth), { Tab = "tickets" })
	offer(root, Models.buildDealBoard(ANCHORED), A.DealBoard, R.Deal.Title, { Tab = "tickets", Deal = true })
	offer(root, Models.buildStarterKiosk(ANCHORED), A.StarterKiosk, R.Starter.Title, { Pass = "StarterBundle", ProductKey = "StarterBundle", Starter = true })
	root.Parent = world
	return root
end

return Offers
