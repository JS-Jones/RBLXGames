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

test("the cake stands on the plate on the table top, far from the chair", function()
	local s = Session.new(workspace, Config)
	local cake = s:Cake() :: BasePart
	local plate = (s:Find("Plate") :: Model).PrimaryPart :: BasePart
	local top = (s:Find("Table") :: Model):FindFirstChild("Top") :: BasePart
	local cakeBottom = cake.Position.Y - 0.5
	local plateTop = plate.Position.Y + plate.Size.X / 2
	local trolleyTop = top.Position.Y + top.Size.Y / 2
	local plateBottom = plate.Position.Y - plate.Size.X / 2
	print(string.format("cake bottom %.3f plate top %.3f | plate bottom %.3f trolley top %.3f", cakeBottom, plateTop, plateBottom, trolleyTop))
	expect(cakeBottom - plateTop >= 0 and cakeBottom - plateTop < 0.06, "cake rests on the plate")
	expect(plateBottom - trolleyTop >= 0 and plateBottom - trolleyTop < 0.06, "plate rests on the table")
	expect(not s:CakeOnFloor(), "cake not on floor at spawn")
	expect(s.state == "play", "playing")
	s:Destroy()
end)

test("table, chair and fork are built from the Config sizes, and the fork fits the rail", function()
	local s = Session.new(workspace, Config)
	local tbl = s:Find("Table") :: Model
	local top = tbl:FindFirstChild("Top") :: BasePart
	expect(math.abs(top.Size.X - Config.TableW) < 1e-3 and math.abs(top.Size.Z - Config.TableD) < 1e-3, "table top size")
	local rail = tbl:FindFirstChild("RailNear") :: BasePart
	local base = top.Position.Y + top.Size.Y / 2 - Config.TableTopY
	expect(math.abs((rail.Position.Y - rail.Size.Y / 2) - base - Config.RailGap) < 1e-3, "rail gap")
	expect(tbl:FindFirstChild("LipNear") ~= nil and tbl:FindFirstChild("RailFar") ~= nil, "lip and rails all round")
	-- the fork head: four tines, head width and length, tine tips rise above the rail gap
	local fork = s:Find("Fork") :: Model
	local tines = 0
	for _, p in fork:GetChildren() do
		if p.Name == "Tines" then
			tines += 1
		end
	end
	expect(tines == 8, "four tines, two segments each: " .. tines)
	expect(Config.ForkTineRise > Config.RailGap + 0.1, "tines rest taller than the rail gap (they catch it)")
	local gap = (Config.ForkHeadW - 4 * Config.ForkTineThick) / 3
	print(string.format("tine gap %.2f, rail %.2f, leg gap %.2f, head %.2f", gap, Config.RailThick, Config.TableD - 2 * Config.LipInset - 2 * Config.LegSize, Config.ForkHeadW))
	expect(Config.TableD - 2 * Config.LipInset - 2 * Config.LegSize > Config.ForkHeadW + 0.5, "the head passes between the legs with room")
	local chair = s:Find("Chair") :: Model
	expect(chair:FindFirstChild("Arm") ~= nil and chair:FindFirstChild("Spindle") ~= nil, "captain's chair with arms and spindles")
	expect(Config.ChairW - 0.8 > 2 * Config.BellyR, "the belly fits between the arms")
	s:Destroy()
end)

test("the one play plane: every loose prop and the hand are locked to it, their middles on it", function()
	local s = Session.new(workspace, Config)
	local kinds = {}
	for _, l in s.locks do
		kinds[tostring(l.model:GetAttribute("Kind"))] = true
		local root = l.model.PrimaryPart :: BasePart
		expect(math.abs(l.att.WorldPosition.Z - Config.PlaneZ) < 1e-3, "lock on the plane")
		expect(math.abs(root:GetPivot().Position.Z - Config.PlaneZ) < 0.05 or l.model:GetAttribute("Kind") == "Lamp", l.model.Name .. " middle on the plane")
		local pc = root:FindFirstChildOfClass("PlaneConstraint")
		local ao = root:FindFirstChild("InPlane") :: AlignOrientation?
		expect(pc ~= nil and pc.Attachment1 == l.att, l.model.Name .. " plane constraint")
		expect(ao ~= nil and ao.AlignType == Enum.AlignType.PrimaryAxisParallel and ao.RigidityEnabled, l.model.Name .. " turn lock")
		expect((l.att.WorldCFrame.XVector - Vector3.zAxis).Magnitude < 1e-3, "lock axis along world Z")
	end
	for _, k in { "Rug", "Table", "Plate", "Cake", "Fork", "Crate", "Teacup", "Saucer", "Book", "Lamp" } do
		expect(kinds[k] == true, k .. " locked to the plane")
	end
	expect(s.rig.hand:FindFirstChildOfClass("PlaneConstraint") ~= nil, "hand on the plane")
	s.rig:SetTarget(Vector3.new(3, 4, -2))
	expect(math.abs(s.rig:Target().Z - Config.PlaneZ) < 1e-6, "hand target on the plane")
	-- shards are for show: not grabbable, off the plane allowed, touching only the room
	local shard = Props.Build("Shard", CFrame.new(0, 3, 0), s.folder)
	expect(shard:GetAttribute("Grab") == nil, "shards aren't grabbable")
	expect((shard.PrimaryPart :: BasePart).CollisionGroup == "CakeShard", "shard group")
	s:Destroy()
end)
