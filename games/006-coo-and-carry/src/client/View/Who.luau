--!strict
--[[
	View/Who: turns the server's bird keys into what this client RENDERS (advice 3: the client acts on rendered
	positions). Keys: "p<UserId>" (a player), "n<k>" (an NPC Postbird, ActorView), "h<k>" (a hawk, ActorView).
	A bare number or "<UserId>" is read as a player.

	Who.me(): string                     "p<LocalPlayer.UserId>"
	Who.isMe(key): boolean
	Who.player(key): Player?
	Who.pos(key): Vector3?               the rendered position (character root, or the actor's pivot)
	Who.part(key): BasePart?             something to hang a BillboardGui on (Look.Head, Body, or the root)
	Who.look(key): Vector3               the flat heading (root LookVector, or the actor's)
	Who.name(key): string                DisplayName, the Postbird's Name attr, or ""
	Who.root(): BasePart?                your own bird's root (Control's Pilot.root, else the character's)
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players

local Ctx = require(script.Parent.Parent.UI.Ctx)
local ActorView = require(script.Parent.ActorView)

local Who = {}

local function norm(key: any): string
	if type(key) == "number" then
		return "p" .. tostring(key)
	end
	if type(key) == "string" and string.match(key, "^%d+$") then
		return "p" .. key
	end
	return if type(key) == "string" then key else ""
end

function Who.me(): string
	return "p" .. tostring(Players.LocalPlayer.UserId)
end

function Who.isMe(key: any): boolean
	return norm(key) == Who.me()
end

function Who.player(key: any): Player?
	local k = norm(key)
	local id = string.match(k, "^p(%d+)$")
	return if id then Players:GetPlayerByUserId(tonumber(id) :: number) else nil
end

function Who.root(): BasePart?
	local Pilot = Ctx.control("Pilot")
	if Pilot and type(Pilot.root) == "function" then
		local ok, r = pcall(Pilot.root)
		if ok and typeof(r) == "Instance" and r:IsA("BasePart") then
			return r
		end
	end
	local ch = Players.LocalPlayer.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function charRoot(p: Player): BasePart?
	if p == Players.LocalPlayer then
		return Who.root()
	end
	local ch = p.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Who.pos(key: any): Vector3?
	local k = norm(key)
	local p = Who.player(k)
	if p then
		local r = charRoot(p)
		return r and r.Position
	end
	return ActorView.pos(k)
end

function Who.part(key: any): BasePart?
	local k = norm(key)
	local p = Who.player(k)
	local m: Instance? = nil
	if p then
		local ch = p.Character
		m = ch and ch:FindFirstChild("Look")
		if not m then
			return charRoot(p)
		end
	else
		local a = ActorView.get(k)
		m = a and a.model
	end
	if not m then
		return nil
	end
	local h = (m :: Instance):FindFirstChild("Head")
	if h and h:IsA("BasePart") then
		return h
	end
	local b = (m :: Instance):FindFirstChild("Body")
	return if b and b:IsA("BasePart") then b else nil
end

function Who.look(key: any): Vector3
	local k = norm(key)
	local p = Who.player(k)
	local cf: CFrame? = nil
	if p then
		local r = charRoot(p)
		cf = r and r.CFrame
	else
		cf = ActorView.cframe(k)
	end
	local lv = if cf then cf.LookVector else Vector3.new(0, 0, -1)
	local flat = Vector3.new(lv.X, 0, lv.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

function Who.name(key: any): string
	local k = norm(key)
	local p = Who.player(k)
	if p then
		return p.DisplayName
	end
	local f = workspace:FindFirstChild("Npcs")
	local n = f and f:FindFirstChild(k)
	local v = n and n:GetAttribute("Name")
	return if type(v) == "string" then v else ""
end

return Who
