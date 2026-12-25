--!strict
--[[
	World/North: the north towns' mesh dress (owner: world-builder, towns B). World.Build calls North.async(world)
	once, after the part build; it never yields and does nothing in headless tests (server + running only).
	North.async(world)    task -> Saucerton.dress (and the other north pieces as they land); sets World attributes
	                      NorthKitSeconds (load + dress time) and NorthDressed ("Saucerton,...": what went in)
]]

local RunService = game:GetService("RunService")

local Saucerton = require(script.Parent.Saucerton)

local North = {}

function North.async(world: Model)
	if not (RunService:IsServer() and RunService:IsRunning()) then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		local done = {}
		for _, step in { { "Saucerton", Saucerton.dress } } do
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
