--!strict
--[[
	Table/Flippers: moves the World's anchored FlipperL / FlipperR models from the local sim (design/contract.md 7.6).
	Owner: gameplay-engineer (WP-Table). The server never moves them; each client shows its own flippers.
	Yaw (Layout.toWorldCFrame): left = sim.flipperDeg; right = -sim.flipperDeg (Models.Flipper("R") points along -X).
	The Spine strip brightens while FLIP is held and flashes white on a PERFECT flip hit (Theme.Fx.HitFlash); a remote
	orb's FlipHit flag gives a faint 0.15 s moonlight "ghost flipper" flash (contract 7.6).

	Flippers.init()       -- finds workspace.World.Table.FlipperL/R in a task (30 s timeout; never blocks)
	Flippers.update(dt)   -- after Sim.advance, so input -> Sim.setFlip -> Flippers.update share one render step
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Layout"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)

local Flippers = {}

type Side = { model: Model, spine: BasePart?, spineColor: Color3, lastDeg: number }

local sides: { [string]: Side } = {}
local inited = false
local perfectUntil = 0
local PERFECT_FLASH = 0.15
local GHOST_FLASH = 0.15

local function bind(world: Instance)
	local tbl = world:WaitForChild("Table", 10)
	if not tbl then
		Ctx.warnOnce("flippers:table", "workspace.World.Table not found; flippers stay still")
		return
	end
	for _, side in { "L", "R" } do
		local m = tbl:WaitForChild("Flipper" .. side, 10)
		if m and m:IsA("Model") then
			local spine = m:FindFirstChild("Spine", true)
			local sp: BasePart? = if spine and spine:IsA("BasePart") then spine else nil
			sides[side] = {
				model = m,
				spine = sp,
				spineColor = if sp then sp.Color else Theme.Colors.FlipGlow,
				lastDeg = math.huge,
			}
		else
			Ctx.warnOnce("flippers:" .. side, "Flipper" .. side .. " not found")
		end
	end
end

function Flippers.init()
	if inited then
		return
	end
	inited = true
	task.spawn(function()
		local world = Ctx.waitWorld(30)
		if world then
			bind(world)
		else
			Ctx.warnOnce("flippers:world", "workspace.World did not appear in 30 s; flippers stay still")
		end
	end)
	local bus = Ctx.bus
	if bus then
		bus.On("FlipHit", function(p)
			if p.perfect == true then
				perfectUntil = os.clock() + PERFECT_FLASH
			end
		end)
	end
end

function Flippers.update(_dt: number)
	local sim = Ctx.sim
	local deg = sim.flipperDeg
	local flippers = sim.layout.flippers
	local now = os.clock()
	local perfect = now < perfectUntil
	for name, s in sides do
		if s.model.Parent == nil then
			continue
		end
		if math.abs(deg - s.lastDeg) > 1e-3 then
			s.lastDeg = deg
			local def = flippers[name]
			local yaw = if name == "L" then deg else -deg
			s.model:PivotTo(Layout.toWorldCFrame(def.px, def.py, 0, yaw))
		end
		local spine = s.spine
		if spine then
			local c = s.spineColor
			local ghostAt = Ctx.flashAt.RemoteFlipHit
			if perfect then
				c = Theme.Fx.HitFlash
			elseif ghostAt and now - ghostAt < GHOST_FLASH and not sim.flipHeld then
				-- the "ghost flipper": another ball was flipped on its owner's screen (contract 7.6)
				c = s.spineColor:Lerp(Theme.Colors.Moonlight, 0.7)
			elseif sim.flipHeld then
				c = s.spineColor:Lerp(Theme.Fx.HitFlash, 0.45)
			end
			if spine.Color ~= c then
				spine.Color = c
			end
		end
	end
end

return Flippers
