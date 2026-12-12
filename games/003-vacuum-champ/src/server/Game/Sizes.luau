--!strict
--[[
	Game/Sizes: avatar sizes by Model:ScaleTo (contract 9, adv. 2). No Humanoid scale values, no ApplyDescription.
	Sizes.measure(char): number     body height at scale 1 (Head top to the lowest leg/foot bottom, no Accessories);
	                                stored as the character attribute BaseHeight (and the player's)
	Sizes.apply(a, target, secs?)   target "Normal" | "Small" | "Tiny" | "Bin"; secs > 0 = stepped in Sizes.step
	Sizes.step()                    advances stepped shrinks (Clock only, no task.wait)
	Sizes.targetScale(baseHeight, target): number   PURE
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Ctx = require(script.Parent.Ctx)

local Sizes = {}

type Job = { char: Model, from: number, to: number, t0: number, dur: number, done: number }
local jobs: { [Model]: Job } = {}

function Sizes.targetScale(baseHeight: number, target: string): number
	local hgt = (Config.Heights :: any)[target] or 5
	local b = if baseHeight > 0.5 then baseHeight else 5
	return math.clamp(hgt / b, 0.05, 4)
end

function Sizes.measure(char: Model): number
	local cached = char:GetAttribute("BaseHeight")
	if type(cached) == "number" then
		return cached
	end
	local scale = char:GetScale()
	local top: number? = nil
	local bottom: number? = nil
	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		top = head.Position.Y + head.Size.Y / 2
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and not d:FindFirstAncestorOfClass("Accessory") then
			local low = d.Position.Y - d.Size.Y / 2
			local hi = d.Position.Y + d.Size.Y / 2
			if bottom == nil or low < bottom then
				bottom = low
			end
			if top == nil then
				top = hi
			end
		end
	end
	local hgt = 5
	if top and bottom and top > bottom then
		hgt = (top - bottom) / math.max(scale, 0.01)
	end
	char:SetAttribute("BaseHeight", hgt)
	return hgt
end

local function scaleKeepingFeet(char: Model, s: number)
	local ok, cf, size = pcall(char.GetBoundingBox, char)
	local before = if ok then cf.Position.Y - size.Y / 2 else nil
	pcall(char.ScaleTo, char, s)
	if before then
		local ok2, cf2, size2 = pcall(char.GetBoundingBox, char)
		if ok2 then
			local after = cf2.Position.Y - size2.Y / 2
			local dy = before - after
			if math.abs(dy) > 0.01 then
				pcall(char.PivotTo, char, char:GetPivot() + Vector3.new(0, dy, 0))
			end
		end
	end
end

function Sizes.apply(a: any, target: string, secs: number?)
	if target ~= "Bin" then
		a.size = target
		Kit.Handles.setAttr(a.h, "Size", target)
	end
	local char = Kit.Handles.character(a.h)
	if not char then
		return
	end
	local base = Sizes.measure(char)
	if a.h.player then
		Kit.Handles.setAttr(a.h, "BaseHeight", base)
	end
	local want = Sizes.targetScale(base, target)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and target ~= "Bin" then
		hum.UseJumpPower = true
		hum.JumpPower = (Config.JumpBySize :: any)[target] or 50
		hum.WalkSpeed = Config.WalkSpeed
	end
	if secs and secs > 0 then
		jobs[char] = { char = char, from = char:GetScale(), to = want, t0 = Ctx.now(), dur = secs, done = 0 }
	else
		jobs[char] = nil
		scaleKeepingFeet(char, want)
	end
end

function Sizes.step()
	local now = Ctx.now()
	for char, j in jobs do
		if not char.Parent then
			jobs[char] = nil
			continue
		end
		local alpha = math.clamp((now - j.t0) / j.dur, 0, 1)
		local stepN = math.floor(alpha * Config.ShrinkSteps + 1e-6)
		if stepN > j.done then
			j.done = stepN
			scaleKeepingFeet(char, j.from + (j.to - j.from) * (stepN / Config.ShrinkSteps))
		end
		if alpha >= 1 then
			jobs[char] = nil
		end
	end
end

function Sizes.reset()
	table.clear(jobs)
end

return Sizes
