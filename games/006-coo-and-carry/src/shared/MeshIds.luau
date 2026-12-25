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
	PackNature = 111230525292376, -- 20.3k tris: leaf-clump trees (painterly leaves), bushes, crops (stalk wheat), hay, rocks, reeds, washing poles + laundry
	PackSky = 126714670695401, -- Crag (jagged slate shards, 2.6k), CragNest, Cloud1..3; 7.7k tris
	PackRoost = 135046241081855, -- Roost Row: PostOffice, Plot, NamePost, Twig/Nest/Loft/Dovecote, Lane, Lantern, SpotSill, ShutterL/R; 14.2k tris
	-- World kits (Models/Kit; one GLB each, assets/crumbsby/build.py --export): 0 = the part build stays
	World = {
		crumbsby = 138640092318902, -- v3.1 (houses <= 4k tris): 5 houses (beams stop at openings), market set, clutter, gardens, tufts, plaza, lane
		clocktower = 90474773369275, -- Base, Shaft, Belfry, Faces, Spire, HandHour, HandMinute
		ground = 100390125664394, -- 16 rolling ground tiles round Crumbsby, town paths and gardens painted (assets/ground)
		scarecrow = 76885534122744, -- Post, Body, Head, Hat, Pocket (assets/scarecrow)
		saucerton = 109222951845810, -- Saucerton: 6 houses, market set, clutter, saucer plaza, lanes, streets (assets/saucerton)
		teapot = 97549524471233, -- the Grand Teapot: Body, Lid, Spout, Handle, Balcony (assets/saucerton/teapot.py)
		cheesemtn = 77973613581787, -- Cheese Mountain: MtnRock0..3, MtnCheese0..3, MtnTop, MtnWheel, MtnWedge (assets/rindleford/mountain.py)
		rindleford = 134470257820610, -- Rindleford: 4 chalet shapes, Hall, Fennel, CableHut, market set, clutter, plaza (assets/rindleford)
		groundnw = 80031855560447, -- northern countryside tiles x < 0, z < 0 (assets/ground_north; Dress.groundSet via World/GroundNorthPlan)
		groundne = 138713791844228, -- northern countryside tiles x >= 0, z < 0, coast dips under the sea (assets/ground_north)
		millwhistle = 95571800888549, -- Millwhistle: 6 houses (gambrel barn, silo, longhouse, granary, thatch cottage, mill bakery), market, farm clutter, square (assets/millwhistle)
		windmill = 116773943881926, -- the Windmill: MillTower, MillStage, MillCap, MillSails (assets/millwhistle/mw_mill.py)
		groundsw = 136991581810746, -- southern countryside tiles, x < 0 (assets/ground/build.py --south)
		groundse = 72546659114024, -- southern countryside tiles, x >= 0 (assets/ground/build.py --south)
		gullhaven = 98411751276988, -- Gullhaven: 5 houses (net shed, clapboard cottage, harbour house, boat shed, lookout), fish market set, harbour clutter, quay, sea walls, jetties, plaza (assets/gullhaven)
		lighthouse = 127017923759619, -- the banded lighthouse (Base, Tower, Room, Lamp, Lens, Roof), cliff, cap, stairs + Captain Flounder's boat (assets/gullhaven/lighthouse.py)
		gullground = 104230304868374, -- Gullhaven ground: 8 coast tiles (town + strip to z 1500, shared v3 grid) + 6 ShoreWater overlays (assets/gullhaven/ground.py)
		edgenear = 77063830006639, -- world edge, inner ring (16 nodes, 1,500..2,500 out): rolling hills, fields, woods, sea cliffs (assets/edge)
		edgefar = 134136453412664, -- world edge, outer ring (56 nodes, to 6,500): hazy mountains, bay islands, far shore (assets/edge)
	},
}
