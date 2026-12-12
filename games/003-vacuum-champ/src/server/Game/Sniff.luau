--!strict
--[[
	Game/Sniff: anti-camp (GDD 10.3). Staying inside an 8-stud circle for 10 s in a gap volume (15 s anywhere)
	gives SNIFF priority: Nozzle goes there and sucks through the gap walls. The nose meter (player attribute Nose,
	0..1) shows from 6 s.
	Sniff.step(dt)   Sniff.meter(h): number   Sniff.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local S = Config.Sniff

local Sniff = {}

function Sniff.meter(h: any): number
	local a = Ctx.S.Actors.get(h)
	return if a then a.nose else 0
end

function Sniff.step(_dt: number)
	local now = Ctx.now()
	for _, a in Ctx.S.Actors.all() do
		local p = Ctx.S.Actors.pos(a)
		if not p or not Ctx.S.Actors.isFree(a) then
			a.campCenter = nil
			a.nose = 0
		else
			local c = a.campCenter
			if c == nil or Rules.flat(p - c).Magnitude > S.Radius then
				a.campCenter = p
				a.campSince = now
			end
			local t = now - a.campSince
			local inGap = Ctx.S.Doors.inGap(p) ~= nil
			local limit = if inGap then S.GapTime else S.AnyTime
			local nose = if t >= S.WarnAt then math.clamp((t - S.WarnAt) / (limit - S.WarnAt), 0, 1) else 0
			if nose > 0 and a.nose == 0 then
				Ctx.emit(a.h, "toast", { id = "SniffWarn" })
			end
			a.nose = nose
			if t >= limit then
				if Ctx.S.Nozzle.requestSniff(p, a) then
					a.campSince = now
					a.nose = 0
				end
			end
		end
		Kit.Handles.setAttr(a.h, "Nose", math.floor(a.nose * 20) / 20)
	end
end

function Sniff.reset() end

return Sniff
