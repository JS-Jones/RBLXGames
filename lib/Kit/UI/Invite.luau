--!strict
--[[
	Lib.Kit.UI.Invite (Kit v2): the invite button for Kit.Server.Invites (client only).
	SocialService:PromptGameInvite with LaunchData JSON { inviter = UserId } (the server trusts it only between
	friends). Hidden while CanSendGameInviteAsync is false (checked at start and every 2 min). Shows the permanent
	"+N%" invite bonus (attribute KitInviteBonus) and toasts KitEvent Invited / InviteGift.

	Invite.Start(ctx, button: GuiButton?)   ctx = { client, content, theme, fx, sound? }; without a button it only
	                                        listens (call Invite.prompt from your own button)
	Invite.prompt()   Invite.canInvite(): boolean
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Format = require(script.Parent.Format)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

type Map = { [string]: any }

local Invite = {}

local ctx: Map = {}
local can = false

function Invite.canInvite(): boolean
	return can
end

function Invite.prompt()
	local lp = Players.LocalPlayer
	pcall(function()
		local opts = Instance.new("ExperienceInviteOptions")
		opts.LaunchData = HttpService:JSONEncode({ inviter = lp.UserId })
		SocialService:PromptGameInvite(lp, opts)
	end)
end

function Invite.Start(c: Map, button: GuiButton?)
	ctx = c
	local words = ctx.content.Invite
	local badge: TextLabel? = nil
	if button then
		button.Activated:Connect(Invite.prompt)
		local b = Instance.new("TextLabel")
		b.Name = "Bonus"
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(1, -6, 0, 2)
		b.Size = UDim2.fromOffset(44, 20)
		b.BackgroundColor3 = ctx.theme.Colors.Good
		b.TextColor3 = ctx.theme.Colors.PanelDark
		b.Font = ctx.theme.Font
		b.TextSize = 14
		b.Visible = false
		b.ZIndex = button.ZIndex + 2
		HudKit.corner(b, 8)
		b.Parent = button
		badge = b
	end
	local function bonus()
		local pct = tonumber(Players.LocalPlayer:GetAttribute("KitInviteBonus")) or 0
		if badge then
			badge.Visible = pct > 0
			badge.Text = ctx.content.format(words.Bonus, { pct = pct })
		end
	end
	Players.LocalPlayer:GetAttributeChangedSignal("KitInviteBonus"):Connect(bonus)
	bonus()
	task.spawn(function()
		while true do
			local ok, res = pcall(SocialService.CanSendGameInviteAsync, SocialService, Players.LocalPlayer)
			can = ok and res == true
			if button then
				button.Visible = can
			end
			task.wait(120)
		end
	end)
	ctx.client.on("Invited", function(p: Map)
		local names = p.names or {}
		for i = 1, math.max(1, tonumber(p.count) or 1) do
			ctx.fx.toast(ctx.content.format(words.Joined, { name = names[i] or "A friend", amount = Format.short((p.amount or 0) / math.max(1, p.count or 1)) }), "gold")
		end
		ctx.fx.confetti(40)
	end)
	ctx.client.on("InviteGift", function(p: Map)
		ctx.fx.toast(ctx.content.format(words.Gift, { amount = Format.short(p.amount) }), "gold")
	end)
end

return Invite
