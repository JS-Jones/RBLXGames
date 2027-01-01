--!strict
--[[
	Shimmy: waddling a chair along the floor without getting up (gameplay engineer). PURE: no instances, no physics
	engine, so it behaves the same everywhere and tests can play it.

	The chair is a block on two pairs of legs. Holding a side leans him that way: the chair tips up on those legs.
	Let go in time and it drops back, landing a little further on: the higher it was tipped, the longer the step.
	Past the tipping point it falls over; leaning the other way in time saves it.

	Shimmy.new(cfg, x, from, to, blocks): State      blocks = { { x: number, need: number } } things on the floor: a step
	                                            over one counts only if the chair was tipped at least `need` (radians)
	Shimmy.step(s, lean: number, dt): { string }     lean -1..1; returns what happened: "lift", "land", "bonk", "save",
	                                            "fell", "up", "arrived"
	State = { x, angle (radians, + = tipped to the right), speed, peak, mode: "sit" | "fall" | "down", falls, steps }
]]

local Shimmy = {}

export type Block = { x: number, need: number }
export type State = {
	cfg: any,
	x: number,
	goalX: number, -- where the last landing put it (x glides there)
	from: number,
	to: number,
	blocks: { Block },
	angle: number,
	speed: number,
	peak: number,
	mode: string,
	timer: number,
	falls: number,
	steps: number,
	risky: boolean,
	arrived: boolean,
}

function Shimmy.new(cfg: any, x: number, from: number, to: number, blocks: { Block }?): State
	return {
		cfg = cfg, x = x, goalX = x, from = from, to = to, blocks = blocks or {}, angle = 0, speed = 0, peak = 0,
		mode = "sit", timer = 0, falls = 0, steps = 0, risky = false, arrived = false,
	}
end

-- Where a step from x of length d ends, given what lies on the floor and how high the chair was tipped.
local function clip(s: State, d: number, peak: number): (number, boolean)
	local target = s.goalX + d
	local half = s.cfg.ShimmyBase
	local bonk = false
	for _, b in s.blocks do
		local front = s.goalX + math.sign(d) * half
		local ahead = (b.x - front) * math.sign(d)
		if ahead >= -0.05 and ahead < math.abs(d) and peak < b.need then
			target = b.x - math.sign(d) * (half + 0.05)
			if (target - s.goalX) * math.sign(d) < 0 then
				target = s.goalX
			end
			bonk = true
		end
	end
	return math.clamp(target, s.from, s.to), bonk
end

function Shimmy.step(s: State, lean: number, dt: number): { string }
	local cfg = s.cfg
	local out: { string } = {}
	local tip = math.rad(cfg.ShimmyTip)
	s.x += (s.goalX - s.x) * (1 - math.exp(-14 * dt))
	if s.mode == "fall" then
		s.speed += math.sign(s.angle) * 14 * dt
		s.angle += s.speed * dt
		if math.abs(s.angle) >= math.rad(84) then
			s.angle = math.sign(s.angle) * math.rad(84)
			s.speed = 0
			s.mode = "down"
			s.timer = cfg.ShimmyDown
			s.falls += 1
			table.insert(out, "fell")
		end
		return out
	elseif s.mode == "down" then
		s.timer -= dt
		if s.timer <= 0 then
			-- somehow, he is upright again. He did not get up. A little ground is lost
			s.mode = "sit"
			s.angle, s.speed, s.peak, s.risky = 0, 0, 0, false
			s.goalX = math.max(s.from, s.goalX - cfg.ShimmyLose)
			table.insert(out, "up")
		end
		return out
	end
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		local was = s.angle
		local side = if s.angle ~= 0 then math.sign(s.angle) else math.sign(lean)
		if s.angle == 0 and math.abs(lean) * cfg.ShimmyPush <= cfg.ShimmyWeight then
			s.speed = 0
			break -- all four legs on the floor
		end
		-- the weight pulls it back down, less the further it tips, and pulls it over past the tipping point
		local acc = cfg.ShimmyPush * lean - side * cfg.ShimmyWeight * (1 - math.abs(s.angle) / tip) - cfg.ShimmyDamp * s.speed
		if was == 0 and s.peak == 0 then
			table.insert(out, "lift")
		end
		s.speed += acc * h
		s.angle += s.speed * h
		s.peak = math.max(s.peak, math.abs(s.angle))
		if math.abs(s.angle) > tip * 0.86 then
			s.risky = true
		end
		if was ~= 0 and math.sign(s.angle) ~= math.sign(was) then
			-- down on all four: the step
			local peak = s.peak
			local d = math.sign(was) * peak * cfg.ShimmyStride
			if peak > math.rad(3) then
				local to, bonk = clip(s, d, peak)
				s.goalX = to
				s.steps += 1
				table.insert(out, if bonk then "bonk" else "land")
				if s.risky then
					table.insert(out, "save")
				end
			end
			s.angle, s.speed, s.peak, s.risky = 0, 0, 0, false
			if s.goalX >= s.to - 0.05 and not s.arrived then
				s.arrived = true
				table.insert(out, "arrived")
			end
			break
		end
		if math.abs(s.angle) > tip * 1.12 then
			s.mode = "fall"
			s.speed = math.sign(s.angle) * math.max(1.2, math.abs(s.speed))
			break
		end
	end
	return out
end

return Shimmy
