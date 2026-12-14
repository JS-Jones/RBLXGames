--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Generators: games/004-bird-brain-heist/assets/<model>/build.py (pivots in each out/pivots.json).
return {
	Pigeon = 90364365051360, -- v2 plain cartoon pigeon (no helmet): nodes Body, Head, WingL, WingR, Tail; 6,150 tris
	Snowcone = 135562692127647, -- v2 snowball turret, Snowman skin: nodes Ring, Dome, Nose, Beret, Mount, Barrels (twin cannons); 18,494 tris
	VaultDoor = 0,
	Loaf = 0,
}
