--!strict
-- Group-owned Model asset ids (InsertService:LoadAsset) for Mortimer and his props, from assets/walrus/export.py.
-- 0 = the plain fallback stays. Frames and node lists: MeshNodes.luau.
return {
	Mortimer = 120374971650082, -- 22 nodes (body, head, face parts, hat, jumper, flippers, thighs, shins), 19,158 tris
	Chair = 98609862765720, -- ChairLegs, ChairSeat, Cushion, ChairArms, ChairBack; 11.6k tris (detail in the normal maps)
	Table = 136659882995948, -- TableTop, TableFrame; 13k tris
	Fork = 122127793721969, -- Grip, Shaft, Neck, Tines; 6.8k tris (the shaft stretches to Config.ForkLen at runtime)
}
