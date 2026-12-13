--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Generators: games/004-bird-brain-heist/assets/<model>/build.py (pivots in each out/pivots.json).
return {
	Pigeon = 71938486003265, -- nodes Body, Head, WingL, WingR, Tail; 6,500 tris
	Snowcone = 104240035936580, -- nodes Ring, Dome, Nose, Beret, Mount, Barrels; 15,754 tris
	VaultDoor = 0,
	Loaf = 0,
}
