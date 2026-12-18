--!strict
--[[
	Zones (client, Rock Tycoon): area lighting transitions and the area you're in ([USER] immersion: each area looks
	different). Pure data from Shared.Anchors (Areas[area].zone, Core.zone) and Theme (Lighting.Base, Zones, the event
	grades), so it works before or without the world's ZoneVolume parts.
	- Every 0.25 s: which zone holds your character -> the area id ("edge", "quarry", ... or "core").
	- The grade = Theme.Lighting.Base <- Theme.Zones[theme] <- the event grade (Gold Hour / Double Smelt) <- FEVER,
	  tweened over Theme.ZoneTween s (an event's own Tween when it changes). Lighting properties, Atmosphere,
	  ColorCorrection and SunRays by name (World/Sky keeps one of each); bloom through Fx.setBloomBase so the fall
	  feedback never fights it.
	- Entering an area: a short "Quarry: 312 rocks left" toast (finite rocks made readable).

	Zones.Start()
	Zones.current(): string                 the area id you stand in ("core" on the plot / anywhere else)
	Zones.total(area): number               rocks the area started with (Config.Areas[area].veins)
	Zones.left(area): number?               rocks left now (GameState.areasLeft), nil before the first State
	Zones.inBox(pos, cf, size): boolean     PURE
	Bus: "Zone"(area) on change. Listens: "EventGrade"(kind?) and "FeverGrade"(on) from Events.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Fx = require(script.Parent.Fall.Fx)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local LocalPlayer = Players.LocalPlayer

local Zones = {}

local current = "core"
local eventGrade: string? = nil
local fever = false
local tweens: { Tween } = {}

function Zones.inBox(pos: Vector3, cf: CFrame, size: Vector3): boolean
	local p = cf:PointToObjectSpace(pos)
	return math.abs(p.X) <= size.X * 0.5 and math.abs(p.Y) <= size.Y * 0.5 and math.abs(p.Z) <= size.Z * 0.5
end

function Zones.current(): string
	return current
end

function Zones.total(area: string): number
	local a = Ctx.Config.Areas and Ctx.Config.Areas[area]
	local n = 0
	if type(a) == "table" and type(a.veins) == "table" then
		for _, v in a.veins do
			n += tonumber(v.rocks) or 0
		end
	end
	return n
end

function Zones.left(area: string): number?
	local s = Ctx.state
	local l = type(s) == "table" and type(s.areasLeft) == "table" and s.areasLeft[area]
	return if type(l) == "number" then l else nil
end

local function themeOf(area: string): string
	local A = Ctx.Anchors and Ctx.Anchors.Areas
	local a = A and A[area]
	if type(a) == "table" and type(a.theme) == "string" then
		return a.theme
	end
	return "Core"
end

local function locate(pos: Vector3): string
	local A = Ctx.Anchors and Ctx.Anchors.Areas
	if type(A) == "table" then
		for id, a in A do
			local z = type(a) == "table" and a.zone
			if type(z) == "table" and typeof(z.cf) == "CFrame" and typeof(z.size) == "Vector3" and Zones.inBox(pos, z.cf, z.size) then
				return id
			end
		end
	end
	return "core"
end

-- Grade -------------------------------------------------------------------------------------------------------------
local SECTIONS = { "Lighting", "Atmosphere", "ColorCorrection", "Bloom", "SunRays" }

local function layer(out: { [string]: { [string]: any } }, spec: any)
	if type(spec) ~= "table" then
		return
	end
	for _, sec in SECTIONS do
		local t = spec[sec]
		if type(t) == "table" then
			for k, v in t do
				out[sec][k] = v
			end
		end
	end
end

local function target(): ({ [string]: { [string]: any } }, number)
	local out: { [string]: { [string]: any } } = {}
	for _, sec in SECTIONS do
		out[sec] = {}
	end
	local L = Theme.Lighting or {}
	layer(out, L.Base)
	layer(out, Theme.Zones and Theme.Zones[themeOf(current)])
	local t = Theme.ZoneTween or 1.5
	if eventGrade and L[eventGrade] then
		layer(out, L[eventGrade])
	end
	if fever and L.Fever then
		layer(out, L.Fever)
	end
	return out, t
end

local function instFor(sec: string): Instance?
	if sec == "Lighting" then
		return Lighting
	end
	return Lighting:FindFirstChild(sec)
end

local function apply(seconds: number?)
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	local spec, t = target()
	local info = TweenInfo.new(seconds or t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for _, sec in SECTIONS do
		local inst = instFor(sec)
		local props = spec[sec]
		if sec == "Bloom" and type(props.Intensity) == "number" then
			pcall(Fx.setBloomBase, props.Intensity)
		end
		if inst then
			local goal: { [string]: any } = {}
			for k, v in props do
				if k == "Intensity" and sec == "Bloom" then
					continue -- Fx owns the live bloom intensity
				end
				local t2 = typeof(v)
				if t2 == "number" or t2 == "Color3" then
					local ok = pcall(function()
						return (inst :: any)[k]
					end)
					if ok then
						goal[k] = v
					end
				end
			end
			if next(goal) then
				local ok, tw = pcall(TweenService.Create, TweenService, inst, info, goal)
				if ok and tw then
					tw:Play()
					table.insert(tweens, tw)
				end
			end
		end
	end
end

local function areaToast(area: string)
	local nm = Content.Areas[area]
	local left = Zones.left(area)
	if type(nm) ~= "table" or not left or area == "elemental" then
		return
	end
	if left <= 0 then
		Feedback.toast(string.format(Content.Mining.AreaEmpty, nm.Name), "bad", 3)
	else
		local ok, line = pcall(string.format, Content.Hud.AreaRocks, nm.Short, left)
		if ok then
			Feedback.toast(line, "info", 3)
		end
	end
end

function Zones.Start()
	Ctx.on("EventGrade", function(kind: any)
		local k = if type(kind) == "string" and kind ~= "" then kind else nil
		if k ~= eventGrade then
			eventGrade = k
			local spec = k and Theme.Lighting[k]
			apply(type(spec) == "table" and spec.Tween or nil)
		end
	end)
	Ctx.on("FeverGrade", function(on: any)
		if (on == true) ~= fever then
			fever = on == true
			apply(Theme.Lighting.Fever and Theme.Lighting.Fever.Tween or 1)
		end
	end)
	apply(0)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local char = LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local z = locate(root.Position)
				if z ~= current then
					current = z
					apply()
					Ctx.emit("Zone", z)
					if z ~= "core" then
						areaToast(z)
					end
				end
			end
		end
	end)
end

return Zones
