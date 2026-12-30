--!strict
--[[
	HeightHud: the climb's HUD (ui-engineer; style.md "UI look", contract 1): the height number, the height bar
	(Kit ProgressMap with a tick at every zone line from Course.zoneLines(), YOU, plus our BEST marker on its track),
	zone banners and NEW BEST. In the prologue the cake counter shows instead (same top-left spot).

	HeightHud.Start(app)
	HeightHud.update(app, dt)    reads app.phase, app.height, app.best, app.eaten, app.cakesTotal
	HeightHud.zone(app, n)       the banner for zone n (GameEvent Zone, or the client's own first entry in stub mode)
	HeightHud.newBest(app, m)    the toast (GameEvent NewBest)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Hud = require(script.Parent.Hud)
local Sound = require(script.Parent.Sound)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))
local Course: any = require(Shared:WaitForChild("Fork"):WaitForChild("Course"))

local HeightHud = {}

local heightChip: Frame? = nil
local heightLabel: TextLabel? = nil
local cakesChip: Frame? = nil
local cakesLabel: TextLabel? = nil
local mapHolder: Frame? = nil
local bestMark: Frame? = nil
local ProgressMap: any = nil
local lines: { number } = {}
local shownHeight = -1

function HeightHud.Start(app: any)
	heightChip, heightLabel = Hud.chip("Height", Theme.UI.TextSizes.Number)
	cakesChip, cakesLabel = Hud.chip("Cakes", Theme.UI.TextSizes.Body)
	local ok, l = pcall(Course.zoneLines)
	lines = if ok and type(l) == "table" then l else { 0 }
	-- the bar: a holder frame takes the slot; the kit map fills it
	local holder = Instance.new("Frame")
	holder.Name = "Map"
	holder.BackgroundTransparency = 1
	holder.Parent = Hud.gui
	Hud.bind(holder, "Map")
	mapHolder = holder
	-- the kit map refreshes on RenderStepped, which exists only for local scripts: a real client always has it; the
	-- headless smoke test (modules required by a server Script) gets the holder, BEST and goal markers without it
	-- (REQUEST for kit: a ProgressMap option for a caller-driven refresh, so tests can build it too)
	local okMap, err = true, nil
	if RunService:IsClient() then
		okMap, err = pcall(function()
			ProgressMap = require(Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("ProgressMap") :: any)
			local ticks = {}
			for i, y in lines do
				local z = Content.Zones[i]
				table.insert(ticks, { value = y, label = if i < #lines and z then z.Name else "", color = Theme.Colors.Ink })
			end
			local m = ProgressMap.new(holder, {
				ticks = ticks,
				min = lines[1],
				max = lines[#lines],
				width = 18,
				labelWidth = 0,
				others = false,
				value = function(plr: Player)
					return if plr == game:GetService("Players").LocalPlayer then app.height else nil
				end,
			})
			m.frame.Size = UDim2.fromScale(1, 1)
		end)
	else
		ProgressMap = require(Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("ProgressMap") :: any)
	end
	if not okMap then
		warn("[HeightHud] ProgressMap: " .. tostring(err))
	end
	local best = Instance.new("Frame")
	best.Name = "Best"
	best.AnchorPoint = Vector2.new(1, 0.5)
	best.Size = UDim2.fromOffset(14, 14)
	best.BackgroundColor3 = Theme.UI.Hud.HeightBar.Best
	best.BackgroundTransparency = Theme.UI.Hud.HeightBar.BestTransparency
	best.Visible = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = best
	best.Parent = holder
	bestMark = best
	-- the goal at the top of the bar: a CakePink dot
	local goal = Instance.new("Frame")
	goal.Name = "Goal"
	goal.AnchorPoint = Vector2.new(1, 1)
	goal.Position = UDim2.new(1, 0, 0, 0)
	goal.Size = UDim2.fromOffset(18, 18)
	goal.BackgroundColor3 = Theme.UI.Hud.HeightBar.Goal
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(1, 0)
	gc.Parent = goal
	goal.Parent = holder
end

function HeightHud.update(app: any, _dt: number)
	local climb = app.phase == "Climb" or app.phase == "Summit"
	local prologue = app.phase == "Prologue"
	if heightChip then
		heightChip.Visible = climb
	end
	if mapHolder then
		mapHolder.Visible = climb
	end
	if cakesChip then
		cakesChip.Visible = prologue and (app.gen or 0) == 0
	end
	if climb and heightLabel and app.height ~= shownHeight then
		shownHeight = app.height
		heightLabel.Text = string.format(Content.Hud.Height, app.height)
	end
	if prologue and cakesLabel then
		cakesLabel.Text = string.format(Content.Prologue.Count, app.eaten or 0)
	end
	local b, holder = bestMark, mapHolder
	if b and holder and climb and ProgressMap and type(app.best) == "number" and app.best > 0 then
		local hgt = math.max(1, holder.AbsoluteSize.Y)
		local ok, _, y = pcall(ProgressMap.place, {}, app.best, hgt, lines[1], lines[#lines])
		if ok and type(y) == "number" then
			b.Visible = true
			b.Position = UDim2.new(1, -2, 0, y)
		end
	elseif b then
		b.Visible = false
	end
end

function HeightHud.zone(_app: any, n: number)
	local z = Content.Zones[n]
	if z and z.Banner then
		Hud.banner(z.Banner, 2.8)
		Sound.play("Banner")
	end
end

function HeightHud.newBest(_app: any, m: number)
	Hud.toast(string.format(Content.Hud.NewBest, m), 2.5)
	Sound.play("NewBest")
end

return HeightHud
