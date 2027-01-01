#!/usr/bin/env python3
"""live.py OUT tests...: one test file that carries the working tree's src/ with it (no upload needed), with a fake player, screen, mouse and camera, so tools/client_play.luau can drive the real client on a test server."""
import re, sys
from pathlib import Path
G=Path(__file__).resolve().parents[1]
out=Path(sys.argv[1]); tests=[Path(t) for t in sys.argv[2:]]
roots=[('ReplicatedStorage/Shared',G/'src/shared'),('ServerScriptService/Server',G/'src/server'),('StarterPlayer/StarterPlayerScripts/Client',G/'src/client')]
b=['''
local __real = game
local __mods, __kids, __cache = {}, {}, {}
local function __node(path)
	local hit = __kids[path]
	if hit and hit.__n then return hit.__n end
	local parts = string.split(path, "/")
	local real = if #parts == 1 then __real:GetService(parts[1]) else nil
	local n = newproxy(true)
	local mt = getmetatable(n)
	local name = parts[#parts]
	local function child(_, k) local p = path .. "/" .. tostring(k) if __kids[p] then return __node(p) end return if real then real:FindFirstChild(k) else nil end
	local M = { FindFirstChild = child, WaitForChild = child,
		IsA = function(_, c) return c == "Instance" or (c == "ModuleScript" and __mods[path] ~= nil) or (c == "Folder" and __mods[path] == nil) end,
		GetFullName = function() return path end,
		GetChildren = function() local o = {} for p in __kids do if string.match(p, "^(.*)/[^/]+$") == path then table.insert(o, __node(p)) end end return o end }
	mt.__index = function(_, k)
		if k == "Name" then return name end
		if k == "Parent" then table.remove(parts) local pp = table.concat(parts, "/") table.insert(parts, name) return if pp == "" then __real else __node(pp) end
		if M[k] then return M[k] end
		local p = path .. "/" .. tostring(k)
		if __kids[p] then return __node(p) end
		if real then local v = (real :: any)[k] if type(v) == "function" then return function(_, ...) return v(real, ...) end end return v end
		error(tostring(k) .. " is not a member of " .. path, 2)
	end
	mt.__newindex = function(_, k, v) (real :: any)[k] = v end
	mt.__tostring = function() return path end
	mt.__bpath = path
	__kids[path] = __kids[path] or {}
	__kids[path].__n = n
	return n
end
local __paths = setmetatable({}, { __mode = "k" })
local __sig = function() local s = { h = {} } s.Connect = function(_, f) table.insert(s.h, f) return { Disconnect = function() end } end s.Once = s.Connect s.Fire = function(_, ...) for _, f in s.h do f(...) end end return s end
__render, __beat = __sig(), __sig()
__mouse = Vector2.new(640, 360)
__keys = {}
__cam = { ViewportSize = Vector2.new(1280, 720), CFrame = CFrame.new(1.3, 6.2, 27.6), FieldOfView = 34 }
function __cam.ViewportPointToRay(self, x, y) local t = math.tan(math.rad(self.FieldOfView) / 2) local d = Vector3.new((x / 1280 * 2 - 1) * t * 16 / 9, (1 - y / 720 * 2) * t, -1) return Ray.new(self.CFrame.Position, self.CFrame:VectorToWorldSpace(d).Unit) end
function __cam.WorldToViewportPoint(self, p) local l = self.CFrame:PointToObjectSpace(p) local t = math.tan(math.rad(self.FieldOfView) / 2) return Vector3.new((l.X / -l.Z / t / (16 / 9) + 1) * 640, (1 - l.Y / -l.Z / t) * 360, -l.Z) end
local __pl = __real:GetService("Workspace"):FindFirstChild("FakePlayer") or Instance.new("Folder") __pl.Name = "FakePlayer" __pl.Parent = workspace
if not __pl:FindFirstChild("PlayerGui") then local g = Instance.new("Folder") g.Name = "PlayerGui" g.Parent = __pl end
__uis = { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, InputBegan = __sig(), InputEnded = __sig(), InputChanged = __sig(), ModalEnabled = false,
	GetMouseLocation = function() return __mouse end, IsKeyDown = function(_, k) return __keys[k] == true end, GetGamepadState = function() return {} end, IsGamepadButtonDown = function() return false end }
local __mock = { RunService = { RenderStepped = __render, Heartbeat = __beat, IsStudio = function() return __studio == true end, IsClient = function() return true end, IsServer = function() return false end, BindToRenderStep = function() end, UnbindFromRenderStep = function() end },
	Players = { LocalPlayer = __pl }, UserInputService = __uis }
local __V = { ReplicatedStorage = true, ServerScriptService = true, StarterPlayer = true }
local game = setmetatable({}, { __index = function(_, k)
	if __V[k] then return __node(k) end
	if k == "GetService" then return function(_, s) return if __mock[s] then __mock[s] elseif __V[s] then __node(s) else __real:GetService(s) end end
	local v = (__real :: any)[k]
	if type(v) == "function" then return function(_, ...) return v(__real, ...) end end
	return v
end }) :: any
local __rreq = require
local function require(m)
	if type(m) ~= "userdata" or typeof(m) == "Instance" then return __rreq(m) end
	local p = m:GetFullName()
	local c = __cache[p]
	if c then return c[1] end
	if not __mods[p] then error("no module " .. p) end
	local r = __mods[p](m)
	__cache[p] = { r }
	return r
end
''']
order=[]
def kid(p): order.append(p)
for path,d in roots:
    acc=''
    for seg in path.split('/'):
        acc=(acc+'/'+seg).strip('/'); kid(acc)
    for f in sorted(d.rglob('*')):
        rel=f.relative_to(d)
        if f.is_dir(): kid(path+'/'+str(rel)); continue
        if f.suffix!='.luau' or f.name.endswith(('.server.luau','.client.luau')): continue
        src=f.read_text()
        src=re.sub(r'^export type','type',src,flags=re.M)
        src=re.sub(r'\.Parent = (ReplicatedStorage|RS)\b','.Parent = __real:GetService("ReplicatedStorage")',src)
        src=re.sub(r'^--!\w+.*$','',src,flags=re.M)
        name=path+'/'+(str(rel.parent) if rel.name=='init.luau' else str(rel)[:-5])
        if rel.name=='init.luau' and str(rel.parent)=='.': name=path
        kid(name)
        src=src.replace('workspace.CurrentCamera','__cam')
        b.append('__mods[%r] = function(script)\n%s\nend\n'%(name,src))
head=''.join('__kids[%r] = {}\n'%p for p in dict.fromkeys(order))
i=b[0].index('local __paths')
body=b[0]+head+''.join(b[1:])
for t in tests:
    body+='\ndo __file = %r\n%s\nend\n'%(t.name,re.sub(r'^--!\w+.*$','',t.read_text(),flags=re.M))
out.write_text(body); print(len(body)//1024,'KB')
