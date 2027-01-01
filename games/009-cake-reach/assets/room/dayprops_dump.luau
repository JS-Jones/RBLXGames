-- dayprops_dump.luau: every DayProps kind and variant, and Biscuit's poses, as P| lines for dayprops.py (see dayprops.sh)
local function f3(v) return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z) end
local function dump(tag, m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local c = { d.CFrame:GetComponents() }
			local cs = {}
			for i = 1, 12 do cs[i] = string.format("%.4f", c[i]) end
			local shape = "Block"
			if d.ClassName == "WedgePart" then shape = "Wedge"
			elseif d.Shape then shape = d.Shape.Name end
			local sm = d:FindFirstChildOfClass("SpecialMesh")
			if sm and sm.MeshType.Name == "Sphere" then shape = "Ball" end
			print(table.concat({ "P", tag, d.Name, d.ClassName, shape, table.concat(cs, ","), f3(d.Size),
				f3(Vector3.new(d.Color.R, d.Color.G, d.Color.B)), string.format("%.2f", d.Transparency), d.Material.Name }, "|"))
		end
	end
end
local ONLY = ONLY_KINDS
for _, k in DayProps.Kinds do
	if ONLY == nil or ONLY[k] then
		local n = DayProps.Variants[k] or 1
		for v = 1, n do
			local m = DayProps.Build(k, v)
			local cnt = 0
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then cnt += 1 end end
			print(("COUNT|%s|%d|%d"):format(k, v, cnt))
			dump(k .. (n > 1 and tostring(v) or ""), m)
			if k == "Biscuit" then
				for _, st in { "run", "leap", "sit", "nap", "stare" } do
					for _, tt in (st == "run" and { 0, 0.08 } or { 0.3 }) do
						DayProps.PoseCat(m, st, tt, -1)
						dump("Cat_" .. st .. (st == "run" and tostring(tt) or ""), m)
					end
				end
				DayProps.PoseCat(m, "run", 0.05, 1)
				dump("Cat_run_right", m)
			elseif k == "Door" then
				m:PivotTo(CFrame.Angles(0, math.pi / 2, 0))
				dump("Door_front", m)
			end
		end
	end
end
