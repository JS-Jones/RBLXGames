--!strict
--[[
	Looks: the one place where the visible models plug into the physical room (gameplay engineer owns the slot; the
	artists own what they register). Physics shapes never change: a look is welded on (massless, no collision, no
	query) and the prop's own plain parts are hidden once it is on.

	Looks.props[kind] = function(model: Model, pivot: CFrame): Instance?
		Called by Session for every prop of that kind right after it is built (pivot = its Layout pivot). Return the
		skin (already welded, or a BasePart/Model that Looks welds to model.PrimaryPart), or nil if it isn't ready
		yet (Looks retries every 0.5 s for 20 s while the prop exists).
	Looks.body: ((name: string, parent: Instance) -> any)?
		Replaces Bodies.Build for the character (must return { model, mouth, Pose(pose) }); nil = Bodies.
	Looks.Dress(model, pivot)                 what Session calls (safe: an error in a look never breaks the room)
]]

local Looks = {}

Looks.props = {} :: { [string]: (Model, CFrame) -> Instance? }
Looks.body = nil :: ((string, Instance) -> any)?

local function weldOn(model: Model, skin: Instance)
	local root = model.PrimaryPart
	if not root or skin.Parent == model then
		return -- already dressed by the look itself (it welds and hides on its own)
	end
	local parts: { BasePart } = {}
	if skin:IsA("BasePart") then
		table.insert(parts, skin)
	end
	for _, d in skin:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	for _, p in parts do
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		if not p:FindFirstChildOfClass("WeldConstraint") then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	skin.Name = "Look"
	if skin.Parent ~= model then
		skin.Parent = model
	end
	-- the plain physical parts stay (all their physics), just unseen
	for _, c in model:GetChildren() do
		if c:IsA("BasePart") then
			c.Transparency = 1
		end
	end
end

local function try(model: Model, pivot: CFrame, f: (Model, CFrame) -> Instance?): boolean
	local ok, skin = pcall(f, model, pivot)
	if ok and skin then
		weldOn(model, skin :: Instance)
		return true
	end
	return not ok -- an error: stop retrying
end

function Looks.Dress(model: Model, pivot: CFrame)
	local kind = model:GetAttribute("Kind")
	local f = if type(kind) == "string" then Looks.props[kind] else nil
	if not f then
		return
	end
	local fn = f :: (Model, CFrame) -> Instance?
	if try(model, pivot, fn) then
		return
	end
	task.spawn(function()
		for _ = 1, 40 do
			task.wait(0.5)
			if not model.Parent or try(model, pivot, fn) then
				return
			end
		end
	end)
end

return Looks
