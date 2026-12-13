--!strict
--[[
	Guide (client): the ground chevrons and the UPGRADES arrow of the saved guide chain (owner 2026-12-11, patch 4).
	GameState.guide (server, Game/Guide) picks the target:
	  "pile"      the Ball Pile (Layout.Pile.Center) until you carry balls (the first drop)
	  "train"     the nearest Strength station (Layout.Stations kind "Lift") until Strength 5; hidden while training
	  "pile2"     the Pile again (the next drop)
	  "upgrades"  no ground arrows: a big bouncing on-screen arrow at the HUD's UPGRADES button + Content.Guide.Upgrades.
	              Opening the Upgrades menu (bus "UpgradesOpened") fires GuideSeen("upgrades") and hides it at once.
	  "supersize" the Supersize pad (workspace.World.SupersizePad), ONLY while GameState.supersizeReady is true
	  "done"      nothing (everything is destroyed)
	Ground arrows hide while you carry balls, stand on a deck, ride the slide or train. Without GameState.guide (an
	older server) it falls back to the first-time path to the Pile (never picked up a ball).
	The chevrons: a trail of big neon chevrons on the ground from your character to the target, flowing toward it,
	alternating Gold / Pink, along a walkable path (PathfindingService, recomputed every 0.8 s, straight-line fallback).
	Cheap: one pool of 2 x MAX anchored, non-colliding, non-querying parts, moved with BulkMoveTo; nothing moves while
	hidden.

	Guide.Start()     Guide.step(s?): string?   the current guide step ("pile" ... "done"; nil = unknown yet)
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Hud = require(script.Parent.Hud)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any

local Theme = Ctx.Theme
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer
local GW = Ctx.Content.Guide or {}

local Guide = {}

local MAX = 24 -- chevrons
local SPACING = 5 -- studs between chevrons
local SPEED = 7 -- studs/s of flow toward the target
local NEAR = 9 -- stop drawing within this many studs of the target

local folder: Folder? = nil
local arms: { BasePart } = {}
local points: { Vector3 } = {}
local done = false
local phase = 0
local pathAt = 0
local computing = false
local shown = false
local lastTarget: Vector3? = nil
local upgradesSeen = false -- opened locally (the server's flag follows GuideSeen)
local uiArrow: ScreenGui? = nil
local uiArrowHolder: Frame? = nil

local function hrp(): BasePart?
	local char = LocalPlayer.Character
	local h = char and char:FindFirstChild("HumanoidRootPart")
	return if h and h:IsA("BasePart") then h else nil
end

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

-- The guide step: the server's GameState.guide, else the legacy "never picked up a ball" rule.
function Guide.step(state: any?): string?
	local s = state or Ctx.state
	if type(s) ~= "table" then
		return nil
	end
	if type(s.guide) == "string" then
		return s.guide
	end
	local newPlayer
	if s.firstPickup ~= nil then
		newPlayer = s.firstPickup ~= true
	else
		local drops = type(s.stats) == "table" and tonumber(s.stats.drops) or 0
		newPlayer = (tonumber(s.tutorial) or 0) == 0 and drops == 0
	end
	return if newPlayer then "pile" else "done"
end

-- Targets ---------------------------------------------------------------------------------------------------------
local function pileCenter(): Vector3?
	local c = Ctx.lay("Pile.Center", nil)
	return if typeof(c) == "Vector3" then c else nil
end

local function liftStation(from: Vector3?): Vector3?
	local best: Vector3? = nil
	local bestD = math.huge
	for _, st in (Ctx.Layout.Stations or {}) :: { any } do
		if type(st) == "table" and st.kind == "Lift" and typeof(st.pos) == "Vector3" then
			local d = if from then (st.pos - from).Magnitude else 0
			if d < bestD then
				bestD = d
				best = st.pos
			end
		end
	end
	return best
end
Guide.liftStation = liftStation

local function supersizePad(): Vector3?
	local world = workspace:FindFirstChild("World")
	local pad = world and world:FindFirstChild("SupersizePad")
	if pad and pad:IsA("BasePart") then
		return pad.Position
	end
	return nil
end
Guide.supersizePad = supersizePad

-- Where the ground arrows lead right now (nil = hidden).
local function target(s: any, root: BasePart): Vector3?
	local g = Guide.step(s)
	if g == nil or g == "done" or g == "upgrades" or g == "shape" then
		return nil
	end
	if num("Deck") > 0 or num("SlideDeck") > 0 then
		return nil -- on the rail or on the slide
	end
	if num("Carry") > 0 then
		-- owner 2026-12-13: carrying balls during the tutorial's drops -> lead up the stairs to the floor 1 deck
		if g == "pile" or g == "pile2" then
			local d1 = Ctx.Layout.Decks and Ctx.Layout.Decks[1]
			if d1 and d1.Entry then
				local w, e = d1.Entry.W, d1.Entry.E
				return if (w - root.Position).Magnitude <= (e - root.Position).Magnitude then w else e
			end
		end
		return nil
	end
	if g == "pile" or g == "pile2" then
		return pileCenter()
	elseif g == "train" then
		local st = LocalPlayer:GetAttribute("Station")
		if type(st) == "string" and st ~= "" then -- "" = not training (an empty string is truthy in Luau)
			return nil -- already training
		end
		return liftStation(root.Position)
	elseif g == "supersize" then
		if type(s) == "table" and s.supersizeReady == true then
			return supersizePad()
		end
	end
	return nil
end

-- Chevrons --------------------------------------------------------------------------------------------------------
local function build()
	if folder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "MBDGuide"
	f.Parent = workspace
	folder = f
	for i = 1, MAX * 2 do
		local p = Instance.new("Part")
		p.Name = "Chevron" .. i
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Size = Vector3.new(0.7, 0.3, 3)
		p.Color = if ((i - 1) // 2) % 2 == 0 then C.Gold else C.Pink
		p.Transparency = 1
		p.CFrame = CFrame.new(0, -500, 0)
		p.Parent = f
		arms[i] = p
	end
end

local function hideAll()
	if not shown then
		return
	end
	shown = false
	for _, p in arms do
		p.Transparency = 1
	end
	table.clear(points)
	lastTarget = nil
end

local function straight(from: Vector3, to: Vector3)
	table.clear(points)
	table.insert(points, from)
	table.insert(points, to)
end

local function recompute(from: Vector3, to: Vector3)
	if computing then
		return
	end
	computing = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
		local ok = pcall(function()
			path:ComputeAsync(from, to)
		end)
		if lastTarget and (lastTarget - to).Magnitude < 0.5 then
			if ok and path.Status == Enum.PathStatus.Success then
				local wps = path:GetWaypoints()
				table.clear(points)
				for _, w in wps do
					table.insert(points, w.Position)
				end
			else
				straight(from - Vector3.new(0, 2.8, 0), Vector3.new(to.X, from.Y - 2.8, to.Z))
			end
		end
		computing = false
	end)
end

-- The point `d` studs along the polyline (and its direction), or nil past the end.
local function along(d: number): (Vector3?, Vector3?)
	local acc = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local seg = (b - a).Magnitude
		if seg > 1e-3 and acc + seg >= d then
			local u = (d - acc) / seg
			return a:Lerp(b, u), (b - a).Unit
		end
		acc += seg
	end
	return nil, nil
end

local LEFT = CFrame.new(-0.9, 0, 0) * CFrame.Angles(0, math.rad(-45), 0)
local RIGHT = CFrame.new(0.9, 0, 0) * CFrame.Angles(0, math.rad(45), 0)
local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}

-- The UPGRADES arrow (on screen) ------------------------------------------------------------------------------------
local function buildUiArrow()
	if uiArrow then
		return
	end
	local gui = Widgets.screen("MBDGuideArrow", 25, false)
	local holder = Instance.new("Frame")
	holder.Name = "Arrow"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Size = UDim2.fromOffset(180, 110)
	holder.Visible = false
	holder.Parent = gui
	local a = Instance.new("TextLabel")
	a.Name = "Glyph"
	a.BackgroundTransparency = 1
	a.Size = UDim2.new(1, 0, 0, 64)
	a.Font = UI.Font
	a.TextScaled = true
	a.Text = "▲"
	a.TextColor3 = C.Gold
	a.TextStrokeTransparency = 0
	a.TextStrokeColor3 = UI.TextStroke
	a.Parent = holder
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(0, 62)
	l.Size = UDim2.new(1, 0, 0, 34)
	l.Font = UI.Font
	l.TextScaled = true
	l.Text = GW.Upgrades or "Open UPGRADES!"
	l.TextColor3 = C.Flash
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.Parent = holder
	uiArrow = gui
	uiArrowHolder = holder
end

-- which = "upgrades" (the UPGRADES button) | "shop" (the SHOP button; owner 2026-12-13: the "buy a shape" step)
local function placeUiArrow(on: boolean, which: string?)
	local h = uiArrowHolder
	if not h then
		return
	end
	local b: GuiObject? = if which == "shop" then Hud.shopButton else Hud.upgradesButton
	if not on or not b or not b.Visible then
		h.Visible = false
		return
	end
	local glyph = h:FindFirstChild("Glyph") :: TextLabel?
	local label = h:FindFirstChild("Label") :: TextLabel?
	if not glyph or not label then
		return
	end
	label.Text = if which == "shop" then (GW.Shape or "Buy a new SHAPE in the SHOP!") else (GW.Upgrades or "Open UPGRADES!")
	local pos, size = b.AbsolutePosition, b.AbsoluteSize
	local sg = h:FindFirstAncestorWhichIsA("ScreenGui")
	local w = if sg then sg.AbsoluteSize.X else 1000
	local small = Widgets.small()
	local bounce = math.abs(math.sin(os.clock() * 5)) * (if small then 8 else 12)
	if small then
		-- phones: under the button (UPGRADES and SHOP sit side by side), pointing up
		h.AnchorPoint = Vector2.new(0.5, 0)
		h.Size = UDim2.fromOffset(140, 74)
		glyph.Text = "▲"
		glyph.Position = UDim2.fromOffset(0, 0)
		glyph.Size = UDim2.new(1, 0, 0, 46)
		label.Position = UDim2.fromOffset(0, 46)
		label.Size = UDim2.new(1, 0, 0, 26)
		local x = math.clamp(pos.X + size.X / 2, 74, w - 74)
		h.Position = UDim2.fromOffset(x, pos.Y + size.Y + 2 + bounce)
	else
		-- bigger screens: left of the button (SHOP is under it), pointing right
		h.AnchorPoint = Vector2.new(1, 0.5)
		h.Size = UDim2.fromOffset(280, 64)
		glyph.Text = "►"
		glyph.Position = UDim2.new(1, -64, 0, 0)
		glyph.Size = UDim2.fromOffset(64, 64)
		label.Position = UDim2.fromOffset(0, 14)
		label.Size = UDim2.new(1, -70, 0, 36)
		h.Position = UDim2.fromOffset(pos.X - 4 - bounce, pos.Y + size.Y / 2)
	end
	h.Visible = true
end

local KitShop: any = nil
local function shopOpen(): boolean
	if KitShop == nil then
		local ok, m = pcall(function()
			return require(Kit:WaitForChild("UI"):WaitForChild("Shop") :: ModuleScript)
		end)
		KitShop = if ok then m else false
	end
	if not KitShop then
		return false
	end
	local ok, open = pcall(KitShop.isOpen)
	return ok and open == true
end

local function markUpgradesSeen()
	if upgradesSeen then
		return
	end
	local g = Guide.step(nil)
	if g ~= "upgrades" then
		return
	end
	upgradesSeen = true
	placeUiArrow(false)
	task.spawn(function()
		local r = Ctx.remote("GuideSeen")
		if r and r:IsA("RemoteEvent") then
			r:FireServer("upgrades")
		elseif r and r:IsA("RemoteFunction") then
			pcall(function()
				(r :: RemoteFunction):InvokeServer("upgrades")
			end)
		end
	end)
end

-- Frame step --------------------------------------------------------------------------------------------------------
local bound = false
local function finish()
	if done then
		return
	end
	done = true
	if bound then
		bound = false
		RunService:UnbindFromRenderStep("MBDGuide")
	end
	local f = folder
	if f then
		f:Destroy()
	end
	folder = nil
	table.clear(arms)
	table.clear(points)
	shown = false
	lastTarget = nil
	local ua = uiArrow
	if ua then
		ua:Destroy()
	end
	uiArrow = nil
	uiArrowHolder = nil
end

local function step(dt: number)
	local s = Ctx.state
	local g = Guide.step(s)
	if g == "done" then
		finish()
		return
	end
	if g == "shape" then
		placeUiArrow(not shopOpen(), "shop")
	else
		placeUiArrow(g == "upgrades" and not upgradesSeen, "upgrades")
	end
	local root = hrp()
	local tgt = if root then target(s, root) else nil
	if not root or not tgt then
		hideAll()
		return
	end
	if not lastTarget or (lastTarget - tgt).Magnitude > 0.5 then
		lastTarget = tgt
		table.clear(points)
		pathAt = 0
	end
	local now = os.clock()
	if now - pathAt > 0.8 then
		pathAt = now
		if #points < 2 then
			straight(root.Position - Vector3.new(0, 2.8, 0), Vector3.new(tgt.X, root.Position.Y - 2.8, tgt.Z))
		end
		recompute(root.Position, tgt)
	end
	-- start the path at the character (the first waypoint lags while walking)
	if #points >= 1 then
		points[1] = root.Position - Vector3.new(0, 2.8, 0)
	end
	local total = 0
	for i = 1, #points - 1 do
		total += (points[i + 1] - points[i]).Magnitude
	end
	local stopAt = total - NEAR
	phase = (phase + dt * SPEED) % SPACING
	table.clear(moveParts)
	table.clear(moveCFs)
	shown = true
	local pulse = 0.15 + 0.15 * math.sin(now * 6)
	for i = 1, MAX do
		local d = 3 + (i - 1) * SPACING + phase
		local l, r = arms[2 * i - 1], arms[2 * i]
		local pos, dir = nil, nil
		if d < stopAt then
			pos, dir = along(d)
		end
		if pos and dir then
			local flat = Vector3.new(dir.X, 0, dir.Z)
			if flat.Magnitude < 0.05 then
				flat = Vector3.new(0, 0, -1)
			end
			local base = CFrame.lookAt(pos + Vector3.new(0, 0.25, 0), pos + Vector3.new(0, 0.25, 0) + flat.Unit)
			table.insert(moveParts, l)
			table.insert(moveCFs, base * LEFT)
			table.insert(moveParts, r)
			table.insert(moveCFs, base * RIGHT)
			-- fade in near you, fade out near the target
			local fade = math.clamp(math.min((d - 3) / 6, (stopAt - d) / 6), 0, 1)
			local t = 1 - (1 - pulse) * fade
			l.Transparency = t
			r.Transparency = t
		else
			l.Transparency = 1
			r.Transparency = 1
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Guide.Start()
	Ctx.on("UpgradesOpened", markUpgradesSeen)
	-- Start (or restart) whenever a GameState puts this player on a step before "done" (patch 5: not only the first
	-- State, so a later State, a reset save or a server that re-opens the chain still gets the chevrons)
	local function ensure()
		local g = Guide.step(nil)
		if g == nil or g == "done" or bound then
			return
		end
		done = false
		build()
		buildUiArrow()
		bound = true
		RunService:BindToRenderStep("MBDGuide", Enum.RenderPriority.Camera.Value + 5, step)
	end
	Ctx.on("State", ensure)
	ensure()
end

return Guide
