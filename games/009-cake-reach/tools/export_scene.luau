--!strict
-- export_scene: dumps the room exactly as Session builds it (every part's shape, size, CFrame, physical properties,
-- which body it belongs to) plus Config, as JSON between markers. tools/export_scene.py runs it on a real server
-- and writes tools/scene.json, the single source for the offline MuJoCo mirror (tools/mirror.py).
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)

test("export scene", function()
	local s = Session.new(workspace, Config)
	local bodies = {}
	local function partInfo(p: BasePart)
		local cp = p.CurrentPhysicalProperties
		local shape = "Block"
		if p:IsA("WedgePart") then
			shape = "Wedge"
		elseif p:IsA("Part") then
			shape = (p :: Part).Shape.Name
		end
		return {
			name = p.Name, shape = shape, size = { p.Size.X, p.Size.Y, p.Size.Z },
			cf = { p.CFrame:GetComponents() }, density = cp.Density, friction = cp.Friction,
			frictionWeight = cp.FrictionWeight, elasticity = cp.Elasticity, anchored = p.Anchored,
			canCollide = p.CanCollide, mass = p.Mass,
		}
	end
	for _, m in s.folder:GetChildren() do
		if m:IsA("Model") and m.Name ~= "Body" then
			local parts = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, partInfo(d))
				end
			end
			local rope = nil
			for _, d in m:GetDescendants() do
				if d:IsA("RopeConstraint") then
					local a0 = d.Attachment0 :: Attachment
					local a1 = d.Attachment1 :: Attachment
					rope = { length = d.Length, a = { a0.WorldPosition.X, a0.WorldPosition.Y, a0.WorldPosition.Z }, b = { a1.WorldPosition.X, a1.WorldPosition.Y, a1.WorldPosition.Z }, bPart = (a1.Parent :: Instance).Name }
				end
			end
			table.insert(bodies, { name = m.Name, kind = m:GetAttribute("Kind"), grab = m:GetAttribute("Grab"), breakable = m:GetAttribute("Breakable") == true, parts = parts, rope = rope })
		elseif m:IsA("BasePart") and m.Name == "Hand" then
			table.insert(bodies, { name = "Hand", kind = "Hand", parts = { partInfo(m) } })
		end
	end
	local cfg = {}
	for k, v in Config do
		if type(v) == "number" then
			cfg[k] = v
		end
	end
	print("SCENE_JSON_BEGIN" .. HttpService:JSONEncode({ bodies = bodies, config = cfg, mouth = { s:Mouth().X, s:Mouth().Y, s:Mouth().Z } }) .. "SCENE_JSON_END")
	s:Destroy()
end)
