--!strict
--[[
	Lib.Kit.World.NeonSign: "aim here" Neon signs that rest UNLIT (dim, still readable) and light up when worth it
	(a lane is live, a jackpot is ready, a combo is running). Generalised from game 001's NeonSigns.

	NeonSign.new(parent, cframe, text, settings?, theme?): Sign
		cframe: the centre of the board. Its LookVector points AT THE READER (the text is on the Front face), so
		        use CFrame.lookAt(boardCentre, viewerPoint).
		settings (all optional):
			name: string = "NeonSign"        the Model's name
			width: number = 12, height: number = 4, depth: number = 0.6
			color: Color3 = theme Glow       the lit colour (frame tube, text and light)
			lit: boolean = false             the starting state
			restTransparency: number = 0.65  frame transparency when unlit
			frame: boolean = true            the Neon frame tube around the board
			postHeight: number = 0           > 0: two posts this tall run from the board's bottom edge down
			arrow: "Down" | "Up" | nil       a Neon chevron below (Down) or above (Up) the board, pointing at the target
			light: boolean = true            a PointLight that switches on with the sign
			tag: string?                     a CollectionService tag for the Model
		Returns a Sign: { model: Model, board: Part, textLabel: TextLabel,
		                  SetLit(self, on: boolean, intensity: number?), Pulse(self, color: Color3?),
		                  SetText(self, text: string), IsLit(self): boolean, Destroy(self) }
		intensity is 0..1 (default 1): how bright the lit state is (scale it by how much the target is worth).

	Model layout (any client can drive it; the state lives in attributes):
		Model <name>  attributes KitNeonSign = true, Lit: boolean, Intensity: number, LitColor: Color3,
		              RestTransparency: number
		  Board  (Part)  dark panel; SurfaceGui "SignTextGui" with TextLabel "SignText" on its Front
		  Glow   (Parts) the Neon frame tube / arrow pieces
		  Post   (Parts) optional legs

	NeonSign.fromModel(model): Sign?        wraps an existing sign Model (built by NeonSign.new)
	NeonSign.SetLitByName(root, name, on, intensity?): number
		lights every NeonSign Model called `name` under `root`; returns how many it changed
	NeonSign.apply(model, on, intensity?)   sets the look from the arguments (no object needed; works on clients)
]]

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Util = require(script.Parent.Util)

export type Settings = {
	name: string?,
	width: number?,
	height: number?,
	depth: number?,
	color: Color3?,
	lit: boolean?,
	restTransparency: number?,
	frame: boolean?,
	postHeight: number?,
	arrow: string?,
	light: boolean?,
	tag: string?,
}

export type Sign = {
	model: Model,
	board: BasePart,
	textLabel: TextLabel?,
	SetLit: (self: Sign, on: boolean, intensity: number?) -> (),
	Pulse: (self: Sign, color: Color3?) -> (),
	SetText: (self: Sign, text: string) -> (),
	IsLit: (self: Sign) -> boolean,
	Destroy: (self: Sign) -> (),
}

local NeonSign = {}

local DIM = 0.35 -- how much of the lit colour the frame keeps when unlit

local function dim(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function findLabel(model: Model): TextLabel?
	local board = model:FindFirstChild("Board")
	local gui = board and board:FindFirstChild("SignTextGui")
	local t = gui and gui:FindFirstChild("SignText")
	if t and t:IsA("TextLabel") then
		return t
	end
	return nil
end

function NeonSign.apply(model: Model, on: boolean, intensity: number?)
	local k = math.clamp(intensity or 1, 0, 1)
	local color = model:GetAttribute("LitColor")
	local litColor: Color3 = if typeof(color) == "Color3" then color else Util.DefaultTheme.Colors.Glow
	local restT = model:GetAttribute("RestTransparency")
	local rest: number = if type(restT) == "number" then restT else 0.65
	model:SetAttribute("Lit", on)
	model:SetAttribute("Intensity", if on then k else 0)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Glow" then
			if on then
				d.Color = litColor
				d.Transparency = (1 - k) * rest * 0.6
			else
				d.Color = dim(litColor, DIM)
				d.Transparency = rest
			end
		end
	end
	local board = model:FindFirstChild("Board")
	if board then
		local light = board:FindFirstChildWhichIsA("PointLight")
		if light then
			light.Enabled = on and k > 0
			light.Brightness = 0.6 + 1.6 * k
		end
		local gui = board:FindFirstChild("SignTextGui")
		if gui and gui:IsA("SurfaceGui") then
			gui.Brightness = if on then 1.5 + 1.5 * k else 1
		end
	end
	local label = findLabel(model)
	if label then
		label.TextColor3 = if on then litColor else dim(litColor, 0.6)
		label.TextTransparency = if on then 0 else 0.25
	end
end

local function wrap(model: Model): Sign
	local board = model:FindFirstChild("Board") :: BasePart
	local sign = {
		model = model,
		board = board,
		textLabel = findLabel(model),
	}

	function sign.SetLit(_self: Sign, on: boolean, intensity: number?)
		NeonSign.apply(model, on, intensity)
	end

	function sign.IsLit(_self: Sign): boolean
		return model:GetAttribute("Lit") == true
	end

	function sign.SetText(_self: Sign, text: string)
		local label = findLabel(model)
		if label then
			label.Text = text
		end
	end

	-- A short bright flash, then back to the current state (lit or unlit).
	function sign.Pulse(_self: Sign, color: Color3?)
		local wasLit = model:GetAttribute("Lit") == true
		local k = model:GetAttribute("Intensity")
		local flash = color or (model:GetAttribute("LitColor") :: Color3?) or Util.DefaultTheme.Colors.Glow
		local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tweens = {}
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d.Name == "Glow" then
				d.Color = Color3.new(1, 1, 1)
				d.Transparency = 0
				table.insert(tweens, TweenService:Create(d, info, { Color = flash }))
			end
		end
		local label = findLabel(model)
		if label then
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextTransparency = 0
			table.insert(tweens, TweenService:Create(label, info, { TextColor3 = flash }))
		end
		for _, t in tweens do
			t:Play()
		end
		task.delay(0.5, function()
			if model.Parent then
				NeonSign.apply(model, wasLit, if type(k) == "number" and k > 0 then k else 1)
			end
		end)
	end

	function sign.Destroy(_self: Sign)
		model:Destroy()
	end

	return (sign :: any) :: Sign
end

function NeonSign.fromModel(model: Instance): Sign?
	if model:IsA("Model") and model:GetAttribute("KitNeonSign") == true and model:FindFirstChild("Board") then
		return wrap(model)
	end
	return nil
end

function NeonSign.SetLitByName(root: Instance, name: string, on: boolean, intensity: number?): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d.Name == name and d:IsA("Model") and d:GetAttribute("KitNeonSign") == true then
			NeonSign.apply(d, on, intensity)
			n += 1
		end
	end
	return n
end

function NeonSign.new(parent: Instance, cframe: CFrame, text: string, settings: Settings?, theme: any?): Sign
	local s: Settings = settings or {}
	local th = Util.theme(theme)
	local C, M = th.Colors, th.Materials
	local w = s.width or 12
	local h = s.height or 4
	local depth = s.depth or 0.6
	local color = s.color or C.Glow
	local tube = math.clamp(math.min(w, h) * 0.08, 0.25, 0.7)

	local m = Instance.new("Model")
	m.Name = s.name or "NeonSign"
	m:SetAttribute("KitNeonSign", true)
	m:SetAttribute("LitColor", color)
	m:SetAttribute("RestTransparency", s.restTransparency or 0.65)

	local board = Util.deco(m, {
		Name = "Board",
		Size = Vector3.new(w, h, depth),
		CFrame = cframe,
		Color = C.Panel,
		Material = M.Panel,
	})
	Util.text(board, "SignText", text, color, Enum.NormalId.Front, th)

	if s.frame ~= false then
		local z = -depth / 2 + tube / 2 - 0.05
		local bars = {
			{ Vector3.new(w + tube, tube, tube), Vector3.new(0, h / 2, z) },
			{ Vector3.new(w + tube, tube, tube), Vector3.new(0, -h / 2, z) },
			{ Vector3.new(tube, h, tube), Vector3.new(-w / 2, 0, z) },
			{ Vector3.new(tube, h, tube), Vector3.new(w / 2, 0, z) },
		}
		for _, b in bars do
			Util.neon(m, { Name = "Glow", Size = b[1], CFrame = cframe * CFrame.new(b[2]), Color = color })
		end
	end

	if s.arrow == "Down" or s.arrow == "Up" then
		-- a chevron of two Neon bars whose tip points at the target
		local dir = if s.arrow == "Down" then -1 else 1
		local len = math.clamp(h * 0.6, 1.5, 6)
		local y = dir * (h / 2 + len * 0.55 + tube)
		for _, sx in { -1, 1 } do
			Util.neon(m, {
				Name = "Glow",
				Size = Vector3.new(len, tube * 1.4, tube * 1.4),
				CFrame = cframe
					* CFrame.new(sx * len * 0.33, y, 0)
					* CFrame.Angles(0, 0, math.rad(sx * dir * -40)),
				Color = color,
			})
		end
	end

	local postH = s.postHeight or 0
	if postH > 0 then
		for _, sx in { -1, 1 } do
			Util.part(m, {
				Name = "Post",
				Size = Vector3.new(0.8, postH + h * 0.5, 0.8),
				CFrame = cframe * CFrame.new(sx * (w / 2 - 1), -h / 2 - postH / 2 + h * 0.25, depth / 2 + 0.4),
				Color = C.WallDark,
				Material = M.Metal,
			})
		end
	end

	if s.light ~= false then
		local l = Util.light(board, color, math.max(12, w * 1.2), 1.5)
		l.Enabled = false
	end

	m.PrimaryPart = board
	if s.tag then
		CollectionService:AddTag(m, s.tag)
	end
	m.Parent = parent
	local sign = wrap(m)
	NeonSign.apply(m, s.lit == true, 1)
	return sign
end

return NeonSign
