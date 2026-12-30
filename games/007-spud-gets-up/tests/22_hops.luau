--!strict
-- 22_hops: the move bot proves the route ONE STEP AT A TIME (rest -> each rest in its `next`), then chains the steps
-- into the file's whole route (Fork/Moves; coordinator plan 2026-12-30).
-- OFFLINE: tools/offline.py tests/22_hops.luau --set FILE=prologue|zone1|zone2 [--set ONLY=<rest id>]
--          [--set BUDGET=60] [--set NOISY=20]
-- Prints per step: HOP | from > to | found (moves) or TOO HARD (closest miss) | noisy % | the moves.
-- SERVER: nothing yet (routes are replayed by tests/21 once recorded).
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Course = require(Fork.Course)
local Moves = require(Fork.Moves)
local Sim = require(Fork.Sim)

local G = _G :: any
local FILE = G.FILE

local function fmtMove(m: any): string
	return string.format("%s@(%.1f,%.1f)->(%.1f,%.1f)/%d r%d", m.kind, m.dx, m.dy, m.ex, m.ey, m.n, m.release)
end

if FILE then
	local c = Course.forGen(Course.merge({ "prologue", "zone1", "zone2" }, "house"), 0)
	local budget = tonumber(G.BUDGET) or 60
	local nNoisy = tonumber(G.NOISY) or 20
	local found: { [string]: any } = {}
	for _, r in c.rests do
		if string.sub(r.id, 1, #FILE + 1) == FILE .. "." and (G.ONLY == nil or string.find("," .. tostring(G.ONLY) .. ",", "," .. r.id .. ",", 1, true)) then
			for _, nid in r.next do
				local to = Course.rest(c, nid)
				if not to then
					continue
				end
				test("hop " .. r.id .. " > " .. nid, function()
					local t0 = os.clock()
					local toward = if (to.x0 + to.x1) / 2 < (r.x0 + r.x1) / 2 then -1 else 1
					local w = r.x1 - r.x0
					local spots = { (r.x0 + r.x1) / 2 }
					if w > 5 then
						table.insert(spots, 1, if toward > 0 then r.x1 - 2 else r.x0 + 2)
					end
					-- every spot, single fine moves first (the most robust kind), then chains; every win is scored by the
					-- blind noisy player and the most forgiving one is the move a person would learn
					local best: any, bestCp: any, nz: any = nil, nil, nil
					local closest = { dist = math.huge, x = 0, y = 0 }
					local tried = 0
					for _, x in spots do
						local _, cp = Moves.startAt(c, r, x)
						local tEnd = os.clock() + budget / #spots
						local wins = {}
						for _, cfg in { { depth = 1, beam = 1, angleStep = 15, spacing = 0.75, want = 24, share = 0.25 }, { depth = 4, beam = 14, angleStep = 30, spacing = 1, want = 16, share = 1 }, { depth = 5, beam = 16, angleStep = 30, spacing = 1, want = 4, share = 1 } } do
							local left = (tEnd - os.clock()) * cfg.share
							if left < 2 or (cfg.depth == 5 and #wins > 0) then
								continue
							end
							local hh = Moves.hop(c, cp, to, { budget = left, want = cfg.want, depth = cfg.depth, beam = cfg.beam, angleStep = cfg.angleStep, spacing = cfg.spacing })
							tried += hh.tried
							if hh.closest.dist < closest.dist then
								closest = hh.closest
							end
							for _, w in hh.wins do
								table.insert(wins, w)
							end
						end
						for _, w in wins do
							local z = Moves.noisy(c, cp, w, to, nNoisy, 1)
							if not nz or z.rate > nz.rate then
								nz, best, bestCp = z, { ok = true, moves = w }, cp
							end
						end
						if nz and nz.rate >= 0.9 then
							break
						end
					end
					if not best then
						best = { ok = false, closest = closest, tried = tried }
					end
					local line
					if best.ok then
						assert(nz)
						if G.CORRECT then
							local nc = Moves.noisyCorrect(c, bestCp, best.moves, to, tonumber(G.NCORRECT) or 10, 7)
							print(string.format("CORRECT | %s > %s | blind %.0f %% | correcting %.0f %% (replans %.1f)", r.id, nid, nz.rate * 100, nc.rate * 100, nc.replans))
						end
						local moves = {}
						for _, m in best.moves do
							table.insert(moves, fmtMove(m))
						end
						local misses = {}
						for _, res in nz.results do
							if res ~= "ok" then
								misses[res] = (misses[res] or 0) + 1
							end
						end
						local ms = {}
						for k, v in misses do
							table.insert(ms, k .. " x" .. v)
						end
						found[r.id .. ">" .. nid] = { cp = bestCp, moves = best.moves }
						line = string.format("HOP | %s > %s | %d moves | %.0f %% | %s | misses: %s", r.id, nid, #best.moves, nz.rate * 100, table.concat(moves, " "), table.concat(ms, ", "))
					else
						line = string.format("HOP | %s > %s | TOO HARD (closest (%.1f, %.1f), %.1f from the rest; %d moves tried) | - |", r.id, nid, best.closest.x, best.closest.y, best.closest.dist, best.tried)
					end
					print(line .. string.format("  [%.0f s]", os.clock() - t0))
					expect(best.ok, "no hop found in the budget")
				end)
			end
		end
	end
	if G.CHAIN then
		-- the whole route of the file: follow next[1] from the file's first rest, each hop from where the last one
		-- really ended (re-searched when the remembered moves don't work from there)
		test("chain " .. FILE, function()
			local first = nil
			for _, r in c.rests do
				if string.sub(r.id, 1, #FILE + 1) == FILE .. "." then
					first = r
					break
				end
			end
			assert(first, "no rests")
			local sim, cp = Moves.startAt(c, first)
			local cur, steps, total = first, {}, 0
			local log = { start = 0, x = {}, y = {}, h = {} }
			for _ = 1, 40 do
				local nid = cur.next[1]
				local to = nid and Course.rest(c, nid)
				if not to then
					break
				end
				local f = found[cur.id .. ">" .. nid]
				local ok = false
				if f then
					local okR, rec, endCp = Moves.record(c, cp, f.moves, to)
					if okR then
						ok, cp = true, endCp
						for i = 1, #rec.x do
							table.insert(log.x, rec.x[i]); table.insert(log.y, rec.y[i]); table.insert(log.h, rec.h[i])
						end
						total += #f.moves
					end
				end
				if not ok then
					local h = Moves.hop(c, cp, to, { budget = budget, want = 1, depth = 4, beam = 10 })
					if h.ok then
						local _, rec, endCp = Moves.record(c, cp, h.moves, to)
						ok, cp = true, endCp
						for i = 1, #rec.x do
							table.insert(log.x, rec.x[i]); table.insert(log.y, rec.y[i]); table.insert(log.h, rec.h[i])
						end
						total += #h.moves
					end
				end
				table.insert(steps, (if ok then "" else "BROKEN at ") .. nid)
				if not ok then
					break
				end
				cur = to
			end
			Sim.restore(sim, cp)
			print(string.format("CHAIN | %s | %d moves, %.1f s of play | %s", FILE, total, #log.x * 4 / 240, table.concat(steps, " > ")))
			print(string.format("[route] chain:%s = { x = { %s }, y = { %s }, h = { %s } }", FILE, table.concat(log.x, ","), table.concat(log.y, ","), table.concat(log.h, ",")))
		end)
	end
end
