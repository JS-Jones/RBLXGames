--!strict
-- Group-owned Model asset ids of our own meshes (InsertService:LoadAsset, one GLB per pack; owner: world-builder).
-- 0 = no mesh: the part-built fallback is used. Sources: games/007-spud-gets-up/assets/<pack>/build.py.
return {
	Spud = 72936249562437, -- v2 (round mittens), 31 nodes: Body, Sprout, Arm/Hand L/R, Eye/Pupil/Glint/Lid/Lash/Happy/Brow L/R, Cheeks, Sweat, Tear, Mouth_* x8
	Chair = 100640475692825, -- 9 nodes: Seat, Back, Arms, Lift, Base, Casters, Roots, GoldRim, Flower
	Fork = 81570448387939, -- 4 nodes: Handle, Shaft, Rod (unit length), Head
	Cakes = 75669035242309, -- 8 nodes: Sponge, Choc, Roll, Cupcake, Mouldy, Tonight, Flame, Glow
}
