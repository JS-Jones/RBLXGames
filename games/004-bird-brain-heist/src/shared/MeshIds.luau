--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Generators: games/004-bird-brain-heist/assets/<model>/build.py (pivots in each out/pivots.json).
return {
	Pigeon = 90364365051360, -- v2 plain cartoon pigeon (no helmet): nodes Body, Head, WingL, WingR, Tail; 6,150 tris
	Turret = 104936623661598, -- v3 toy-army sentry (orange paint-shell round, no snow): nodes Base, Ring, Head, Radar, Mount, Barrel; 10,380 tris (assets/turret)
	VaultDoor = 0,
	Loaf = 0,
}
