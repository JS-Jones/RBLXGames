--!strict
--[[
	Travel: the camera's moves between scenes (ui-engineer). Never a cut: it leans in while one scene sets up the next (Sim/Stage),
	and only at the end of the day does it go further.

	Travel.keep: boolean             this journey carries on through a scene change (the end of the day)
	Travel.Go(steps, keep?)                 steps = { Step }, played one after another; a new Go replaces an unfinished one
	Step = { t: number, to: Vector3?, push: number?, shift: number?, dark: number?, hold: number?, fn: (() -> ())? }
	       t seconds to get there (then `hold`, then fn). to = what it looks at, push = how far it goes toward it (0..0.97),
	       shift = where the camera stands along the room, dark = 0..1 (the inside of things)
	Travel.Step(dt)                  every frame (App)
	Travel.active: boolean           App leaves the camera to Travel while this is true
	Travel.Camera(base: CFrame): CFrame      the camera now, from the usual frame (before any shift)
	Travel.dark: number              how dark the inside is now
	Travel.hurry: boolean            the player is pressing: go faster
	Travel.Shift(): number           where it stands now (so App carries on from there)
	Travel.Start(shift)              where the camera stands as the journey begins
]]
local CamMath = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CamMath"))

local Travel = {}

export type Step = { t: number, to: Vector3?, push: number?, shift: number?, dark: number?, hold: number?, fn: (() -> ())? }
type Pose = { to: Vector3, push: number, shift: number, dark: number }

Travel.active = false
Travel.dark = 0
Travel.hurry = false
Travel.keep = false

local now: Pose = { to = Vector3.new(1.3, 5, 0), push = 0, shift = 0, dark = 0 }
local from: Pose = table.clone(now)
local steps: { Step } = {}
local i, t, fired = 0, 0, false

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * k * (k * (6 * k - 15) + 10)
end

function Travel.Start(shift: number)
	now = { to = now.to, push = 0, shift = shift, dark = 0 }
end

function Travel.Go(s: { Step }, keep: boolean?)
	Travel.keep = keep == true
	steps = s
	i, t, fired = 1, 0, false
	from = table.clone(now)
	Travel.active = #s > 0
end

function Travel.Stop()
	Travel.keep = false
	steps = {}
	Travel.active = false
	Travel.dark = 0
	now.push, now.dark = 0, 0
end

function Travel.Shift(): number
	return now.shift
end

function Travel.Step(dt: number)
	if not Travel.active then
		return
	end
	t += dt * (if Travel.hurry then 2.5 else 1)
	local s = steps[i]
	if not s then
		Travel.active = false
		return
	end
	local k = ease(t / math.max(s.t, 0.01))
	-- coming from no push, the thing it looks at is simply where it's going
	local start = if from.push < 0.01 and s.to then s.to else from.to
	now.to = if s.to then start:Lerp(s.to, k) else from.to
	now.push = from.push + ((s.push or 0) - from.push) * k
	now.shift = from.shift + ((s.shift or from.shift) - from.shift) * k
	now.dark = from.dark + ((s.dark or 0) - from.dark) * k
	Travel.dark = now.dark
	if t >= s.t + (s.hold or 0) then
		local fn = s.fn
		local mine = steps
		if fn and not fired then
			fired = true
			fn()
			if steps ~= mine then
				return -- fn started another journey
			end
		end
		from = table.clone(now)
		i, t, fired = i + 1, 0, false
		if i > #steps then
			Travel.active = false
			Travel.dark = 0
		end
	end
end

function Travel.Camera(base: CFrame): CFrame
	return CamMath.pushIn(base + Vector3.new(now.shift, 0, 0), now.to, now.push)
end

return Travel
