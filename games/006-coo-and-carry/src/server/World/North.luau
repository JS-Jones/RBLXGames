--!strict
--[[
	World/North: the north towns' mesh dress (owner: world-builder, towns B). World.Build calls North.async(world)
	once, after the part build; it never yields and does nothing in headless tests (server + running only).
	North.async(world)    task -> the northern ground tiles (Dress.groundSet with World/GroundNorthPlan: World.GroundTiles_groundnw /
	                      _groundne + World.CountrysideNorth), Saucerton.dress, Rindleford.dress (+ Cheese Mountain's meshes); sets World attributes
	                      NorthKitSeconds (load + dress time) and NorthDressed ("Saucerton,...": what went in)
]]

local RunService = game:GetService("RunService")

local Saucerton = require(script.Parent.Saucerton)
local Rindleford = require(script.Parent.Rindleford)
local Dress = require(script.Parent.Dress)
local GroundNorthPlan = require(script.Parent.GroundNorthPlan)

local North = {}

function North.async(world: Model)
	if not (RunService:IsServer() and RunService:IsRunning()) then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		local done = {}
		local function ground(w: Model): boolean
			return Dress.groundSet(w, GroundNorthPlan :: any, "CountrysideNorth")
		end
		for _, step in { { "Ground", ground }, { "Saucerton", Saucerton.dress }, { "Rindleford", Rindleford.dress } } do
			local ok, res = pcall(step[2], world)
			if ok and res then
				table.insert(done, step[1])
			elseif not ok then
				warn("[World] " .. step[1] .. " dress failed: " .. tostring(res))
			end
		end
		world:SetAttribute("NorthKitSeconds", math.floor((os.clock() - t0) * 100) / 100)
		world:SetAttribute("NorthDressed", table.concat(done, ","))
	end)
end

return North
