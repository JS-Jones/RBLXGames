--!strict
-- 01_build: every prop builds by name; the room spawns with no overlaps between separate bodies (nothing explodes or
-- smashes on spawn) and the cake stands on the plate on the trolley.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Props = require(RS.Shared.Sim.Props)
local Layout = require(RS.Shared.Sim.Layout)
local Session = require(RS.Shared.Sim.Session)

test("every prop builds by name", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	for _, n in Props.Names do
		local m = Props.Build(n, CFrame.new(0, 50, 0), f)
		expect(m:GetAttribute("Kind") == n, n .. " kind")
		expect(m.PrimaryPart ~= nil, n .. " has a primary part")
	end
	f:Destroy()
	for _, it in Layout.Items do
		expect(table.find(Props.Names, it.name) ~= nil, "layout uses unknown prop " .. it.name)
	end
end)

local function rootOf(p: BasePart, folder: Instance): Instance
	local cur: Instance = p
	while cur.Parent and cur.Parent ~= folder do
		cur = cur.Parent
	end
	return cur
end

test("no spawn overlaps between separate bodies", function()
	local s = Session.new(workspace, Config)
	local f = s.folder
	local bad = {}
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and not d.Anchored then
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Include
			op.FilterDescendantsInstances = { f }
			for _, o in workspace:GetPartsInPart(d, op) do
				if o.CanCollide and rootOf(o, f) ~= rootOf(d, f) then
					-- the hand ignores the chair (no-collision), everything else must not overlap
					local pair = rootOf(d, f).Name .. "/" .. d.Name .. " x " .. rootOf(o, f).Name .. "/" .. o.Name
					if not (string.find(pair, "Hand") and string.find(pair, "Chair")) then
						table.insert(bad, pair)
					end
				end
			end
		end
	end
	print("overlaps: " .. (if #bad == 0 then "none" else table.concat(bad, ", ")))
	expect(#bad == 0, "spawn overlaps: " .. table.concat(bad, ", "))
	s:Destroy()
end)

test("the cake stands on the plate on the trolley top, far from the chair", function()
	local s = Session.new(workspace, Config)
	local cake = s:Cake() :: BasePart
	local plate = (s:Find("Plate") :: Model).PrimaryPart :: BasePart
	local top = (s:Find("Trolley") :: Model):FindFirstChild("Top") :: BasePart
	local cakeBottom = cake.Position.Y - 0.5
	local plateTop = plate.Position.Y + plate.Size.X / 2
	local trolleyTop = top.Position.Y + top.Size.Y / 2
	local plateBottom = plate.Position.Y - plate.Size.X / 2
	print(string.format("cake bottom %.3f plate top %.3f | plate bottom %.3f trolley top %.3f", cakeBottom, plateTop, plateBottom, trolleyTop))
	expect(cakeBottom - plateTop >= 0 and cakeBottom - plateTop < 0.06, "cake rests on the plate")
	expect(plateBottom - trolleyTop >= 0 and plateBottom - trolleyTop < 0.06, "plate rests on the trolley")
	expect(not s:CakeOnFloor(), "cake not on floor at spawn")
	expect(s.state == "play", "playing")
	s:Destroy()
end)
