--!strict
-- 130 world play (qa-playtester, final QA): the FULL world, meshes in (every dress step run by hand, because
-- headless servers don't run the async dress tasks), against the REAL colliders (CanCollide parts a bird's root
-- collides with: CollisionGroup "Birds", sphere r = RootSize / 2).
--   * World.Build + every dress step finish, the budget holds after the meshes, colliders added by the dress never
--     land on a pad, sill, plot perch or the spawn (a player who joined early would be shoved)
--   * every pad (17) and every sill (12): the bird's body there is clear of colliders; a bot flies in from the front
--     (the Layout LookVector) or from above along a swept sphere; then the real game sees the perch (PerchAt) and
--     the real Mail sees the delivery (a letter to each of the 12 recipients, flown in along the free path)
--   * no pad or sill sits hidden inside a mesh, and nobody important is beyond the soft edge
--   * route sweeps against the colliders: 20 ribbon lanes (floor, middle, top), the 20 NPC routes at Npc.LowY and
--     Npc.HighY (stall -> waypoints -> above the chute -> down), the 10 crumb trails, the 8 thermal columns, the
--     washing ropes, the intro rings path to Pip's sill
--   * pockets: free spots within 18 studs of a pad or sill that are walled on 4 sides and roofed (a bird can wedge)
-- PRINTS every finding with its position; the expectations fail on what would block real play.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Layout = require(RS.Shared.Layout) :: any
local Config = require(RS.Shared.Config) :: any
local Sky = require(RS.Shared.Sky) :: any
local Models = require(RS.Shared.Models) :: any
local MR = require(RS.Shared.MailRules) :: any
local T = Game.Test

local V = Vector3.new
local R = Config.Flight.RootSize / 2

T.boot(1301)
local world = T.world() :: Model
local WM = SSS.Server.World
local WorldMod = require(WM) :: any

-- colliders before the dress (to see what the dress changes under a player who joined early)
local function colliderSet(): { [BasePart]: boolean }
	local s = {}
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			s[d] = true
		end
	end
	return s
end
local before = colliderSet()

local dressed: { [string]: any } = {}
local t0 = os.clock()
for _, step in
	{
		{ "scenery", function()
			return Models.Scenery.loadAll() ~= nil
		end },
		{ "skyUpgrade", function()
			WorldMod.Sky.upgrade(world)
			return true
		end },
		{ "scarecrow", function()
			return WorldMod.Dress.scarecrow(world)
		end },
		{ "ground", function()
			return WorldMod.Dress.ground(world)
		end },
		{ "groundSouth", function()
			return WorldMod.Dress.groundSet(world, require(WM.GroundSouthPlan) :: any, "CountrysideSouth")
		end },
		{ "groundNorth", function()
			return WorldMod.Dress.groundSet(world, require(WM.GroundNorthPlan) :: any, "CountrysideNorth")
		end },
		{ "crumbsby", function()
			return WorldMod.Dress.crumbsby(world)
		end },
		{ "millwhistle", function()
			return (require(WM.Millwhistle) :: any).dress(world)
		end },
		{ "saucerton", function()
			return (require(WM.Saucerton) :: any).dress(world)
		end },
		{ "rindleford", function()
			return (require(WM.Rindleford) :: any).dress(world)
		end },
		{ "gullhaven", function()
			return (require(WM.Gullhaven) :: any).dress(world)
		end },
		{ "edge", function()
			return (require(WM.Edge) :: any).dress(world)
		end },
	} :: { any }
do
	local ok, res = pcall(step[2])
	dressed[step[1]] = if ok then res else ("ERROR " .. tostring(res))
end
local dressSeconds = os.clock() - t0
local after = colliderSet()

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { world }
params.CollisionGroup = "Birds"
params.RespectCanCollide = true
local over = OverlapParams.new()
over.FilterType = Enum.RaycastFilterType.Include
over.FilterDescendantsInstances = { world }
over.CollisionGroup = "Birds"
over.RespectCanCollide = true

local function f(v: Vector3): string
	return string.format("(%d, %d, %d)", math.floor(v.X + 0.5), math.floor(v.Y + 0.5), math.floor(v.Z + 0.5))
end
-- exact geometry (GetPartsInPart with a ball; GetPartBoundsInRadius only checks bounding boxes)
local probe = Instance.new("Part")
probe.Shape = Enum.PartType.Ball
probe.Anchored = true
probe.CanCollide = false
probe.CanQuery = false
probe.CanTouch = false
probe.Transparency = 1
probe.Parent = workspace
local function blockersAt(p: Vector3, r: number): { BasePart }
	probe.Size = Vector3.one * (2 * r)
	probe.CFrame = CFrame.new(p)
	local out = {}
	for _, b in workspace:GetPartsInPart(probe, over) do
		if b.CanCollide then
			table.insert(out, b)
		end
	end
	return out
end
local function names(list: { BasePart }): string
	local t = {}
	for i, b in list do
		if i > 3 then
			table.insert(t, "...")
			break
		end
		table.insert(t, b:GetFullName())
	end
	return table.concat(t, "; ")
end
-- a swept bird body from a to b: nil when free, else the hit
local function sweep(a: Vector3, b: Vector3, r: number?): RaycastResult?
	local d = b - a
	local len = d.Magnitude
	if len < 1e-3 then
		return nil
	end
	local n = math.ceil(len / 900)
	for i = 1, n do
		local p0, p1 = a + d * ((i - 1) / n), a + d * (i / n)
		local hit = workspace:Spherecast(p0, r or R, p1 - p0, params)
		if hit then
			return hit
		end
	end
	return nil
end

-- meshes (visual only, CanQuery false): OBB containment, shrunk so a pad on a roof edge doesn't count
local meshes: { MeshPart } = {}
for _, d in world:GetDescendants() do
	if d:IsA("MeshPart") and d.Transparency < 1 then
		table.insert(meshes, d)
	end
end
local function insideMesh(p: Vector3, shrink: number): MeshPart?
	for _, m in meshes do
		local lp = m.CFrame:PointToObjectSpace(p)
		local h = m.Size * (0.5 * shrink)
		if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z then
			-- big ground / edge meshes contain everything near the ground: only things that stand up
			if m.Size.Y > 3 and m.Size.X < 200 and m.Size.Z < 200 then
				return m
			end
		end
	end
	return nil
end

-- targets: every pad (Sky.pads = the server's perch points) and every recipient sill, with an arrival direction
type Target = { id: string, pos: Vector3, look: Vector3, kind: string, radius: number }
local targets: { Target } = {}
for _, p in Layout.Pads do
	local look = p.cframe.LookVector
	table.insert(targets, { id = p.id, pos = Sky.pads()[p.id] or p.cframe.Position, look = V(look.X, 0, look.Z), kind = "pad", radius = Config.Perch.Radius })
end
for _, rid in MR.recipients() do
	local r = Layout.Recipients[rid]
	local look = r.spot.LookVector
	table.insert(targets, { id = rid, pos = r.sill, look = V(look.X, 0, look.Z), kind = "sill", radius = Config.Letters.SillRadius })
end

-- the approach a bot flies for a target: the first free one of front (50 out, 25 up), above (60 up), 8 compass
-- directions (40 out, 20 up). Returns the start, the free end (as close as the swept body gets) and the name.
local function approach(tg: Target): (Vector3?, Vector3?, string, { string })
	local body = tg.pos + V(0, R + 0.2, 0)
	local tried = {}
	local starts: { any } = {}
	if tg.look.Magnitude > 0.1 then
		table.insert(starts, { "front", body + tg.look.Unit * 50 + V(0, 25, 0) })
	end
	table.insert(starts, { "above", body + V(0, 60, 0) })
	for i = 0, 7 do
		local a = math.rad(45 * i)
		table.insert(starts, { "dir" .. (45 * i), body + V(math.sin(a) * 40, 20, math.cos(a) * 40) })
	end
	for _, s in starts do
		local from = s[2]
		if #blockersAt(from, R) == 0 then
			local hit = sweep(from, body)
			local stop = if hit then from + (body - from).Unit * math.max(0, (hit.Position - from).Magnitude - R - 0.3) else body
			if (stop - tg.pos).Magnitude <= tg.radius - 0.5 then
				return from, stop, s[1], tried
			end
			table.insert(tried, s[1] .. " hit " .. (if hit then hit.Instance:GetFullName() .. " " .. f(hit.Position) else "?"))
		else
			table.insert(tried, s[1] .. " start blocked")
		end
	end
	return nil, nil, "none", tried
end

test("World.Build and every dress step finish; the budget holds with the meshes in", function()
	print(string.format("[130] dress %.1f s", dressSeconds))
	for k, v in dressed do
		print("[130] dress", k, tostring(v))
		expect(v == true, "dress step " .. k .. " -> " .. tostring(v))
	end
	local parts, meshN, unanchored = 0, 0, 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshN += 1
			end
			if not d.Anchored then
				unanchored += 1
			end
		end
	end
	print("[130] BaseParts after dress", parts, "of which MeshParts", meshN, "unanchored", unanchored)
	expect(parts <= 6000, "BaseParts after the dress " .. parts .. " > 6,000")
	expect(unanchored == 0, unanchored .. " unanchored parts after the dress")
	for _, town in (world :: any).Towns:GetChildren() do
		expect(town:GetAttribute("Dressed") == true, town.Name .. " not dressed")
	end
end)

test("the dress never drops a collider onto a pad, sill, plot perch or the spawn (early joiners)", function()
	local added, removed = {}, 0
	for p in after do
		if not before[p] then
			table.insert(added, p)
		end
	end
	for p in before do
		if not after[p] then
			removed += 1
		end
	end
	local gone: { [string]: number } = {}
	for p in before do
		if not after[p] then
			local k = (p.Parent and p.Parent:GetFullName() or "?") .. "." .. p.Name
			gone[k] = (gone[k] or 0) + 1
		end
	end
	for k, n in gone do
		print("[130] collider removed by the dress", k, n)
	end
	print("[130] colliders: before", #(function()
		local t = {}
		for p in before do
			table.insert(t, p)
		end
		return t
	end)(), "added by the dress", #added, "removed", removed)
	local spots: { any } = {}
	for _, tg in targets do
		table.insert(spots, { tg.id, tg.pos + V(0, R + 0.2, 0) })
	end
	for i, p in Layout.Roost.plots do
		table.insert(spots, { "Plot" .. i, p.perch + V(0, R + 0.2, 0) })
	end
	table.insert(spots, { "Spawn", Layout.Spawn.Position + V(0, Config.Birds.SpawnUp, 0) })
	table.insert(spots, { "IntroStart", Layout.Intro.start })
	local bad = {}
	for _, s in spots do
		for _, p in added do
			local lp = p.CFrame:PointToObjectSpace(s[2])
			local h = p.Size / 2 + Vector3.one * (R + 1)
			if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z then
				table.insert(bad, s[1] .. " <- " .. p:GetFullName())
			end
		end
	end
	for _, b in bad do
		print("[130] DRESS COLLIDER ON", b)
	end
	expect(#bad == 0, #bad .. " dress colliders on spots: " .. table.concat(bad, " | "))
end)

test("every pad and sill: body clear, a bot flies in, not hidden in a mesh, inside the edge", function()
	local fails, notes = {}, {}
	for _, tg in targets do
		local body = tg.pos + V(0, R + 0.2, 0)
		local bl = blockersAt(body, R)
		if #bl > 0 then
			table.insert(fails, tg.id .. " body inside " .. names(bl))
		end
		local from, stop, how, tried = approach(tg)
		if not from then
			table.insert(fails, tg.id .. " unreachable: " .. table.concat(tried, ", "))
		else
			if how ~= "front" then
				table.insert(notes, tg.id .. " front blocked, reached from " .. how .. " (" .. table.concat(tried, ", ") .. ")")
			end
			print(string.format("[130] %-22s %-4s reach %-6s end %.1f from the point", tg.id, tg.kind, how, ((stop :: Vector3) - tg.pos).Magnitude))
		end
		-- the top is open (perching from above, the Dive into town)
		local up = workspace:Raycast(body, V(0, 40, 0), params)
		if up then
			table.insert(notes, tg.id .. " roofed at +" .. math.floor(up.Position.Y - body.Y) .. " by " .. up.Instance:GetFullName())
		end
		local m = insideMesh(body, 0.6)
		if m then
			table.insert(notes, tg.id .. " deep inside the box of mesh " .. m:GetFullName() .. " " .. f(m.Size))
		end
		local edge = Layout.Bounds - 30
		if math.abs(tg.pos.X) > edge or math.abs(tg.pos.Z) > edge then
			table.insert(fails, tg.id .. " at the edge " .. f(tg.pos))
		end
	end
	for _, n in notes do
		print("[130] NOTE", n)
	end
	for _, x in fails do
		print("[130] FAIL", x)
	end
	expect(#fails == 0, #fails .. " pad/sill problems: " .. table.concat(fails, " | "))
end)

test("the real game: a bot perches on all 17 pads and delivers to all 12 recipients by flying in", function()
	T.boot(1302)
	local h = T.add("Flyer", { satchel = 3, fledged = true })
	local bad = {}
	for _, p in Layout.Pads do
		if not T.perch(h, p.id) then
			table.insert(bad, "perch " .. p.id .. " -> " .. tostring(h.attrs.PerchAt))
		end
	end
	for _, rid in MR.recipients() do
		local tg
		for _, x in targets do
			if x.id == rid then
				tg = x
			end
		end
		T.boot(1303)
		h = T.add("Flyer" .. rid, { satchel = 3, fledged = true })
		local boardId = if rid == "PostmasterGus" then "Crumbsby.Board" else "Roost.Board"
		T.perch(h, boardId)
		local l = T.offer(h, boardId, { to = rid }, 1)
		local okT, resT = T.take(h, 1)
		if not (okT and resT == "ok") or #T.tube(h) == 0 then
			table.insert(bad, "no letter for " .. rid .. " (" .. tostring(resT) .. ")")
			continue
		end
		local _ = l
		local from, stop = approach(tg)
		if not from then
			table.insert(bad, "no path to " .. rid)
			continue
		end
		T.place(h, from :: Vector3, Vector3.zero)
		T.run(0.1, 0.05)
		T.clear(h)
		local a, b = from :: Vector3, stop :: Vector3
		local n = math.max(2, math.ceil((b - a).Magnitude / 1.5))
		local got = nil
		for k = 1, n do
			local p = a:Lerp(b, k / n)
			T.move(h, p, (b - a).Unit * 30)
			T.run(0.05, 0.05)
			local ev = T.events(h, "delivered")
			if #ev > 0 then
				got = ev[#ev][2]
				break
			end
		end
		if not got then
			-- hover at the end of the free path for a moment
			T.move(h, b, Vector3.zero)
			T.run(0.5, 0.05)
			local ev = T.events(h, "delivered")
			got = if #ev > 0 then ev[#ev][2] else nil
		end
		if not got then
			table.insert(bad, "no delivery to " .. rid .. " (path end " .. string.format("%.1f", (b - tg.pos).Magnitude) .. " from the sill)")
		end
	end
	for _, b in bad do
		print("[130] FAIL", b)
	end
	expect(#bad == 0, table.concat(bad, " | "))
end)

-- route sweeps -------------------------------------------------------------------------------------------------
local function sweepLine(pts: { Vector3 }, r: number, label: string, out: { string }, skipEnds: number?)
	local skip = skipEnds or 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		if skip > 0 then
			local d = (b - a)
			if d.Magnitude <= 2 * skip then
				continue
			end
			if i == 2 then
				a += d.Unit * skip
			end
			if i == #pts then
				b -= d.Unit * skip
			end
		end
		if #blockersAt(a, r) > 0 then
			table.insert(out, label .. " starts inside " .. names(blockersAt(a, r)) .. " at " .. f(a))
		end
		local hit = sweep(a, b, r)
		if hit then
			table.insert(out, label .. " seg " .. (i - 1) .. " hits " .. hit.Instance:GetFullName() .. " at " .. f(hit.Position))
		end
	end
end

test("ribbons (20 lanes, floor / middle / top) are clear of colliders", function()
	local out = {}
	for _, l in Sky.ribbons() do
		for _, y in { l.y0 + R + 0.5, (l.y0 + l.y1) / 2, l.y1 - R - 0.5 } do
			sweepLine({ V(l.a.X, y, l.a.Z), V(l.b.X, y, l.b.Z) }, R, "ribbon " .. l.id .. " y" .. math.floor(y), out)
		end
	end
	for _, x in out do
		print("[130] FAIL", x)
	end
	expect(#out == 0, #out .. " ribbon hits: " .. table.concat(out, " | "))
end)

test("NPC Postbird routes (low and high) are clear of colliders", function()
	local N = Config.Npc
	local pads = Sky.pads()
	local out = {}
	local function cruiseAt(p: Vector3, y: number): Vector3
		return V(p.X, math.max(y, Sky.groundY(p.X, p.Z) + 40), p.Z)
	end
	for _, a in Layout.TownOrder do
		for _, b in Layout.TownOrder do
			if a ~= b then
				for _, y in { N.LowY, N.HighY } do
					local s = pads[a .. ".Stall"]
					local c = pads[b .. ".Chute"]
					local pts = { s + V(0, R + 0.5, 0), cruiseAt(s, y) }
					for _, w in Layout.Waypoints[a][b] do
						table.insert(pts, cruiseAt(w, y))
					end
					table.insert(pts, cruiseAt(c, y))
					table.insert(pts, c + V(0, R + 0.5, 0))
					sweepLine(pts, R, "npc " .. a .. "->" .. b .. " y" .. y, out, 1)
				end
			end
		end
	end
	for _, x in out do
		print("[130] NPC", x)
	end
	-- NPCs are kinematic (they pass through); this is about what players SEE: a Postbird inside the mountain
	expect(#out == 0, #out .. " NPC route hits: " .. table.concat(out, " | "))
end)

test("crumb trails, thermals, washing ropes and the intro path are clear", function()
	local out = {}
	for _, tr in Sky.crumbs() do
		for i, p in tr.pts do
			local bl = blockersAt(p, Config.Crumbs.Radius * 0.5)
			if #bl > 0 then
				table.insert(out, "crumb " .. tr.id .. "#" .. i .. " inside " .. names(bl) .. " " .. f(p))
			end
			if math.abs(p.X) > Layout.Bounds or math.abs(p.Z) > Layout.Bounds then
				table.insert(out, "crumb " .. tr.id .. "#" .. i .. " beyond the edge")
			end
		end
		sweepLine(tr.pts, R, "crumbs " .. tr.id, out)
	end
	for i, th in Layout.Thermals do
		local base = V(th.X, Sky.groundY(th.X, th.Z) + 4, th.Z)
		local hit = sweep(base, V(th.X, Config.Sky.ThermalTop, th.Z), R)
		if hit then
			table.insert(out, "thermal " .. i .. " " .. f(base) .. " capped by " .. hit.Instance:GetFullName() .. " at y" .. math.floor(hit.Position.Y))
		end
	end
	for i, w in Layout.Washing do
		local d = (w.b - w.a)
		local a, b = w.a + d.Unit * 1.5, w.b - d.Unit * 1.5
		local hit = workspace:Raycast(a, b - a, params)
		if hit then
			table.insert(out, "washing " .. i .. " (" .. tostring(w.town) .. ") rope through " .. hit.Instance:GetFullName() .. " " .. f(hit.Position))
		end
		if Layout.isSeaXZ(w.a.X, w.a.Z) or Layout.isSeaXZ(w.b.X, w.b.Z) then
			table.insert(out, "washing " .. i .. " pole in the sea")
		end
	end
	local ip = { Sky.spawn().Position + V(0, Config.Birds.SpawnUp, 0) }
	print("[130] intro spawn", f(ip[1]), "blockers", names(blockersAt(ip[1], R)))
	for _, cf in Layout.Intro.rings do
		table.insert(ip, cf.Position)
	end
	table.insert(ip, Layout.Recipients.GrannyPip.sill + Layout.Recipients.GrannyPip.spot.LookVector * 3)
	sweepLine(ip, R, "intro path", out)
	for _, x in out do
		print("[130] FAIL", x)
	end
	expect(#out == 0, #out .. " route problems: " .. table.concat(out, " | "))
end)

test("big town meshes have a collider inside (no fly-through buildings)", function()
	local ghosts = {}
	local box = Instance.new("Part")
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.Transparency = 1
	box.Parent = workspace
	local checked = 0
	for _, town in (world :: any).Towns:GetChildren() do
		for _, d in town:GetDescendants() do
			if d:IsA("MeshPart") and d.Transparency < 1 then
				local sz = d.Size
				local big = (sz.X >= 12 and sz.Y >= 10) or (sz.Z >= 12 and sz.Y >= 10)
				-- foliage, bunting, cranes and the turning sails are fly-through on purpose
				local soft = string.find(d.Name, "Oak") or string.find(d.Name, "Pine") or string.find(d.Name, "Blossom") or string.find(d.Name, "Bunting") or string.find(d.Name, "Crane") or d.Name == "SailsMesh"
				if big and not soft and sz.X < 150 and sz.Z < 150 then
					checked += 1
					box.Size = sz * 0.5
					box.CFrame = d.CFrame
					local hit = false
					for _, b in workspace:GetPartsInPart(box, over) do
						if b.CanCollide then
							hit = true
							break
						end
					end
					if not hit then
						table.insert(ghosts, d:GetFullName() .. " " .. f(d.Position) .. " size " .. f(sz))
					end
				end
			end
		end
	end
	box:Destroy()
	for _, g in ghosts do
		print("[130] GHOST", g)
	end
	print("[130] big meshes checked", checked, "without a collider", #ghosts)
	expect(#ghosts == 0, #ghosts .. " big meshes a bird flies through: " .. table.concat(ghosts, " | "))
end)

test("no pockets a bird can wedge into near pads and sills", function()
	local dirs = { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1), V(0, 1, 0) }
	local found = {}
	local total = 0
	for _, tg in targets do
		local c = tg.pos + V(0, R + 0.2, 0)
		local n = 0
		local first: Vector3? = nil
		for dx = -18, 18, 3 do
			for dz = -18, 18, 3 do
				for dy = 0, 15, 3 do
					local p = c + V(dx, dy, dz)
					if p.Y > Sky.groundY(p.X, p.Z) + R and #blockersAt(p, R) == 0 then
						local closed = 0
						for _, d in dirs do
							if workspace:Raycast(p, d * (R + 2.5), params) then
								closed += 1
							end
						end
						if closed == #dirs then
							n += 1
							first = first or p
						end
					end
				end
			end
		end
		if n > 0 then
			total += n
			table.insert(found, tg.id .. " x" .. n .. " e.g. " .. f(first :: Vector3))
		end
	end
	for _, x in found do
		print("[130] POCKET", x)
	end
	expect(total <= 6, total .. " wedge pockets: " .. table.concat(found, " | "))
end)

probe:Destroy()
T.boot(1399)
