--!strict
--[[
	Fork/House: the whole house as one course per generation, the sim options for a saved state, and where a saved
	pose goes (decision 11). Owner: gameplay-engineer. Shared: the server (Game) and the client (Loop) build the SAME
	sim from it, so a GameSync checkpoint restores bit for bit.

	House.course(gen): Course.Data          Course.merge of house.json's zone files (cached), with that generation's
	                                        cakes (Course.forGen: gen 0 the five, later the grey one)
	House.simOpts(st): SimOpts              st = { free, cakesEaten = { int }, turnSeen, turnDone }: pinned unless free;
	                                        rules = (turnDone and 0 or 1) + 2 (the turn freeze, the summit freeze)
	House.summit(): { x0, x1, y }           House.shaft(): { x0, x1, y }   (house.json)
	House.place(course, pose?): (x, y, c, s, rest?)
	    pose = { restId, dx, x, y }: on that rest's CURRENT top (x = x0 + dx, kept 2.5 inside its ends), upright.
	    An unknown rest id (a map edit): Course.restBelow(pose.x, pose.y). No pose or nothing found: the start (hearth).
	House.restOf(course, x, y): (rest?, dx)  the rest a resting chair centre is on (restAt, else restBelow)
]]

local Course = require(script.Parent.Course)
local Tuning = require(script.Parent.Tuning)

local House = {}

local base: any = nil
local perGen: { [string]: any } = {}

function House.base(): any
	if not base then
		local files = {}
		for _, z in Course.house().zones do
			table.insert(files, z.file)
		end
		base = Course.merge(files, "house")
	end
	return base
end

function House.course(gen: number): any
	local key = if gen <= 0 then "first" else "later"
	local c = perGen[key]
	if not c then
		c = Course.forGen(House.base(), if gen <= 0 then 0 else 1)
		perGen[key] = c
	end
	return c
end

function House.summit(): { x0: number, x1: number, y: number }
	local s = Course.house().summit
	return { x0 = s.x0, x1 = s.x1, y = s.y }
end

function House.shaft(): { x0: number, x1: number, y: number }
	local s = Course.house().shaft
	return { x0 = s[1], x1 = s[2], y = 24 } -- above the kitchen ceiling (22) only the shaft is open
end

function House.simOpts(st: { [string]: any }): { [string]: any }
	return {
		mode = if st.free then nil else "pinned",
		eaten = st.cakesEaten or {},
		turnSeen = st.turnSeen == true,
		rules = (if st.turnDone then 0 else 1) + 2,
		summit = House.summit(),
	}
end

local function onRest(r: any, dx: number): (number, number)
	local lo, hi = r.x0 + 2.5, r.x1 - 2.5
	local x = if lo <= hi then math.clamp(r.x0 + dx, lo, hi) else (r.x0 + r.x1) / 2
	return x, r.y + Tuning.RestHeight
end

function House.place(course: any, pose: any): (number, number, number, number, any)
	if type(pose) == "table" then
		local r = if type(pose.restId) == "string" then Course.rest(course, pose.restId) else nil
		local dx = if type(pose.dx) == "number" then pose.dx else nil
		if not r and type(pose.x) == "number" and type(pose.y) == "number" then
			r = Course.restBelow(course, pose.x, pose.y)
			dx = if r then pose.x - r.x0 else nil
		end
		if r then
			local x, y = onRest(r, dx or (r.x1 - r.x0) / 2)
			return x, y, 1, 0, r
		end
	end
	return course.chair.x, course.chair.y, 1, 0, nil
end

function House.restOf(course: any, x: number, y: number): (any, number)
	local r = Course.restAt(course, x, y) or Course.restBelow(course, x, y)
	return r, if r then x - r.x0 else 0
end

return House
