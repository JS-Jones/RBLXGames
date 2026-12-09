--!strict
--[[
	Lib.Kit.World.Lobby: a complete, themed lobby plaza (spawn, shop stand, collection stand, round entry pad,
	leaderboard wall, 3-step winners podium, title sign, low walls with invisible barriers, seeded decor).
	Generalised from game 001's Rim terrace lobby. Everything is anchored. About 230 parts at the default size.

	Lobby.Build(parent: Instance?, settings?, theme?, content?): Model
		Builds Model "KitLobby" under `parent` (default workspace). Idempotent: if parent already has a "KitLobby",
		returns it unchanged.

		settings (all optional):
			origin: CFrame = CFrame.new()   the centre of the floor's TOP surface. Local -Z is the "front": the entry
			                                pad is there and the spawn (at the back) faces it.
			size: Vector2 = (120, 90)       floor width (X) x depth (Z), clamped to at least (90, 70)
			tileSize: number = 15           checker floor tile size
			wallHeight: number = 4          the visible low wall; invisible barriers go up to barrierHeight
			barrierHeight: number = 24
			seed: number = 7                the decor scatter seed
			spawnEnabled: boolean = true
			include: { Spawn, Shop, Collection, EntryPad, BoardWall, Podium, Title, Walls, Decor: boolean? }
			         (all true by default; set a key to false to leave that piece out)
			podiumHeights: { number } = { 6, 4.5, 3 }   step top heights above the floor for 1st, 2nd, 3rd

		theme: a kit Theme (see Util header); missing tokens use Util.DefaultTheme.
		content (all optional strings): Title, Subtitle, Shop, ShopSub, ShopPrompt, Collection, CollectionSub,
			CollectionPrompt, Play, PlaySub, Board, Podium

	Named anchors (direct children of KitLobby; other agents depend on these exact names):
		Spawn            SpawnLocation (Neutral, Duration 0), faces the entry pad
		ShopStand        Model; its "Counter" part holds ProximityPrompt "KitPrompt". KitAction = "Shop" is set on
		                 the Model AND the prompt.
		CollectionStand  same, KitAction = "Collection"
		EntryPad         Part (Neon, CanTouch, CanCollide) with attribute KitAction = "Play"
		BoardWall        Model with Part "BoardFace": its FRONT face (blank) faces the plaza, for a leaderboard
		                 SurfaceGui (about 24 x 13 studs; attribute KitBoardFace = true)
		PodiumAnchor     invisible, anchored, no-collide Part at the podium's centre on the floor; LookVector faces
		                 the audience. Attributes Step1Top / Step2Top / Step3Top (heights above the floor).
		Podium1/2/3      the podium steps (solid Parts; 1st in the middle, 2nd on its left, 3rd on its right as seen
		                 by the audience)
	Other children: Floor, Walls, Barriers, Signs (NeonSign models: "TitleSign", "PlaySign", "ShopSign",
	"CollectionSign", "BoardTitle", "PodiumSign"), Decor.

	Lobby.PodiumSpots(lobby: Instance): { CFrame }
		{ 1st, 2nd, 3rd } character CFrames standing on the steps (step top + 3 studs, facing the audience):
		ready for Character:PivotTo. Empty table if the podium is missing.
	Lobby.Defaults: { settings, content }   the default tables (read only)
]]

local Util = require(script.Parent.Util)
local NeonSign = require(script.Parent.NeonSign)

local Lobby = {}

local DEFAULT_SETTINGS = {
	origin = CFrame.new(),
	size = Vector2.new(120, 90),
	tileSize = 15,
	wallHeight = 4,
	barrierHeight = 24,
	seed = 7,
	spawnEnabled = true,
	podiumHeights = { 6, 4.5, 3 },
}

local DEFAULT_INCLUDE = {
	Spawn = true,
	Shop = true,
	Collection = true,
	EntryPad = true,
	BoardWall = true,
	Podium = true,
	Title = true,
	Walls = true,
	Decor = true,
}

local DEFAULT_CONTENT = {
	Title = "WELCOME!",
	Subtitle = "Step on the pad to play",
	Shop = "SHOP",
	ShopSub = "Skins, trails and more",
	ShopPrompt = "Open Shop",
	Collection = "COLLECTION",
	CollectionSub = "Find them all",
	CollectionPrompt = "Open Collection",
	Play = "PLAY",
	PlaySub = "Stand here to join the round",
	Board = "TOP PLAYERS",
	Podium = "WINNERS",
}

Lobby.Defaults = { settings = DEFAULT_SETTINGS, content = DEFAULT_CONTENT, include = DEFAULT_INCLUDE }

local function folder(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A service stand: a counter with a glowing trim, two posts, a back panel, a slanted roof and a lit sign.
local function stand(
	lobby: Model,
	signs: Model,
	name: string,
	kitAction: string,
	at: CFrame,
	accent: Color3,
	title: string,
	sub: string,
	promptText: string,
	signName: string,
	th: Util.Theme
): Model
	local C, M = th.Colors, th.Materials
	local m = Instance.new("Model")
	m.Name = name
	local function blk(pn: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, solid: boolean): Part
		local props = { Name = pn, Size = size, CFrame = at * cf, Color = color, Material = mat }
		return if solid then Util.part(m, props) else Util.deco(m, props)
	end
	-- the stand faces local -Z (its customers stand in front of it)
	local counter = blk("Counter", Vector3.new(14, 4, 4), CFrame.new(0, 2, 0), accent, M.Wall, true)
	blk("CounterTop", Vector3.new(15, 0.6, 5), CFrame.new(0, 4.3, -0.2), C.Trim, M.Trim, true)
	blk("Kick", Vector3.new(14.2, 0.8, 4.2), CFrame.new(0, 0.4, 0), C.WallDark, M.Wall, true)
	Util.neon(m, {
		Name = "Trim",
		Size = Vector3.new(14.2, 0.4, 0.3),
		CFrame = at * CFrame.new(0, 3.3, -2.05),
		Color = C.Trim,
	})
	for _, sx in { -1, 1 } do
		blk("Post", Vector3.new(1.2, 12, 1.2), CFrame.new(sx * 7, 6, 3), C.Trim, M.Trim, true)
		blk("Post", Vector3.new(1, 7.6, 1), CFrame.new(sx * 7, 8, -2.4), C.Trim, M.Trim, false)
	end
	blk("Back", Vector3.new(14, 8, 0.6), CFrame.new(0, 8, 3.1), C.WallDark, M.Wall, true)
	blk("Roof", Vector3.new(17, 1, 9), CFrame.new(0, 12.4, 0.3) * CFrame.Angles(math.rad(-8), 0, 0), accent, M.Wall, false)
	Util.neon(m, {
		Name = "RoofTrim",
		Size = Vector3.new(17.2, 0.5, 0.3),
		CFrame = at * CFrame.new(0, 12.4, -4.2),
		Color = accent,
	})
	-- stripes on the back panel
	for i = -1, 1 do
		blk("Stripe", Vector3.new(1.6, 7.6, 0.2), CFrame.new(i * 4.5, 8, 2.75), accent, M.Wall, false)
	end
	local subPart = blk("SubBoard", Vector3.new(12, 1.8, 0.3), CFrame.new(0, 6.8, 2.6), C.Panel, M.Panel, false)
	Util.text(subPart, "StandSubText", sub, C.Text, Enum.NormalId.Front, th)

	-- the sign's LookVector points at the reader, which is the stand's own -Z side
	NeonSign.new(signs, at * CFrame.new(0, 15.4, -1.2), title, {
		name = signName,
		width = 14,
		height = 3.6,
		color = accent,
		lit = true,
	}, th)

	Util.prompt(counter, promptText, title, kitAction, 10)
	m:SetAttribute("KitAction", kitAction)
	m.PrimaryPart = counter
	m.Parent = lobby
	return m
end

function Lobby.Build(parent: Instance?, settings: { [string]: any }?, theme: any?, content: { [string]: any }?): Model
	local root: Instance = parent or workspace
	local existing = root:FindFirstChild("KitLobby")
	if existing and existing:IsA("Model") then
		return existing
	end

	local s = Util.merge(DEFAULT_SETTINGS, settings)
	local inc = Util.merge(DEFAULT_INCLUDE, s.include)
	local txt = Util.merge(DEFAULT_CONTENT, content)
	local th = Util.theme(theme)
	local C, M = th.Colors, th.Materials

	local origin: CFrame = s.origin
	local size: Vector2 = s.size
	local W, D = math.max(size.X, 90), math.max(size.Y, 70)
	local hx, hz = W / 2, D / 2
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	-- local CFrame at (x, y, z) whose Front (-Z) faces local point (tx, tz)
	local function facing(x: number, y: number, z: number, tx: number, tz: number): CFrame
		local from = Vector3.new(x, y, z)
		local to = Vector3.new(tx, y, tz)
		if (to - from).Magnitude < 1e-3 then
			return at(x, y, z)
		end
		return origin * CFrame.lookAt(from, to)
	end

	local lobby = Instance.new("Model")
	lobby.Name = "KitLobby"
	lobby:SetAttribute("KitLobby", true)
	local signs = folder(lobby, "Signs")

	-- Floor: a thick base slab, a checker of big tiles, a trim border and a centre medallion
	do
		local floor = folder(lobby, "Floor")
		Util.part(floor, {
			Name = "Base",
			Size = Vector3.new(W + 4, 4, D + 4),
			CFrame = at(0, -2.2, 0),
			Color = C.WallDark,
			Material = M.Wall,
		})
		local tile: number = s.tileSize
		local nx, nz = math.max(1, math.ceil(W / tile)), math.max(1, math.ceil(D / tile))
		local tw, td = W / nx, D / nz
		for ix = 0, nx - 1 do
			for iz = 0, nz - 1 do
				Util.part(floor, {
					Name = "Tile",
					Size = Vector3.new(tw, 1, td),
					CFrame = at(-hx + tw * (ix + 0.5), -0.5, -hz + td * (iz + 0.5)),
					Color = if (ix + iz) % 2 == 0 then C.Floor else C.FloorAlt,
					Material = M.Floor,
				})
			end
		end
		for _, e in { { 0, -hz, W + 4, 2 }, { 0, hz, W + 4, 2 }, { -hx, 0, 2, D }, { hx, 0, 2, D } } do
			Util.part(floor, {
				Name = "Border",
				Size = Vector3.new(e[3], 1.2, e[4]),
				CFrame = at(e[1], -0.4, e[2]),
				Color = C.Trim,
				Material = M.Trim,
			})
		end
		-- centre medallion: a disc, an accent ring and a glowing core, flush-ish with the floor
		Util.cylinder(floor, {
			Name = "Medallion",
			Height = 0.2,
			Diameter = 22,
			CFrame = at(0, 0.05, 0),
			Color = C.Trim,
			Material = M.Trim,
		}, true)
		Util.cylinder(floor, {
			Name = "MedallionRing",
			Height = 0.24,
			Diameter = 18,
			CFrame = at(0, 0.07, 0),
			Color = C.Accent,
			Material = M.Trim,
		}, true)
		Util.cylinder(floor, {
			Name = "MedallionCore",
			Height = 0.28,
			Diameter = 8,
			CFrame = at(0, 0.09, 0),
			Color = C.Glow,
			Material = M.Glow,
		}, true)
		-- a glowing path from the spawn to the entry pad
		Util.neon(floor, {
			Name = "PathGlow",
			Size = Vector3.new(1, 0.1, D - 40),
			CFrame = at(0, 0.02, 0),
			Color = C.Play,
			Transparency = 0.35,
		})
	end

	-- Walls (low, visible) and invisible barriers (tall)
	if inc.Walls then
		local walls = folder(lobby, "Walls")
		local barriers = folder(lobby, "Barriers")
		local wh: number = s.wallHeight
		local bh: number = s.barrierHeight
		for _, e in { { 0, -hz - 1.5, W + 6, 1.4 }, { 0, hz + 1.5, W + 6, 1.4 }, { -hx - 1.5, 0, 1.4, D + 2 }, { hx + 1.5, 0, 1.4, D + 2 } } do
			Util.part(walls, {
				Name = "Wall",
				Size = Vector3.new(e[3], wh, e[4]),
				CFrame = at(e[1], wh / 2, e[2]),
				Color = C.Wall,
				Material = M.Wall,
			})
			Util.deco(walls, {
				Name = "WallCap",
				Size = Vector3.new(e[3] + 0.4, 0.5, e[4] + 0.4),
				CFrame = at(e[1], wh + 0.25, e[2]),
				Color = C.Trim,
				Material = M.Trim,
			})
			local b = Util.part(barriers, {
				Name = "Barrier",
				Size = Vector3.new(e[3], bh, e[4]),
				CFrame = at(e[1], bh / 2, e[2]),
				Color = C.Wall,
				Material = M.Wall,
				Transparency = 1,
			})
			b.CastShadow = false
		end
		-- corner pillars with glowing caps
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local px, pz = sx * (hx + 1.5), sz * (hz + 1.5)
				Util.part(walls, {
					Name = "Pillar",
					Size = Vector3.new(4, wh + 6, 4),
					CFrame = at(px, (wh + 6) / 2, pz),
					Color = C.WallDark,
					Material = M.Wall,
				})
				Util.deco(walls, {
					Name = "PillarCap",
					Size = Vector3.new(5, 1, 5),
					CFrame = at(px, wh + 6.5, pz),
					Color = C.Trim,
					Material = M.Trim,
				})
				local orb = Util.ball(walls, {
					Name = "PillarOrb",
					Size = Vector3.new(3, 3, 3),
					CFrame = at(px, wh + 8.5, pz),
					Color = C.Accent,
					Material = M.Glow,
				})
				orb.CastShadow = false
				Util.light(orb, C.Accent, 20, 1.2)
			end
		end
	end

	-- Spawn at the back, facing the entry pad (local -Z)
	if inc.Spawn then
		local z = hz - 16
		local sp = Instance.new("SpawnLocation")
		sp.Name = "Spawn"
		sp.Size = Vector3.new(12, 1, 12)
		sp.CFrame = at(0, 0.3, z)
		sp.Color = C.Spawn
		sp.Material = M.Trim
		sp.TopSurface = Enum.SurfaceType.Smooth
		sp.BottomSurface = Enum.SurfaceType.Smooth
		sp.Anchored = true
		sp.CanCollide = true
		sp.Neutral = true
		sp.Duration = 0
		sp.Enabled = s.spawnEnabled ~= false
		local decal = sp:FindFirstChildWhichIsA("Decal")
		if decal then
			decal:Destroy()
		end
		sp.Parent = lobby
		local deco = folder(lobby, "SpawnDecor")
		Util.cylinder(deco, {
			Name = "SpawnRing",
			Height = 0.6,
			Diameter = 19,
			CFrame = at(0, 0, z),
			Color = C.Accent,
			Material = M.Trim,
		}, true)
		Util.cylinder(deco, {
			Name = "SpawnGlow",
			Height = 0.7,
			Diameter = 17.4,
			CFrame = at(0, 0, z),
			Color = C.Spawn,
			Material = M.Glow,
			Transparency = 0.4,
		}, false)
	end

	-- Entry pad at the front with an arch over it and the PLAY sign
	if inc.EntryPad then
		local z = -hz + 16
		local deco = folder(lobby, "EntryDecor")
		Util.part(deco, {
			Name = "PadBase",
			Size = Vector3.new(18, 1, 18),
			CFrame = at(0, 0.5, z),
			Color = C.WallDark,
			Material = M.Wall,
		})
		local pad = Util.part(lobby, {
			Name = "EntryPad",
			Size = Vector3.new(14, 0.4, 14),
			CFrame = at(0, 1.2, z),
			Color = C.Play,
			Material = M.Glow,
			Transparency = 0.1,
		})
		pad.CastShadow = false
		pad.CanTouch = true
		pad.CanQuery = true
		pad:SetAttribute("KitAction", "Play")
		Util.text(pad, "PadText", txt.Play, C.TextStroke, Enum.NormalId.Top, th)
		Util.light(pad, C.Play, 20, 1.4)
		-- the arch
		for _, sx in { -1, 1 } do
			Util.part(deco, {
				Name = "ArchLeg",
				Size = Vector3.new(2.4, 16, 2.4),
				CFrame = at(sx * 10.5, 8, z + 4),
				Color = C.Wall,
				Material = M.Wall,
			})
			Util.neon(deco, {
				Name = "ArchGlow",
				Size = Vector3.new(0.5, 15, 0.5),
				CFrame = at(sx * 9.2, 8, z + 4),
				Color = C.Play,
			})
		end
		Util.deco(deco, {
			Name = "ArchTop",
			Size = Vector3.new(24, 2, 3),
			CFrame = at(0, 17, z + 4),
			Color = C.Trim,
			Material = M.Trim,
		})
		-- PLAY sign hangs from the arch and faces the plaza (local +Z), arrow pointing down at the pad
		NeonSign.new(signs, at(0, 12.6, z + 4) * CFrame.Angles(0, math.pi, 0), txt.Play, {
			name = "PlaySign",
			width = 12,
			height = 4,
			color = C.Play,
			arrow = "Down",
			lit = true,
		}, th)
		local subBoard = Util.deco(deco, {
			Name = "PlaySubBoard",
			Size = Vector3.new(16, 1.2, 0.3),
			CFrame = at(0, 1.2, z + 9.2) * CFrame.Angles(0, math.pi, 0),
			Color = C.Panel,
			Material = M.Panel,
		})
		Util.text(subBoard, "PlaySubText", txt.PlaySub, C.Text, Enum.NormalId.Front, th)
	end

	-- Title sign above the front, facing the spawn
	if inc.Title then
		local z = -hz - 1.5
		local postH = 20
		local title = NeonSign.new(signs, at(0, postH + 5, z) * CFrame.Angles(0, math.pi, 0), txt.Title, {
			name = "TitleSign",
			width = math.min(W * 0.5, 54),
			height = 9,
			depth = 1,
			color = C.Accent,
			postHeight = postH,
			lit = true,
		}, th)
		if txt.Subtitle and txt.Subtitle ~= "" then
			local sub = Util.deco(title.model, {
				Name = "SubBoard",
				Size = Vector3.new(math.min(W * 0.4, 40), 2.4, 0.4),
				CFrame = at(0, postH - 0.6, z + 0.3) * CFrame.Angles(0, math.pi, 0),
				Color = C.Panel,
				Material = M.Panel,
			})
			Util.text(sub, "SubtitleText", txt.Subtitle, C.Text, Enum.NormalId.Front, th)
		end
	end

	-- Shop (left) and Collection (right) stands, facing the plaza centre
	local standZ = -hz * 0.2
	if inc.Shop then
		stand(
			lobby,
			signs,
			"ShopStand",
			"Shop",
			facing(-hx + 9, 0, standZ, 0, standZ),
			C.Shop,
			txt.Shop,
			txt.ShopSub,
			txt.ShopPrompt,
			"ShopSign",
			th
		)
	end
	if inc.Collection then
		stand(
			lobby,
			signs,
			"CollectionStand",
			"Collection",
			facing(hx - 9, 0, standZ, 0, standZ),
			C.Collection,
			txt.Collection,
			txt.CollectionSub,
			txt.CollectionPrompt,
			"CollectionSign",
			th
		)
	end

	-- Leaderboard wall on the left, back half, facing the plaza
	if inc.BoardWall then
		local bz = hz * 0.45
		local cf = facing(-hx + 3, 0, bz, 0, bz)
		local m = Instance.new("Model")
		m.Name = "BoardWall"
		Util.part(m, {
			Name = "Backing",
			Size = Vector3.new(28, 20, 2),
			CFrame = cf * CFrame.new(0, 10, 1),
			Color = C.Wall,
			Material = M.Wall,
		})
		local face = Util.part(m, {
			Name = "BoardFace",
			Size = Vector3.new(24, 13, 0.4),
			CFrame = cf * CFrame.new(0, 8.5, -0.2),
			Color = C.Panel,
			Material = M.Panel,
		})
		face:SetAttribute("KitBoardFace", true)
		for _, b in {
			{ Vector3.new(24.6, 0.4, 0.4), Vector3.new(0, 15.2, -0.4) },
			{ Vector3.new(24.6, 0.4, 0.4), Vector3.new(0, 1.8, -0.4) },
			{ Vector3.new(0.4, 13.4, 0.4), Vector3.new(-12.2, 8.5, -0.4) },
			{ Vector3.new(0.4, 13.4, 0.4), Vector3.new(12.2, 8.5, -0.4) },
		} do
			Util.neon(m, { Name = "Glow", Size = b[1], CFrame = cf * CFrame.new(b[2]), Color = C.Gold })
		end
		Util.deco(m, {
			Name = "Cap",
			Size = Vector3.new(30, 1.2, 3),
			CFrame = cf * CFrame.new(0, 20.4, 1),
			Color = C.Trim,
			Material = M.Trim,
		})
		NeonSign.new(m, cf * CFrame.new(0, 17.7, -0.6), txt.Board, {
			name = "BoardTitle",
			width = 18,
			height = 3,
			color = C.Gold,
			frame = false,
			lit = true,
		}, th)
		m.PrimaryPart = face
		m.Parent = lobby
	end

	-- Winners podium on the right, back half, facing the plaza
	if inc.Podium then
		local pz = hz * 0.45
		local cf = facing(hx - 12, 0, pz, 0, pz)
		local heights: { number } = s.podiumHeights
		local anchor = Util.deco(lobby, {
			Name = "PodiumAnchor",
			Size = Vector3.new(1, 1, 1),
			CFrame = cf,
			Color = C.Gold,
			Transparency = 1,
		})
		anchor.CastShadow = false
		local m = folder(lobby, "PodiumDecor")
		-- 1st in the middle; the audience (looking at the podium's Front) sees 2nd on their left, 3rd on their right.
		-- The audience's left is the podium's local +X.
		local slots: { { x: number, top: number, col: Color3 } } = {
			{ x = 0, top = heights[1] or 6, col = C.Gold },
			{ x = 7, top = heights[2] or 4.5, col = C.Silver },
			{ x = -7, top = heights[3] or 3, col = C.Bronze },
		}
		for i, sl in slots do
			local x, top, col = sl.x, sl.top, sl.col
			anchor:SetAttribute("Step" .. i .. "Top", top)
			local step = Util.part(lobby, {
				Name = "Podium" .. i,
				Size = Vector3.new(7, top, 7),
				CFrame = cf * CFrame.new(x, top / 2, 0),
				Color = C.Trim,
				Material = M.Trim,
			})
			Util.deco(m, {
				Name = "StepTop",
				Size = Vector3.new(7.2, 0.3, 7.2),
				CFrame = cf * CFrame.new(x, top - 0.1, 0),
				Color = col,
				Material = M.Trim,
			})
			local plate = Util.deco(m, {
				Name = "StepNumber",
				Size = Vector3.new(3.2, math.min(3.2, top - 0.8), 0.2),
				CFrame = cf * CFrame.new(x, top / 2, -3.6),
				Color = col,
				Material = M.Trim,
			})
			Util.text(plate, "StepNumberText", tostring(i), C.Text, Enum.NormalId.Front, th)
			step:SetAttribute("Place", i)
		end
		Util.part(m, {
			Name = "PodiumBase",
			Size = Vector3.new(23, 0.6, 10),
			CFrame = cf * CFrame.new(0, 0.3, 0),
			Color = C.WallDark,
			Material = M.Wall,
		})
		Util.deco(m, {
			Name = "Backdrop",
			Size = Vector3.new(24, 16, 1),
			CFrame = cf * CFrame.new(0, 8, 6),
			Color = C.Wall,
			Material = M.Wall,
		})
		for i = -2, 2 do
			Util.deco(m, {
				Name = "BackdropStripe",
				Size = Vector3.new(1.4, 15.6, 0.2),
				CFrame = cf * CFrame.new(i * 5, 8, 5.45),
				Color = if i % 2 == 0 then C.Gold else C.Accent,
				Material = M.Trim,
			})
		end
		NeonSign.new(signs, cf * CFrame.new(0, 13.6, 5.2), txt.Podium, {
			name = "PodiumSign",
			width = 14,
			height = 3.4,
			color = C.Gold,
			lit = true,
		}, th)
	end

	-- Decor: planters along the side walls and lamp posts, placed with a seeded Random away from the play pieces
	if inc.Decor then
		local decor = folder(lobby, "Decor")
		local rng = Random.new(s.seed)
		local function planter(x: number, z: number)
			local d = rng:NextNumber(3.4, 4.6)
			local h = rng:NextNumber(1.6, 2.4)
			Util.cylinder(decor, {
				Name = "Pot",
				Height = h,
				Diameter = d,
				CFrame = at(x, h / 2, z),
				Color = C.Pot,
				Material = M.Pot,
			}, true)
			local b = rng:NextNumber(3.4, 4.8)
			Util.ball(decor, {
				Name = "Bush",
				Size = Vector3.new(b, b, b),
				CFrame = at(x, h + b * 0.35, z),
				Color = C.Plant,
				Material = M.Plant,
			})
		end
		-- along the front and back walls, leaving the centre lane (entry and spawn) clear
		local count = math.max(2, math.floor((W - 40) / 18))
		for i = 1, count do
			local t = (i - 0.5) / count
			local x = -hx + 6 + t * (hx - 20)
			planter(x, -hz + 3.5)
			planter(-x, -hz + 3.5)
			planter(x, hz - 3.5)
			planter(-x, hz - 3.5)
		end
		-- lamp posts flanking the glowing path
		for _, sz in { -0.18, 0.18 } do
			for _, sx in { -1, 1 } do
				local x, z = sx * 7, sz * D
				Util.cylinder(decor, {
					Name = "LampPost",
					Height = 9,
					Diameter = 0.8,
					CFrame = at(x, 4.5, z),
					Color = C.WallDark,
					Material = M.Metal,
				}, true)
				local bulb = Util.ball(decor, {
					Name = "LampBulb",
					Size = Vector3.new(1.8, 1.8, 1.8),
					CFrame = at(x, 9.6, z),
					Color = C.Spawn,
					Material = M.Glow,
				})
				bulb.CastShadow = false
				Util.light(bulb, C.Spawn, 16, 1)
			end
		end
	end

	local floorModel = lobby:FindFirstChild("Floor")
	local primary = lobby:FindFirstChild("Spawn") or (floorModel and floorModel:FindFirstChild("Base"))
	if primary and primary:IsA("BasePart") then
		lobby.PrimaryPart = primary
	end
	lobby.Parent = root
	return lobby
end

function Lobby.PodiumSpots(lobby: Instance): { CFrame }
	local spots: { CFrame } = {}
	for i = 1, 3 do
		local step = lobby:FindFirstChild("Podium" .. i, true)
		if not (step and step:IsA("BasePart")) then
			return {}
		end
		spots[i] = step.CFrame * CFrame.new(0, step.Size.Y / 2 + 3, 0)
	end
	return spots
end

return Lobby
