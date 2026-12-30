--!strict
--[[
	Fork/Bot: a search bot that plays the fork sim through the player's own input (aim offset + HOLD), to prove
	each obstacle can be cleared. Owner: gameplay-engineer. Pure (no services); headless tests and offline tools only.

	Bot.search(course, obstacle, opts?): Result
	    Beam search over short gestures: each gesture moves the aim (like a mouse or a thumb) in a straight line from
	    where it is to one of Bot.Targets over segBlocks input blocks, with HOLD up, down, or re-grabbed (up, then down). Nodes are
	    sim checkpoints; the score is progress along obstacle.path; duplicates (same cell, dig and aim) are merged.
	    opts = { beam = 14, maxSegs = 240, segBlocks = 12, settleBlocks = 30, lookBlocks = 0 (safety look-ahead),
	           yield = (() -> ())? (called once per segment), holdModes = { 0, 1, 2 } (0 up, 1 down, 2 re-grab),
	           startCp = checkpoint? (continue from a state), targets = { {x, y} }? (gesture end points),
	           score = ((sim) -> number)? (replaces the path score), visit = ((sim) -> ())? (every child state),
	           goal = ((sim) -> boolean)? (replaces Course.inGoal), course = Data? (the sim's course if startCp
	           comes from a merged course) }
	    Result = { ok, segs, steps, seconds (sim time), log = Sim.InputLog from the obstacle's start, score }
	    The log is exactly what a player's client would send: replay it with Sim.replay from a fresh Sim.new.
	Bot.replay(course, obstacle, log): (boolean, sim)   -- runs a recorded log, true if the goal was reached and held
	Bot.progress(obstacle, x, y): number                 -- the path score
]]

local Sim = require(script.Parent.Sim)
local Course = require(script.Parent.Course)

local Bot = {}

-- gesture end points (aim offsets from the pivot): a 1.5-stud grid inside the fork's reach
Bot.Targets = {}
for gx = -6, 6 do
	for gy = -6, 6 do
		local x, y = gx * 1.5, gy * 1.5
		local d = math.sqrt(x * x + y * y)
		if d >= 2.4 and d <= 9.1 then
			table.insert(Bot.Targets, { x, y })
		end
	end
end

function Bot.progress(o: any, x: number, y: number): number
	local path = o.path
	local best, bestScore = math.huge, 0
	local acc = 0
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local ex, ey = b.x - a.x, b.y - a.y
		local len = math.sqrt(ex * ex + ey * ey)
		local u = math.clamp(((x - a.x) * ex + (y - a.y) * ey) / (len * len), 0, 1)
		local dx, dy = x - (a.x + ex * u), y - (a.y + ey * u)
		local d = math.sqrt(dx * dx + dy * dy)
		if d <= best + 0.5 then
			best = math.min(best, d)
			bestScore = acc + u * len - 1.5 * d
		end
		acc += len
	end
	return bestScore
end

local goalOverride: ((any) -> boolean)? = nil
local function inGoal(o: any, sim: any): boolean
	if goalOverride then
		return goalOverride(sim)
	end
	return Course.inGoal(o, sim)
end

type Node = { cp: { number }, ax: number, ay: number, hold: boolean, parent: Node?, gx: { number }?, gy: { number }?, gh: { number }?, score: number, segs: number }

function Bot.search(course: any, o: any, opts: { [string]: any }?): { [string]: any }
	local op = opts or {}
	local beamW = op.beam or 14
	local maxSegs = op.maxSegs or 240
	local segBlocks = op.segBlocks or 12
	local settle = op.settleBlocks or 30
	local lookBlocks = op.lookBlocks or 0
	local holdModes = op.holdModes or { 0, 1, 2 }
	local targets = op.targets or Bot.Targets
	local scoreFn, visit = op.score, op.visit
	goalOverride = op.goal
	local start = table.clone(course)
	start.chair, start.aim = o.chair, o.aim
	local sim = Sim.new(start, { mode = o.mode, eaten = o.eaten })
	local per = sim.t.InputEvery
	local ax0, ay0 = o.aim.x, o.aim.y
	if op.startCp then
		-- continue from a checkpoint (chained routes); the aim starts where that sim's input was
		Sim.restore(sim, op.startCp)
		ax0, ay0 = sim.aimX / sim.t.AimQuant, sim.aimY / sim.t.AimQuant
	end
	local root: Node = { cp = Sim.checkpoint(sim), ax = ax0, ay = ay0, hold = false, score = -math.huge, segs = 0 }
	local beam = { root }
	local found: Node? = nil
	for seg = 1, maxSegs do
		local cand: { Node } = {}
		local seen: { [string]: Node } = {}
		for _, node in beam do
			for _, tg in targets do
				for _, hv in holdModes do
					-- 0 = HOLD up, 1 = HOLD down, 2 = re-grab (up for the first third of the gesture, then down)
					local hold = hv >= 1
					Sim.restore(sim, node.cp)
					local gx, gy, gh = table.create(segBlocks), table.create(segBlocks), table.create(segBlocks)
					for b = 1, segBlocks do
						local f = math.min(1, b / (segBlocks * 0.6))
						local ax = node.ax + (tg[1] - node.ax) * f
						local ay = node.ay + (tg[2] - node.ay) * f
						Sim.setInput(sim, ax, ay, if hv == 2 then b > segBlocks // 3 else hold)
						gx[b], gy[b], gh[b] = sim.pAimX, sim.pAimY, sim.pHold
						for _ = 1, per do
							Sim.step(sim)
						end
					end
					if visit then
						visit(sim)
					end
					local score = if scoreFn then scoreFn(sim) else Bot.progress(o, sim.cx, sim.cy)
					local endCp = nil
					if lookBlocks > 0 and o.goal ~= "cake" then
						-- safety: keep the gesture's end pose for a moment; a pose that can't be held scores its fall
						endCp = Sim.checkpoint(sim)
						for _ = 1, lookBlocks do
							Sim.setInput(sim, tg[1], tg[2], hold)
							for _ = 1, per do
								Sim.step(sim)
							end
						end
						score = math.min(score, if scoreFn then scoreFn(sim) else Bot.progress(o, sim.cx, sim.cy))
						Sim.restore(sim, endCp)
					end
					if o.goal == "cake" then
						score = 0
						for i = 1, sim.nCakes do
							local k = (i - 1) * 8
							if sim.cakes[k + 5] == 1 then
								score += 1000
							elseif sim.cakes[k + 5] == 0 then
								local mx, my = sim.cx + sim.t.MouthX, sim.cy + sim.t.MouthY
								local dx, dy = sim.cakes[k + 1] - mx, sim.cakes[k + 2] - my
								score -= math.sqrt(dx * dx + dy * dy)
							else
								score -= 100
							end
						end
					end
					local child: Node = {
						cp = Sim.checkpoint(sim),
						ax = tg[1],
						ay = tg[2],
						hold = hold,
						parent = node,
						gx = gx,
						gy = gy,
						gh = gh,
						score = score,
						segs = seg,
					}
					if inGoal(o, sim) then
						-- the goal must hold: let go and rest for settle blocks
						local cp = child.cp
						local ok = true
						if o.goal ~= "cake" then
							for _ = 1, settle do
								Sim.setInput(sim, tg[1], tg[2], hold)
								for _ = 1, per do
									Sim.step(sim)
								end
							end
							ok = inGoal(o, sim)
						end
						Sim.restore(sim, cp)
						if ok then
							found = child
							break
						end
					end
					local key = string.format("%d,%d,%d,%d,%d", math.floor(sim.cx * 2), math.floor(sim.cy * 2), sim.dug, math.floor(tg[1] / 3), math.floor(tg[2] / 3))
					if sim.nCakes > 0 then
						key ..= string.format(",%d,%d", math.floor(sim.cakes[1] * 4), math.floor(sim.cakes[2] * 4))
					end
					local prev = seen[key]
					if not prev or prev.score < score then
						if not prev then
							table.insert(cand, child)
						else
							local idx = table.find(cand, prev)
							if idx then
								cand[idx] = child
							end
						end
						seen[key] = child
					end
				end
				if found then
					break
				end
			end
			if found then
				break
			end
		end
		if found then
			break
		end
		table.sort(cand, function(a, b)
			return a.score > b.score
		end)
		beam = {}
		for i = 1, math.min(beamW, #cand) do
			beam[i] = cand[i]
		end
		if op.yield then
			op.yield() -- headless servers stop scripts that run too long without yielding
		end
		if op.verbose and seg % 10 == 0 then
			print(string.format("[bot] %s seg %d best %.2f", o.id, seg, beam[1] and beam[1].score or 0))
		end
	end
	goalOverride = nil
	local best = found or beam[1]
	-- rebuild the log
	local chain = {}
	local n: Node? = best
	while n and n.parent do
		table.insert(chain, 1, n)
		n = n.parent
	end
	local log = { start = 0, x = {}, y = {}, h = {} }
	for _, c in chain do
		for b = 1, #(c.gx :: { number }) do
			table.insert(log.x, (c.gx :: { number })[b])
			table.insert(log.y, (c.gy :: { number })[b])
			table.insert(log.h, (c.gh :: { number })[b])
		end
	end
	return {
		ok = found ~= nil,
		segs = #chain,
		steps = #log.x * per,
		seconds = #log.x * per * sim.t.Step,
		log = log,
		score = best.score,
		endCp = best.cp,
	}
end

function Bot.replay(course: any, o: any, log: any): (boolean, any)
	local start = table.clone(course)
	start.chair, start.aim = o.chair, o.aim
	local sim = Sim.new(start, { mode = o.mode, eaten = o.eaten })
	Sim.replay(sim, log, #log.x)
	if not inGoal(o, sim) then
		return false, sim
	end
	if o.goal ~= "cake" and #log.x > 0 then
		-- held: keep the last input for the search's settle time; the chair must still be in the goal
		local n = #log.x
		local hold = { start = 0, x = table.create(30, log.x[n]), y = table.create(30, log.y[n]), h = table.create(30, log.h[n]) }
		Sim.replay(sim, hold, 30)
	end
	return inGoal(o, sim), sim
end

return Bot
