--!strict
-- Group-owned Model asset ids (InsertService:LoadAsset) for Mortimer and his props, from assets/walrus/export.py.
-- 0 = the plain fallback stays. Frames and node lists: MeshNodes.luau.
return {
	Mortimer = 120374971650082, -- 22 nodes (body, head, face parts, hat, jumper, flippers, thighs, shins), 19,158 tris
	Chair = 98609862765720, -- ChairLegs, ChairSeat, Cushion, ChairArms, ChairBack; 11.6k tris (detail in the normal maps)
	Table = 91518460878727, -- TableTop, TableFrame at Config.TableW 4.6 x TableD 3.0; 13k tris (PropSkin scales X to TableW if Config moves)
	Fork = 122127793721969, -- Grip, Shaft, Neck, Tines; 6.8k tris (the shaft stretches to Config.ForkLen at runtime)
	Prudence = 100154631351666, -- 20 nodes (Mortimer's rig: body, head, muzzle, quills, glasses, face, cardigan, arms, legs), 18,859 tris
}
