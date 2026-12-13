--!strict
--[[
	DeckZoom (owner patch 5: "When you first get on the deck, I always find myself zooming out to get a better look.
	Can you automatically do this for players"). Client only, the default (Custom) camera only.
	- Arriving on a deck (attribute Deck 0 -> k): the camera eases out to DeckZoom studs (Config Camera.DeckZoom, 30)
	  over 0.5 s, unless you're already zoomed out further. It pushes Player.CameraMinZoomDistance up step by step and
	  then puts the limits back, so afterwards your own zoom (wheel / pinch) works as usual: it never fights you.
	- The Fall Cam (Fall/Camera, Scriptable while your balls fall) is untouched; it hands back to this zoom.
	- Leaving the deck (Deck -> 0: the slide down, going home, a respawn): eases back to the zoom you had before
	  arriving, if you're still zoomed out past it.

	DeckZoom.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local LocalPlayer = Players.LocalPlayer

local DeckZoom = {}

local TWEEN = 0.5
local token = 0
local before: number? = nil -- the zoom distance before arriving on the deck

local function distance(): number?
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then
		return nil
	end
	return (cam.CFrame.Position - cam.Focus.Position).Magnitude
end

-- Ease the default camera's zoom from its current distance to `to` by moving one zoom limit, then restore the limits.
local function easeTo(to: number)
	token += 1
	local my = token
	local from = distance()
	if not from then
		return
	end
	local minZ, maxZ = LocalPlayer.CameraMinZoomDistance, LocalPlayer.CameraMaxZoomDistance
	to = math.clamp(to, minZ, maxZ)
	if math.abs(to - from) < 1 then
		return
	end
	task.spawn(function()
		local t = 0
		while t < TWEEN and my == token do
			t += RunService.RenderStepped:Wait()
			local k = math.clamp(t / TWEEN, 0, 1)
			local e = 1 - (1 - k) * (1 - k)
			local d = from + (to - from) * e
			if to > from then
				LocalPlayer.CameraMinZoomDistance = math.min(d, maxZ)
			else
				LocalPlayer.CameraMaxZoomDistance = math.max(d, minZ)
			end
		end
		-- the limits come back at once: the camera keeps the new distance and the player's zoom is free again
		LocalPlayer.CameraMinZoomDistance = minZ
		LocalPlayer.CameraMaxZoomDistance = maxZ
	end)
end

function DeckZoom.Start()
	local onDeck = false
	local function check()
		local v = LocalPlayer:GetAttribute("Deck")
		local now = type(v) == "number" and v > 0
		if now == onDeck then
			return
		end
		onDeck = now
		if now then
			local d = distance()
			local want = Ctx.cfg("Camera.DeckZoom", 30)
			if d and d < want - 1 then
				before = d
				easeTo(want)
			else
				before = nil
			end
		else
			local b = before
			before = nil
			if not b then
				return
			end
			task.spawn(function()
				-- the Fall Cam may still own the camera (balls falling while you slide): wait until it hands back
				local t0 = os.clock()
				while distance() == nil and not onDeck and os.clock() - t0 < 15 do
					task.wait(0.1)
				end
				local d = distance()
				if not onDeck and d and d > b + 1 then
					easeTo(b)
				end
			end)
		end
	end
	LocalPlayer:GetAttributeChangedSignal("Deck"):Connect(check)
	check()
end

return DeckZoom
