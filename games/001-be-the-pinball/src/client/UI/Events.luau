--!strict
--[[
	UI.Events: maps gameplay events to text and screen juice (story.md "Event -> Content key map", GDD 7 shake table).
	Reveals and catches live in UI.Reveal; the HUD numbers in UI.Hud; sounds in UI.Audio.

	GDD 26.11 (rev 4): the game-1 gating is cut (Ctx.isGame1() is always false); the one-time prompts stay for the
	account's first round. Historical note on the old policy: only the 5 tutorial prompts plus the story.md feedback
	(score floats, SKILL SHOT, PERFECT FLIP, CAUGHT!, GIANT!/TINY!/MEGA GIANT!, BALL SAVED!, the Echo BONK, the Egg Nest
	lines without Fossil/LANTERN rewards, BALL N OF 3, GAME OVER). Feed.toast already drops every toast in game 1.

	Events.Start()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Reveal = require(script.Parent.Reveal)
local Index = require(script.Parent.Index)
local Shop = require(script.Parent.Shop)

local UI = Theme.UI
local C = UI.Colors
local TC = Theme.Colors

local Events = {}

local MEDAL_IDS = { "Bronze", "Silver", "Gold" }
-- rev 4 (GDD 26.10): every hit floats its points at once from the local Bus event (below); the server's ScoreUpdate
-- for these sources is not floated again
local LOCAL_FLOAT_SOURCES = { Bumper = true, Post = true, Sling = true, NestSkull = true }
local NO_FLOAT_SOURCES = {
	Catch = true,
	GhostCatch = true,
	RexBonk = true,
	Jackpot = true,
	Echo = true,
	EchoBonk = true,
	CrownSteal = true,
}

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

local function g1(): boolean
	return Ctx.isGame1()
end

local function nameOf(userId: any): string
	return Format.name(Ctx.displayName(userId))
end

---------------------------------------------------------------------------------------------------------------------
-- Tutorial prompts (game 1: exactly 5, one at a time, each until its beat completes or 6 s)
---------------------------------------------------------------------------------------------------------------------
local shownPrompts: { [string]: boolean } = {}
local launched = false

local function promptText(id: string): string?
	local i = table.find(Content.Onboarding.Game1Ids, id)
	if not i then
		return nil
	end
	local template = Content.Onboarding.Game1[i]
	if id == "Launch" then
		return Format.fill(template, (Content.Input.Hold :: any)[Ctx.device] or Content.Input.Hold.Touch)
	elseif id == "Flip" then
		return Format.fill(template, (Content.Input.Tap :: any)[Ctx.device] or Content.Input.Tap.Touch)
	end
	return template
end

local function showTutorialPrompt(id: string)
	if shownPrompts[id] then
		return
	end
	local text = promptText(id)
	if not text then
		return
	end
	shownPrompts[id] = true
	Feed.prompt(id, text, 6)
end

local function completePrompt(id: string)
	Feed.clearPrompt(id)
end

---------------------------------------------------------------------------------------------------------------------
-- Crown bookkeeping
---------------------------------------------------------------------------------------------------------------------
local holdingCrown = false
local stolenAt = -math.huge
local crownIntroShown = false
local game2CycleShown = false

local function bonkJuice()
	Juice.Shake(1.0, 0.35)
	Juice.Punch(8, 0.3)
	Juice.Flash(C.Crown, 0.45, 0.3)
end

local function bonkBanner(amount: number, double: boolean)
	local text = if double then Content.Banners.RexBonkDouble else Content.Banners.RexBonk
	Feed.banner(Format.fill(text, Format.commas(amount)), { color = C.Crown, line = C.Crown, priority = true, time = 1.6 })
	Juice.Confetti(50)
	Hud.bump()
end

-- Game 1: when the Echo bonk ends the free saves, the server drops Balls to 1 (also by its fallback). Tell the player
-- this ball is the last one, queued behind the bonk banner (round-1 F01).
local game1LastShown = false
local function watchGame1LastBall()
	local plr = Ctx.Player
	local prev = plr:GetAttribute("Balls")
	plr:GetAttributeChangedSignal("Balls"):Connect(function()
		local v = plr:GetAttribute("Balls")
		local was = prev
		prev = v
		if game1LastShown or not g1() or not Ctx.inGame then
			return
		end
		if v == 1 and type(was) == "number" and was > 1 then
			game1LastShown = true
			-- the attribute can beat the Echo ack; the bonk banner is a priority one and would clear the queue
			task.delay(0.4, function()
				Feed.banner(Content.Banners.Game1LastBall, { color = C.Danger, line = C.Danger, time = 2.0 })
			end)
		end
	end)
end

function Events.Start()
	watchGame1LastBall()
	-------------------------------------------------------------------------------------------------- table and ball
	Ctx.on("GameStart", function()
		launched = false
		game1LastShown = false
		Feed.hint(nil)
	end)
	Ctx.on("BallReady", function(p)
		local n = num(p.ballNumber, 1)
		local total = num(p.totalBalls, Config.Game.BallsPerGame)
		local last = num(p.ballsLeft, 2) <= 1 and total > 1
		-- game 1 plays as one long ball (drains are saved until the Echo bonk): "BALL 1 OF 3" would promise balls
		-- that never come, so the Launch prompt covers this moment instead (round-1 F01)
		if not g1() then
			Feed.banner(Format.fill(Content.Banners.BallNumber, n, total), {
				sub = if last then Content.Banners.LastBall else nil,
				time = 1.0,
			})
		end
		if Ctx.isFirstRound() and n == 1 then
			-- Hunt/Tutorial fires TutorialPrompt "Launch"; this is the fallback if it never does
			task.delay(1.3, function()
				if not launched and Ctx.isFirstRound() then
					showTutorialPrompt("Launch")
				end
			end)
		end
	end)
	Ctx.on("BallSave", function()
		Feed.banner(Content.Banners.BallSaved, { color = C.Accent })
	end)
	Ctx.on("GameOver", function(p)
		Feed.hint(nil)
		Feed.clearPrompt()
		Feed.banner(Content.Banners.GameOver, {
			sub = Format.fill(Content.Banners.FinalScore, Format.commas(num(p.score, 0))),
			time = Config.Game.GameOverCardTime,
			priority = true,
			line = C.Danger,
		})
		if Ctx.attr("Afk") == true then
			task.delay(2.6, function()
				Feed.toast(Content.Toasts.AfkEnded, C.Danger, { time = 5 })
			end)
		end
	end)
	Ctx.on("ScoreUpdate", function(p)
		local delta = num(p.delta, 0)
		if delta <= 0 or NO_FLOAT_SOURCES[p.source] or LOCAL_FLOAT_SOURCES[p.source] then
			return
		end
		local surge = Ctx.gameState("CyclePhase") == "Surge"
		local color = if surge then Theme.Fx.FloatText.Surge else Theme.Fx.FloatText.Points
		local at = Ctx.toWorld(p.x, p.y, 8)
		if not at then
			local b = Ctx.ballWorld()
			at = if b then b + Vector3.new(0, 6, 0) else nil
		end
		local size = if delta >= 2000 then 34 elseif delta >= 500 then 28 else 22
		Juice.Float(at, "+" .. Format.commas(delta), color, { size = size, time = 0.8 })
		if delta >= 2000 then
			Hud.bump()
		end
	end)
	Ctx.on("RoarComplete", function(p)
		Feed.banner(Format.fill(Content.Banners.Roar, num(p.newMultiplier, 2)), { color = C.Accent })
		Feed.toast(Content.Toasts.KickbackReady, C.Accent)
		Juice.Shake(0.2, 0.2)
	end)
	Ctx.on("SkillShot", function()
		Feed.banner(Format.fill(Content.Banners.SkillShot, Format.commas(Config.Plunger.SkillShotPoints)), {
			color = C.Accent,
			priority = false,
		})
		Juice.Confetti(18, { C.Accent, C.Text })
		Juice.Punch(3, 0.15)
	end)
	Ctx.on("RampRun", function(p)
		local text = if p.combo then Content.Banners.RampCombo else Content.Banners.Ramp
		Feed.banner(Format.fill(text, Format.commas(num(p.points, Config.Ramp.Points))), { color = C.Accent })
	end)
	Ctx.on("KickbackFire", function(p)
		if not p.silent then
			Feed.toast(Content.Toasts.Kickback, C.Accent)
		end
		Juice.Shake(0.15, 0.12)
	end)
	Ctx.on("ExtraBall", function()
		Feed.banner(Content.Banners.ExtraBall, { color = C.Accent })
	end)
	Ctx.on("NewBest", function()
		if g1() then
			return
		end
		Feed.banner(Content.Banners.NewBest, { color = C.Gold, line = C.Gold })
		Juice.Confetti(24, { C.Gold, C.Text })
	end)
	Ctx.on("BallReset", function()
		Feed.toast(Content.Toasts.BallRescue, C.TextDim)
	end)
	Ctx.on("BallRescue", function()
		Feed.toast(Content.Toasts.BallRescue, C.TextDim)
	end)
	Ctx.on("Drain", function()
		Feed.hint(nil)
		Juice.EdgeGlow(C.Danger, 0.45, 0.45)
		Juice.Shake(0.2, 0.2)
	end)
	Ctx.on("PerfectFlip", function()
		local b = Ctx.ballWorld()
		Juice.Float(if b then b + Vector3.new(0, 7, 0) else nil, Content.Banners.PerfectFlip, Theme.Fx.FloatText.Perfect, {
			size = 26,
			time = 0.7,
		})
	end)
	-- instant hit floats: base points x ROAR multiplier x Surge (x2 GIANT on bumpers), at the ball
	local function hitFloat(base: number, giantX2: boolean)
		if not Ctx.inGame then
			return
		end
		local mult = num(Ctx.attr("Multiplier"), 1)
		if giantX2 then
			mult *= Config.Bumper.GiantMult
		end
		local surge = Ctx.gameState("CyclePhase") == "Surge"
		if surge then
			mult *= (Config.Cycle :: any).SurgePointsMult or 2
		end
		local pts = math.floor(base * mult + 0.5)
		local b = Ctx.ballWorld()
		local color = if surge then Theme.Fx.FloatText.Surge else Theme.Fx.FloatText.Points
		Juice.Float(
			if b then b + Vector3.new((math.random() - 0.5) * 4, 6, 0) else nil,
			"+" .. Format.commas(pts),
			color,
			{ size = if pts >= 500 then 28 else 22, time = 0.7 }
		)
	end
	Ctx.on("PostHit", function()
		hitFloat(Config.Post.Points, false)
	end)
	Ctx.on("SlingHit", function()
		hitFloat(Config.Sling.Points, false)
	end)
	Ctx.on("BumperHit", function(p)
		if p.bumperId == "Nest" then
			hitFloat(Config.NestSkull.Points, false)
		else
			hitFloat(Config.Bumper.Points, p.giant == true)
		end
		if p.giant then
			Juice.Shake(0.3, 0.08)
		else
			Juice.Shake(0.12, 0.08)
		end
	end)
	Ctx.on("SlingHit", function()
		Juice.Shake(0.08, 0.06)
	end)
	Ctx.on("RivalBump", function(p)
		local k = math.clamp(num(p.speed, 0) / 150, 0.2, 1)
		Juice.Shake((if p.giant then 0.45 else 0.2) * k, 0.12)
	end)
	Ctx.on("PlungerIdle", function()
		Feed.hint(Format.fill(Content.Onboarding.PlungerIdle, (Content.Input.Hold :: any)[Ctx.device] or "HOLD"))
	end)
	Ctx.on("ChargeStart", function()
		Feed.hint(nil)
	end)
	Ctx.on("Launch", function()
		Feed.hint(nil)
		launched = true
		completePrompt("Launch")
		-- game 2, first launch: introduce the cycle bar (once)
		if not game2CycleShown and not g1() and Ctx.gamesPlayed() == 1 then
			game2CycleShown = true
			task.delay(0.8, function()
				Feed.prompt("Game2Cycle", Content.Onboarding.Game2Cycle, 6)
			end)
		end
	end)
	Ctx.on("FlipHit", function()
		completePrompt("Flip")
	end)

	-------------------------------------------------------------------------------------------------- tutorial
	Ctx.on("TutorialPrompt", function(p)
		if type(p.id) == "string" then
			showTutorialPrompt(p.id)
		end
	end)
	Ctx.on("TutorialPromptDone", function(p)
		if type(p.id) == "string" then
			completePrompt(p.id)
		end
	end)
	Ctx.on("TutorialAck", function(p)
		if p.ok == false then
			-- refused: Hunt/Tutorial re-arms the beat, so forget its prompts here too; the re-armed beat prompts again
			if p.step == "Grow" then
				completePrompt("Giant")
				shownPrompts.Potion = nil
				shownPrompts.Giant = nil
			elseif p.step == "Catch" then
				shownPrompts.Footprints = nil
			end
			return
		end
		if p.step == "Echo" then
			-- the jackpot text only once the server has paid it (the local RexEchoBonk keeps the shake and sound)
			bonkBanner(Config.Rex.EchoPoints, false)
		end
		if p.step == "Catch" then
			completePrompt("Footprints")
		elseif p.step == "Grow" then
			completePrompt("Potion")
		elseif p.step == "Echo" then
			completePrompt("Giant")
		end
	end)
	Ctx.on("GhostCatch", function()
		completePrompt("Footprints")
	end)

	-------------------------------------------------------------------------------------------------- the Rex
	local function bonk(amount: number, double: boolean)
		bonkJuice()
		bonkBanner(amount, double)
	end
	Ctx.on("Gulp", function(p)
		if g1() or not Ctx.isMe(p.victim) then
			return
		end
		Feed.banner(Content.Banners.Gulped, { sub = Content.Banners.GulpedSub, color = C.Danger, line = C.Danger, priority = true, time = 1.4 })
		Juice.Shake(0.6, 0.4)
		Juice.Punch(4, 0.2)
		Juice.EdgeGlow(C.Danger, 0.35, 0.6)
	end)
	Ctx.on("GulpSpit", function(p)
		if g1() or not Ctx.isMe(p.victim) then
			return
		end
		Feed.banner(Content.Banners.Spit, { color = TC.RexBody })
		Juice.Shake(0.3, 0.2)
	end)
	Ctx.on("RexBonk", function(p)
		if g1() or not Ctx.isMe(p.player) then
			return
		end
		bonk(num(p.jackpot, 0), p.rampage == true)
	end)
	Ctx.on("RexEchoBonk", function()
		completePrompt("Giant")
		bonkJuice()
	end)
	Ctx.on("RexRescue", function(p)
		if g1() then
			return
		end
		if Ctx.isMe(p.rescuer) then
			Feed.toast(Format.fill(Content.Toasts.RexRescuer, nameOf(p.rescued)), C.Social)
		elseif Ctx.isMe(p.rescued) then
			Feed.toast(Format.fill(Content.Toasts.RexRescued, nameOf(p.rescuer)), C.Social)
		end
	end)
	Ctx.on("RexReveal", function()
		if g1() then
			return
		end
		local jp = Ctx.gameState("Jackpot")
		if Ctx.attr("Size") == "Giant" and type(jp) == "number" and jp > 0 then
			Feed.toast(Format.fill(Content.Hud.Jackpot, Format.commas(jp)), C.Crown)
		end
	end)

	-------------------------------------------------------------------------------------------------- potions
	local function sized(p: { [string]: any }, text: string, color: Color3)
		if not Ctx.isMe(p.player) then
			return
		end
		Feed.banner(text, { color = color, line = color })
		Juice.Flash(color, 0.72, 0.3)
		Juice.Punch(3, 0.2)
	end
	Ctx.on("PotionGrow", function(p)
		sized(p, Content.Banners.Giant, TC.Grow)
		if Ctx.isMe(p.player) then
			completePrompt("Potion")
		end
	end)
	Ctx.on("PotionShrink", function(p)
		sized(p, Content.Banners.Tiny, TC.Shrink)
	end)
	Ctx.on("PotionMegaGrow", function(p)
		sized(p, Content.Banners.MegaGiant, TC.Grow)
		if Ctx.isMe(p.player) then
			Juice.Confetti(20, { TC.Grow, TC.Crown, C.Text })
		end
	end)
	Ctx.on("PotionDenied", function()
		Feed.toast(Content.Toasts.PotionDenied, C.TextDim)
	end)
	Ctx.on("SizeEnd", function(p)
		if p.player == nil or Ctx.isMe(p.player) then
			Feed.toast(Content.Toasts.SizeEnd, C.TextDim)
		end
	end)
	Ctx.on("GiantShove", function(p)
		if Ctx.isMe(p.giant) then
			Feed.toast(Content.Toasts.Shove, TC.Grow)
			Juice.Shake(0.25, 0.15)
		end
	end)
	Ctx.on("Shoved", function(p)
		if Ctx.isMe(p.target) then
			Feed.toast(Content.Toasts.Shoved, TC.Grow)
			Juice.Shake(0.35, 0.2)
		end
	end)

	-------------------------------------------------------------------------------------------------- the Egg Nest
	Ctx.on("EyeEnter", function()
		Feed.banner(Content.Nest.Enter, { color = TC.Shrink, line = TC.Shrink, time = 1.2 })
		if not g1() then
			task.delay(0.9, function()
				Feed.prompt("NestTap", Format.fill(Content.Nest.TapHint, (Content.Input.Tap :: any)[Ctx.device] or "TAP"), 2.6)
			end)
		end
	end)
	Ctx.on("EggCrack", function(p)
		local fx = Juice.screen
		if not fx then
			return
		end
		local size = fx.AbsoluteSize
		local i = math.clamp(math.floor(num(p.index, 1)), 1, 3)
		local x = size.X * (0.3 + 0.2 * (i - 1))
		Juice.FloatScreen(Vector2.new(x, size.Y * 0.36), Format.fill(Content.Nest.Crack, Format.commas(Config.Eggs.Points)), C.Text, {
			size = 30,
			time = 1.0,
		})
		Juice.Shake(0.15, 0.1)
		local reward = p.reward
		local text: string? = nil
		local color = C.Fossil
		local hidden = g1()
		if reward == "Fossils" then
			if p.overflow == "Lantern" then
				text = if hidden then nil else Format.fill(Content.Nest.LanternOverflow, num(p.amount, Config.Eggs.OverflowFossils))
			elseif p.overflow == "ExtraBall" then
				text = if hidden then nil else Format.fill(Content.Nest.ExtraBallOverflow, num(p.amount, Config.Eggs.OverflowFossils))
			else
				text = if hidden then nil else Format.fill(Content.Nest.Rewards.Fossils, num(p.amount, 25))
			end
		elseif reward == "Lantern" then
			text = if hidden then nil else Content.Nest.Rewards.Lantern
			color = C.Lantern
		elseif reward == "MegaGrow" then
			text = Content.Nest.Rewards.MegaGrow
			color = TC.Grow
		elseif reward == "ExtraBall" then
			text = Content.Nest.Rewards.ExtraBall
			color = C.Accent
		end
		if text then
			local label = text
			task.delay(0.2, function()
				Juice.FloatScreen(Vector2.new(x, size.Y * 0.44), label, color, { size = 26, time = 1.2 })
			end)
		end
	end)
	Ctx.on("NestExit", function()
		Feed.clearPrompt("NestTap")
	end)

	-------------------------------------------------------------------------------------------------- the cycle
	Ctx.on("SurgeStart", function()
		if g1() then
			return
		end
		Feed.banner(Content.Cycle.SurgeStart, { color = C.Accent, time = 1.4 })
	end)
	Ctx.on("SurgeEnd", function()
		if g1() then
			return
		end
		Feed.banner(Content.Cycle.SurgeEnd, { color = C.TextDim })
	end)
	Ctx.on("RampageWarning", function()
		if g1() then
			return
		end
		Feed.banner(Content.Cycle.RampageWarning, { color = C.Danger, line = C.Danger, time = 1.4 })
	end)
	Ctx.on("RampageStart", function()
		if g1() then
			return
		end
		Feed.banner(Content.Cycle.RampageStart, { color = C.Danger, line = C.Danger, time = 1.8, priority = true })
		Juice.Shake(0.4, 0.4)
		Juice.EdgeGlow(C.Danger, 0.4, 0.6)
	end)
	Ctx.on("RampageEnd", function()
		if g1() then
			return
		end
		Feed.banner(Content.Cycle.RampageEnd, { color = C.TextDim })
	end)
	Ctx.on("MedalEarned", function(p)
		if g1() then
			return
		end
		local id = p.tier
		if type(id) == "number" then
			id = MEDAL_IDS[id]
		end
		local medal = (Content.Medals :: any)[id]
		if not medal then
			return
		end
		local color = (Theme.Medals :: any)[id] or C.Gold
		Feed.banner(Format.fill(Content.Banners.Medal, medal.Caps, num(p.fossils, 0)), { color = color, line = color, time = 1.4 })
		Juice.Confetti(16, { color, C.Text })
	end)
	Ctx.on("CycleEnd", function(p)
		if g1() then
			return
		end
		local sub = if p.solo == true
			then Format.fill(Content.Cycle.SoloBest, Format.commas(num(p.cycleBest, num(p.myPoints, 0))))
			else Format.fill(Content.Cycle.YourPoints, Format.commas(num(p.myPoints, 0)))
		Feed.banner(Content.Cycle.CycleEnd, { sub = sub, color = C.Gold, line = C.Gold, time = 2.0 })
		if num(p.myMedal, 0) == 0 then
			task.delay(2.4, function()
				Feed.toast(Content.Medals.None, C.TextDim)
			end)
		end
	end)
	Ctx.on("Podium", function(p)
		if g1() then
			return
		end
		Feed.banner(Content.Podium.Banner, { color = C.Gold, line = C.Gold, time = 1.6 })
		if type(p.top3) == "table" then
			for place, entry in p.top3 do
				if type(entry) == "table" and Ctx.isMe(entry.userId) then
					Feed.toast(Format.fill(Content.Toasts.PodiumReward, place, num(entry.fossils, 0)), C.Gold, { time = 4 })
				end
			end
		end
	end)

	-------------------------------------------------------------------------------------------------- the crown
	Ctx.on("CrownAppear", function()
		if g1() or crownIntroShown or Ctx.gamesPlayed() < 1 then
			return
		end
		crownIntroShown = true
		Feed.prompt("CrownIntro", Content.Crown.Intro, 6)
	end)
	Ctx.on("CrownGain", function(p)
		if g1() then
			return
		end
		if Ctx.isMe(p.holder) then
			holdingCrown = true
			Feed.banner(Content.Banners.CrownGain, { color = C.Crown, line = C.Crown })
			Juice.Confetti(14, { C.Crown, C.Text })
		elseif holdingCrown then
			holdingCrown = false
			if os.clock() - stolenAt > 2 then
				Feed.toast(Content.Crown.Lost, C.TextDim)
				Ctx.emit("CrownLostMine")
			end
		end
	end)
	Ctx.on("CrownLost", function(p)
		if g1() then
			return
		end
		-- Crown.luau sends the holder who LOST it (the old holder)
		if holdingCrown and Ctx.isMe(p.holder) then
			holdingCrown = false
			if os.clock() - stolenAt > 2 then
				Feed.toast(Content.Crown.Lost, C.TextDim)
				Ctx.emit("CrownLostMine")
			end
		end
	end)
	Ctx.on("CrownSteal", function(p)
		if g1() then
			return
		end
		if Ctx.isMe(p.thief) then
			holdingCrown = true
			Feed.banner(Format.fill(Content.Crown.Steal, Format.commas(Config.Crown.StealBonusPoints + num(p.amount, 0))), {
				color = C.Crown,
				line = C.Crown,
				priority = true,
			})
			Juice.Shake(0.6, 0.3)
			Juice.Punch(5, 0.2)
			Juice.Confetti(30, { C.Crown, C.Text })
		elseif Ctx.isMe(p.victim) then
			holdingCrown = false
			stolenAt = os.clock()
			Feed.toast(Format.fill(Content.Crown.Stolen, nameOf(p.thief)), C.Danger)
			Juice.Shake(0.6, 0.3)
			Juice.Punch(5, 0.2)
		end
	end)
	Ctx.on("CrownShield", function(p)
		if Ctx.isMe(p.victim) then
			Feed.toast(Content.Crown.Shield, TC.Moonlight)
		end
	end)

	-------------------------------------------------------------------------------------------------- social and meta
	Ctx.on("ServerBanner", function(p)
		if g1() then
			return
		end
		local who = Format.name(if type(p.playerName) == "string" then p.playerName else "?")
		local kind = p.kind
		local template = (Content.Banners.Server :: any)[kind]
		if not template then
			return
		end
		local text: string
		local color: Color3
		if kind == "Golden" or kind == "Shadow" then
			local sp = Reveal.speciesName(p.species) or "Raptor"
			text = Format.fill(template, who, (Content.Species :: any)[sp].Caps)
			color = (Theme.Tiers :: any)[kind].Text
		elseif kind == "RexBonk" then
			text = Format.fill(template, who, Format.commas(num(p.amount, 0)))
			color = C.Accent
		else
			text = Format.fill(template, who)
			color = C.Crown
		end
		Feed.serverBanner(text, color)
	end)
	Ctx.on("FriendBoost", function(p)
		Feed.toast(Format.fill(Content.Toasts.FriendBoost, num(p.pct, 10)), C.Social)
	end)
	Ctx.on("Assist", function(p)
		Feed.toast(Format.fill(Content.Reveal.Assist, Reveal.entryName(p.species, p.tier)), C.Social)
	end)
	Ctx.on("IndexNew", function(p)
		if g1() or type(p.entryId) ~= "string" then
			return
		end
		Feed.toast(
			Format.fill(Content.Reveal.NewEntry, Reveal.entryNameFromId(p.entryId), num(p.owned, 1), 14),
			C.Accent,
			{ time = 4 }
		)
	end)
	Ctx.on("CompanionChirp", function(p)
		if not Ctx.isMe(p.player) then
			return
		end
		local b = Ctx.ballWorld()
		Juice.Float(if b then b + Vector3.new((math.random() - 0.5) * 6, 8, 0) else nil, Content.Squad.Chirp, C.Social, {
			size = 18,
			time = 0.8,
			body = true,
		})
	end)
	Ctx.on("SquadMatch", function(p)
		if Ctx.isMe(p.player) then
			Feed.toast(Format.fill(Content.Toasts.SquadMatch, num(p.fossils, 10)), C.Social)
		end
	end)
	Ctx.on("MasteryStar", function(p)
		local star = math.clamp(math.floor(num(p.star, 1)), 1, 3)
		local name = if type(p.entryId) == "string" then Reveal.entryNameFromId(p.entryId) else "?"
		Feed.toast(Format.fill(Content.Toasts.MasteryStar, name, Content.Index.StarCaps[star], num(p.fossils, 0)), Theme.MedalOrder[star])
	end)
	Ctx.on("LureSpawn", function(p)
		local text = (Content.Toasts.Lure :: any)[p.kind]
		if text then
			Feed.toast(text, TC.FootWarm, { time = 4 })
		end
	end)
	Ctx.on("IndexSkinUnlocked", function(p)
		local item = (Content.Shop.Items :: any)[p.itemId]
		if item then
			Feed.toast(Format.fill(Content.Toasts.IndexSkin, item.Name), C.Accent, { time = 4 })
		end
	end)
	Ctx.on("ChallengeTick", function(p)
		local ch = (Content.Challenges :: any)[p.id]
		if ch then
			Feed.toast(Format.fill(Content.Toasts.ChallengeTick, ch.Name, num(p.progress, 0), num(p.target, 1)), C.Accent)
		end
	end)
	Ctx.on("ChallengeDone", function(p)
		Feed.toast(Format.fill(Content.Toasts.ChallengeDone, num(p.fossils, 0)), C.Accent)
	end)
	Ctx.on("ChallengesAllDone", function()
		Feed.toast(Format.fill(Content.Toasts.ChallengesAllDone, Config.Challenges.AllDoneFossils), C.Accent, { time = 4 })
	end)
	Ctx.on("LanternGain", function()
		if Ctx.unlocked("lantern") then
			Feed.toast(Content.Toasts.LanternGain, C.Lantern)
		end
	end)
	Ctx.on("LanternUse", function()
		Feed.toast(Content.Toasts.LanternLit, C.Lantern)
		Juice.Flash(C.Lantern, 0.8, 0.35)
	end)
	Ctx.on("AfkOn", function()
		Feed.toast(Content.Toasts.AfkWarn, C.Danger, { time = 6 })
	end)
	Ctx.on("ShopUnlocked", function()
		Feed.toast(Content.Onboarding.Hub2Shop, C.Accent, { time = 4 })
	end)

	-------------------------------------------------------------------------------------------------- rounds (rev 4)
	Ctx.on("Knockout", function(p)
		if Ctx.isMe(p.bumper) then
			Feed.banner(Format.fill(Content.Pvp.KnockoutBy, Format.name(tostring(p.victimName or nameOf(p.victim)))), {
				sub = Format.fill(Content.Pvp.KnockoutPoints, Format.commas(num(p.points, 0))),
				color = C.Crown,
				line = C.Crown,
				priority = true,
				time = 1.6,
			})
			Juice.Shake(0.5, 0.25)
			Juice.Punch(5, 0.2)
			Juice.Confetti(24, { C.Crown, C.Text })
			Hud.bump()
		elseif Ctx.isMe(p.victim) then
			Feed.banner(Format.fill(Content.Pvp.KnockedOut, Format.name(tostring(p.bumperName or nameOf(p.bumper)))), {
				color = C.Danger,
				line = C.Danger,
				time = 1.6,
			})
		end
	end)
	Ctx.on("RexLoss", function(p)
		if Ctx.isMe(p.victim) then
			Feed.banner(Content.Banners.RexLoss, { color = C.Danger, line = C.Danger, priority = true, time = 1.4 })
			Juice.Shake(0.5, 0.3)
			Juice.EdgeGlow(C.Danger, 0.35, 0.6)
		end
	end)
	Ctx.on("RoundEnd", function(p)
		local w = p.winner
		if p.solo == true or type(w) ~= "table" then
			Feed.banner(Content.Round.Complete, { color = C.Gold, line = C.Gold, priority = true, time = 2.0 })
			return
		end
		if Ctx.isMe(w.userId) then
			Feed.banner(Content.Round.YouWin, {
				sub = Format.commas(num(w.points, 0)),
				color = C.Gold,
				line = C.Gold,
				priority = true,
				time = 2.4,
			})
			Juice.Confetti(60, { C.Gold, C.Crown, C.Text })
			Juice.Flash(C.Gold, 0.6, 0.3)
		else
			Feed.banner(Format.fill(Content.Round.Winner, Format.name(tostring(w.name or "?"))), {
				sub = Format.commas(num(w.points, 0)),
				color = C.Gold,
				line = C.Gold,
				priority = true,
				time = 2.0,
			})
			Juice.Confetti(30, { C.Gold, C.Text })
		end
	end)
	local CALLOUT = { [5] = "Legendary", [6] = "Golden", [7] = "Mythic" }
	Ctx.on("GhostCallout", function(p)
		local key = CALLOUT[math.floor(num(p.tier, 0))]
		local text = key and (Content.Callout :: any)[key]
		if text then
			local look = Theme.TiersByIndex[math.clamp(math.floor(num(p.tier, 5)), 1, 7)]
			Feed.banner(text, { color = look.Text, line = look.Text, time = 2.5 })
		end
	end)
	Ctx.on("PlayPad", function(p)
		if p.ok == true then
			return -- the GameStart / Joined banner covers it
		end
		if p.reason == "Wait" or p.reason == "Entered" then
			local at = if type(p.nextAt) == "number" then p.nextAt else Ctx.gameState("RoundEndsAt")
			local left = if type(at) == "number" then at - Ctx.serverNow() else 0
			Feed.toast(Format.fill(Content.Round.WaitNext, Format.countdown(left, Content.Cycle.Countdown)), C.TextDim, {
				force = true,
			})
		elseif p.reason ~= "InGame" then
			Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
		end
	end)
	Ctx.on("OpenPanel", function(p)
		if Ctx.attr("InGame") == true then
			return
		end
		if p.panel == "Shop" then
			Shop.open()
		elseif p.panel == "Squad" then
			Index.open()
		end
	end)
	Ctx.on("GameStart", function()
		Feed.banner(Content.Round.Joined, { color = C.Accent, time = 1.4 })
	end)
end

return Events
