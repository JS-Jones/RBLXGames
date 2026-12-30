--!strict
-- Group-owned Model asset ids of our own meshes (InsertService:LoadAsset, one GLB per pack; owner: world-builder).
-- 0 = no mesh: the part-built fallback is used. Sources: games/008-fork-duel/assets/<pack>/build.py.
return {
	Fork = 105709975202420, -- v1 (hard-surface, 11 nodes: Head, Gem, Collar, Joint1-2, Seg1-3, Grip, Trim, Pommel)
	Cake = 75543326088199, -- v1, 9 nodes: Body, Glaze, Cream, Fruit, Glow, SplatBody, SplatCrumbs, SplatCream, SplatFruit
	Cafe = 76312052819705, -- v1, 12 nodes: Cloth, TableRim, TableBase, Plate, ChairFrame, ChairCushion, Shade, Bulb, Stand, Dome, Mug, Jar
}
