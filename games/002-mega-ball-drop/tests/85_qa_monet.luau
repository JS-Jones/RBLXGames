--!strict
-- 85_qa_monet (qa-playtester, round 4, rev 7): what the engineer's 21_ge_monet doesn't cover. Player-visible state for
-- passes and tools, Carpet exploits (remote args, the real-HRP "where" check, death / leave mid-flight), a coil jump
-- across the 16-stud stair barriers (geometry), invite anti-abuse, Ticket packs credited raw with every boost on,
-- the tally = payout with passes, the scaled Daily (GDD §10), the pass stand icons and the rev 7 Content keys.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local Players = require(SSS.Server.Game.Players) :: any

local G = "PurchaseGranted"

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, speed: number?, strength: number?, id: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	if speed then
		T.setLevel(h, "speed", speed)
	end
	if strength then
		T.setLevel(h, "strength", strength)
	end
	return h
end

local function dummy(p: any, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "QADummy"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.Transparency = 1
	hrp.Position = pos
	hrp.Parent = m
	Instance.new("Humanoid").Parent = m
	m.PrimaryPart = hrp
	m.Parent = workspace
	p.char = m
	return m
end

test("qa4 passes/tools state: Pass_ + Tool_ attributes, GameState, boost, VIP items, coil WalkSpeed/JumpHeight, toggle saved", function()
	T.start()
	local h = vet("Buyer", 65, 5, -8101)
	local p = T.P(h)
	local char = dummy(p, Vector3.new(0, 3, 70))
	local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
	Players.applyWalk(p)
	local w0, j0 = hum.WalkSpeed, hum.JumpHeight
	for key in Config.Monetization.Passes do
		expect(Kit.Handles.getAttr(h, "Pass_" .. key) == false, "Pass_" .. key .. " starts false")
	end
	-- a toggle without the pass does nothing
	T.tool(h, "SpeedCoil", true)
	expect(Kit.Handles.getAttr(h, "Tool_SpeedCoil") == false and hum.WalkSpeed == w0, "Tool without the pass")
	for key in Config.Monetization.Passes do
		T.setPass(h, key, true)
		expect(Kit.Handles.getAttr(h, "Pass_" .. key) == true, "Pass_" .. key)
	end
	local st = Game.state(h)
	local n = 0
	for _ in st.passes or {} do
		n += 1
	end
	expect(n == 7, "GameState.passes " .. n)
	expect(st.tools and st.tools.SpeedCoil == true and st.tools.JumpCoil == true and st.tools.AutoPour == true, "tools default ON")
	expect(Kit.Handles.getAttr(h, "Tool_SpeedCoil") == true and Kit.Handles.getAttr(h, "VIP") == true, "Tool_ + VIP attrs")
	expect(Kit.Shop.owns(h, "skin_vipgold") and Kit.Shop.owns(h, "trail_golddust"), "VIP items")
	expect(math.abs(T.boost(h) - 2 * 1.1) < 1e-9 and math.abs((st.boost or 0) - 2.2) < 1e-9, "boost 2.2: " .. tostring(st.boost))
	expect(#T.outbox(h, "Purchase") == 7, "Purchase events")
	print(("qa4 coils: WalkSpeed %.1f -> %.1f (cap %d), JumpHeight %.1f -> %.1f"):format(w0, hum.WalkSpeed, Config.Tools.SpeedCap, j0, hum.JumpHeight))
	expect(hum.WalkSpeed == math.min(Config.Tools.SpeedCap, w0 * Config.Tools.SpeedMult), "Speed Coil WalkSpeed")
	expect(math.abs(hum.JumpHeight - Config.Tools.BaseJumpHeight * Config.Tools.JumpMult) < 1e-6, "Jump Coil JumpHeight")
	T.run(1)
	T.tool(h, "SpeedCoil", false)
	T.tool(h, "JumpCoil", false)
	expect(Kit.Handles.getAttr(h, "Tool_SpeedCoil") == false and hum.WalkSpeed == w0 and math.abs(hum.JumpHeight - j0) < 1e-6, "toggles off")
	expect(Game.state(h).tools.SpeedCoil == false, "GameState follows the toggle")
	char:Destroy()
	p.char = nil
	T.leave(h)
	local h2 = vet("Buyer", 65, 5, -8101)
	T.setPass(h2, "SpeedCoil", true)
	expect(Kit.Handles.getAttr(h2, "Tool_SpeedCoil") == false, "the OFF toggle is saved across rejoin")
	expect(Kit.Shop.owns(h2, "skin_vipgold"), "VIP skin stays owned")
	noErrors()
end)

test("qa4 carpet exploits: remote args, no pass, real-HRP location, cooldown, death and leave mid-flight", function()
	T.start()
	local h = vet("Carpeter", 27, 5) -- top floor 6
	local p = T.P(h)
	local bad = {}
	for _, a in { 0, 11, -1, 1.5, "3", 1e9, 0 / 0 } do
		local ok = Kit.Test.remote(h, "Carpet", a)
		if ok then
			table.insert(bad, tostring(a))
		end
		T.step(1)
	end
	expect(#bad == 0, "Carpet accepted args: " .. table.concat(bad, ","))
	local ok0, r0 = Kit.Test.remote(h, "Carpet", 3)
	expect(ok0 and type(r0) == "table" and r0.reason == "pass", "no pass: " .. tostring(r0 and r0.reason))
	T.setPass(h, "FlyingCarpet", true)
	-- the real-player path: the HRP decides where you are (fakes can't pass `where` through the remote)
	local function asReal(pos: Vector3, floor: number): any
		local char = dummy(p, pos)
		h.fake = false
		local okc, res = pcall(T.Ctx.sys.Tools.carpet, p, floor, "pile")
		h.fake = true
		char:Destroy()
		p.char = nil
		return if okc then res else { ok = false, reason = "error " .. tostring(res) }
	end
	local mid = asReal(Vector3.new(-60, 150, -40), 6)
	expect(not mid.ok and mid.reason == "where", "mid-air next to the tower: " .. tostring(mid.reason))
	local pad5 = asReal(Layout.Pads.W[5] + Vector3.new(0, 3, 0), 6)
	expect(not pad5.ok and pad5.reason == "empty", "teleported onto pad 5 with no stack: " .. tostring(pad5.reason))
	local far = asReal(Vector3.new(0, 3, 90), 6)
	expect(not far.ok and far.reason == "where", "spawn is not a carpet point: " .. tostring(far.reason))
	local pile = asReal(Layout.Pile.Center + Vector3.new(3, 3, 0), 6)
	expect(pile.ok and p.carry > 0, "at the Pile: picks up and flies: " .. tostring(pile.reason))
	expect(Kit.Handles.getAttr(h, "CarpetT0") > 0 and Kit.Handles.getAttr(h, "CarpetTo") == 6, "Carpet attrs")
	-- death mid-flight: no landing afterwards, stack returned, attrs cleared
	T.step(0.5)
	T.Ctx.sys.Trips.returnStack(p, "death")
	T.run(Config.Tools.CarpetTime + 0.5)
	print(("qa4 carpet death mid-flight: CarpetT0 %s, deck %d, carry %d"):format(tostring(Kit.Handles.getAttr(h, "CarpetT0")), p.deck, p.carry))
	expect(Kit.Handles.getAttr(h, "CarpetT0") == 0 and p.deck == 0 and p.carry == 0, "death mid-flight clears the carpet")
	-- cooldown, spam
	local cd = T.carpet(h, 2, "pile")
	expect(not cd.ok and cd.reason == "cooldown", "cooldown after a flight: " .. tostring(cd.reason))
	T.run(Config.Tools.CarpetCooldown)
	local spam, lim = 0, 0
	for _ = 1, 20 do
		local okS, rS = Kit.Test.remote(h, "Carpet", 2)
		if okS then
			spam += 1
		elseif rS == "limited" then
			lim += 1
		end
	end
	expect(lim > 0, "Carpet remote not rate limited")
	-- leave mid-flight
	T.run(Config.Tools.CarpetCooldown)
	local l = vet("CarpetLeaver", 27, 5)
	T.setPass(l, "FlyingCarpet", true)
	expect(T.carpet(l, 4, "pile").ok, "flight")
	T.step(0.5)
	T.leave(l)
	T.run(Config.Tools.CarpetTime + 1)
	print(("qa4 carpet spam: %d accepted, %d limited"):format(spam, lim))
	noErrors()
end)

test("qa4 barriers: a Jump Coil jump (10.8) can't cross a stair divider to a higher flight (geometry, both sides)", function()
	local World = require(SSS.Server.World)
	local w = World.Build()
	local Anchors = require(RS.Shared.Models.Anchors) :: any
	local JUMP = Config.Tools.BaseJumpHeight * Config.Tools.JumpMult
	local BODY = 5
	local report = {}
	for _, side in { "W", "E" } do
		local sx = if side == "W" then -1 else 1
		local xDiv = sx * Anchors.Stairs.XDivider
		local blockers = {}
		for _, d in (w :: any).Stairs[side]:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide then
				local cf, sz = d.CFrame, d.Size
				-- world AABB
				local ex = math.abs(cf.RightVector.X) * sz.X + math.abs(cf.UpVector.X) * sz.Y + math.abs(cf.LookVector.X) * sz.Z
				if math.abs(cf.Position.X - xDiv) <= ex / 2 + 0.01 then
					table.insert(blockers, d)
				end
			end
		end
		local function blocked(pt: Vector3): boolean
			for _, b in blockers do
				local o = b.CFrame:PointToObjectSpace(pt)
				local s = b.Size / 2
				if math.abs(o.X) <= s.X and math.abs(o.Y) <= s.Y and math.abs(o.Z) <= s.Z then
					return true
				end
			end
			return false
		end
		local flights = Anchors.flights(sx)
		local function surfaces(lane: string, z: number): { number }
			local out = {}
			for _, g in flights do
				if g.lane == lane then
					local z1 = g.z0 + g.dir * g.run
					local lo, hi = math.min(g.z0, z1), math.max(g.z0, z1)
					if z >= lo and z <= hi then
						table.insert(out, g.y0 + g.rise * math.abs(z - g.z0) / g.run)
					end
				end
			end
			return out
		end
		local holes, checks = {}, 0
		for fi, f in flights do
			local other = if f.lane == "I" then "O" else "I"
			local z1 = f.z0 + f.dir * f.run
			local lo, hi = math.min(f.z0, z1) + 1, math.max(f.z0, z1) - 1
			local z = lo
			while z <= hi do
				local s = f.y0 + f.rise * math.abs(z - f.z0) / f.run
				for _, yo in surfaces(other, z) do
					if yo > s + 1 and yo <= s + JUMP then
						-- can a body (BODY tall, ~2 wide) cross the divider at a bottom height b with yo <= b <= s + JUMP?
						local b = yo
						while b <= s + JUMP do
							checks += 1
							local clear = true
							for dz = -1, 1 do
								for dy = 0, BODY, 1 do
									if blocked(Vector3.new(xDiv, b + dy, z + dz)) then
										clear = false
										break
									end
								end
								if not clear then
									break
								end
							end
							if clear then
								table.insert(holes, ("%s flight %d z %.0f: from %.1f up to %.1f"):format(side, fi, z, s, yo))
								break
							end
							b += 0.5
						end
					end
				end
				z += 1
			end
			task.wait()
		end
		table.insert(report, ("%s: %d blockers on the divider, %d reachable higher-lane crossings tested, %d open"):format(side, #blockers, checks, #holes))
		expect(#holes == 0, "coil jump crosses the divider: " .. table.concat(holes, " | ", 1, math.min(#holes, 5)))
	end
	print("qa4 barriers (jump " .. JUMP .. "): " .. table.concat(report, " | "))
	-- deck front barrier height vs the coil jump
	local deck = (w :: any).Machine.Decks:FindFirstChild("Deck_3")
	local bar = deck and deck:FindFirstChild("Barrier", true)
	expect(bar and bar.Size.Y >= 16 and bar.Size.Y > JUMP + BODY, "deck barrier height")
end)

test("qa4 invites anti-abuse: garbage join data, stay across sessions, second inviter, raw rewards with x2 Tickets, 25% cap", function()
	T.start()
	local inviter = vet("Host", 1, 1, -8201)
	T.setPass(inviter, "DoubleTickets", true)
	T.setPass(inviter, "Vip", true)
	local P = T.P
	local Inv = T.Invites
	-- garbage / hostile join data never errors and never registers
	local g = T.addFake("Garbage", -8202)
	local cases: { any } = { 1, "x", {}, { ReferredByPlayerId = "abc" }, { ReferredByPlayerId = 0 }, { ReferredByPlayerId = 0 / 0 },
		{ ReferredByPlayerId = 1.5 }, { LaunchData = "{bad json" }, { LaunchData = string.rep("a", 500) },
		{ LaunchData = '{"inviter":"-8201"}' }, { LaunchData = '{"inviter":1e400}' } }
	local reg = 0
	for _, jd in cases do
		local ok, res = pcall(Inv.fromJoinData, P(g), jd, function()
			return true
		end)
		expect(ok, "fromJoinData errored on " .. tostring(jd))
		if res then
			reg += 1
		end
	end
	print(("qa4 invites: %d of %d hostile join payloads registered (LaunchData from a friend with a string id may count)"):format(reg, #cases))
	-- stay is cumulative across sessions; paid once
	local n = T.addFake("Newcomer", -8203)
	T.setPass(n, "DoubleTickets", true)
	expect(T.invite(inviter, n, { secs = 100 }), "registered")
	T.leave(n)
	n = T.addFake("Newcomer", -8203)
	T.setPass(n, "DoubleTickets", true)
	expect(not P(n).wasNew, "rejoin is not new")
	expect(not T.invite(T.addFake("Other", -8204), n, {}), "a second inviter can't take over")
	local b0 = Kit.Currency.balance(inviter)
	T.run(Config.Invite.Stay - 100 + 5, 1)
	local gift = Kit.Currency.balance(n)
	local got = Kit.Currency.balance(inviter) - b0
	print(("qa4 invites: gift %d (x2 pass on), inviter reward %d (x2 + VIP on), bonus %d%%"):format(gift, got, Inv.percent(P(inviter))))
	expect(gift == Config.Invite.Gift, "gift is raw")
	expect(got == Config.Invite.Base, "reward is raw (no x2 / VIP)")
	expect(Kit.Handles.getAttr(inviter, "InviteBonus") == Config.Invite.PerFriend, "InviteBonus attribute")
	-- the bonus caps at 25% however many friends
	T.data(inviter).invites = 12
	expect(Inv.percent(P(inviter)) == Config.Invite.Cap, "cap 25%")
	expect(math.abs(T.boost(inviter) - 2 * 1.1 * 1.25) < 1e-9, "boost 2 x 1.1 x 1.25")
	-- an alt-farm check: what one invited account is worth to a rich inviter
	local rich = vet("Rich", 1, 1, -8205)
	T.data(rich).last10 = { 1e6, 1e6, 1e6 }
	local rb0 = Kit.Currency.balance(rich)
	local alt = T.addFake("Alt", -8206)
	T.invite(rich, alt, { secs = Config.Invite.Stay + 1 })
	print(("qa4 invites: one 3-minute alt pays a 1M-average inviter %d Tickets (DailyCap %d/day)"):format(
		Kit.Currency.balance(rich) - rb0, Config.Invite.DailyCap))
	noErrors()
end)

test("qa4 packs: credited RAW with x2 Tickets + VIP + invite bonus; last10, Best and boards untouched; unknown key refused", function()
	T.start()
	local h = vet("Packer", 9, 10)
	for _, k in { "DoubleTickets", "Vip" } do
		T.setPass(h, k, true)
	end
	T.data(h).invites = 3
	T.runTrip(h, 3)
	T.runTrip(h, 3)
	local d = T.data(h)
	local last = table.clone(d.last10)
	local best = Kit.Score.best(h)
	local lines = {}
	for key, def in Config.Monetization.Products do
		if def.base then
			local want = Game.Test.Robux.packAmount(T.P(h), key)
			local sum = 0
			for _, v in last do
				sum += v
			end
			local expectAmt = math.max(def.base, math.floor(def.avg * sum / #last))
			local b0 = Kit.Currency.balance(h)
			expect(T.receipt(h, key, "qa4-" .. key) == G, "granted " .. key)
			local got = Kit.Currency.balance(h) - b0
			table.insert(lines, ("%s %d"):format(key, got))
			expect(got == want and math.abs(got - expectAmt) <= 1, ("%s credited %d, pack %d, formula %d"):format(key, got, want, expectAmt))
		end
	end
	print("qa4 packs (boost " .. T.boost(h) .. "): " .. table.concat(lines, ", "))
	expect(#d.last10 == #last and d.last10[#d.last10] == last[#last], "packs touched last10")
	expect(Kit.Score.best(h) == best, "packs touched Best")
	expect(T.receipt(h, "NotAProduct", "qa4-x") ~= G, "unknown product key granted")
	expect(T.receipt(h, "DoubleTickets", "qa4-pass") ~= G, "a pass key as a product granted")
	noErrors()
end)

test("qa4 tally = payout with passes: sum of ball pay = Drop line, pegPts x boost, first visit x boost", function()
	T.start()
	local plain = vet("Plain", 9, 20)
	local rich = vet("Boosted", 9, 20)
	for _, k in { "DoubleTickets", "Vip" } do
		T.setPass(rich, k, true)
	end
	T.data(rich).invites = 2
	local boost = T.boost(rich)
	local r0 = T.runTrip(plain, 2)
	local pp = T.balls(plain)[1].pegPts
	local r = T.runTrip(rich, 2)
	local msgs = {}
	for _, m in T.balls(rich) do
		if m.owner == rich.id then
			table.insert(msgs, m)
		end
	end
	local sum = 0
	for _, m in msgs do
		sum += m.pay
	end
	local drop, fv = 0, 0
	for _, l in r.lines do
		if l.key == "Drop" then
			drop = l.amount
		elseif l.key == "FirstVisit" then
			fv = l.amount
		end
	end
	print(("qa4 tally: boost %.3f, sum pay %.0f, Drop line %d, total %d; pegPts %.2f vs %.2f; first visit %d vs %d")
		:format(boost, sum, drop, r.total, msgs[1].pegPts, pp, fv, math.floor(Formula.floorReward(2) * boost)))
	expect(math.abs(drop - math.floor(sum)) <= 1, "Drop line = sum of wire pay (what the tally lands on)")
	expect(math.abs(msgs[1].pegPts / pp - boost) < 1e-6, "pegPts carries the boost (the live tally)")
	expect(fv == math.floor(Formula.floorReward(2) * boost), "first visit x boost")
	expect(r.total == drop + fv, "Slam.total = lines")
	expect(r0.error == nil and r.error == nil, "trips")
	noErrors()
end)

test("qa4 daily: GDD §10 scaled streak = max(fixed_d, k_d x last-10 average)", function()
	T.start()
	local h = vet("Streaker", 9, 10)
	T.data(h).last10 = { 20e3, 20e3, 20e3 }
	local b0 = Kit.Currency.balance(h)
	local r = Kit.Test.action(h, "ClaimDaily")
	local got = Kit.Currency.balance(h) - b0
	local gdd = math.max(Config.Daily.Streak[1], 5 * 20e3)
	print(("qa4 daily day 1 with a 20K average: paid %d, GDD %d"):format(got, gdd))
	expect(r.ok, "claim")
	expect(got == gdd, ("Daily pays fixed %d, GDD scaled %d"):format(got, gdd))
end)

test("qa4 content + pass stand: rev 7 keys the client asks for; stand tiles carry their icons", function()
	local Content = require(RS.Shared.Content) :: any
	local missing = {}
	for _, k in { "Soon", "CarpetRefused" } do
		if Content.Robux[k] == nil then
			table.insert(missing, "Robux." .. k)
		end
	end
	for _, k in { "Carpet", "DoubleBalls" } do
		if type(Content.Robux.Upsell and Content.Robux.Upsell[k]) ~= "string" then
			table.insert(missing, "Robux.Upsell." .. k)
		end
	end
	for key in Config.Monetization.Passes do
		if not (Content.Robux.Passes[key] and Content.Robux.Passes[key].Name) then
			table.insert(missing, "Robux.Passes." .. key)
		end
	end
	for key in Config.Monetization.Products do
		if not (Content.Robux.Products[key] and Content.Robux.Products[key].Name) then
			table.insert(missing, "Robux.Products." .. key)
		end
	end
	for _, k in { "Button", "Joined", "Welcome", "Bonus" } do
		if Content.Invite[k] == nil then
			table.insert(missing, "Invite." .. k)
		end
	end
	local w = require(SSS.Server.World).Build()
	local stand = w:FindFirstChild("PassStand", true)
	local tiles, icons = 0, 0
	if stand then
		for _, d in stand:GetDescendants() do
			if string.match(d.Name, "^Pass_%w+$") and d:IsA("BasePart") then
				tiles += 1
				local icon = d:FindFirstChild("Icon", true)
				if icon and icon:IsA("ImageLabel") and icon.Image ~= "" then
					icons += 1
				end
			end
		end
	end
	print(("qa4 pass stand: %s, %d tiles, %d with a server-side icon; missing Content: %s"):format(
		tostring(stand ~= nil), tiles, icons, if #missing == 0 then "none" else table.concat(missing, ", ")))
	expect(stand ~= nil and tiles == 7, "PassStand with 7 tiles")
	expect(icons == 7, ("only %d/7 stand tiles get an icon (Models/Robux looks up ImageIds[passKey])"):format(icons))
	expect(#missing == 0, "missing Content: " .. table.concat(missing, ", "))
end)
