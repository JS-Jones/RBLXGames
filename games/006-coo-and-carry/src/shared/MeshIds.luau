--!strict
-- Group-owned Model asset ids of the hero meshes (InsertService:LoadAsset). 0 = use the part-built fallback.
-- Pigeon / PigeonPlain: game 004's owner-approved mesh (games/004-bird-brain-heist/assets/pigeon/build.py), reused as is.
-- Hawk: assets/hawk/build.py (same 5 nodes as the pigeon), 9,698 tris.
-- Pack*: one GLB per set (Models/Scenery.load): Gear (assets/gear), Folk (assets/folk), Nature + Sky (assets/nature).
return {
	Pigeon = 90364365051360, -- plain cartoon pigeon, "Classic" texture: nodes Body, Head, WingL, WingR, Tail; 6,150 tris
	PigeonPlain = 111618487405459, -- same mesh, "Plain" recolour texture: Dove, Sparrow, Crow (NPC Postbirds)
	Hawk = 108249303104249, -- comic-villain hawk: Body, Head, WingL, WingR, Tail; 9,698 tris
	PackGear = 85267790499692, -- Cap, Satchel, Tube, TubeCap, Crate<Good> x5; 4.7k tris
	PackFolk = 112839330510687, -- 12 recipients (Body/Head/ArmL/ArmR/Legs) + Pupils + LidHalf/LidClosed; 61k tris, 53 nodes
	PackNature = 97204173086135, -- 19k tris: trees, bushes, crops, hay, rocks, reeds, washing poles + laundry
	PackSky = 129083895718266, -- Crag, CragNest, Cloud1..3; 15k tris
	-- World kits (Models/Kit; one GLB each, assets/crumbsby/build.py --export): 0 = the part build stays
	World = {
		crumbsby = 120168478823170, -- 5 houses, market set, clutter, plaza, lane
		clocktower = 112614911960892, -- Base, Shaft, Belfry, Faces, Spire, HandHour, HandMinute
	},
}
