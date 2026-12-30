--!strict
--[[
	Turn: the game's biggest story beat, 11 s over the frozen sim (ui-engineer; gdd 6, style.md "The turn").
	The sim freezes itself on the step that eats the last live cake (frozen 1) and thaws itself: on a HOLD press after
	TurnMinFirst (first time) / TurnMinSeen (seen), or at TurnLength. The beats run on the sim's own clock (steps since
	frozenAt), so a skip, a lag spike or a correction can never desync them; a thaw ends the sequence at once (gdd:
	"Skip = jump to step 7").
	  0.0  the grey, furry cake in Spud's lap: Slipping face, then Flat; a grey puff
	  1.0  music slows a semitone (Sound hook); the Turn lighting preset tweens in (saturation -0.35 over 4 s)
	  2.0  Mum's fridge note unfolds big on screen (6 s or a tap)
	  4.0  grey fuzz creeps 20 studs across the floor from the cellar wall and stops (cosmetic)
	  5.5  "Hnnngh..." Spud strains, the chair lifts with him; "...the chair is coming too."; Determined
	  7.0  the camera pulls up the shaft once (4 s) to tonight's cake glowing at the top, then back
	  9.6  the title stamp SPUD GETS UP
	  11   control returns (the sim thaws), the climb music starts, the height HUD shows
	SKIP (seen turns only, or the player's "Skip the turn" setting) holds HOLD for one block (app.pulse).

	Turn.Start(app) / Turn.begin(app) / Turn.update(app, dt) / Turn.finish(app, skipped) / Turn.active: boolean
	Turn.beats: { string }   the beats fired this time (tests)
	Turn.skipVisible(): boolean   SKIP is on screen (Pad)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Plane = require(script.Parent.Plane)
local UiKit = require(script.Parent.UiKit)
local Hud = require(script.Parent.Hud)
local Fx = require(script.Parent.Fx)
local Cam = require(script.Parent.Cam)
local Notes = require(script.Parent.Notes)
local Sound = require(script.Parent.Sound)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local Turn = {}

Turn.active = false
Turn.beats = {} :: { string }
local skipBtn: TextButton? = nil
local fuzz: Folder? = nil
local seenAtStart = false
local fadeOv: any = nil -- the pull-up's camera override, fading out after the thaw (frame-driven, not a task)
local FadeTime = 0.6

local function tweenLighting(preset: any, time: number)
	pcall(function()
		local info = TweenInfo.new(time, Enum.EasingStyle.Sine)
		if preset.Lighting then
			local props = {}
			for k, v in preset.Lighting do
				if typeof(v) == "number" or typeof(v) == "Color3" then
					props[k] = v
				end
			end
			TweenService:Create(Lighting, info, props):Play()
		end
		local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		if cc and preset.ColorCorrection then
			TweenService:Create(cc, info, preset.ColorCorrection):Play()
		end
	end)
end

function Turn.Start(app: any)
	local b = UiKit.button(app.gui, Content.Turn.Skip, function()
		if app.pulse then
			app.pulse()
		end
	end, { Name = "TurnSkip", Visible = false, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(140, Theme.UI.ButtonHeight), TextSize = Theme.UI.TextSizes.Body, ZIndex = 7 })
	skipBtn = b
end

local function beat(name: string): boolean
	if table.find(Turn.beats, name) then
		return false
	end
	table.insert(Turn.beats, name)
	return true
end

function Turn.begin(app: any)
	Turn.active = true
	table.clear(Turn.beats)
	seenAtStart = app.loop.sim.turnSeen == 1
	app.faceFor("Slipping", 0.6)
	Sound.music("Turn", { fade = 0.5 })
	beat("cake")
	local rs = app.rs
	Fx.burst(app.fx, rs.chairX + 1, rs.chairY + 0.5, Theme.Colors.RotGrey, 8, 4, 0.3, { up = 2, gravity = 8, life = 1.2 })
end

local function shaftTop(app: any): (number, number)
	local house = app.house or {}
	local shaft = house.shaft or { 8, 72 }
	local summit = house.summit
	local x = if summit then (summit.x0 + summit.x1) / 2 else (shaft[1] + shaft[2]) / 2
	local lines = app.zoneLines or { 0, 300 }
	local y = if summit then summit.y + 4 else lines[#lines]
	return x, y
end

local function creep(app: any)
	if fuzz then
		fuzz:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "TurnFuzz"
	f.Parent = app.world
	fuzz = f
	local x0 = app.cellarX or -60
	task.spawn(function()
		for i = 0, 20 do
			if not f.Parent then
				return
			end
			for _, z in { -1.6, 0.2, 1.8 } do
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Shape = Enum.PartType.Ball
				p.Material = Enum.Material.Fabric
				p.Color = Theme.Colors.RotGrey
				local r = 0.5 + ((i * 7 + math.floor(z * 10)) % 5) * 0.12
				p.Size = Vector3.new(r, r * 0.6, r)
				p.CFrame = CFrame.new(Plane.point(x0 + i, 0.15, z))
				p.Parent = f
			end
			task.wait(0.09)
		end
	end)
end

function Turn.update(app: any, dt: number)
	if not Turn.active then
		-- after the thaw: blend the pull-up back into the follow camera over FadeTime, then hand it back
		local ov = fadeOv
		if ov then
			if app.cam.ov ~= ov then
				fadeOv = nil -- someone else (the summit, a Restart) took the camera
			else
				ov.w -= dt / FadeTime
				if ov.w <= 0 then
					fadeOv = nil
					Cam.setOverride(app.cam, nil)
				end
			end
		end
		return
	end
	local sim = app.loop.sim
	local t = math.max(0, (sim.stepN - (sim.frozenAt or sim.stepN)) * sim.t.Step)
	local rs = app.rs
	if t >= 0.6 and beat("flat") then
		app.faceFor("Deadpan", 0.9)
	end
	if t >= Theme.Lighting.Turn.Start and beat("light") then
		Sound.musicSpeed(0.89, 1.5)
		local L = Theme.Lighting.Turn
		tweenLighting(L, L.Tween)
	end
	if t >= 2 and beat("note") then
		Notes.show(Content.Turn.Note and { Shout = Content.Turn.Note.Shout, Small = Content.Turn.Note.Small, From = "Mum", Hand = "Mum" }, { big = true, time = 6 })
	end
	if t >= 4 and beat("fuzz") then
		Sound.play("TurnFuzz")
		creep(app)
	end
	if t >= 5.5 and beat("strain") then
		Sound.play("TurnStrain")
		app.faceFor("Straining", 1.3)
		app.lift = 0.6
		Fx.text(app.fx, rs.chairX, rs.chairY + 3.5, Content.Turn.Strain, Theme.Colors.NoteCream, Theme.UI.TextSizes.Body)
	end
	if t >= 6.4 and beat("chair") then
		Fx.text(app.fx, rs.chairX, rs.chairY + 5, Content.Turn.ChairComes, Theme.Colors.NoteCream, Theme.UI.TextSizes.Small)
	end
	if t >= 6.9 and beat("determined") then
		app.faceFor("Determined", 3)
		app.lift = 0
	end
	-- the pull-up: 7.0 .. 11.0, eased up for 1.6 s, a look for 0.8 s, eased back for 1.6 s
	if t >= 7 and t < 11 then
		beat("pull")
		local k = t - 7
		local w = if k < 1.6 then k / 1.6 elseif k < 2.4 then 1 else math.max(0, 1 - (k - 2.4) / 1.6)
		w = w * w * (3 - 2 * w)
		local tx, ty = shaftTop(app)
		Cam.setOverride(app.cam, tx, ty - 20, 90, w)
	end
	if t >= 9.6 and beat("stamp") then
		Sound.play("TurnStamp")
		Hud.banner(Content.Turn.Title, 1.6)
	end
	if skipBtn then
		local canSkip = seenAtStart and t >= (sim.t.TurnMinSeen or 0.5)
		skipBtn.Visible = canSkip
		if canSkip and app.settings and app.settings.skipTurn == 1 and beat("autoskip") then
			app.pulse()
		end
	end
end

function Turn.skipVisible(): boolean
	return skipBtn ~= nil and (skipBtn :: TextButton).Visible
end

function Turn.finish(app: any, skipped: boolean)
	if not Turn.active then
		return
	end
	Turn.active = false
	table.insert(Turn.beats, if skipped then "skipped" else "done")
	if skipBtn then
		skipBtn.Visible = false
	end
	Notes.hide()
	app.lift = 0
	-- back to the kitchen look, and the follow camera, softly
	tweenLighting(Theme.Lighting.Base, Theme.Lighting.Tween)
	fadeOv = app.cam.ov -- Turn.update fades it out frame by frame
	if fadeOv and fadeOv.w <= 0 then
		fadeOv = nil
		Cam.setOverride(app.cam, nil)
	end
	Sound.musicSpeed(1, 0.5)
	Sound.music("Climb", { fade = 2 })
	if not table.find(Turn.beats, "stamp") then
		Hud.banner(Content.Turn.Title, 1.4)
	end
end

return Turn
