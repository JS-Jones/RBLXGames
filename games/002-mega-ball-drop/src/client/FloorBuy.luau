--!strict
--[[
	FloorBuy (client): buying floors with Tickets (GDD rev 8 §4; owner playtest #2). The client only sends the intent;
	the server's BuyFloor (function, floor k) checks the order and the funds and spends the Tickets.
	- A ProximityPrompt at every locked floor gate, at the frozen Layout's deck entries (Layout.Decks[k].Entry.W / .E,
	  client anchors); without them, on Machine.Decks.Lock_<k>_<W|E>. "Unlock" / "TREETOPS · 1K Tickets".
	  A world prompt with attributes KitAction = "BuyFloor" and Floor = k is handled the same way (no duplicate).
	- FloorBuy.open(k): a small card "BUY TREETOPS for 1K Tickets" with UNLOCK (56 px) and ×, from the height map.
	- Results: ok -> the server's GameEvent FloorUnlocked plays the celebration (Hud); "order" -> "Unlock X first!";
	  "funds" -> "Need N more Tickets"; others -> the kit's reason text.

	FloorBuy.Start()   FloorBuy.open(k)   FloorBuy.buy(k)   FloorBuy.owned(): number   FloorBuy.cost(k): number?
	FloorBuy.coins(): number
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ctx = require(script.Parent.Ctx)
local Audio = require(script.Parent.Fall.Audio)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local C = Theme.Colors
local G = Content.FloorGate
local LocalPlayer = Players.LocalPlayer

local FloorBuy = {}

local card: Frame? = nil
local cardTitle: TextLabel? = nil
local cardLine: TextLabel? = nil
local cardFloor = 0
local buying = false
local prompts: { [ProximityPrompt]: number } = {}

function FloorBuy.coins(): number
	local c = LocalPlayer:GetAttribute("KitCoins")
	return if type(c) == "number" then c else 0
end

function FloorBuy.owned(): number
	local a = LocalPlayer:GetAttribute("OwnedFloor") or LocalPlayer:GetAttribute("TopFloor")
	local s = Ctx.state
	local n = tonumber(a) or (if type(s) == "table" then tonumber(s.floorsOwned) or tonumber(s.topFloor) else nil) or 1
	return math.clamp(math.floor(n), 1, Ctx.floors())
end

function FloorBuy.cost(k: number): number?
	local F = Ctx.Formula
	if F and type(F.floorCost) == "function" then
		local ok, v = pcall(F.floorCost, k)
		if ok and type(v) == "number" then
			return v
		end
	end
	local f = Ctx.Config.Floors and Ctx.Config.Floors[k]
	return if type(f) == "table" and type(f.Cost) == "number" then f.Cost else nil
end

local function upperName(k: number): string
	return string.upper(Ctx.floorName(k))
end

local function signLine(k: number): string
	-- "TREETOPS · 1K Tickets" (Content.FloorGate.Sign is two lines for the world sign)
	local txt = string.format(G.Sign, upperName(k), Format.short(FloorBuy.cost(k) or 0))
	return (string.gsub(txt, "\n", " · "))
end

local function refuse(k: number, reason: any)
	if reason == "order" then
		Feedback.toast(string.format(G.NeedPrev, upperName(math.max(1, FloorBuy.owned() + 1))), "bad", 3)
	elseif reason == "funds" then
		-- rev 10 §18.4: "Not enough Tickets!" and (server-guarded) the smallest covering pack (Store)
		Ctx.emit("CantAfford", "floor:" .. k)
		return
	elseif reason == "max" then
		Feedback.toast(G.Owned, "info", 2)
	else
		local R = Content.Kit.Reasons or {}
		Feedback.toast(R[tostring(reason)] or R.funds or G.Owned, "bad", 3)
	end
	Audio.play("Deny", 1, 0.5)
end

function FloorBuy.buy(k: number)
	-- Owner patch 4: every click on an unaffordable floor goes to the can't-afford flow (checked before the
	-- in-flight guard, so no click is swallowed)
	local o0 = FloorBuy.owned()
	if k == o0 + 1 and FloorBuy.coins() < (FloorBuy.cost(k) or 0) then
		refuse(k, "funds")
		return
	end
	if buying then
		return
	end
	local owned = FloorBuy.owned()
	if k <= owned then
		Feedback.toast(G.Owned, "info", 2)
		return
	end
	if k > owned + 1 then
		refuse(k, "order")
		return
	end
	local cost = FloorBuy.cost(k) or 0
	if FloorBuy.coins() < cost then
		refuse(k, "funds") -- a friendly early answer; the server checks again anyway
		return
	end
	buying = true
	task.spawn(function()
		local r = Ctx.remote("BuyFloor")
		local ok, res = false, nil
		if r and r:IsA("RemoteFunction") then
			ok, res = pcall(function()
				return (r :: RemoteFunction):InvokeServer(k)
			end)
		end
		buying = false
		if ok and type(res) == "table" and res.ok then
			FloorBuy.close()
			Audio.play("Buy", 1, 0.8)
			Ctx.emit("FloorBought", k)
			-- The celebration comes with GameEvent FloorUnlocked (Hud); refresh the state for the HUD.
			Ctx.emit("Resync")
		else
			refuse(k, if type(res) == "table" then res.reason else "loading")
		end
	end)
end

-- The confirm card -------------------------------------------------------------------------------------------------
function FloorBuy.close()
	local c = card
	if c then
		c.Visible = false
	end
end

local function paintCard()
	local k = cardFloor
	local t, l = cardTitle, cardLine
	if not t or not l or k < 1 then
		return
	end
	t.Text = upperName(k)
	t.TextColor3 = Ctx.gem(k)
	local cost = FloorBuy.cost(k) or 0
	local owned = FloorBuy.owned()
	if k <= owned then
		l.Text = G.Owned
		l.TextColor3 = C.Mint
	elseif k > owned + 1 then
		l.Text = string.format(G.NeedPrev, upperName(owned + 1))
		l.TextColor3 = C.TextDim or C.Metal
	elseif FloorBuy.coins() < cost then
		l.Text = string.format(G.NotEnough, Format.short(cost - FloorBuy.coins()))
		l.TextColor3 = C.TextDim or C.Metal
	else
		l.Text = string.format(G.Sign, upperName(k), Format.short(cost)):match("\n(.*)$") or ""
		l.TextColor3 = C.Gold
	end
end

function FloorBuy.open(k: number)
	local c = card
	if not c or k < 2 or k > Ctx.floors() then
		return
	end
	cardFloor = k
	paintCard()
	c.Visible = true
	HudKit.pop(c, 1.08)
	Audio.play("Click", 1, 0.5)
end

local function buildCard()
	local gui = Widgets.screen("MBDFloorBuy", 12, false)
	local c = Instance.new("Frame")
	c.Name = "BuyFloor"
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.fromOffset(340, 190)
	c.BackgroundColor3 = UI.PanelColor
	c.BackgroundTransparency = 0.04
	c.Visible = false
	c.Active = true
	HudKit.corner(c, UI.Radius)
	local st = HudKit.stroke(c, C.Gold, 3, 0)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	c.Parent = gui
	local title = Widgets.text(c, "", {
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -80, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { max = UI.TextSizes.Big })
	title.Font = UI.Font
	cardTitle = title
	local line = Widgets.text(c, "", {
		Position = UDim2.fromOffset(16, 58),
		Size = UDim2.new(1, -32, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { max = UI.TextSizes.Body })
	cardLine = line
	Widgets.button(c, G.Button, function()
		FloorBuy.buy(cardFloor)
	end, "Good", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -32, 0, UI.ButtonHeight),
		BackgroundColor3 = C.Gold,
	})
	Widgets.button(c, string.upper(Content.Tooltip.Close), FloorBuy.close, "Bad", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(UI.MinTouch + 4, UI.MinTouch + 4),
	})
	card = c
end

-- Gate prompts -----------------------------------------------------------------------------------------------------
local function refreshPrompts()
	local owned = FloorBuy.owned()
	for p, k in prompts do
		if not p.Parent then
			prompts[p] = nil
			continue
		end
		p.Enabled = k > owned
		p.ObjectText = signLine(k)
	end
	if card and card.Visible then
		paintCard()
	end
end

local function lockFloor(name: string): number?
	local k = string.match(name, "^Lock_(%d+)")
	return if k then tonumber(k) else nil
end

local function addPrompt(lock: Instance)
	local k = lockFloor(lock.Name)
	if not k or k < 2 then
		return
	end
	local host: Instance? = if lock:IsA("BasePart") then lock else (if lock:IsA("Model") then lock.PrimaryPart or lock:FindFirstChildWhichIsA("BasePart", true) else nil)
	if not host or host:FindFirstChildOfClass("ProximityPrompt") then
		return -- the world already has a gate prompt (handled through PromptTriggered)
	end
	local p = Instance.new("ProximityPrompt")
	p.Name = "BuyFloorPrompt"
	p.ActionText = G.Prompt
	p.ObjectText = signLine(k)
	p.HoldDuration = 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.Style = Enum.ProximityPromptStyle.Default
	p:SetAttribute("BuyFloor", k)
	p.Parent = host
	prompts[p] = k
	p.Enabled = k > FloorBuy.owned()
end

local function gateAnchors(): boolean
	local decks = Ctx.Layout.Decks
	if type(decks) ~= "table" then
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "MBDFloorGates"
	local any = false
	for k = 2, Ctx.floors() do
		local d = decks[k]
		local entry = type(d) == "table" and d.Entry
		if type(entry) ~= "table" then
			continue
		end
		for _, side in { "W", "E" } do
			local pos = entry[side]
			if typeof(pos) ~= "Vector3" then
				continue
			end
			local a = Instance.new("Part")
			a.Name = "Lock_" .. k .. "_" .. side
			a.Size = Vector3.new(1, 1, 1)
			a.Transparency = 1
			a.Anchored = true
			a.CanCollide = false
			a.CanQuery = false
			a.CanTouch = false
			a.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
			a.Parent = folder
			addPrompt(a)
			any = true
		end
	end
	folder.Parent = workspace
	return any
end

local function watchLocks()
	if gateAnchors() then
		refreshPrompts()
		return
	end
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local machine = world and world:WaitForChild("Machine", 30)
		local decks = machine and machine:WaitForChild("Decks", 30)
		if not decks then
			return
		end
		for _, ch in decks:GetChildren() do
			addPrompt(ch)
		end
		decks.ChildAdded:Connect(function(ch: Instance)
			task.defer(addPrompt, ch)
		end)
		refreshPrompts()
	end)
end

function FloorBuy.Start()
	buildCard()
	watchLocks()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local k = prompt:GetAttribute("BuyFloor") or prompt:GetAttribute("Floor")
		if prompt:GetAttribute("BuyFloor") == nil and prompt:GetAttribute("KitAction") ~= "BuyFloor" then
			return
		end
		if type(k) == "number" then
			FloorBuy.buy(k)
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("OwnedFloor"):Connect(refreshPrompts)
	LocalPlayer:GetAttributeChangedSignal("TopFloor"):Connect(refreshPrompts)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		if card and card.Visible then
			paintCard()
		end
	end)
	Ctx.on("State", refreshPrompts)
end

return FloorBuy
