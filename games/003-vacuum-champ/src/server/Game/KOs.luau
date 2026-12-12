--!strict
--[[
	Game/KOs: players getting KO'd, BAGGED and respawning (GDD §6, rev 5 rookie window; contract v2 §8).
	A KO never kills the Humanoid: the body ragdolls on the rug, the ref counts, then the player stands up in the Corner
	with 3 s of spawn protection. Nothing is lost but time.

	KOs.ko(a, cause, opts?): string   cause "punch" | "slam" | "bagged" | "reset". Returns "ko" | "bonked" | "skip".
		A rookie (first 60 s of a first session) is only ragdolled for Config.Grace.oneShotRagdoll ("bonked"),
		except a reset (always a KO: no exploit).
	KOs.respawnNow(a, why)            the ONE respawn path (timer, Back in the Ring, boss KO): bag release,
	                                  Ragdoll.clear, Corner spot, protection
	KOs.step(dt)                      respawns at KOUntil; bagged real avatars are re-held each tick only if moved
	KOs.releaseAll()                  boss KO / fight end: everyone bagged or KO'd stands up now
	KOs.onDied(a)                     a Humanoid death in a fight = KO'd (same delay)
	KOs.onCharacter(a, char)          a character spawned while KO'd waits anchored in the Corner
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local KOs = {}

local function fightingCount(): number
	local n = #Ctx.S.Fight.counted()
	return math.max(1, n)
end

local function nextSlot(): number
	local used = {}
	for _, x in Ctx.S.Actors.all() do
		if x.bagged then
			used[x.binSlot] = true
		end
	end
	local i = 1
	while used[i] do
		i += 1
	end
	return i
end

local function holdInBin(a: any)
	local root = Ctx.S.Actors.root(a)
	local c = Ctx.S.Actors.character(a)
	if not root or not c or not Ctx.S.Boss then
		return
	end
	local cf = Ctx.S.Boss.pivot() * Rules.binSlot(a.binSlot)
	root.Anchored = true
	pcall(function()
		c:PivotTo(cf)
	end)
end

function KOs.ko(a: any, cause: string, _opts: any?): string
	local now = Ctx.now()
	if not Ctx.S.Actors.isUp(a) then
		return "skip"
	end
	local P = Ctx.S.Actors.pos(a) or Vector3.zero
	if cause ~= "reset" and Ctx.S.Actors.isRookie(a, now) then
		-- rookie window (GDD rev 5): one-shots only ragdoll
		Ctx.S.Ragdoll.cancelPull(a)
		local away = Rules.flat(P - (Ctx.S.Boss and Ctx.S.Boss.pivot().Position or P))
		local knock = (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)) * 20 + Vector3.new(0, 12, 0)
		Ctx.S.Ragdoll.bonk(a, Config.Grace.oneShotRagdoll, knock)
		a.bonked += 1
		Ctx.emit(a.h, "bonked", { cause = cause })
		return "bonked"
	end
	local delay = Rules.respawnDelay(fightingCount())
	a.koUntil = now + delay
	a.kod += 1
	a.firing = false
	Kit.Handles.setAttr(a.h, "Firing", false)
	Ctx.S.Ragdoll.cancelPull(a)
	Ctx.stats.kos += 1
	if cause == "bagged" then
		a.bagged = true
		a.binSlot = nextSlot()
		Ctx.stats.bagged += 1
		holdInBin(a)
	else
		local away = Rules.flat(P - (Ctx.S.Boss and Ctx.S.Boss.pivot().Position or P))
		local knock = (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)) * 30 + Vector3.new(0, 25, 0)
		Ctx.S.Ragdoll.bonk(a, delay, knock)
	end
	Ctx.S.Actors.publish(a)
	Ctx.emit(a.h, "koPlayer", { cause = cause, back = a.koUntil })
	return "ko"
end

function KOs.respawnNow(a: any, why: string)
	local wasBagged = a.bagged
	a.koUntil = 0
	a.bagged = false
	a.binSlot = 0
	Ctx.S.Ragdoll.clear(a)
	a.immuneUntil = 0
	local root = Ctx.S.Actors.root(a)
	if root then
		root.Anchored = false
	end
	Ctx.S.Actors.toCorner(a)
	Ctx.S.Actors.protect(a, Config.Fair.Protection)
	Ctx.S.Actors.publish(a)
	Ctx.emit(a.h, "respawn", { why = why, bagged = wasBagged })
end

function KOs.step(_dt: number)
	local now = Ctx.now()
	for _, a in Ctx.S.Actors.all() do
		if a.koUntil > 0 and now >= a.koUntil then
			KOs.respawnNow(a, "timer")
		elseif a.bagged and a.h.fake and Ctx.S.Boss then
			a.virtual = (Ctx.S.Boss.pivot() * Rules.binSlot(a.binSlot)).Position
		end
	end
end

function KOs.releaseAll()
	for _, a in Ctx.S.Actors.all() do
		if a.koUntil > 0 or a.bagged then
			KOs.respawnNow(a, "release")
		end
	end
end

function KOs.onDied(a: any)
	if Kit.Rounds.isPlaying() and a.inFight and Ctx.S.Actors.isUp(a) then
		KOs.ko(a, "reset")
	end
end

function KOs.onCharacter(a: any, char: Model)
	if a.koUntil > Ctx.now() then
		local root = char:FindFirstChild("HumanoidRootPart")
		local cf = Ctx.S.Actors.cornerSpot()
		pcall(function()
			char:PivotTo(cf + Vector3.new(0, 3, 0))
		end)
		if root and root:IsA("BasePart") then
			root.Anchored = true
		end
	end
end

return KOs
