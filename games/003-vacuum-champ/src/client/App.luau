--!strict
--[[
	App: wires the Escape the Vacuum Champ client (ui-engineer). Main.client.luau only calls App.Start().
	Order: Sfx -> kit UI context (Widgets, Feedback, Kit Client) -> Hud (kit RoundHud bound into HudSlots) ->
	Controls -> NozzleView -> Body -> Fx -> Onboarding -> kit Results, Feed, Leaderboard (lobby wall) -> music.
	Every module starts under pcall: one failing module never takes the rest of the client down.
]]

local Ctx = require(script.Parent.Ctx)

local App = {}

local function safeRequire(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok and type(res) == "table" then
			return res
		end
		warn("[VC] " .. name .. " failed to load: " .. tostring(res))
	end
	return { Start = function() end }
end

local function safeStart(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[VC] " .. name .. ".Start failed: " .. tostring(err))
	end
end

-- Content.Toasts / Pops as kit Feed words ("%s" -> "{name}", "%d" -> "{n}"), so Kit.Announce keys can name them
local function feedWords(kitFeed: { [string]: string }?): { [string]: string }
	local out: { [string]: string } = table.clone(kitFeed or {})
	local function add(tbl: { [string]: any })
		for k, v in tbl do
			if type(v) == "string" then
				local s = string.gsub(v, "%%s", "{name}", 1)
				s = string.gsub(s, "%%d", "{n}", 1)
				s = string.gsub(s, "%%%%", "%%")
				if out[k] == nil then
					out[k] = s
				end
			end
		end
	end
	-- the server's Kit.Announce keys (sent to everyone, so never "You ...")
	local A = Ctx.Content.Announcer
	local T = Ctx.Content.Toasts
	out.RoundStart = A.RoundStart[1]
	out.Binned = A.Binned[1]
	out.Rescue = A.Rescue[1]
	out.Emptied = A.Emptied[2] or A.Emptied[1]
	out.GloveArmed = (string.gsub(T.GloveArmedAll, "%%d", "{glove}", 1))
	out.Knockdown = A.Knockdown[1]
	out.NewChampion = A.NewChampion[1]
	add(Ctx.Content.Toasts)
	add(Ctx.Content.Pops)
	return out
end

function App.Start()
	local Lib = Ctx.Lib
	local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
	local Sfx = require(Lib:WaitForChild("Sfx")) :: any
	local KitClient = require(KitUI:WaitForChild("Client")) :: any
	local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
	local Format = Ctx.Format

	pcall(Sfx.Init, if type(Ctx.AudioIds) == "table" then Ctx.AudioIds else {})
	Ctx.setSfx(Sfx)

	local sound = function(name: string)
		Ctx.sound(name, { volume = 0.5 })
	end
	local kitCtx = { theme = Ctx.KitTheme, sound = sound }
	safeStart("Widgets", function()
		Widgets.init(kitCtx)
	end)
	safeStart("Feedback", function()
		Feedback.Start(kitCtx, { shake = not Ctx.reducedMotion() })
		-- phones: the toast column sits below the round card instead of over it
		local gui = Feedback.screen
		local col = gui and gui:FindFirstChild("Toasts")
		local cam = workspace.CurrentCamera
		if col and col:IsA("GuiObject") and cam and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500 then
			col.Position = UDim2.fromScale(0.5, 0.48)
		end
	end)

	local words = table.clone(Ctx.Content.Kit)
	local content = Format.content(words)
	content.Feed = feedWords(content.Feed)
	local kit = Ctx.kit
	kit.client = KitClient
	kit.theme = Ctx.KitTheme
	kit.content = content
	kit.fx = Feedback
	kit.sound = sound

	task.spawn(function()
		local ok, err = pcall(KitClient.Start, {
			onFail = function(_action: string, reason: string)
				if reason == "busy" or reason == "limited" then
					return
				end
				local text = content.Reasons[reason] or content.Reasons.error
				Feedback.toast(text, "bad")
			end,
		})
		if not ok then
			warn("[VC] Kit Client: " .. tostring(err))
		end
	end)

	local Hud = safeRequire("Hud")
	local Controls = safeRequire("Controls")
	local NozzleView = safeRequire("NozzleView")
	local Body = safeRequire("Body")
	local Fx = safeRequire("Fx")
	local Onboarding = safeRequire("Onboarding")

	safeStart("Hud", Hud.Start)
	Ctx.setObjective = Hud.setObjective
	safeStart("Controls", Controls.Start)
	safeStart("NozzleView", NozzleView.Start)
	safeStart("Body", Body.Start)
	safeStart("Fx", Fx.Start)
	safeStart("Onboarding", Onboarding.Start)

	safeStart("Results", function()
		local Results = require(KitUI:WaitForChild("Results")) :: any
		Results.Start(kit, { autoClose = true, confetti = true })
	end)
	safeStart("Feed", function()
		local Feed = require(KitUI:WaitForChild("Feed")) :: any
		Feed.Start(kit, { chat = true })
	end)
	task.spawn(function()
		local ok, err = pcall(function()
			local Leaderboard = require(KitUI:WaitForChild("Leaderboard")) :: any
			-- no live board on the HUD (the TeamStrip slot covers the round); the all-time board on the lobby wall
			Leaderboard.Start(kit, { phases = {}, surface = true })
		end)
		if not ok then
			warn("[VC] Leaderboard: " .. tostring(err))
		end
	end)

	-- music: the lobby loop, then the fight loop in a round (silent until AudioIds has ids)
	local current = ""
	local function music()
		local want = if Ctx.phase() == "Playing" then "Fight" else "Lobby"
		if want ~= current then
			current = want
			pcall(Sfx.PlayMusic, want, { volume = 0.35, fade = 1.5 })
		end
	end
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(music)
	music()
end

return App
