--!strict
--[[
	Lib.Kit.World.Booth (Kit v2): purchase signs, booths and AFK stations, built from parts and wired by attributes
	(no scripts inside). Generalised from game 002's Pass Stand, plaza pass signs and Gym stations.
	Every builder returns a Model built at `cframe` (the base centre on the ground; LookVector = the front, toward
	the player), anchored, PrimaryPart set. Colours come from a kit Theme (Util.theme); text from the arguments.

	Booth.sign(parent, cframe, settings?, theme?): Model "KitSign"
		A standing sign board with a click prompt. settings = { title, sub?, width = 8, height = 5, color?,
		pass = key? | product = key? | action = kitAction?, actionText = "Buy", attrs = { [k]: v }? }
		pass / product: the prompt gets KitPass / KitProduct = key (Kit.Robux prompts it on the server: a click only).
		action: the prompt gets KitAction (e.g. "Shop", "Goals", "Prestige": the UI opens that panel).
	Booth.stand(parent, cframe, settings?, theme?): Model "KitBooth"
		A market booth: counter, striped awning, a back board with up to 6 item tiles. settings = { title, sub?,
		width = 16, items = { { key, label, sub?, color?, pass = true? | product = true? } }?, action = "Passes"?,
		color?, color2? }. Each tile is a Part "Tile_<key>" with its own prompt (KitPass / KitProduct = key);
		the counter's prompt carries KitAction = action (open the store panel).
	Booth.station(parent, cframe, id, kind, settings?, theme?): Model "KitStation_<id>"
		An AFK station pad: a raised platform, a neon edge, a "Stand" part (where the player is put), a label and a
		prompt (KitStation = id). Attributes KitStation = id, KitStationKind = kind on the Model (Kit.Stations.bindFolder
		registers it). settings = { label = kind, color?, size = 8, actionText = "Train" }
	Booth.row(origin, count, spacing, facing?): { CFrame }   evenly spaced CFrames along origin's RightVector
	Booth.ring(center, radius, count, startAngle?): { CFrame }   CFrames on a circle, each facing the centre
	Booth.grid(origin, cols, rows, dx, dz): { CFrame }       a grid of CFrames (row-major), same facing as origin
]]
local Util = require(script.Parent.Util)

type Map = { [string]: any }

local Booth = {}

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or workspace
	return m
end

local function prompt(part: BasePart, settings: Map, objectText: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "KitPrompt"
	p.ActionText = settings.actionText or "Buy"
	p.ObjectText = objectText
	p.HoldDuration = 0
	p.MaxActivationDistance = settings.distance or 10
	p.RequiresLineOfSight = false
	if settings.pass then
		p:SetAttribute("KitPass", settings.pass)
	elseif settings.product then
		p:SetAttribute("KitProduct", settings.product)
	end
	if settings.action then
		p:SetAttribute("KitAction", settings.action)
	end
	for k, v in settings.attrs or {} do
		p:SetAttribute(k, v)
	end
	p.Parent = part
	return p
end

function Booth.sign(parent: Instance?, cframe: CFrame, settings: Map?, theme: Map?): Model
	local s = settings or {}
	local th = Util.theme(theme)
	local C = th.Colors
	local w, hgt = s.width or 8, s.height or 5
	local m = model(parent, "KitSign")
	local postH = 3
	for i = -1, 1, 2 do
		Util.part(m, {
			Name = "Post",
			Size = Vector3.new(0.5, postH, 0.5),
			CFrame = cframe * CFrame.new(i * (w / 2 - 0.6), postH / 2, 0),
			Color = C.Trim,
			Material = th.Materials.Metal,
		})
	end
	local board = Util.part(m, {
		Name = "Board",
		Size = Vector3.new(w, hgt, 0.5),
		CFrame = cframe * CFrame.new(0, postH + hgt / 2, 0),
		Color = C.Panel,
		Material = th.Materials.Panel,
	})
	Util.neon(m, {
		Name = "Glow",
		Size = Vector3.new(w + 0.3, 0.3, 0.6),
		CFrame = cframe * CFrame.new(0, postH + hgt + 0.15, 0),
		Color = s.color or C.Gold,
	})
	-- the sign faces -Z of cframe toward the reader? cframe.LookVector is the front: put the text on the Front face
	board.CFrame = CFrame.lookAt(board.Position, board.Position + cframe.LookVector)
	local lines = { s.title or "" }
	if s.sub then
		table.insert(lines, s.sub)
	end
	Util.label(board, lines, { Face = Enum.NormalId.Front, Color = s.color or C.Gold, Glow = true }, th)
	prompt(board, s, s.title or "")
	for k, v in s.attrs or {} do
		m:SetAttribute(k, v)
	end
	if s.pass then
		m:SetAttribute("KitPass", s.pass)
	elseif s.product then
		m:SetAttribute("KitProduct", s.product)
	end
	return Util.finish(m, board)
end

function Booth.stand(parent: Instance?, cframe: CFrame, settings: Map?, theme: Map?): Model
	local s = settings or {}
	local th = Util.theme(theme)
	local C = th.Colors
	local w = s.width or 16
	local d = 8
	local m = model(parent, "KitBooth")
	local counter = Util.part(m, {
		Name = "Counter",
		Size = Vector3.new(w, 3.4, 2.4),
		CFrame = cframe * CFrame.new(0, 1.7, -d / 2 + 1.2),
		Color = s.color or C.Shop,
		Material = th.Materials.Panel,
	})
	Util.neon(m, {
		Name = "Trim",
		Size = Vector3.new(w + 0.2, 0.25, 2.6),
		CFrame = counter.CFrame * CFrame.new(0, 1.8, 0),
		Color = s.color2 or C.Gold,
	})
	local backH = 9
	local back = Util.part(m, {
		Name = "Board",
		Size = Vector3.new(w, backH, 0.6),
		CFrame = cframe * CFrame.new(0, backH / 2, d / 2 - 0.3),
		Color = C.Panel,
		Material = th.Materials.Panel,
	})
	back.CFrame = CFrame.lookAt(back.Position, back.Position + cframe.LookVector)
	for i = -1, 1, 2 do
		Util.part(m, {
			Name = "Pillar",
			Size = Vector3.new(0.6, backH + 1.6, 0.6),
			CFrame = cframe * CFrame.new(i * (w / 2 - 0.3), (backH + 1.6) / 2, -d / 2 + 0.3),
			Color = C.Trim,
			Material = th.Materials.Trim,
		})
	end
	-- striped awning
	local stripes = math.max(4, math.floor(w / 3))
	local sw = w / stripes
	for i = 1, stripes do
		Util.deco(m, {
			Name = "Awning",
			Size = Vector3.new(sw, 0.4, d + 1),
			CFrame = cframe * CFrame.new(-w / 2 + sw * (i - 0.5), backH + 1.8, 0) * CFrame.Angles(math.rad(-8), 0, 0),
			Color = if i % 2 == 0 then (s.color2 or C.Gold) else (s.color or C.Shop),
			Material = th.Materials.Panel,
		})
	end
	-- the title on top of the awning front
	local titleBar = Util.part(m, {
		Name = "TitleBar",
		Size = Vector3.new(w * 0.7, 2.2, 0.4),
		CFrame = cframe * CFrame.new(0, backH + 3.4, -d / 2 - 0.4),
		Color = C.Panel,
		Material = th.Materials.Panel,
	})
	titleBar.CFrame = CFrame.lookAt(titleBar.Position, titleBar.Position + cframe.LookVector)
	local tl = { s.title or "STORE" }
	if s.sub then
		table.insert(tl, s.sub)
	end
	Util.label(titleBar, tl, { Face = Enum.NormalId.Front, Color = s.color2 or C.Gold, Glow = true }, th)
	-- item tiles on the back board (up to 6, 3 x 2)
	local items = s.items or {}
	local cols = math.min(3, math.max(1, #items))
	local tw = (w - 2) / cols
	for i, it in items do
		if i > 6 then
			break
		end
		local col = (i - 1) % cols
		local row = math.floor((i - 1) / cols)
		local tile = Util.part(m, {
			Name = "Tile_" .. tostring(it.key),
			Size = Vector3.new(tw - 0.6, 3.4, 0.3),
			CFrame = back.CFrame * CFrame.new(-w / 2 + 1 + tw * (col + 0.5), backH / 2 - 2.2 - row * 3.8, -0.45),
			Color = it.color or C.Accent,
			Material = th.Materials.Panel,
		})
		local lines = { it.label or tostring(it.key) }
		if it.sub then
			table.insert(lines, it.sub)
		end
		Util.label(tile, lines, { Face = Enum.NormalId.Front, Color = C.Text, Glow = true }, th)
		local ps = { actionText = s.actionText or "Buy", distance = 12 }
		if it.pass then
			ps.pass = it.key
		elseif it.product then
			ps.product = it.key
		end
		if ps.pass or ps.product then
			prompt(tile, ps, it.label or tostring(it.key))
			tile:SetAttribute(if it.pass then "KitPass" else "KitProduct", it.key)
		end
	end
	prompt(counter, { actionText = s.openText or "Open", action = s.action or "Passes" }, s.title or "Store")
	m:SetAttribute("KitAction", s.action or "Passes")
	return Util.finish(m, counter)
end

function Booth.station(parent: Instance?, cframe: CFrame, id: string, kind: string, settings: Map?, theme: Map?): Model
	local s = settings or {}
	local th = Util.theme(theme)
	local C = th.Colors
	local size = s.size or 8
	local m = model(parent, "KitStation_" .. id)
	local base = Util.part(m, {
		Name = "Base",
		Size = Vector3.new(size, 1, size),
		CFrame = cframe * CFrame.new(0, 0.5, 0),
		Color = C.Panel,
		Material = th.Materials.Panel,
	})
	Util.neon(m, {
		Name = "Edge",
		Size = Vector3.new(size + 0.3, 0.25, size + 0.3),
		CFrame = cframe * CFrame.new(0, 1.05, 0),
		Color = s.color or C.Accent,
		Transparency = 0.2,
	})
	local stand = Util.part(m, {
		Name = "Stand",
		Size = Vector3.new(size - 2, 0.4, size - 2),
		CFrame = cframe * CFrame.new(0, 1.2, 0),
		Color = s.color or C.Accent,
		Material = th.Materials.Glow,
	})
	local sign = Util.part(m, {
		Name = "Label",
		Size = Vector3.new(size, 1.6, 0.3),
		CFrame = cframe * CFrame.new(0, 5.2, size / 2 - 0.15),
		Color = C.Panel,
		Material = th.Materials.Panel,
	})
	sign.CFrame = CFrame.lookAt(sign.Position, sign.Position + cframe.LookVector)
	for i = -1, 1, 2 do
		Util.part(m, {
			Name = "Post",
			Size = Vector3.new(0.4, 4.2, 0.4),
			CFrame = cframe * CFrame.new(i * (size / 2 - 0.3), 3.1, size / 2 - 0.15),
			Color = C.Trim,
			Material = th.Materials.Metal,
		})
	end
	Util.label(sign, s.label or kind, { Face = Enum.NormalId.Front, Color = s.color or C.Accent, Glow = true }, th)
	local p = prompt(stand, { actionText = s.actionText or "Train", attrs = { KitStation = id } }, s.label or kind)
	p.MaxActivationDistance = 8
	m:SetAttribute("KitStation", id)
	m:SetAttribute("KitStationKind", kind)
	local _ = base
	return Util.finish(m, stand)
end

function Booth.row(origin: CFrame, count: number, spacing: number, facing: Vector3?): { CFrame }
	local out = {}
	local start = -(count - 1) * spacing / 2
	for i = 0, count - 1 do
		local cf = origin * CFrame.new(start + i * spacing, 0, 0)
		if facing then
			cf = CFrame.lookAt(cf.Position, cf.Position + Vector3.new(facing.X, 0, facing.Z))
		end
		table.insert(out, cf)
	end
	return out
end

function Booth.ring(center: Vector3, radius: number, count: number, startAngle: number?): { CFrame }
	local out = {}
	local a0 = startAngle or 0
	for i = 0, count - 1 do
		local a = a0 + i * (2 * math.pi / math.max(1, count))
		local pos = center + Vector3.new(math.sin(a) * radius, 0, math.cos(a) * radius)
		table.insert(out, CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z)))
	end
	return out
end

function Booth.grid(origin: CFrame, cols: number, rows: number, dx: number, dz: number): { CFrame }
	local out = {}
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			table.insert(out, origin * CFrame.new((c - (cols - 1) / 2) * dx, 0, r * dz))
		end
	end
	return out
end

return Booth
