--!strict
-- Lobby (rev 4, contract 16.2-16.3): wires the terrace props the environment-artist builds.
--   Models tagged KioskShop / KioskSquad: ProximityPrompt "KioskPrompt" (in the Counter part) -> Event OpenPanel
--   {panel = "Shop" | "Squad"} to that player (the UI opens the panel).
--   Part tagged PlayPad: touching it = Hub "Play" (a late entry) -> Event PlayPad {ok, reason?, nextAt?}.
-- Live servers only (no players in headless tests). Missing props are simply not wired.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)
local Sys = require(script.Parent.Sys)

local Lobby = {}

local PAD_DEBOUNCE = 1.5
local padAt: { [number]: number } = {}
local wired: { [Instance]: boolean } = {}

local function wireKiosk(model: Instance, panel: string)
	if wired[model] then
		return
	end
	local prompt = model:FindFirstChild("KioskPrompt", true)
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	wired[model] = true
	prompt.Triggered:Connect(function(player: Player)
		local ps = Registry.get(player)
		if ps then
			Sys.TableRules.markInput(ps)
			Net.send(ps, "OpenPanel", { panel = panel })
		end
	end)
end

local function wirePad(part: Instance)
	if wired[part] or not part:IsA("BasePart") then
		return
	end
	wired[part] = true
	part.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		local ps = player and Registry.get(player)
		if not ps or ps.run then
			return
		end
		local now = Clock.now()
		if now - (padAt[ps.id] or -math.huge) < PAD_DEBOUNCE then
			return
		end
		padAt[ps.id] = now
		Sys.TableRules.markInput(ps)
		local ok, why, nextAt = Sys.Cycle.requestEntry(ps)
		Net.send(ps, "PlayPad", { ok = ok, reason = why, nextAt = nextAt })
	end)
end

local function watch(tag: string, fn: (Instance) -> ())
	for _, inst in CollectionService:GetTagged(tag) do
		fn(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
end

function Lobby.Start()
	watch("KioskShop", function(m)
		-- the prompt may be added a moment after the tag
		task.defer(wireKiosk, m, "Shop")
	end)
	watch("KioskSquad", function(m)
		task.defer(wireKiosk, m, "Squad")
	end)
	watch("PlayPad", wirePad)
end

return Lobby
