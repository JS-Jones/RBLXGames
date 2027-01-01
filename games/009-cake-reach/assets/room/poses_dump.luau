--!strict
-- The assembled scene on a real server (world-builder): the room scenery, the props dressed through Sim/Looks exactly
-- like src/client/App does, and Mortimer as the body; posed at rest, then holding the fork at full reach. Prints
-- every visible part as one line for assets/room/assembled.py:
--   P|pose|fullName|class|shape|cf(12)|size(3)|color(3)|transparency|meshId
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Looks = require(RS.Shared.Sim.Looks)
local IK = require(RS.Shared.Sim.IK)
local Session = require(RS.Shared.Sim.Session)
local Room = require(RS.Shared.Models.Room)
local World = require(game.ServerScriptService.Server.World)
local Models = RS.Shared.Models

local function f3(v: Vector3): string
	return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
end

local function dump(tag: string)
	local n = 0
	local lines = {}
	for _, root in { workspace:FindFirstChild("World"), workspace:FindFirstChild("Play") } do
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.99 and d.LocalTransparencyModifier < 0.99 then
					local cf = d.CFrame
					local c = { cf:GetComponents() }
					local cs = {}
					for i = 1, 12 do
						cs[i] = string.format("%.4f", c[i])
					end
					local shape = if d:IsA("Part") then d.Shape.Name else "-"
					local mid = if d:IsA("MeshPart") then d.MeshId else "-"
					table.insert(lines, table.concat({ "P", tag, d:GetFullName(), d.ClassName, shape, table.concat(cs, ","),
						f3(d.Size), f3(Vector3.new(d.Color.R, d.Color.G, d.Color.B)), string.format("%.2f", d.Transparency),
						mid }, "|"))
					n += 1
				end
			end
		end
	end
	for i = 1, #lines, 40 do
		print(table.concat(lines, "\n", i, math.min(#lines, i + 39)))
	end
	print(("DUMP %s parts=%d"):format(tag, n))
end

test("every level dump", function()
	-- the looks, exactly as src/client/App.registerLooks plugs them in
	local RoomM = require(Models.Room)
	for kind, skin in { Rug = "Rug", Cake = "CakeSlice", Plate = "Plate" } do
		Looks.props[kind] = function(m: Model, pivot: CFrame): Instance?
			local root = m.PrimaryPart
			return RoomM.Skin(skin, pivot, if kind == "Rug" and root then root.Size.X else nil)
		end
	end
	for _, kind in { "Chair", "Table", "Fork" } do
		local mod = require(Models:FindFirstChild(kind) :: ModuleScript) :: any
		Looks.props[kind] = function(m: Model, _pivot: CFrame): Instance?
			return mod.Skin(m)
		end
	end
	local China = require(Models.China)
	for _, kind in China.Kinds do
		Looks.props[kind] = function(_m: Model, pivot: CFrame): Instance?
			return China.Skin(kind, pivot)
		end
	end
	local Mortimer = require(Models.Mortimer) :: any
	Looks.body = function(_name: string, parent: Instance): any
		return Mortimer.Build(parent)
	end
	-- load every mesh pack first (server LoadAsset), then build
	local Mesh = require(Models.Mesh) :: any
	for _, k in Mesh.Packs do
		print("PACK " .. k .. " " .. tostring(Mesh.loadNow(k) ~= nil))
	end
	Room.LoadMeshes()
	World.Build()
	local s = Session.new(workspace, Config, "StandIn")
	task.wait(6)
	-- the arm in six places (the hand is put there: test servers don't step physics)
	local spots = { Vector3.new(-5, 0.6, 0), Vector3.new(-5, 5.5, 0), Vector3.new(4.2, 0.6, 0), Vector3.new(4.5, 4, 0), Vector3.new(6, 8.5, 0), Vector3.new(7, 0.6, 0) }
	for i, v in spots do
		local t = IK.clampTarget(s.rig.ik, Vector3.new(v.X, v.Y, Config.PlaneZ))
		s.rig.hand.CFrame = CFrame.new(t)
		for _ = 1, 15 do
			s:PoseBody()
			task.wait(0.05)
		end
		dump("P" .. i)
	end
end)
