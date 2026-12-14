--!strict
-- Gameplay-engineer smoke test: both hero GLBs LoadAsset on a real server with every node the code poses, and the
-- pigeon mesh dresses the rig (contract §4.1, §8). Yields up to ~12 s per mesh.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Assets = require(SSS.Server.Game.Assets) :: any

local NODES = {
	Pigeon = { "Body", "Head", "WingL", "WingR", "Tail" },
	Turret = { "Base", "Ring", "Head", "Radar", "Mount", "Barrel" },
}

for key, nodes in NODES do
	test("mesh " .. key .. ": LoadAsset gives every node, model space", function()
		local m = Assets.loadNow(key)
		expect(m ~= nil, key .. " failed to load (status " .. tostring(Assets.status(key)) .. ")")
		local names = {}
		for _, c in m:GetChildren() do
			table.insert(names, c.Name)
		end
		print(key .. " nodes: " .. table.concat(names, ","))
		for _, n in nodes do
			local p = m:FindFirstChild(n)
			expect(p ~= nil and p:IsA("MeshPart"), key .. " missing node " .. n)
		end
		local ref = if key == "Pigeon" then m.Body else m.Base
		local want = if key == "Pigeon" then Vector3.new(0, 1.671, 0.072) else Vector3.new(0, 1.18, 0)
		expect((ref.Position - want).Magnitude < 0.3, key .. " centre " .. tostring(ref.Position))
		if key == "Pigeon" then
			expect(m.Head.Position.Z < m.Tail.Position.Z, "pigeon faces -Z")
		else
			expect(m.Barrel.Position.Z < m.Base.Position.Z - 5, "turret barrel faces -Z")
		end
	end)
end

test("mesh pigeon dresses the StarterCharacter", function()
	local Game = require(SSS.Server.Game) :: any
	Game.Test.boot(5)
	if Assets.status("Pigeon") ~= "mesh" then
		Assets.folder():SetAttribute("Status_Pigeon", "mesh")
	end
	local Character = require(SSS.Server.Game.Character) :: any
	local sc = game:GetService("StarterPlayer").StarterCharacter:Clone()
	sc.Parent = workspace
	sc:PivotTo(CFrame.new(0, 60, 0))
	Character.dress(sc)
	local look = sc:FindFirstChild("Look")
	expect(look and look:FindFirstChild("Body") and look.Body:IsA("MeshPart"), "mesh look")
	expect(math.abs(look.Body.Position.Y - (60 - 1.3 + 1.671)) < 0.3, "body height " .. look.Body.Position.Y)
	sc:Destroy()
	expect(RS.Assets:FindFirstChild("Pigeon") ~= nil, "Assets.Pigeon")
end)
