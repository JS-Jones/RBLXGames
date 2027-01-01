--!strict
-- 11_levels: every level builds on the plane with no spawn overlaps, the cake supported; LoadLevel swaps the room;
-- the medal rules; the saved progress rule (validation, only open levels, best medals kept, next level opens).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)
local Levels = require(RS.Shared.Sim.Levels)
local Progress = require(game.ServerScriptService.Server.Game.Progress)

local function rootOf(p: Instance, folder: Instance): Instance
	local cur: Instance = p
	while cur.Parent and cur.Parent ~= folder do
		cur = cur.Parent :: Instance
	end
	return cur
end

test("every level builds cleanly and LoadLevel swaps the room", function()
	local s = Session.new(workspace, Config)
	for n = 1, Levels.Count do
		s:LoadLevel(n)
		expect(s.level == n and s.state == "play", "level " .. n .. " loaded")
		local bad = {}
		for _, d in s.folder:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide and not d.Anchored then
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Include
				op.FilterDescendantsInstances = { s.folder }
				for _, o in workspace:GetPartsInPart(d, op) do
					if o.CanCollide and rootOf(o, s.folder) ~= rootOf(d, s.folder) then
						local pair = rootOf(d, s.folder).Name .. "/" .. d.Name .. " x " .. rootOf(o, s.folder).Name .. "/" .. o.Name
						if not (string.find(pair, "Hand") and string.find(pair, "Chair")) then
							table.insert(bad, pair)
						end
					end
				end
			end
		end
		print(string.format("level %d %s: %d props, overlaps %s", n, Levels.List[n].name, #s.folder:GetChildren(), if #bad == 0 then "none" else table.concat(bad, ", ")))
		expect(#bad == 0, "level " .. n .. " spawn overlaps")
		expect(not s:CakeOnFloor(), "level " .. n .. " cake supported")
		for _, l in s.locks do
			expect(math.abs(l.att.WorldPosition.Z - Config.PlaneZ) < 1e-3, "on the plane")
		end
	end
	s:LoadLevel(Levels.Find("The Good China"))
	expect(#s:FindAll("Teacup") >= 7, "level 2 has the cup towers")
	s:LoadLevel(Levels.Find("Tall Order"))
	expect(s:Find("CakeStand") ~= nil and s:Find("Plate") == nil, "level 3: the cake on a stand")
	s:LoadLevel(Levels.Find("On Castors"))
	expect(s:Find("Rug") == nil and (s:Find("Table") :: Model):FindFirstChild("Castors") ~= nil, "level 4: bare boards, a table on wheels")
	s:LoadLevel(Levels.Find("Hanging Basket"))
	expect(s:Find("Table") == nil and s:Find("Basket") ~= nil, "level 5: the basket, no table")
	local pulls = s.attempt.pulls
	s.rig.onGrab(s:Find("Fork") :: Model)
	expect(s.attempt.pulls == pulls + 1, "level 5: picking up the fork counts as a go")
	s:Step(1 / 60)
	expect(s.state == "play", "level 5 steps without a table or a rug")
	s:LoadLevel(Levels.Find("Sunday Best"))
	expect(s:Find("CakeStand") ~= nil and #s:FindAll("Teacup") == 3, "level 6: the stand and a tower")
	-- 7: a poke with the fork in the hand makes the cat hop; an empty hand doesn't
	s:LoadLevel(Levels.Find("Biscuit"))
	local cat = (s:Find("Cat") :: Model).PrimaryPart :: BasePart
	expect(not s:PokeCat(cat), "no fork, no hop")
	local grip = (s:Find("Fork") :: Model):FindFirstChild("Grip") :: BasePart
	s.rig.hand.CFrame = CFrame.new(grip.Position + Vector3.new(0, 0.4, 0))
	expect(s.rig:Grab(), "took the fork")
	expect(s:PokeCat(cat) and cat.AssemblyLinearVelocity.X > 5, "the cat hops toward him")
	expect(not s:PokeCat(cat) and s.attempt.catPokes == 1, "one hop per rest")
	-- 8: the train's motor turns round at the near end
	s:LoadLevel(Levels.Find("The Birthday Express"))
	local train = s:Find("Train") :: Model
	local drive = (train.PrimaryPart :: BasePart):FindFirstChild("Drive") :: LinearVelocity
	s:StepTrain(0.1)
	expect(drive.LineVelocity > 0, "sets off toward him")
	train:PivotTo(CFrame.new(Config.TrainNear + 0.1, 0.1, Config.PlaneZ))
	s:StepTrain(0.1)
	expect(s.attempt.trips == 1 and s.trainDir == -1, "arrives and turns")
	s:StepTrain(0.1)
	expect(drive.LineVelocity == 0, "waits at the end")
	s.rig.hand.CFrame = CFrame.new((train.PrimaryPart :: BasePart).Position + Vector3.new(1.5, 0.5, 0))
	expect(s.rig:Candidate() ~= train, "the train can't be grabbed")
	-- 9: calm, then the curtain's warning, then the gust
	s:LoadLevel(Levels.Find("The Open Window"))
	local seen = {}
	local old = s.onEvent
	s.onEvent = function(k: string, x: any)
		if k == "gust" then
			table.insert(seen, x)
		end
	end
	for _ = 1, 80 do
		s.now += 0.1
		s:StepGust(0.1)
	end
	s.onEvent = old
	expect(table.concat(seen, ",") == "warn,blow,calm" and s.attempt.gusts == 1, "one gust in 8 s: " .. table.concat(seen, ","))
	local Content = require(RS.Shared.Content)
	for n, lv in Levels.List do
		expect(Content.Levels[n].Name == lv.name and Content.Levels[n].Par == lv.par, "level " .. n .. " name and par match Content")
	end
	s:LoadLevel(99)
	expect(s.level == Levels.Count, "clamped")
	s:Destroy()
end)

test("part-built looks sit on their props and add no physics", function()
	local China = require(RS.Shared.Models.China)
	local Props = require(RS.Shared.Sim.Props)
	local Looks = require(RS.Shared.Sim.Looks)
	for _, kind in China.Kinds do
		local pv = CFrame.new(0, 40, Config.PlaneZ) * CFrame.Angles(0, math.rad(30), 0)
		local m = Props.Build(kind, pv, workspace)
		local root = m.PrimaryPart :: BasePart
		local mass = root.AssemblyMass
		local lo, hi = math.huge, -math.huge
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Hook" then
				local _, s2 = p.CFrame, p.Size
				local h = (math.abs(p.CFrame.XVector.Y) * s2.X + math.abs(p.CFrame.YVector.Y) * s2.Y + math.abs(p.CFrame.ZVector.Y) * s2.Z) / 2
				lo, hi = math.min(lo, p.Position.Y - h), math.max(hi, p.Position.Y + h)
			end
		end
		Looks.props[kind] = function(_m: Model, pivot: CFrame): Instance?
			return China.Skin(kind, pivot)
		end
		Looks.Dress(m, pv)
		Looks.props[kind] = nil
		local look = m:FindFirstChild("Look")
		expect(look ~= nil, kind .. " dressed")
		expect(math.abs(root.AssemblyMass - mass) < 1e-3, kind .. " mass unchanged")
		for _, p in (look :: Instance):GetChildren() do
			local b = p :: BasePart
			expect(not b.CanCollide and b.Massless and not b.Anchored, kind .. " look is for show")
			expect(b.Position.Y > lo - 0.1 and b.Position.Y < hi + 0.1, kind .. " look inside the prop's height: " .. b.Name)
		end
		m:Destroy()
	end
end)

test("Ring Ring: it rings, gives up, tries again; the handset at his ear wins", function()
	local s = Session.new(workspace, Config)
	s:LoadLevel(Levels.Find("Ring Ring"))
	expect(s:Goal() == "ear" and s:Cake() == (s:Find("Handset") :: Model).PrimaryPart, "the handset is the goal")
	expect(((s:Find("PhoneHook") :: Model).PrimaryPart :: BasePart):FindFirstChild("Cord") ~= nil, "on its cord")
	local hp = (s:Find("Handset") :: Model).PrimaryPart :: BasePart
	s.going = "there" -- (the way there is tested in 18_shimmy)
	s.rig:Place(Config.ChairStop, 1)
	s.rig.hand.CFrame = CFrame.new(hp.Position - Vector3.new(0.9, 0, 0))
	expect(s.rig:Candidate() == s:Find("Handset"), "the hand takes the handset")
	s.rig.onGrab(s:Find("Handset") :: Model)
	local seen = { ring = 0, missed = 0, lost = 0, won = 0 }
	s.onEvent = function(k: string)
		if seen[k] then
			seen[k] += 1
		end
	end
	for _ = 1, math.ceil((Config.RingEvery * Config.RingCount + Config.RingPause + 3) * 10) do
		s.now += 0.1
		s:StepRing()
	end
	expect(seen.missed == 1 and seen.ring > Config.RingCount, string.format("rings %d, missed %d", seen.ring, seen.missed))
	local h = s:Find("Handset") :: Model
	h:PivotTo(CFrame.new(3, 0.1, Config.PlaneZ))
	s.touched = true
	s:Step(1 / 60)
	expect(s.state == "play" and seen.lost == 0, "a dropped telephone isn't a lost cake")
	h:PivotTo(CFrame.new(s:PlaneMouth()))
	s:Step(1 / 60)
	h:PivotTo(CFrame.new(s:GoalSpot()))
	for _ = 1, 60 do
		s.now += 0.05
		s:Step(1 / 60)
	end
	expect(s.state == "won" and seen.won == 1, "answered: " .. s.state)
	s:LoadLevel(Levels.Find("The Good China"))
	expect(s.who == "Prudence" and s:Goal() == "mouth", "then it's Prudence's turn")
	s:LoadLevel(1)
	expect(s.who ~= "Prudence", "and back to his own chair")
	local Content = require(RS.Shared.Content)
	expect(#Content.Story == Levels.Count and #Content.Levels == Levels.Count, "a story card for every level")
	for n, st in Content.Story do
		expect(#st.Intro <= 90 and #st.Hook <= 90, "card " .. n .. " fits")
	end
	s:Destroy()
end)

test("Whistle Stop, Catch! and Shut It", function()
	local s = Session.new(workspace, Config)
	local seen: { [string]: number } = {}
	local function listen()
		seen = {}
		s.onEvent = function(k: string)
			seen[k] = (seen[k] or 0) + 1
		end
	end
	-- the kettle: a slow touch does nothing, a poke switches it off
	s:LoadLevel(Levels.Find("Whistle Stop"))
	listen()
	local tine = (s:Find("Fork") :: Model):FindFirstChild("Tines") :: BasePart
	local sw = (s:Find("Kettle") :: Model):FindFirstChild("Switch") :: BasePart
	for _ = 1, 60 do
		s.now += 0.1
		s:StepWhistle()
	end
	expect((seen.whistle or 0) >= 2, "it whistles")
	expect(not s:PokeKettle(tine, sw), "a resting tine doesn't switch it off")
	tine.AssemblyLinearVelocity = Vector3.new(-Config.PokeSwitch * 2, 0, 0)
	expect(s:PokeKettle(tine, sw) and s.goalDone, "a poke does")
	for _ = 1, 60 do
		s.now += 0.05
		s:Step(1 / 60)
	end
	expect(s.state == "won", "quiet: " .. s.state)
	-- the parcels: warned, thrown, dropped; three caught win
	s:LoadLevel(Levels.Find("Catch!"))
	listen()
	local function untilAir()
		for _ = 1, 400 do
			s.now += 0.05
			s:StepCatch()
			if s.parcelWas == "air" then
				return
			end
		end
	end
	untilAir()
	local p = s.parcel :: Model
	expect(seen.windup == 1 and seen.thrown == 1 and (p.PrimaryPart :: BasePart).AssemblyLinearVelocity.X > 5, "thrown toward him after a warning")
	p:PivotTo(CFrame.new(2, 0.4, Config.PlaneZ))
	s:StepCatch()
	expect(seen.dropped == 1 and s.attempt.caught == 0, "on the floor: not caught")
	for i = 1, Config.CatchCount do
		untilAir()
		local root = (s.parcel :: Model).PrimaryPart :: BasePart
		s.rig.hand.CFrame = CFrame.new(root.Position + Vector3.new(0, 0.6, 0))
		expect(s.rig:Grab() and s.rig:Held() == s.parcel, "took parcel " .. i)
		s:StepCatch()
		expect(s.attempt.caught == i, "caught " .. i)
	end
	expect(s.goalDone, "three caught")
	-- the window: a soft knock no, a hard throw yes; books come back
	s:LoadLevel(Levels.Find("Shut It"))
	listen()
	local books = s:FindAll("Book")
	expect(#books == 3 and s:Find("Fork") == nil, "three books, no fork")
	local root = (books[1] :: Model).PrimaryPart :: BasePart
	root.AssemblyLinearVelocity = Vector3.new(-Config.SashSpeed * 0.5, 0, 0)
	expect(not s:HitSash(root) and seen.softhit == 1, "a knock isn't enough")
	root.AssemblyLinearVelocity = Vector3.zero;
	(books[1] :: Model):PivotTo(CFrame.new(-6, 0.3, Config.PlaneZ))
	s.bookSpeed = 0
	for _ = 1, 40 do
		s.now += 0.1
		s:StepThrow()
	end
	expect((seen.bookback or 0) >= 1 and root.Position.X > 2, "the book is back on the stool")
	root.AssemblyLinearVelocity = Vector3.new(-Config.SashSpeed * 2, 0, 0)
	expect(s:HitSash(root) and s.goalDone, "slammed")
	s:LoadLevel(Levels.Find("Hanging Basket"))
	expect(s.who == "Yuzu", "then over to Yuzu's")
	-- the door bell: the tines hold the ring, and pulling it down opens the door
	s:LoadLevel(Levels.Find("Knock Knock"))
	listen()
	local ring = (s:Find("BellRing") :: Model).PrimaryPart :: BasePart
	local fork = s:Find("Fork") :: Model
	local t2 = fork:FindFirstChild("Tines") :: BasePart
	expect(not s:CatchBell(t2, ring), "not without the fork in hand")
	local gr = fork:FindFirstChild("Grip") :: BasePart
	s.rig.hand.CFrame = CFrame.new(gr.Position + Vector3.new(0.4, 0, 0))
	expect(s.rig:Grab() and s:CatchBell(t2, ring) and s.bellRope ~= nil, "the tines hold the ring")
	s.now += 0.5
	s:StepBell()
	s.now += 1.5
	s:StepBell()
	expect(not s.goalDone, "a touch isn't a pull");
	(s:Find("BellRing") :: Model):PivotTo((s:Find("BellRing") :: Model):GetPivot() - Vector3.new(0, Config.BellPull + 0.2, 0))
	s:StepBell()
	expect(s.goalDone and seen.dooropen == 1, "the door opens")
	-- the bath: fruit in the tub counts once, a miss comes back
	s:LoadLevel(Levels.Find("Bath Time"))
	listen()
	local fruit = s:FindAll("Citrus")
	expect(#fruit == 3 and s:Find("Tub") ~= nil, "three fruits and a tub")
	for i, c in fruit do
		(c :: Model):PivotTo(CFrame.new(Config.TubX, 0.4, Config.PlaneZ))
		s:StepToss()
		s:StepToss()
		expect(s.attempt.caught == i, "fruit " .. i .. " counted once")
	end
	expect(s.goalDone, "bath's ready")
	s:Destroy()
end)

test("the house: Prudence's walls, Mortimer's keepsakes", function()
	local House = require(RS.Shared.Models.House)
	expect(House.Keepsakes == Levels.Count, "one keepsake per level")
	local sc = Instance.new("Model")
	local meshes = Instance.new("Folder")
	meshes.Name = "Meshes"
	meshes.Parent = sc
	local wall = Instance.new("MeshPart")
	wall.Name = "WallBack"
	local sa = Instance.new("SurfaceAppearance")
	sa.Parent = wall
	wall.Parent = meshes
	local his = {}
	for _, n in { "WallDecor", "MantelDecor" } do
		local d = Instance.new("MeshPart")
		d.Name = n
		d.Parent = meshes
		table.insert(his, d)
	end
	sc.Parent = workspace
	for _, who in { "Prudence", "Yuzu", "Mortimer" } do
		House.Sync(sc, who, {})
		for _, d in his do
			expect(d.Transparency == (if who == "Mortimer" then 0 else 1), d.Name .. " shows only at Mortimer's, not " .. who)
		end
	end
	House.Sync(sc, "Prudence", {})
	print("wall tint " .. tostring((sa :: any).Color))
	expect((sa :: any).Color ~= Color3.new(1, 1, 1), "the wall is tinted")
	local all = { levels = {} }
	for n = 1, Levels.Count do
		all.levels[tostring(n)] = { served = true }
	end
	House.Sync(sc, "Mortimer", { levels = {} })
	expect((sa :: any).Color == Color3.new(1, 1, 1) and #(sc:FindFirstChild("HouseThings") :: Instance):GetDescendants() == 0, "his own walls, an empty shelf")
	House.Sync(sc, "Mortimer", all)
	local n = #(sc:FindFirstChild("HouseThings") :: Instance):GetDescendants()
	print("keepsake parts " .. n)
	expect(n > 30 and n < 160, "the shelf fills up")
	sc:Destroy()
end)

test("medals", function()
	local a: any = { wobbles = 2, pulls = 3, catches = 2, smashes = 0, cupGrabs = 0, tiltMax = 5, tableStartX = -7.6, tableX = -1, tableMoved = 6.6 }
	local m = Levels.Medals(1, a, Config)
	expect(m.served and m.tidy and m.steady and not m.sneaky, "level 1 by the hook")
	a.wobbles = 0
	expect(Levels.Medals(1, a, Config).sneaky, "level 1 without a wobble")
	a.smashes = 1
	expect(not Levels.Medals(Levels.Find("The Good China"), a, Config).tidy and not Levels.Medals(Levels.Find("The Good China"), a, Config).sneaky, "a smash: not tidy")
	a.smashes, a.pulls = 0, 9
	expect(not Levels.Medals(Levels.Find("The Good China"), a, Config).steady and Levels.Medals(Levels.Find("The Good China"), a, Config).sneaky, "over par; china untouched")
	a.tableMoved = 1
	expect(Levels.Medals(Levels.Find("Tall Order"), a, Config).sneaky, "level 3 straight off the stand")
	a.spears = 0
	expect(not Levels.Medals(Levels.Find("On Castors"), a, Config).sneaky and not Levels.Medals(Levels.Find("Hanging Basket"), a, Config).sneaky, "4 and 5 the plain way")
	a.pulls, a.spears = 1, 1
	expect(Levels.Medals(Levels.Find("On Castors"), a, Config).sneaky and Levels.Medals(Levels.Find("Hanging Basket"), a, Config).sneaky, "one tug; skewered")
end)

test("saved progress: validated, open levels only, best kept, next opens", function()
	local save = { unlocked = 1, levels = {} }
	local good = { served = true, tidy = false, steady = true, sneaky = false }
	expect(not Progress.Apply(save, 2, good, 3, 3), "a locked level is refused")
	expect(not Progress.Apply(save, 1.5, good, 3, 3), "a bad level is refused")
	expect(not Progress.Apply(save, 1, { served = false }, 3, 3), "an unserved result is refused")
	expect(not Progress.Apply(save, 1, good, -1, 3), "bad pulls refused")
	expect(not Progress.Apply(save, 1, { served = true, tidy = "yes" }, 3, 3), "bad medal refused")
	expect(Progress.Apply(save, 1, good, 5, 3) and save.unlocked == 2, "level 1 served opens level 2")
	expect(Progress.Apply(save, 1, { served = true, tidy = true }, 7, 3), "again")
	local l1 = save.levels["1"]
	expect(l1.tidy and l1.steady and l1.bestPulls == 5, "best of every medal kept")
	expect(Progress.Apply(save, 2, good, 4, 3) and Progress.Apply(save, 3, good, 4, 3), "2 and 3")
	expect(save.unlocked == 3, "never past the last level")
end)
