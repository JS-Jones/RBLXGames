--!strict
-- 03_smash: china smashes on a hard velocity change, not on a gentle set-down, not during the spawn grace;
-- shards stay, are capped, and a smashed held cup is let go.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)

local function knock(s: any, m: Model, dv: number): boolean
	local p = m.PrimaryPart :: BasePart
	p.AssemblyLinearVelocity = Vector3.zero
	s.smash:Step(1 / 60, s.now)
	p.AssemblyLinearVelocity = Vector3.new(0, dv, 0)
	local broke = s.smash:Step(1 / 60, s.now)
	return #broke > 0 and m.Parent == nil
end

test("grace: nothing smashes right after a reset", function()
	local s = Session.new(workspace, Config)
	local cup = s:Find("Teacup") :: Model
	expect(not knock(s, cup, 60), "smashed during the grace")
	s:Destroy()
end)

test("hard knock smashes, gentle set-down doesn't", function()
	local s = Session.new(workspace, Config)
	s.now += Config.SmashGrace + 0.1
	local cups = s:FindAll("Teacup")
	expect(not knock(s, cups[1], Config.SmashSpeed * 0.4), "gentle set-down smashed")
	expect(not knock(s, cups[1], Config.SmashSpeed - 1), "just under the threshold smashed")
	expect(knock(s, cups[1], Config.SmashSpeed + 1), "hard knock didn't smash")
	expect(#s.smash.shards == Config.ShardsPerPiece, "shards: " .. #s.smash.shards)
	for _, sh in s.smash.shards do
		expect(sh.Parent == s.folder and sh:GetAttribute("Grab") == nil, "shards stay, for show only (not grabbable)")
	end
	-- a falling drop from the trolley top hits at about sqrt(2 g h): it must smash; a drop from the crate need not
	local vTrolley = math.sqrt(2 * Config.Gravity * Config.TableTopY)
	print(string.format("impact from table top %.1f, from 1 stud %.1f, threshold %d", vTrolley, math.sqrt(2 * Config.Gravity), Config.SmashSpeed))
	expect(vTrolley > Config.SmashSpeed, "a fall from the table top must smash")
	expect(math.sqrt(2 * Config.Gravity * 1.0) < Config.SmashSpeed, "a 1-stud drop must not smash")
	s:Destroy()
end)

test("shards are capped and a smashed held cup is let go", function()
	local s = Session.new(workspace, Config)
	s.now += 5
	local cup = s:Find("Teacup") :: Model
	s.rig.hand.CFrame = CFrame.new((cup.PrimaryPart :: BasePart).Position + Vector3.new(0, 0.6, 0))
	expect(s.rig:Grab() and s.rig:Held() == cup, "grabbed the cup")
	-- the hand's spring can jolt a held cup on a slow frame: never a smash while held
	local p = cup.PrimaryPart :: BasePart
	p.AssemblyLinearVelocity = Vector3.zero
	s.smash:Step(1 / 30, s.now, cup)
	p.AssemblyLinearVelocity = Vector3.new(Config.SmashSpeed * 2, 0, 0)
	expect(#s.smash:Step(1 / 30, s.now, cup) == 0 and cup.Parent ~= nil, "smashed in the hand")
	s.smash:Break(cup)
	s.rig:Step(0)
	expect(s.rig:Held() == nil, "still holding a smashed cup")
	for _ = 1, 30 do
		local m = s:Find("Teacup") or s:Find("Saucer") or s:Find("Teapot") or s:Find("Plate")
		if not m then
			-- rebuild breakables to keep smashing
			s:Reset()
			s.now += 5
			m = s:Find("Teacup")
		end
		s.smash:Break(m :: Model)
	end
	expect(#s.smash.shards <= Config.MaxShards, "shards over the cap: " .. #s.smash.shards)
	s:Destroy()
end)
