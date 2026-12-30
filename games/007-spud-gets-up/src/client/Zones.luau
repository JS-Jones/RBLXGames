--!strict
--[[
	Zones: the client's zone streamer (ui-engineer; contract 6 "Streaming"). The server's workspace stays empty (our
	physics is data). Each zone of house.json is built once into its own Folder: Models.Course.buildZone(n) when the
	world-builder's module exists, else CourseView's part build from the same polygons. Only the camera's zone and its
	neighbours are parented in (ZonesMath, 40-stud band); the rest stay built, parented to nil.

	Zones.Start(app)          builds every zone of app.house (app.world is the parent)
	Zones.update(app)         re-parents by the camera's height (cheap: only on a zone change)
	Zones.camZone: number     Zones.folders: { [n]: Instance }
	Zones.partCount(): number parts currently parented in (the budget test)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CourseView = require(script.Parent.CourseView)
local ZonesMath = require(script.Parent.ZonesMath)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Course: any = require(Shared:WaitForChild("Fork"):WaitForChild("Course"))

local Zones = {}

Zones.camZone = -1
Zones.folders = {} :: { [number]: Instance }
local parentRef: Instance? = nil
local zonesRef: { any } = {}

local function look(n: number): any
	if n == 0 then
		return Theme.ZonePrologue
	end
	return Theme.Zones[n] or Theme.Zones[#Theme.Zones]
end

local function buildZone(z: any): Instance
	local holder = Instance.new("Folder")
	holder.Name = "Zone" .. z.n
	-- the world-builder's mesh skins (contract 6) when present, else parts from the same polygons
	local models = Shared:FindFirstChild("Models")
	local mc = models and models:FindFirstChild("Course")
	if mc and mc:IsA("ModuleScript") then
		local ok, built = pcall(function()
			return (require(mc) :: any).buildZone(z.n)
		end)
		if ok and typeof(built) == "Instance" then
			built.Parent = holder
			return holder
		end
		warn("[Zones] Models.Course.buildZone(" .. z.n .. ") failed, using parts: " .. tostring(built))
	end
	local okC, data = pcall(Course.get, z.file)
	if okC and data then
		local L = look(z.n)
		CourseView.build(data, holder, { backdropZ = Theme.PlayPlane.Backdrop[1] + 8 + z.n * 0.4, wall = L.Wall, shadow = L.Shadow })
	else
		warn("[Zones] no course file " .. tostring(z.file))
	end
	return holder
end

function Zones.Start(app: any)
	parentRef = app.world
	zonesRef = (app.house and app.house.zones) or {}
	for _, f in Zones.folders do
		f:Destroy()
	end
	table.clear(Zones.folders)
	for _, z in zonesRef do
		Zones.folders[z.n] = buildZone(z)
	end
	Zones.camZone = -1
end

function Zones.update(app: any)
	local cam = app.cam
	if not cam or not cam.st then
		return
	end
	local y = cam.st.y
	local ov = cam.ov
	if ov and ov.w > 0.5 then
		y = ov.y -- a story shot (the turn's pull-up) shows the zones it looks at
	end
	local n = ZonesMath.camZone(zonesRef, y, if Zones.camZone >= 0 then Zones.camZone else nil)
	if n == Zones.camZone then
		return
	end
	Zones.camZone = n
	local want = ZonesMath.want(zonesRef, n)
	for zn, f in Zones.folders do
		local p = if want[zn] then parentRef else nil
		if f.Parent ~= p then
			f.Parent = p
		end
	end
end

function Zones.partCount(): number
	local total = 0
	for _, f in Zones.folders do
		if f.Parent then
			total += CourseView.partCount(f)
		end
	end
	return total
end

return Zones
