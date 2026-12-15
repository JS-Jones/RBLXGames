--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Generators: games/004-bird-brain-heist/assets/<model>/build.py (pivots in each out/pivots.json).
return {
	Pigeon = 90364365051360, -- v2 plain cartoon pigeon (no helmet), "Classic" texture: nodes Body, Head, WingL, WingR, Tail; 6,150 tris
	PigeonPlain = 111618487405459, -- same mesh, "Plain" recolour texture (build.py --plain): Dove .. Peacock
	Helmet = 136543396933844, -- the Mind Helmet hat (build.py --helmet): node Helmet, pigeon model space
	Turret = 104936623661598, -- v3 toy-army sentry (orange paint-shell round, no snow): nodes Base, Ring, Head, Radar, Mount, Barrel; 10,380 tris (assets/turret)
	-- turret skins (assets/turret/build.py --skin <Key>): same mesh + nodes, new textures; Sentry = Turret
	Turrets = {
		DesertCamo = 72000966498026,
		JungleCamo = 106666381290468,
		ToySoldier = 92471823622797,
		RoboSentry = 110739733631121,
		DiscoDome = 119915863116800,
		GoldSentry = 122464557750282,
		ChromeSentry = 114418882186403,
	},
	VaultDoor = 0,
	Loaf = 0,
}
