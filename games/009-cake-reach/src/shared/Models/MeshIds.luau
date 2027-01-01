--!strict
-- Group-owned Model asset ids (InsertService:LoadAsset) for Mortimer and his props, from assets/walrus/export.py.
-- 0 = the plain fallback stays. Frames and node lists: MeshNodes.luau.
return {
	Mortimer = 120374971650082, -- 22 nodes (body, head, face parts, hat, jumper, flippers, thighs, shins), 19,158 tris
	Chair = 104546850290473, -- ChairLegs, ChairSeat, Cushion, ChairArms, ChairBack; 11.6k tris (flat warm-brown cartoon maps, brick cushion)
	Table = 126388549723000, -- TableTop, TableFrame at Config.TableW 4.6 x TableD 3.0; 13k tris (PropSkin scales X to TableW if Config moves)
	Fork = 122127793721969, -- Grip, Shaft, Neck, Tines; 6.8k tris (the shaft stretches to Config.ForkLen at runtime)
	Prudence = 73464335038661, -- 19 nodes (Mortimer's rig: body, head, muzzle, quills, glasses, face, cardigan, arms, paws, lap skirt, shins), 18,999 tris
	Pip = 96187236167450, -- 19 nodes (Mortimer's rig: body, head, beak, tufts, scarf, face, romper, sleeves, mittens, lap, shins), 18,218 tris
	Yuzu = 123684004266275, -- 19 nodes (Mortimer's rig: body, head, boxy muzzle, citrus hat + leaf, face, gown, sleeves, hands, lap, shins), 16,818 tris
	Bartleby = 116726120614475, -- 19 nodes (Mortimer's rig: body, head, jaw, bottle-cap crown, cravat, face, waistcoat, sleeves, hands, lap, shins), 17,719 tris
	Dolores = 85991350998335, -- 20 nodes (Mortimer's rig: body, head, muzzle, turban + plume, boa, face, gown, arms, gloves, lap, shins), 18,919 tris
}
