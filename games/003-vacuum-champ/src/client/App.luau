--!strict
--[[
	App: wires the Knock Out the Vacuum client (ui-engineer). Main.client.luau only calls App.Start().
	Order: Sfx -> kit UI context (Widgets, Feedback, Kit Client) -> BossView -> Gun -> Panels -> Hud (kit RoundHud +
	Leaderboard bound into HudSlots) -> Controls -> Body -> Fx -> Onboarding -> kit Results, Feed, Tags -> music.
	Every module loads and starts under pcall: one failing module never takes the rest of the client down.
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
		warn("[KOV] " .. name .. " failed to load: " .. tostring(res))
	end
	return { Start = function() end }
end

local function safeStart(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[KOV] " .. name .. ".Start failed: " .. tostring(err))
	end
end

function App.Start()
	local Lib = Ctx.Lib
	local KitUI = Lib:WaitForChild("Kit"):WaitForChild("UI")
	local Sfx = require(Lib:WaitForChild("Sfx")) :: any
	local KitClient = require(KitUI:WaitForChild("Client")) :: any
	local Widgets = require(KitUI:WaitForChild("Widgets")) :: any
	local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
	local Format = Ctx.Format
	local Content = Ctx.Content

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
		-- phones: the toast column sits below the boss bar and clock instead of over them
		local gui = Feedback.screen
		local col = gui and gui:FindFirstChild("Toasts")
		local cam = workspace.CurrentCamera
		if col and col:IsA("GuiObject") and cam and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500 then
			col.Position = UDim2.fromScale(0.5, 0.5)
		end
	end)

	local content = Format.content(Content.Kit)
	if type(content.Board) == "table" then
		content.Board = table.clone(content.Board)
		content.Board.Title = Content.Hud.FightBoard
	end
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
				if text then
					Feedback.toast(text, "bad")
				end
			end,
		})
		if not ok then
			warn("[KOV] Kit Client: " .. tostring(err))
		end
	end)

	local BossView = safeRequire("BossView")
	local Gun = safeRequire("Gun")
	local Panels = safeRequire("Panels")
	local Hud = safeRequire("Hud")
	local Controls = safeRequire("Controls")
	local Body = safeRequire("Body")
	local Fx = safeRequire("Fx")
	local Onboarding = safeRequire("Onboarding")

	safeStart("BossView", BossView.Start)
	safeStart("Gun", Gun.Start)
	safeStart("Panels", Panels.Start)
	safeStart("Hud", Hud.Start)
	Ctx.setObjective = Hud.setObjective
	safeStart("Controls", Controls.Start)
	safeStart("Body", Body.Start)
	safeStart("Fx", Fx.Start)
	safeStart("Onboarding", Onboarding.Start)

	safeStart("Results", function()
		local Results = require(KitUI:WaitForChild("Results")) :: any
		-- the server's NextGoal kind "Gun" ({ id = gun key, progress = cash, target = price }): Results words it
		-- through Content.Kit.NextGoal, with the gun's display name as {name} (guns aren't kit shop items)
		local words = table.clone(content)
		words.NextGoal = table.clone(content.NextGoal or {})
		local NG = Content.Kit.NextGoal
		words.NextGoal.Gun = NG.Save
		pcall(KitClient.on, "Results", function(res: any)
			local g = type(res) == "table" and res.nextGoal or nil
			if type(g) == "table" and g.kind == "Gun" then
				local ok = (tonumber(g.progress) or 0) >= (tonumber(g.target) or 0)
				words.NextGoal.Gun = if ok then NG.BuyNow else NG.Save
			end
		end)
		local gunItems = {}
		for tier, key in Ctx.GunKeys do
			table.insert(gunItems, { id = key, name = Ctx.gunName(tier) })
		end
		local client = setmetatable({
			catalog = function()
				local cat = KitClient.catalog()
				local out = if type(cat) == "table" then table.clone(cat) else {}
				local coll = if type(out.collection) == "table" then table.clone(out.collection) else {}
				local items = if type(coll.items) == "table" then table.clone(coll.items) else {}
				for _, it in gunItems do
					table.insert(items, it)
				end
				coll.items = items
				out.collection = coll
				return out
			end,
		}, { __index = KitClient })
		local rctx = table.clone(kit)
		rctx.content = words
		rctx.client = client
		Results.Start(rctx, { autoClose = true, confetti = true })
	end)
	safeStart("Feed", function()
		local Feed = require(KitUI:WaitForChild("Feed")) :: any
		Feed.Start(kit, { chat = true })
	end)
	safeStart("Tags", function()
		local Tags = require(KitUI:WaitForChild("Tags")) :: any
		local C = Ctx.Theme.Colors
		Tags.Start(Ctx.Theme, {
			{
				attr = "Mvp",
				text = function(v: any)
					return if v == true then Content.Hud.Mvp else nil
				end,
				color = function()
					return C.Ink
				end,
				bg = C.ChampGold,
				order = 1,
			},
			{
				attr = "KitPass_Vip",
				text = function(v: any)
					return if v == true then Content.Store.Passes.Vip.Name else nil
				end,
				color = function()
					return C.Ink
				end,
				bg = C.Brass,
				order = 2,
			},
		})
	end)

	-- music: the break loop, then the fight loop in a fight (silent until AudioIds has ids)
	local current = ""
	local function music()
		local want = if Ctx.playing() then "Fight" else "Lobby"
		if want ~= current then
			current = want
			pcall(Sfx.PlayMusic, want, { volume = 0.35, fade = 1.5 })
		end
	end
	workspace:GetAttributeChangedSignal("KitPhase"):Connect(music)
	music()
end

return App
