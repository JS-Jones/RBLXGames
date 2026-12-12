--!strict
--[[
	Kit.Server.Announce (Kit v2): server-wide moments ("Ann hit a JACKPOT!") as a toast feed and a chat line, plus
	per-player toasts. The server sends keys and params, never sentences; the client words them with Content
	(Lib.Kit.UI.Feed shows the toast and, when chat = true, a TextChatService system message).

	Announce.all(key, params?, opts?): boolean   KitEvent Feed { key, params, chat, kind } to everyone.
		opts = { chat = true, kind = "gold", cooldown = 10 (s per key: drops repeats, so jackpot spam stays sane),
		         except = Handle? }
	Announce.to(h, key, params?, kind?)          KitEvent Feed to one player (never chat)
	Announce.reset()                             clears the cooldowns (tests)
]]
local Handles = require(script.Parent.Handles)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)

type Handle = Handles.Handle
type Map = { [string]: any }

local Announce = {}

local last: { [string]: number } = {}

function Announce.all(key: string, params: Map?, opts: Map?): boolean
	local o = opts or {}
	local now = Clock.now()
	local cd = if type(o.cooldown) == "number" then o.cooldown else 10
	if now - (last[key] or -math.huge) < cd then
		return false
	end
	last[key] = now
	local payload = { key = key, params = params or {}, chat = o.chat ~= false, kind = o.kind or "gold" }
	for _, h in Handles.all() do
		if h ~= o.except then
			Net.send(h, "Feed", payload)
		end
	end
	return true
end

function Announce.to(h: Handle, key: string, params: Map?, kind: string?)
	Net.send(h, "Feed", { key = key, params = params or {}, chat = false, kind = kind or "info" })
end

function Announce.reset()
	table.clear(last)
end

return Announce
