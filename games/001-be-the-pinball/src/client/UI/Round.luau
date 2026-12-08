--!strict
--[[
	UI.Round: the round UI (GDD 26.1-26.3, contract 16). Plain step 1; the results card polish comes later.
	  - Countdown (replaces the cycle bar): top centre, M:SS at about 2x the score's size, the phase name under it
	    (Content.Cycle.Phases). Intermission reads Content.Round.NextRound. In the last 10 s of a round it pulses red at
	    1 Hz and ticks each second (Audio.Ui "Tick").
	  - OUT card (Player attribute Out): Content.Round.Out with the round score and a LOBBY button (Hub "Lobby"). It sits
	    low in the centre, so the table stays visible for spectating.
	  - Lobby HUD (not in a run, or Out after LOBBY): SHOP, SQUAD and PLAY buttons in a right-side column, clear of the
	    jump button (bottom right) and the thumbstick (bottom left). PLAY = Hub "Play" (late entry); a "Wait" refusal
	    shows Content.Round.WaitNext.
	Reads GameState RoundState ("Intermission"/"Lobby", "Playing"/"Play", "Results"), RoundEndsAt, CyclePhase and the
	Player attributes InGame, Out, InRound, CyclePoints.

	Round.Start()
	Ctx.countdownBottom: px below the top of the HUD screen where the countdown block ends (Hud stacks under it)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Audio = require(script.Parent.Audio)
local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Index = require(script.Parent.Index)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)
local Shop = require(script.Parent.Shop)

local UI = Theme.UI
local C = UI.Colors
local S = UI.Sizes

local Round = {}

local screen: ScreenGui
local block: Frame
local timeLabel: TextLabel
local phaseLabel: TextLabel
local outCard: Frame
local outLabel: TextLabel
local watchLabel: TextLabel
local watching = ""
local lobbyCol: Frame
local playBtn: TextButton

local lastTickSecond = -1
local busy = false

local function roundState(): string
	local s = Ctx.gameState("RoundState")
	if s == "Lobby" then
		return "Intermission"
	elseif s == "Play" then
		return "Playing"
	end
	return if type(s) == "string" then s else ""
end

local function phaseName(): string
	local phases = (Content.Cycle :: any).Phases
	local st = roundState()
	if st == "Results" then
		return phases.Results
	end
	local ph = Ctx.gameState("CyclePhase")
	return (type(ph) == "string" and phases[ph]) or ""
end

---------------------------------------------------------------------------------------------------------------------
-- Countdown
---------------------------------------------------------------------------------------------------------------------
local function layout()
	local size = screen.AbsoluteSize
	local scoreH = math.clamp(math.floor(size.Y * UI.TextSize.ScoreOfHeight), UI.TextSize.ScoreMin, UI.TextSize.ScoreMax)
	local timeH = math.min(84, scoreH * 2)
	local phaseH = math.max(16, math.floor(timeH * 0.3))
	timeLabel.Size = UDim2.fromOffset(math.floor(timeH * 5), timeH)
	local tc = timeLabel:FindFirstChildOfClass("UITextSizeConstraint")
	if tc then
		tc.MaxTextSize = timeH
	end
	phaseLabel.Position = UDim2.new(0.5, 0, 0, timeH - 2)
	phaseLabel.Size = UDim2.fromOffset(math.floor(timeH * 5), phaseH)
	local pc = phaseLabel:FindFirstChildOfClass("UITextSizeConstraint")
	if pc then
		pc.MaxTextSize = phaseH
	end
	block.Size = UDim2.new(1, 0, 0, timeH + phaseH)
	Ctx.countdownBottom = if block.Visible then timeH + phaseH + 2 else 0
end

local function updateCountdown()
	local st = roundState()
	local endsAt = Ctx.gameState("RoundEndsAt")
	local show = st ~= "" and type(endsAt) == "number"
	if show ~= block.Visible then
		block.Visible = show
		layout()
	end
	if not show then
		return
	end
	local left = math.max(0, (endsAt :: number) - Ctx.serverNow())
	local mmss = Format.countdown(left, Content.Cycle.Countdown)
	if st == "Intermission" then
		timeLabel.Text = Format.fill(Content.Round.NextRound, mmss)
	else
		timeLabel.Text = mmss
	end
	phaseLabel.Text = phaseName()
	local final = st == "Playing" and left > 0 and left <= 10
	if final then
		-- 1 Hz red pulse and a tick on each new second
		local frac = left % 1
		timeLabel.TextColor3 = C.Text:Lerp(C.Danger, math.clamp(frac * 1.4, 0, 1))
		local sec = math.ceil(left)
		if sec ~= lastTickSecond then
			lastTickSecond = sec
			Audio.Ui("Tick")
			Juice.Pop(timeLabel, 1.12)
		end
	else
		timeLabel.TextColor3 = C.Text
		lastTickSecond = -1
	end
end

---------------------------------------------------------------------------------------------------------------------
-- OUT card and the lobby buttons
---------------------------------------------------------------------------------------------------------------------
local function roundScore(): number
	local v = Ctx.attr("CyclePoints")
	if type(v) ~= "number" then
		v = Ctx.attr("Score")
	end
	return if type(v) == "number" then v else 0
end

local function isOut(): boolean
	return Ctx.attr("Out") == true
end

local function inLobby(): boolean
	-- not playing a ball, and not an Out spectator who hasn't pressed LOBBY yet
	if Ctx.attr("InGame") == true then
		return false
	end
	if isOut() and Ctx.attr("InLobby") ~= true then
		return false
	end
	return true
end

local function updatePanels()
	local out = isOut() and Ctx.attr("InLobby") ~= true
	if out ~= outCard.Visible then
		outCard.Visible = out
		if out then
			Juice.Pop(outCard, 1.15)
		end
	end
	if out then
		outLabel.Text = Format.fill(Content.Round.Out, Format.commas(roundScore()))
	end
	watchLabel.Visible = out and watching ~= ""
	if watchLabel.Visible then
		local hint = (Content.Round :: any).SpectateHint
		local text = Format.fill(Content.Round.Spectating, watching)
		watchLabel.Text = if type(hint) == "string" then text .. " " .. hint else text
	end
	local lobby = inLobby() and not Ctx.panelOpen and not Ctx.hubVisible
	lobbyCol.Visible = lobby
	playBtn.Visible = lobby and roundState() == "Playing" and Ctx.attr("InRound") ~= true
end

local function goLobby()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local res = Ctx.hub("Lobby")
		busy = false
		if not res.ok then
			Audio.Ui("Error")
			Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
		end
	end)
end

local function play()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local res: any = Ctx.hub("Play")
		busy = false
		if res.ok or res.reason == "InGame" then
			return
		end
		Audio.Ui("Error")
		if res.reason == "Wait" or res.reason == "Entered" then
			local at = if type(res.nextAt) == "number" then res.nextAt else Ctx.gameState("RoundEndsAt")
			local left = if type(at) == "number" then at - Ctx.serverNow() else 0
			Feed.toast(Format.fill(Content.Round.WaitNext, Format.countdown(left, Content.Cycle.Countdown)), C.TextDim, {
				force = true,
			})
		else
			Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
local function build()
	screen = Kit.screen("BTP_Round", 6, false)

	block = Instance.new("Frame")
	block.Name = "Countdown"
	block.BackgroundTransparency = 1
	block.Visible = false
	block.Parent = screen
	timeLabel = Kit.text(block, "", {
		Name = "Time",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
	}, { size = 84, stroke = UI.Stroke.TextBig })
	phaseLabel = Kit.text(block, "", {
		Name = "Phase",
		AnchorPoint = Vector2.new(0.5, 0),
	}, { size = 24, body = true })

	-- OUT: low centre, compact; the table above it stays visible
	outCard = Kit.panel(screen, {
		Name = "Out",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -UI.Padding.Screen),
		Size = UDim2.fromOffset(320, 132),
		Visible = false,
	})
	outLabel = Kit.text(outCard, "", {
		Size = UDim2.new(1, -24, 0, 48),
		Position = UDim2.fromOffset(12, 10),
	}, { size = 40, color = C.Danger })
	Kit.button(outCard, Content.Buttons.Lobby, goLobby, "Accent", {
		Name = "Lobby",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(200, S.HubButton),
	})

	-- spectating: who the camera follows (Table/Camera cycles on a tap; Bus SpectateTarget)
	watchLabel = Kit.text(screen, "", {
		Name = "Watching",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -(UI.Padding.Screen + 132 + 6)),
		Size = UDim2.fromOffset(360, 26),
		Visible = false,
	}, { size = 20, body = true, color = C.TextDim })

	-- the lobby column: right side, vertically centred (the jump button sits bottom right)
	lobbyCol = Instance.new("Frame")
	lobbyCol.Name = "Lobby"
	lobbyCol.BackgroundTransparency = 1
	lobbyCol.AnchorPoint = Vector2.new(1, 0.5)
	lobbyCol.Position = UDim2.new(1, -UI.Padding.Screen, 0.45, 0)
	lobbyCol.Size = UDim2.fromOffset(150, S.PlayAgain + S.HubButton * 2 + 20)
	lobbyCol.Visible = false
	Kit.list(lobbyCol, 10, false)
	lobbyCol.Parent = screen
	playBtn = Kit.button(lobbyCol, Content.Buttons.Play, play, "Accent", {
		Name = "Play",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, S.PlayAgain),
	})
	Kit.button(lobbyCol, Content.Buttons.Shop, function()
		Shop.open()
	end, "Secondary", { Name = "Shop", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, S.HubButton) })
	Kit.button(lobbyCol, Content.Buttons.Squad, function()
		Index.open()
	end, "Social", { Name = "Squad", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, S.HubButton) })
end

function Round.Start()
	build()
	layout()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	Ctx.on("SpectateTarget", function(p)
		watching = if type(p.userId) == "number" and p.userId ~= 0 then Format.name(tostring(p.name or "?"), 12) else ""
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(updateCountdown)
		if not ok then
			Ctx.warnOnce("roundCountdown", tostring(err))
		end
	end)
	task.spawn(function()
		while screen.Parent do
			local ok, err = pcall(updatePanels)
			if not ok then
				Ctx.warnOnce("roundPanels", tostring(err))
			end
			task.wait(0.2)
		end
	end)
end

return Round
