--!strict
-- The assembled scene on a real server (world-builder): the room scenery, the props dressed through Sim/Looks exactly
-- like src/client/App does, and Mortimer as the body; posed at rest, then holding the fork at full reach. Prints
-- every visible part as one line for assets/room/assembled.py:
--   P|pose|fullName|class|shape|cf(12)|size(3)|color(3)|transparency|meshId
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Looks = require(RS.Shared.Sim.Looks)
local Session = require(RS.Shared.Sim.Session)
local Driver = require(RS.Shared.Sim.Driver)
local IK = require(RS.Shared.Sim.IK)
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

test("assembled scene dump", function()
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
	local d = Driver.new(s)
	local t0 = os.clock()
	while os.clock() - t0 < 25 do
		local sc = (workspace:FindFirstChild("World") :: Model):FindFirstChild("Scenery") :: Model
		if sc:GetAttribute("Meshes") and s.body and s.body.mesh then
			break
		end
		task.wait(0.5)
	end
	d:wait(2.5)
	print("MESHES room=" .. tostring(((workspace:FindFirstChild("World") :: Model):FindFirstChild("Scenery") :: Model)
		:GetAttribute("Meshes")) .. " body=" .. tostring(s.body and s.body.mesh))
	dump("rest")
	-- pick the fork up by its handle and reach as far toward the cake as he can
	local fork = s:Find("Fork") :: Model
	local grip = fork:FindFirstChild("Grip") :: BasePart
	local plane = function(v: Vector3): Vector3
		return Vector3.new(v.X, v.Y, Config.PlaneZ)
	end
	local p = grip.Position
	for k = 0, 40 do
		local q = grip.CFrame:PointToWorldSpace(Vector3.new(-grip.Size.X / 2 + 1.0 + 0.2 * k, 0, 0))
		local want = plane(q + Vector3.new(0, 0.55, 0))
		if (IK.clampTarget(s.rig.ik, want) - want).Magnitude < 0.1 then
			p = q
			break
		end
	end
	d:moveTo(plane(p + Vector3.new(0, 2, 0)), 12, 4)
	local got = false
	for _, dy in { 0.55, 0.35, 0.2, 0.75 } do
		d:moveTo(plane(p + Vector3.new(0, dy, 0)), 5, 3)
		d:wait(0.3)
		got = d:grab() and s.rig:Held() == fork
		if got then
			break
		end
		d:release()
	end
	print("HAND " .. tostring(s.rig:Target()) .. " grip " .. tostring(grip.Position) .. " p " .. tostring(p))
	print("GRAB " .. tostring(got) .. " held=" .. tostring(s.rig:Held() and s.rig:Held():GetAttribute("Kind")))
	d:moveTo(Vector3.new(-9, 4.6, Config.PlaneZ), 8, 5)
	d:wait(1.0)
	dump("reach")
	d:stop()
end)
