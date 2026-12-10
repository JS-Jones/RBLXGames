--!strict
-- 19_wb_stair_walk (world-builder, owner playtest #2 "invisible wall at the stair corner"): walk every line up both
-- staircases to floor 10, round every corner (turn and deck landings, tight and wide), and assert: no step up over
-- 1.5 studs, and no collidable part (visible or invisible) inside the walker's body anywhere on the path.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

test("wb stairs: every route up both sides to floor 10 walks with no jump and no wall", function()
	local World = require(SSS.Server.World)
	local w = World.Build()
	local Models = require(RS.Shared.Models)
	local A = Models.Geo.Anchors
	local S = A.Stairs
	local FC = Models.Geo.FloorCount
	local deckY = Models.Geo.deckY
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { w }
	rp.RespectCanCollide = true
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { w }
	op.RespectCanCollide = true

	-- one walking line per (inner-lane offset, outer-lane offset, turn-landing depth) per side
	local function path(sx: number, offA: number, offB: number, dz: number): { Vector3 }
		local xLow = sx * (S.XDivider + S.XOuter) / 2
		local xA = sx * (S.XDivider - offA)
		local xB = sx * (S.XDivider + offB)
		local pts = { Vector3.new(xLow, 0, A.FootZ + 2), Vector3.new(xLow, 0, A.FootZ), Vector3.new(xLow, deckY(1), S.DeckZ1 - 1) }
		for k = 2, FC do
			local zt = A.turnZ(k)
			table.insert(pts, Vector3.new(xA, deckY(k - 1), S.DeckZ1 - 1))
			table.insert(pts, Vector3.new(xA, 0, zt + dz))
			table.insert(pts, Vector3.new(xB, 0, zt + dz))
			table.insert(pts, Vector3.new(xB, deckY(k), S.DeckZ1 - 1))
		end
		return pts
	end

	-- an exact-geometry probe (GetPartBoundsInBox would use the sloped parts' axis-aligned bounds)
	local probe = Instance.new("Part")
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.Transparency = 1
	probe.Size = Vector3.new(1.6, 4.9, 1.6)
	probe.Parent = workspace
	local fails: { string } = {}
	local samples, maxStep = 0, 0
	for _, sx in { -1, 1 } do
		for _, v in { { 2.5, 2.5, 0.8 }, { 1.5, 1.5, 1.2 }, { 5, 5, 5 }, { 8, 8, 8 }, { 2.5, 7, 3 } } do
			local pts = path(sx, v[1], v[2], v[3])
			local y = 0
			for i = 2, #pts do
				local p, q = pts[i - 1], pts[i]
				local flat = Vector3.new(q.X - p.X, 0, q.Z - p.Z)
				local n = math.max(1, math.ceil(flat.Magnitude / 0.4))
				for j = 1, n do
					local at = Vector3.new(p.X, 0, p.Z) + flat * (j / n)
					local hit = workspace:Raycast(Vector3.new(at.X, y + 3, at.Z), Vector3.new(0, -8, 0), rp)
					local tag = string.format("side %d line %s/%s/%s at (%.1f, %.1f, %.1f)", sx, v[1], v[2], v[3], at.X, y, at.Z)
					if not hit then
						table.insert(fails, "no floor or step > 3: " .. tag)
						break
					end
					local gy = hit.Position.Y
					local up = gy - y
					maxStep = math.max(maxStep, up)
					if up > 1.5 then
						table.insert(fails, string.format("step %.2f (%s) %s", up, hit.Instance:GetFullName(), tag))
					end
					y = gy
					samples += 1
					-- the walker's body: 2 wide, from 1.1 above the floor (a step's worth) to 6.0 (head, with margin)
					probe.CFrame = CFrame.new(at.X, gy + 3.55, at.Z)
					for _, part in workspace:GetPartsInPart(probe, op) do
						table.insert(fails, string.format("blocked by %s (T=%.1f, at %s, size %s) %s", part:GetFullName(), part.Transparency, tostring(part.Position), tostring(part.Size), tag))
					end
				end
				if #fails > 12 then
					break
				end
			end
		end
	end
	probe:Destroy()
	print(string.format("[stair walk] %d samples, biggest step %.2f, %d problems", samples, maxStep, #fails))
	expect(#fails == 0, table.concat(fails, "\n", 1, math.min(#fails, 12)))
end)

test("wb rev 8 world: elements, gates, no jump pieces, solid rings, part budget, anchored", function()
	local World = require(SSS.Server.World)
	local w = World.Build()
	local Layout = require(RS.Shared.Layout)
	local Config = require(RS.Shared.Config)
	local pegs = w:FindFirstChild("Machine") and w.Machine:FindFirstChild("Pegs")
	expect(pegs ~= nil, "Machine.Pegs")
	local want, have = 0, 0
	local byKind: { [string]: number } = {}
	for _, p in Layout.Pegs do
		if not p.gone then
			want += 1
		end
	end
	for _, c in (pegs :: Instance):GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("PegId") then
			have += 1
			local el = c:GetAttribute("Element") or "Peg"
			byKind[el] = (byKind[el] or 0) + 1
		elseif c:GetAttribute("Element") == "PortalExit" then
			byKind.PortalExit = (byKind.PortalExit or 0) + 1
		end
	end
	local kinds = {}
	for k, n in byKind do
		table.insert(kinds, k .. " " .. n)
	end
	table.sort(kinds)
	print("[rev8 world] slots " .. have .. "/" .. want .. ": " .. table.concat(kinds, ", "))
	expect(have == want, ("built slots %d ~= %d"):format(have, want))
	for _, el in { "Bumper", "Spinner", "BouncePad", "GoldPeg", "Splitter", "Portal", "CometPeg", "Vortex", "PortalExit" } do
		expect((byKind[el] or 0) > 0, "no " .. el)
	end
	expect(w:FindFirstChild("Pads") == nil, "Jump Pads still built")
	expect(w:FindFirstChild("JumpSign_W") == nil and w:FindFirstChild("JumpSign_E") == nil, "SUPER JUMP signs still built")
	for _, st in w.Gym:GetChildren() do
		expect(st:GetAttribute("Kind") ~= "Jacks", "Jacks station " .. st.Name)
	end
	local bd = w:FindFirstChild("Backdrop")
	expect(bd and not bd:FindFirstChild("Moon") and not bd:FindFirstChild("Planets") and not bd:FindFirstChild("Stars"), "world moon/planets/stars")
	expect(w:FindFirstChild("Beacon", true) ~= nil, "no TOP Beacon")
	for k = 2, Config.FloorCount do
		for _, s in { "W", "E" } do
			local g = w.Machine.Decks:FindFirstChild(("Lock_%d_%s"):format(k, s))
			expect(g and g:IsA("Model") and g.PrimaryPart and g:FindFirstChild("GateSign"), ("gate %d %s"):format(k, s))
		end
	end
	for k = 1, Config.FloorCount do
		for _, d in w.Machine.Rings[("Ring_%d"):format(k)]:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Segment" or d.Name == "Inner") then
				expect(d.Transparency == 0 and d.Material ~= Enum.Material.Glass, "ring " .. k .. " not solid")
			end
		end
	end
	local parts, loose, glass = 0, 0, 0
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if not d.Anchored then
				loose += 1
			end
			if d.Material == Enum.Material.Glass then
				glass += 1
			end
		end
	end
	print(("[rev8 world] parts %d, unanchored %d, Glass %d"):format(parts, loose, glass))
	expect(parts <= 6000, "parts " .. parts)
	expect(loose == 0, "unanchored " .. loose)
	expect(glass == 0, "Glass material parts " .. glass)
end)
