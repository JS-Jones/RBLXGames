--!strict
--[[
	Game/Board: the cliff board state, the world sync and the best lane (owner: gameplay-engineer; contract §2.3, §2.6).
	Board.current(P): Board          { rows, bins, types } from the owned pads (Formula.board)
	Board.apply(P, animate)          workspace BoardRows / BoardTypes / Bins / BinBoost; World.setBoard / setBins;
	                                 GameEvent BoardChanged; then a best-lane measurement (old glow kept until done)
	Board.step(dt)                   the measurement in slices of Sim.LaneBudgetMs (fixed seeds per lane, Lanes.PerLane
	                                 balls each, cached by Layout.key) -> workspace BestLaneX, LaneMeans (JSON)
	Board.measureNow(board): { means, best, bestX }   synchronous (tests)
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula
local Layout = Ctx.Layout
local Batch = require(ReplicatedStorage.Shared.Sim.Batch) :: any

local Board = {}

local cache: { [string]: any } = {}
local job: any = nil

function Board.current(P: any): any
	return Formula.board(P.d)
end

local function finish(key: string, means: { number })
	local L = Config.Lanes
	local best = 1
	for i = 1, #means do
		if means[i] > means[best] then
			best = i
		end
	end
	local r = { means = means, best = best, bestX = L.From + L.Width * (best - 0.5) }
	cache[key] = r
	return r
end

local function publish(r: any)
	Ctx.ws("BestLaneX", r.bestX)
	local ok, json = pcall(HttpService.JSONEncode, HttpService, r.means)
	if ok then
		Ctx.ws("LaneMeans", json)
	end
end

function Board.measureNow(board: any): any
	local L = Layout.build(board)
	local hit = cache[L.key]
	if hit then
		return hit
	end
	local r = Batch.lanes(board, Config.Lanes.PerLane, 0.2)
	return finish(L.key, r.means)
end

function Board.apply(P: any, animate: boolean)
	local b = Board.current(P)
	local L = Layout.build(b)
	Ctx.ws("BoardRows", b.rows)
	Ctx.ws("BoardTypes", table.concat(P.d.types, ","))
	Ctx.ws("Bins", b.bins)
	Ctx.ws("BinBoost", P.d.binBoost)
	Ctx.world("setBoard", L, b.rows, animate)
	Ctx.world("setBins", b.bins, Config.Bins.Values[b.bins], P.d.binBoost, animate)
	Ctx.event(P.h, "BoardChanged", { rows = b.rows, types = P.d.types, bins = b.bins, boost = P.d.binBoost })
	local hit = cache[L.key]
	if hit then
		job = nil
		publish(hit)
	elseif not job or job.key ~= L.key then
		job = { key = L.key, board = b, layout = L, lane = 1, j = 1, sums = table.create(Config.Lanes.Count, 0) }
	end
end

function Board.step(_dt: number)
	local jb = job
	if not jb then
		return
	end
	local L = Config.Lanes
	local t0 = os.clock()
	local budget = Config.Sim.LaneBudgetMs / 1000
	while jb.lane <= L.Count do
		local x0 = L.From + L.Width * (jb.lane - 1)
		local x = x0 + L.Width * (jb.j - 0.5) / L.PerLane
		local pay = Batch.ball(jb.layout, x, jb.lane * 100000 + jb.j, 0.2)
		jb.sums[jb.lane] += pay
		jb.j += 1
		if jb.j > L.PerLane then
			jb.j = 1
			jb.lane += 1
		end
		if os.clock() - t0 > budget then
			return
		end
	end
	local means = {}
	for i = 1, L.Count do
		means[i] = jb.sums[i] / L.PerLane
	end
	job = nil
	publish(finish(jb.key, means))
end

function Board.pending(): boolean
	return job ~= nil
end

function Board.reset()
	job = nil
end

return Board
