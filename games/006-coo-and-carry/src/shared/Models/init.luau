--!strict
--[[
	Models: every model builder for Coo & Carry (owner: world-builder). style.md "Model list" (M1 core first).
	Rules: builders are pure and headless-safe (never yield); pivot = base centre at y 0, front = local -Z; hero
	models unanchored + welded by default (opts.anchored = true anchors), world pieces get anchored by World.

	Pigeon     Models.Pigeon.build(opts | bird?) / .fallback / .setTubes(m, n) / .setLetters(m, "10") / .setSprout(m, on)
	           / .pose(m, Pose) / .Poses { Glide, Flap(t), Dash, Dive, Idle(t), Perch(t) }   (postie gear: cap, satchel,
	           leg tubes, sprout; NPC Postbirds: build({ bird = "Dove" | "Sparrow" | "Crow", npc = true }))
	Mesh       Models.Mesh.load(key) (server, YIELDS) / .get(key) / .AllKeys { "Pigeon", "PigeonPlain", "Hawk" }
	Goods      Models.Goods.crate(good, opts?) (1 part) / .icon(good, scale?, opts?) / .glyph(guiObject, good)
	Market     Models.Market.stall(town) / .pile(good) / .bubble(good) / .chute()
	Mail       Models.Mail.board(town) / .loose()
	Town       Models.Town.house(town, seed, opts?) / .bell() / .safeRing(town, r, groundY?, opts?) / .impostor(town, lm?)
	           / .gable / .pyramid (helpers)
	Landmark   Models.Landmark.clockTower() / .scarecrow() / .cheeseMountain()  (windmill, lighthouse, teapot, crag: W2/W4)
	Townsfolk  Models.Townsfolk.spot(kind, town)   (figures Townsfolk.build(id): W3)
	Roost      Models.Roost.row() / .tier(n) / .setTier(plot, n) / .plot(i) / .postOffice() / .upgrade(root)  (W5 meshes)
	Intro      Models.Intro.build() (basket + lid, Gus's cart, sign) / .ring()
	Ground     Models.Ground.build() (terrain from Layout.Terrain + quilt, roads, river) / .sea() / .scenery()
	Kit        Models.Kit.load(set) (server, YIELDS) / .place(set, node, parent, cf, opts?) / .info / .tris: the mesh-first
	           world kits (assets/crumbsby: houses, market, props, plaza; the clock tower), ids in MeshIds.World
	KitInfo    generated node table (bbox centre / size / tris per kit node)
	Looks, Util   data and helpers
	Animation (client): Pigeon.pose per frame; lids, shutters, bubbles: View code.
]]

return {
	Pigeon = require(script.Pigeon),
	Mesh = require(script.Mesh),
	Goods = require(script.Goods),
	Market = require(script.Market),
	Mail = require(script.Mail),
	Town = require(script.Town),
	Landmark = require(script.Landmark),
	Townsfolk = require(script.Townsfolk),
	Hawk = require(script.Hawk),
	Scenery = require(script.Scenery),
	Roost = require(script.Roost),
	Intro = require(script.Intro),
	Ground = require(script.Ground),
	Kit = require(script.Kit),
	KitInfo = require(script.KitInfo),
	Looks = require(script.Looks),
	Util = require(script.Util),
}
