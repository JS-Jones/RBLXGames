--!strict
-- Net: the remotes (design/contract.md 6), sends, and the generic validation every inbound message goes through.
--   Net.Start()                         creates ReplicatedStorage.Remotes and connects the handlers (idempotent)
--   Net.send(ps, name, payload?)        to one player (fakes: appended to ps.outbox)
--   Net.broadcast(name, payload?, filter?) / Net.broadcastNotGame1(name, payload?)
--   Net.handlePlay(ps, kind, ...)       the exact path of the Play remote (generic checks, rate limits, dispatch)
--   Net.handleHub(ps, action, arg)      the exact path of the Hub remote function
--   Net.handleReport(ps, ...)           the exact path of BallReport
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Protocol = require(ReplicatedStorage.Shared.Protocol)
local Clock = require(script.Parent.Clock)
local RateLimit = require(script.Parent.RateLimit)
local Registry = require(script.Parent.Registry)
local Geo = require(script.Parent.Geo)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Net = {}

local V = Config.Validation
local remotes: Folder? = nil
local eventRemote: RemoteEvent? = nil

-- Argument kinds: "num" finite number; "bool"; "side" L|R; "bumper" L|R|Nest; "lane" 1..4; "eye" 1..2; "egg" 1..3;
-- "id" integer 0..65535; "slot" integer 1..255; "pedestal" a pedestal id; "x"/"y"/"t" the claim position and time.
type Spec = { args: { string }, perSec: number?, burst: number?, reject: ((PState, { any }, string?) -> ())? }

-- Game-1 beats: a rejected claim (lag, a far position) tells the client so Hunt/Tutorial re-arms the beat instead of
-- moving on to a step the server will refuse. "Done" (already done, or not in the tutorial) needs no retry.
local function tutorialReject(step: string): (PState, { any }, string?) -> ()
	return function(ps: PState, _a: { any }, reason: string?)
		if reason ~= "Done" then
			Net.send(ps, "TutorialAck", { step = step, ok = false, reason = reason })
		end
	end
end

local SPECS: { [string]: Spec } = {
	Launch = { args = { "num", "bool" }, perSec = 4 },
	GateReturn = { args = {}, perSec = 4 },
	Flip = { args = { "bool" }, perSec = V.FlipMaxPerSec },
	FlipHit = { args = { "side", "bool", "x", "y", "t" }, perSec = 10 },
	BumperHit = { args = { "bumper", "x", "y", "t" } },
	SlingHit = { args = { "side", "x", "y", "t" } },
	LaneRoll = { args = { "lane", "x", "y", "t" } },
	RampEnter = { args = { "x", "y", "t" } },
	KickbackFire = { args = { "side", "x", "y", "t" }, perSec = 4 },
	EyeEnter = {
		args = { "eye", "x", "y", "t" },
		perSec = 2,
		reject = function(ps)
			Net.send(ps, "NestDenied", {})
		end,
	},
	EggCrack = { args = { "egg" }, perSec = 6 },
	NestExit = { args = {}, perSec = 2 },
	Drain = { args = { "x", "y", "t" }, perSec = 4 },
	Rescue = { args = {}, perSec = 0.2, burst = 1 },
	RevealRequest = { args = { "id", "x", "y", "t" }, perSec = 20 },
	GhostCatch = { args = { "id", "x", "y", "t" }, perSec = 3, burst = 3 },
	PotionTouch = {
		args = { "pedestal", "x", "y", "t" },
		perSec = 4,
		reject = function(ps, a)
			Net.send(ps, "PotionDenied", { pedestal = a[1] })
		end,
	},
	RexBonk = { args = { "x", "y", "t" }, perSec = 4 },
	GiantTouch = { args = { "slot", "x", "y", "t" }, perSec = 10 },
	TutorialCatch = { args = { "num", "num", "x", "y", "t" }, perSec = 4, reject = tutorialReject("Catch") },
	TutorialGrow = { args = { "x", "y", "t" }, perSec = 4, reject = tutorialReject("Grow") },
	EchoBonk = { args = { "num", "num", "x", "y", "t" }, perSec = 4, reject = tutorialReject("Echo") },
	LanternUse = { args = {}, perSec = 0.1, burst = 1 },
	Input = { args = {}, perSec = 2 },
	Resync = { args = {}, perSec = 1 },
}
Net.Specs = SPECS

local function finite(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) < 1e6
end

local function isInt(v: any, lo: number, hi: number): boolean
	return finite(v) and v == math.floor(v) and v >= lo and v <= hi
end

local function checkArg(kind: string, v: any): boolean
	if kind == "num" or kind == "x" or kind == "y" or kind == "t" then
		if kind == "t" then
			return type(v) == "number" and v == v and math.abs(v) < 1e10
		end
		return finite(v)
	elseif kind == "bool" then
		return type(v) == "boolean"
	elseif kind == "side" then
		return v == "L" or v == "R"
	elseif kind == "bumper" then
		return v == "L" or v == "R" or v == "Nest"
	elseif kind == "lane" then
		return isInt(v, 1, 4)
	elseif kind == "eye" then
		return isInt(v, 1, 2)
	elseif kind == "egg" then
		return isInt(v, 1, 3)
	elseif kind == "id" then
		return isInt(v, 0, 65535)
	elseif kind == "slot" then
		return isInt(v, 1, 255)
	elseif kind == "pedestal" then
		return type(v) == "string" and Geo.pedestals[v] ~= nil
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------------------------
function Net.send(ps: PState, name: string, payload: { [string]: any }?)
	local body = payload or {}
	local box = ps.outbox
	if box then
		table.insert(box, { name = name, payload = body })
		if #box > 4000 then
			table.remove(box, 1)
		end
		return
	end
	local p = ps.player
	local ev = eventRemote
	if p and ev and p.Parent == Players then
		ev:FireClient(p, name, body)
	end
end

function Net.broadcast(name: string, payload: { [string]: any }?, filter: ((PState) -> boolean)?)
	for _, ps in Registry.all() do
		if filter == nil or filter(ps) then
			Net.send(ps, name, payload)
		end
	end
end

local function notGame1(ps: PState): boolean
	return ps.attrs.Game1 ~= true
end
Net.notGame1 = notGame1

function Net.broadcastNotGame1(name: string, payload: { [string]: any }?)
	Net.broadcast(name, payload, notGame1)
end

---------------------------------------------------------------------------------------------------------------------
-- Inbound
---------------------------------------------------------------------------------------------------------------------
-- Generic checks; returns the validated argument list or nil plus a reason.
local function validate(ps: PState, kind: string, args: { any }): ({ any }?, string?)
	local spec = SPECS[kind]
	if not spec then
		return nil, "UnknownKind"
	end
	local now = Clock.now()
	local out = {}
	local x, y, t
	for i, a in spec.args do
		local v = args[i]
		if not checkArg(a, v) then
			return nil, "BadArg"
		end
		out[i] = v
		if a == "x" then
			x = v
		elseif a == "y" then
			y = v
		elseif a == "t" then
			t = v
		end
	end
	if t ~= nil then
		if t < now - V.EventTimePast or t > now + V.EventTimeFuture then
			return nil, "BadTime"
		end
	end
	if x ~= nil and y ~= nil then
		if not Geo.inBounds(x, y, 2) then
			return nil, "OutOfBounds"
		end
		if not Sys.Track.consistent(ps, t or now, x, y) then
			Sys.Track.strike(ps, "Claim")
			return nil, "Inconsistent"
		end
	end
	return out, nil
end

-- The dispatch table: kind -> function(ps, args) -> (ok, reason)
local function dispatch(ps: PState, kind: string, a: { any }): (boolean, string?)
	local TR = Sys.TableRules
	if kind == "Launch" then
		return TR.onLaunch(ps, a[1], a[2])
	elseif kind == "GateReturn" then
		return TR.onGateReturn(ps)
	elseif kind == "Flip" then
		return TR.onFlip(ps, a[1])
	elseif kind == "FlipHit" then
		return TR.onFlipHit(ps, a[1], a[2], a[3], a[4], a[5])
	elseif kind == "BumperHit" then
		return TR.onBumper(ps, a[1], a[2], a[3], a[4])
	elseif kind == "SlingHit" then
		return TR.onSling(ps, a[1], a[2], a[3], a[4])
	elseif kind == "LaneRoll" then
		return TR.onLane(ps, a[1], a[2], a[3], a[4])
	elseif kind == "RampEnter" then
		return TR.onRamp(ps, a[1], a[2], a[3])
	elseif kind == "KickbackFire" then
		return TR.onKickback(ps, a[1], a[2], a[3], a[4])
	elseif kind == "EyeEnter" then
		return Sys.Nest.tryEnter(ps, a[1], a[2], a[3], a[4])
	elseif kind == "EggCrack" then
		return Sys.Nest.tryCrack(ps, a[1])
	elseif kind == "NestExit" then
		return Sys.Nest.tryExit(ps)
	elseif kind == "Drain" then
		return TR.onDrain(ps, a[1], a[2], a[3])
	elseif kind == "Rescue" then
		return TR.onRescue(ps)
	elseif kind == "RevealRequest" then
		return Sys.Ghosts.tryRevealRequest(ps, a[1], a[2], a[3], a[4])
	elseif kind == "GhostCatch" then
		return Sys.Ghosts.tryCatch(ps, a[1], a[2], a[3], a[4])
	elseif kind == "PotionTouch" then
		return Sys.Potions.tryTouch(ps, a[1], a[2], a[3], a[4])
	elseif kind == "RexBonk" then
		return Sys.Rex.tryBonk(ps, a[1], a[2], a[3])
	elseif kind == "GiantTouch" then
		return Sys.Potions.tryGiantTouch(ps, a[1], a[2], a[3], a[4])
	elseif kind == "TutorialCatch" then
		return Sys.Onboarding.tryTutorialCatch(ps, a[1], a[2], a[3], a[4], a[5])
	elseif kind == "TutorialGrow" then
		return Sys.Onboarding.tryTutorialGrow(ps, a[1], a[2], a[3])
	elseif kind == "EchoBonk" then
		return Sys.Onboarding.tryEchoBonk(ps, a[1], a[2], a[3], a[4], a[5])
	elseif kind == "LanternUse" then
		Sys.TableRules.markInput(ps)
		return Sys.Lantern.tryUse(ps)
	elseif kind == "Input" then
		Sys.TableRules.markInput(ps)
		return true, nil
	elseif kind == "Resync" then
		TR.resync(ps)
		return true, nil
	end
	return false, "UnknownKind"
end

function Net.handlePlay(ps: PState, kind: any, ...: any): (boolean, string?)
	if type(kind) ~= "string" or SPECS[kind] == nil or ps.removed then
		return false, "BadArg"
	end
	if not RateLimit.allow(ps, "Play", V.PlayMaxPerSec, V.PlayMaxPerSec) then
		return false, "Rate"
	end
	local spec = SPECS[kind]
	if spec.perSec and not RateLimit.allow(ps, "Play_" .. kind, spec.perSec, spec.burst) then
		return false, "Rate"
	end
	local args, reason = validate(ps, kind, { ... })
	if not args then
		if spec.reject and reason ~= "BadArg" then
			spec.reject(ps, { ... }, reason)
		end
		return false, reason
	end
	local ok, okOrErr, why = pcall(dispatch, ps, kind, args)
	if not ok then
		local msg = "Play " .. kind .. ": " .. tostring(okOrErr)
		warn("[Net] Play handler error:", msg)
		if #Sys.errors < 200 then
			table.insert(Sys.errors, msg)
		end
		return false, "Error"
	end
	if not okOrErr and spec.reject then
		spec.reject(ps, args, why)
	end
	return okOrErr, why
end

function Net.handleHub(ps: PState, action: any, arg: any): Protocol.HubResult
	if ps.removed then
		return { ok = false, reason = "Busy" }
	end
	if not RateLimit.allow(ps, "Hub", V.HubMaxPerSec, V.HubMaxPerSec) then
		return { ok = false, reason = "Busy" }
	end
	if type(action) ~= "string" or not table.find(Protocol.HubActions, action) then
		return { ok = false, reason = "BadArg" }
	end
	local ok, res = pcall(Sys.Hub.handle, ps, action, arg)
	if not ok then
		local msg = "Hub " .. action .. ": " .. tostring(res)
		warn("[Net] Hub handler error:", msg)
		if #Sys.errors < 200 then
			table.insert(Sys.errors, msg)
		end
		return { ok = false, reason = "Unknown" }
	end
	return res
end

function Net.handleReport(ps: PState, ...: any): boolean
	if ps.removed then
		return false
	end
	if not RateLimit.allow(ps, "Report", V.ReportMaxPerSec, V.ReportMaxPerSec) then
		return false
	end
	local seq, t, x, y, vx, vy, radius, state, flags = ...
	if not (finite(seq) and type(t) == "number" and finite(x) and finite(y) and finite(vx) and finite(vy)) then
		return false
	end
	if not (finite(radius) and isInt(state, 0, 7) and isInt(flags, 0, 255)) then
		return false
	end
	local now = Clock.now()
	local st = t
	if t ~= t or t < now - V.EventTimePast or t > now + V.EventTimeFuture then
		st = now
	end
	return Sys.Track.accept(ps, {
		seq = seq,
		t = st,
		x = x,
		y = y,
		vx = vx,
		vy = vy,
		radius = radius,
		state = state,
		flags = flags,
		recvAt = now,
	} :: any)
end

---------------------------------------------------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------------------------------------------------
local function make(className: string, name: string, parent: Instance): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

function Net.remote(name: string): Instance?
	local f = remotes
	return f and f:FindFirstChild(name)
end

function Net.Start()
	if remotes then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not (folder and folder:IsA("Folder")) then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	local f = folder :: Folder
	local R = Protocol.Remotes
	local report = make("UnreliableRemoteEvent", R.BallReport, f) :: UnreliableRemoteEvent
	local play = make("RemoteEvent", R.Play, f) :: RemoteEvent
	local hub = make("RemoteFunction", R.Hub, f) :: RemoteFunction
	eventRemote = make("RemoteEvent", R.Event, f) :: RemoteEvent
	make("UnreliableRemoteEvent", R.OrbStream, f)
	make("UnreliableRemoteEvent", R.GhostStream, f)
	remotes = f

	report.OnServerEvent:Connect(function(player, ...)
		local ps = Registry.get(player)
		if ps then
			Net.handleReport(ps, ...)
		end
	end)
	play.OnServerEvent:Connect(function(player, kind, ...)
		local ps = Registry.get(player)
		if ps then
			Net.handlePlay(ps, kind, ...)
		end
	end)
	hub.OnServerInvoke = function(player, action, arg)
		local ps = Registry.get(player)
		if not ps then
			return { ok = false, reason = "NotLoaded" }
		end
		return Net.handleHub(ps, action, arg)
	end
end

function Net.reset()
	-- tests: keep the remotes (if any); nothing else is cached here
end

return Net
