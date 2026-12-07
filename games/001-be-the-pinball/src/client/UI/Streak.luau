--!strict
--[[
	UI.Streak: the daily chest popup (GDD 17.1). Shown on the hub (from stage 2) when ProfileView.streak.claimable.
	CLAIM! sends Hub("ClaimStreak"); the server pays and fires StreakClaim. The chest is drawn with Frames.

	Streak.open(), Streak.close()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Audio = require(script.Parent.Audio)
local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Streak = {}

local screen: ScreenGui? = nil
local isOpen = false
local claiming = false

local function getScreen(): ScreenGui
	if not screen then
		screen = Kit.screen("BTP_Streak", 13, false)
	end
	return screen :: ScreenGui
end

local function chest(parent: Instance): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 92)
	holder.Size = UDim2.fromOffset(120, 96)
	holder.Parent = parent
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	body.Size = UDim2.fromScale(1, 0.6)
	body.BackgroundColor3 = Theme.Colors.BoneDark
	body.BorderSizePixel = 0
	Kit.corner(body, 8)
	Kit.stroke(body, C.TextStroke, 3, 0)
	body.Parent = holder
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.Position = UDim2.fromScale(0.5, 0)
	band.Size = UDim2.fromScale(0.2, 1)
	band.BackgroundColor3 = C.Gold
	band.BorderSizePixel = 0
	band.Parent = body
	local lid = Instance.new("Frame")
	lid.Name = "Lid"
	lid.AnchorPoint = Vector2.new(0.5, 1)
	lid.Position = UDim2.fromScale(0.5, 0.42)
	lid.Size = UDim2.fromScale(1.06, 0.36)
	lid.BackgroundColor3 = C.Fossil
	lid.BorderSizePixel = 0
	Kit.corner(lid, 10)
	Kit.stroke(lid, C.TextStroke, 3, 0)
	lid.Parent = holder
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.42)
	glow.Size = UDim2.fromScale(0.7, 0.12)
	glow.BackgroundColor3 = C.Accent
	glow.BackgroundTransparency = 1
	glow.BorderSizePixel = 0
	Kit.round(glow)
	glow.Parent = holder
	return holder
end

function Streak.open()
	local p: any = Ctx.profile
	if not p or type(p.streak) ~= "table" or p.streak.claimable ~= true then
		return
	end
	local s = getScreen()
	Streak.close()
	isOpen = true
	Ctx.panelOpen = true
	local st = p.streak
	local day = math.clamp(if type(st.day) == "number" then st.day else 1, 1, 7)
	local reward = Config.Streak.Rewards[day]

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Selectable = false
	backdrop.Parent = s
	local panel = Kit.panel(backdrop, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 400),
		BackgroundTransparency = 0.04,
		Active = true,
	})
	local fit = Instance.new("UIScale")
	fit.Scale = math.clamp((s.AbsoluteSize.Y - 24) / 400, 0.6, 1)
	fit.Parent = panel
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = C.Gold
		stroke.Transparency = 0
		stroke.Thickness = 3
	end

	Kit.text(panel, Content.Streak.Title, { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0, 38) }, {
		size = 34,
		color = C.Gold,
	})
	local dayText = if day == 7 then Content.Streak.Day7 else Format.fill(Content.Streak.Day, day)
	local total = if type(st.total) == "number" then st.total else day
	if day == 1 and total >= 2 and (total - 1) % 7 ~= 0 then
		dayText = Content.Streak.Restart
	end
	Kit.text(panel, dayText, { Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 0, 30) }, { size = 26 })
	local box = chest(panel)

	local y = 196
	local function rewardLine(text: string, color: Color3)
		Kit.text(panel, text, { Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 28) }, { size = 24, color = color })
		y += 30
	end
	if reward then
		rewardLine(Format.fill(Content.Streak.Reward, reward.fossils), C.Fossil)
		if (reward :: any).lanterns then
			rewardLine(Content.Streak.Lantern, C.Lantern)
		end
		if (reward :: any).rareLure then
			rewardLine(Content.Streak.Lure, Theme.Colors.FootWarm)
			Kit.text(panel, Content.Streak.LureHelp, { Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 20) }, {
				size = 15,
				body = true,
				color = C.TextDim,
			})
			y += 22
		end
	end
	if total >= 2 then
		Kit.text(panel, Format.fill(Content.Streak.Total, total), { Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, 22) }, {
			size = 18,
			color = C.TextDim,
			body = true,
		})
	end

	local claim: TextButton
	claim = Kit.button(panel, Content.Buttons.Claim, function()
		if claiming then
			return
		end
		claiming = true
		task.spawn(function()
			local res = Ctx.hub("ClaimStreak")
			claiming = false
			if res.ok then
				local lid = box:FindFirstChild("Lid") :: Frame?
				local glow = box:FindFirstChild("Glow") :: Frame?
				if lid then
					TweenService:Create(lid, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						Position = UDim2.fromScale(0.62, 0.05),
						Rotation = 28,
					}):Play()
				end
				if glow then
					TweenService:Create(glow, TweenInfo.new(0.3), { BackgroundTransparency = 0, Size = UDim2.fromScale(0.95, 0.3) }):Play()
				end
				Juice.Confetti(40)
				claim.Visible = false
				task.delay(1.4, Streak.close)
			else
				Audio.Ui("Error")
				if res.reason ~= "NotClaimable" then
					Feed.toast(Content.Errors.Generic, C.Danger, { force = true })
				end
				Streak.close()
			end
		end)
	end, "Accent", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -28, 0, UI.Sizes.PlayAgain),
	})
	Kit.glow(claim)
	if Ctx.device == "Gamepad" then
		GuiService.SelectedObject = claim
	end
end

function Streak.close()
	local s = screen
	if s then
		s:ClearAllChildren()
	end
	if isOpen then
		isOpen = false
		Ctx.panelOpen = false
		GuiService.SelectedObject = nil
		Ctx.emit("PanelClosed")
	end
end

return Streak
