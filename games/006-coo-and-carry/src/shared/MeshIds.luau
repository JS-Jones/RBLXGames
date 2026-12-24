--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Pigeon / PigeonPlain: game 004's owner-approved mesh (games/004-bird-brain-heist/assets/pigeon/build.py), reused as is.
-- Hawk: new in W4 (assets/hawk/build.py, same 5 nodes as the pigeon); 0 until uploaded.
return {
	Pigeon = 90364365051360, -- plain cartoon pigeon, "Classic" texture: nodes Body, Head, WingL, WingR, Tail; 6,150 tris
	PigeonPlain = 111618487405459, -- same mesh, "Plain" recolour texture: Dove, Sparrow, Crow (NPC Postbirds)
	Hawk = 0,
}
