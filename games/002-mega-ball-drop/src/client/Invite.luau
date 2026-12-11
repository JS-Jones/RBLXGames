--!strict
--[[
	Invite (client): invite friends (GDD §18, contract-monetization §3, §6).
	- INVITE button (HUD, left row beside STORE) and the store footer (Ctx.emit("Invite")):
	  SocialService:PromptGameInvite(LocalPlayer, ExperienceInviteOptions { LaunchData = JSON { inviter = UserId } }).
	  Hidden while SocialService:CanSendGameInviteAsync(LocalPlayer) is false (checked at start and every 2 min).
	  Ctx.canInvite / bus "CanInvite" (bool) tell the store footer.
	- The +% invite bonus (player attribute InviteBonus) as a Mint badge on the button ("+10%").
	- GameEvent Invited { count, amount }: a gold banner, confetti, Fanfare + CoinRoll (the server's Toast
	  Invite.Joined / Invite.Welcome lines are shown by Hud as gold toasts).

	Invite.Start()
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local W = Content.Invite
local C = Theme.Colors
local LocalPlayer = Players.LocalPlayer

local Invite = {}

local button: TextButton? = nil
local badge: TextLabel? = nil
local busy = false

local function setCan(on: boolean)
	(Ctx :: any).canInvite = on
	local b = button
	if b then
		b.Visible = on
	end
	Ctx.emit("CanInvite", on)
end

local function check()
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(LocalPlayer)
	end)
	setCan(ok and can == true)
end

function Invite.prompt()
	if busy or (Ctx :: any).canInvite == false then
		return
	end
	busy = true
	task.spawn(function()
		local ok = pcall(function()
			local opts = Instance.new("ExperienceInviteOptions")
			opts.LaunchData = HttpService:JSONEncode({ inviter = LocalPlayer.UserId })
			opts.PromptMessage = W.Tip
			SocialService:PromptGameInvite(LocalPlayer, opts)
		end)
		if not ok then
			check()
		end
		task.wait(1)
		busy = false
	end)
end

local function paintBadge()
	local l = badge
	if not l then
		return
	end
	local pct = tonumber(LocalPlayer:GetAttribute("InviteBonus")) or 0
	l.Visible = pct > 0
	l.Text = "+" .. math.floor(pct) .. "%"
end

function Invite.Start()
	local gui = Widgets.screen("MBDInviteHud", 7, false)
	local small = Widgets.small()
	local w = if small then 64 else 70
	local b = Widgets.button(gui, W.Button, Invite.prompt, "Accent2", {
		Name = "Invite",
		Position = UDim2.fromOffset(12 + w + 8, 180),
		Size = UDim2.fromOffset(w, if small then 48 else 56),
		Visible = false,
	})
	button = b
	HudLayout.bind(b, "invite")
	local l = Widgets.text(b, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -8),
		Size = UDim2.fromOffset(40, 20),
		BackgroundTransparency = 0,
		BackgroundColor3 = C.Mint,
		TextColor3 = Theme.UI.TextStroke,
		Visible = false,
		ZIndex = 4,
	}, { max = 14, stroke = 0 })
	HudKit.corner(l, 8)
	badge = l
	paintBadge()
	LocalPlayer:GetAttributeChangedSignal("InviteBonus"):Connect(function()
		paintBadge()
		local bb = badge
		if bb and bb.Visible then
			HudKit.pop(bb, 1.4)
		end
	end)
	Ctx.on("Invite", Invite.prompt)
	Ctx.on("GE:Invited", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local amount = tonumber(p.amount) or 0
		if amount > 0 then
			Feedback.banner("+" .. Format.commas(amount), C.Gold, 2.4, string.format(W.Bonus, tonumber(LocalPlayer:GetAttribute("InviteBonus")) or 0))
		end
		Feedback.confetti(50)
		Audio.play("Fanfare", 1, 0.6)
		Audio.play("CoinRoll", 1.2, 0.5)
		Ctx.emit("TicketsArrive", nil)
	end)
	task.spawn(function()
		check()
		while true do
			task.wait(120)
			check()
		end
	end)
end

return Invite
