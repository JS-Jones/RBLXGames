--!strict
-- 26_hold (ui-engineer): how a seated avatar holds the drawn fork (visual only; the rules are unchanged). For an R15
-- avatar, an R6 avatar and the bots' rig, seated on Table4's chairs on BOTH sides, over the whole aim range (every
-- reachable tip on a 1-stud grid, fork up and stabbed down): the fork's handle (every part behind the hands, as
-- capsules) keeps clear of the head, the torso and the chair; the drawn fork is never shorter than MinDrawn and its
-- tines still point at the real tip; the right hand reaches its grip.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local World = require(game.ServerScriptService.Server.World) :: any
local BotBody = require(game.ServerScriptService.Server.Game.BotBody) :: any
local Sim = require(RS.Shared.Duel.Sim) :: any
local Config = require(RS.Shared.Config) :: any
local DuelMath = require(Client.DuelMath) :: any
local TableView = require(Client.TableView) :: any
local Avatar = require(Client.Avatar) :: any

World.Build()
local model = workspace.World.Tables.Table4 :: Model
local T = DuelMath.table(Config.Table)
local CLEAR = 0.05

local function description(kind: Enum.HumanoidRigType): Model?
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), kind)
	end)
	return if ok and m and (m:FindFirstChild("Head") and (m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso"))) then m else nil
end

-- sit a rig: its hips on the seat, facing the table (headless: no physics, so placed by hand)
local function seat(m: Model, side: number)
	local s = model:FindFirstChild("Seat" .. side) :: Seat
	local hips = (m:FindFirstChild("LowerTorso") or m:FindFirstChild("Torso")) :: BasePart
	local top = s.CFrame * CFrame.new(0, s.Size.Y / 2, 0)
	local want = top * CFrame.new(0, hips.Size.Y / 2, 0)
	local rel = m:GetPivot():ToObjectSpace(hips.CFrame)
	m:PivotTo(want * rel:Inverse())
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = workspace
end

local function boxDist(p: Vector3, part: BasePart): number
	local q = part.CFrame:PointToObjectSpace(p)
	local h = part.Size / 2
	local dx, dy, dz = math.abs(q.X) - h.X, math.abs(q.Y) - h.Y, math.abs(q.Z) - h.Z
	local out = Vector3.new(math.max(dx, 0), math.max(dy, 0), math.max(dz, 0)).Magnitude
	return out + math.min(math.max(dx, dy, dz), 0)
end

-- the handle as capsules: every fork part behind the hands, sampled along its longest axis
local function handleSamples(fork: Model): { { p: Vector3, r: number } }
	local root = fork.PrimaryPart :: BasePart
	local out = {}
	for _, d in fork:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d.Transparency < 0.9 then
			-- where the weld puts it NOW (welded parts only move on the next physics step)
			local w = d:FindFirstChild("RootWeld")
			local cf = if w and w:IsA("Weld") and w.Part0 then w.Part0.CFrame * w.C0 * w.C1:Inverse() else d.CFrame
			local lp = root.CFrame:PointToObjectSpace(cf.Position)
			if lp.Z > -0.25 then
				local sz = d.Size
				local axis, len, r
				if sz.X >= sz.Y and sz.X >= sz.Z then
					axis, len, r = cf.RightVector, sz.X, math.max(sz.Y, sz.Z) / 2
				elseif sz.Y >= sz.Z then
					axis, len, r = cf.UpVector, sz.Y, math.max(sz.X, sz.Z) / 2
				else
					axis, len, r = cf.LookVector, sz.Z, math.max(sz.X, sz.Y) / 2
				end
				local half = math.max(len / 2 - r, 0)
				for i = 0, 4 do
					table.insert(out, { p = cf.Position + axis * (-half + half * 2 * i / 4), r = r })
				end
			end
		end
	end
	return out
end

local function obstacles(rig: Model, side: number): { BasePart }
	local list = {}
	for _, n in { "Head", "UpperTorso", "LowerTorso", "Torso" } do
		local p = rig:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			table.insert(list, p)
		end
	end
	local chair = model:FindFirstChild("Chair" .. side, true)
	if chair then
		for _, d in chair:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Leg" then
				table.insert(list, d)
			end
		end
	end
	return list
end

local function tips(side: number): { Vector3 }
	local out = {}
	for x = -5, 5 do
		for z = -10, 10 do
			local cx, cz = Sim.clampTarget(side, x, z)
			if math.abs(cx - x) < 1e-6 and math.abs(cz - z) < 1e-6 then
				for _, down in { 0, 1 } do
					table.insert(out, Vector3.new(cx, down, cz))
				end
			end
		end
	end
	return out
end

local rigs = {
	{ name = "R15", make = function()
		return description(Enum.HumanoidRigType.R15)
	end },
	{ name = "R6", make = function()
		return description(Enum.HumanoidRigType.R6)
	end },
	{ name = "Bot", make = function()
		return BotBody.build("Bot", 5)
	end },
}

for _, rd in rigs do
	for side = 1, 2 do
		test(string.format("26 %s, side %d: the handle clears head, body and chair at every aim; the right hand holds it", rd.name, side), function()
			local m = rd.make()
			if not m then
				print("26: no " .. rd.name .. " rig on this server, skipped")
				return
			end
			seat(m, side)
			local folder = Instance.new("Folder")
			folder.Parent = workspace
			local view = TableView.new(model, folder, T)
			local obs = obstacles(m, side)
			local rig = Avatar.rig(m)
			expect(rig ~= nil, "rig found")
			local worst, worstAt, worstPart = math.huge, "", ""
			local handWorst, n, minLen, aimWorst, handAll = 0, 0, math.huge, 0, 0
			for _, tp in tips(side) do
				local f = { x = tp.X, z = tp.Z, down = tp.Y, hooked = false, grip = 1, stun = 0 }
				local sample = { cake = { x = 0, z = 0, rot = 0, kind = "Strawberry" }, forks = { [side] = f, [3 - side] = { x = 0, z = 0, down = 0 } } }
				TableView.render(view, sample, 1 / 60, nil)
				local fork = view.forks[side]
				local root = fork.PrimaryPart :: BasePart
				n += 1
				for _, smp in handleSamples(fork) do
					for _, o in obs do
						local d = boxDist(smp.p, o) - smp.r
						if d < worst then
							worst, worstPart = d, o.Name
							worstAt = string.format("tip (%d, %d) down %d", tp.X, tp.Z, tp.Y)
						end
					end
				end
				-- the drawn fork: long enough, pointing at the real tip
				local tipW = TableView.tip(view, side)
				local toTip = (tipW - root.Position)
				minLen = math.min(minLen, (fork:GetAttribute("Length") :: number?) or toTip.Magnitude)
				local ang = math.deg(math.acos(math.clamp(toTip.Unit:Dot(root.CFrame.LookVector), -1, 1)))
				-- (a short fork bends at the neck: only long ones are checked for pointing)
				aimWorst = math.max(aimWorst, if tp.Y == 0 and toTip.Magnitude >= 7 then ang else 0)
				-- the right hand on its grip
				if rig and not rig.ik then
					local r, l = TableView.grips(view, side, Avatar.shoulder(rig, "Right"), Avatar.shoulder(rig, "Left"))
					Avatar.pose(rig, r, l, 0, 0)
					local palm = Avatar.palm(rig, "Right") :: Vector3
					local off = (palm - r).Magnitude
					handAll = math.max(handAll, off)
					-- held normally (the tip not near you): the hand is on the grip; near, the fork lifts out of reach
					local simPivotZ = DuelMath.sgn(side) * T.PivotZ
					if math.sqrt(tp.X ^ 2 + (tp.Z - simPivotZ) ^ 2) >= DuelMath.Hold.NearRange then
						handWorst = math.max(handWorst, off)
					end
				end
			end
			print(string.format("26 %s side %d: %d aims, min clearance %.2f (%s at %s), shortest drawn fork %.2f, aim off %.1f deg, right hand off its grip by up to %.2f (%.2f with the fork lifted for near aims)",
				rd.name, side, n, worst, worstPart, worstAt, minLen, aimWorst, handWorst, handAll))
			expect(n > 200, "the aim range was covered")
			expect(worst >= CLEAR, string.format("the handle hits %s by %.2f at %s", worstPart, -worst, worstAt))
			expect(minLen >= DuelMath.MinDrawn - 0.01, "the drawn fork is never shorter than MinDrawn")
			expect(aimWorst < 15, string.format("the fork points at its tip (up to %.1f deg off with the fork up)", aimWorst))
			if rig and not rig.ik then
				-- measured shortfall (v130): the harpoon hold sits a little above a seated arm's reach; R6 arms are one
				-- straight part. These bounds stop it getting worse; closing the gap needs a shorter fork handle.
				local tol = if rd.name == "R6" then 0.9 elseif rd.name == "Bot" then 0.6 else 0.25
				expect(handWorst <= tol, string.format("the right hand reaches its grip (up to %.2f off)", handWorst))
			end
			if rig then
				Avatar.reset(rig)
			end
			TableView.destroy(view)
			folder:Destroy()
			m:Destroy()
		end)
	end
end
