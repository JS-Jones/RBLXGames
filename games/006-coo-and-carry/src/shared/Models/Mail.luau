--!strict
--[[
	Models/Mail: the Post Board and the loose letter (owner: world-builder; style.md "Post Board", "loose items").

	Mail.board(town, opts?): Model   <= 10 parts: WoodPlanks board on 2 posts under a little town-colour gable roof, a
		PostBlue header plank (SurfaceGui "POST BOARD", Content.Places.PostBoard), 3 pinned envelopes "Envelope1..3"
		(Cream; the client draws each player's own offers: destination stripe + glyph), the perch rail "Perch" on the
		ridge: its top centre = base * (0, 13, 0) (Layout pad). Pivot = base centre, front = -Z.
	Mail.loose(opts?): Model         2 parts: Cream envelope "Envelope" (PrimaryPart) + SealRed seal, white Trail
		(Attachments "TrailA"/"TrailB"). Unanchored, non-collide.
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)
local Town = require(script.Parent.Town)

local Mail = {}

local M = Theme.Materials
local K = Theme.Mail

function Mail.board(town: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local m = Instance.new("Model")
	m.Name = "Board"
	local post = Util.add(m, "PostL", "Block", Vector3.new(1.2, 11, 1.2), CFrame.new(-5.2, 5.5, 0.4), K.Board, M.Wood)
	Util.add(m, "PostR", "Block", Vector3.new(1.2, 11, 1.2), CFrame.new(5.2, 5.5, 0.4), K.Board, M.Wood)
	Util.add(m, "Board", "Block", Vector3.new(10, 6.6, 0.7), CFrame.new(0, 6.2, 0), K.Board, M.Wood)
	local header = Util.add(m, "Header", "Block", Vector3.new(11, 1.8, 0.9), CFrame.new(0, 10.2, -0.1), K.Header)
	Util.text(header, Enum.NormalId.Front, Content.Places.PostBoard.Sign[1], K.HeaderText, { name = "Title", stroke = false })
	Town.gable(m, 2.6, 11, 11.1, 1.9, Town.Roof(town), CFrame.Angles(0, math.rad(90), 0))
	for i = 1, 3 do
		Util.add(m, "Envelope" .. i, "Block", Vector3.new(2.6, 1.8, 0.2), CFrame.new((i - 2) * 3.1, 6.4, -0.45) * CFrame.Angles(0, 0, math.rad((i - 2) * 6)), K.Envelope)
	end
	Util.add(m, "Perch", "Cylinder", Vector3.new(13, 1, 1), CFrame.new(0, 12.5, 0), Town.Trim(town))
	return Util.finish(m, post, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Mail.loose(opts: { [string]: any }?): Model
	local o = opts or {}
	local L = Theme.Loose.Letter
	local m = Instance.new("Model")
	m.Name = "Letter"
	local env = Util.add(m, "Envelope", "Block", L.Size, CFrame.new(0, L.Size.Y / 2, 0), L.Envelope)
	Util.add(m, "Seal", "Ball", Vector3.one * 0.45, CFrame.new(0, L.Size.Y + 0.05, 0), L.Seal)
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA"
	a0.Position = Vector3.new(-0.6, 0, 0)
	a0.Parent = env
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailB"
	a1.Position = Vector3.new(0.6, 0, 0)
	a1.Parent = env
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(L.Trail)
	tr.Transparency = NumberSequence.new(0.3, 1)
	tr.Lifetime = 0.6
	tr.Parent = env
	return Util.finish(m, env, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

return Mail
