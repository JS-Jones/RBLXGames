--!strict
--[[
	Models: every model builder for Don't Shoot the Pigeons! (owner: world-builder). style.md "Model list" (CORE M1).

	Rules: builders are pure and headless-safe (never yield); pivot = base centre at y 0, front = local -Z.
	Hero models (Pigeon, Turret) are rigged with Motor6Ds and unanchored by default (opts.anchored = true anchors only
	the PrimaryPart); world pieces (Nest, Tower, Ground, Fence, Cover, Scenery, Lobby board) come anchored.

	Pigeon   Models.Pigeon.build(opts | skin?) (mesh if loaded, else fallback) / .fallback / .pose(model, Pose) / .Poses
	Turret   Models.Turret.build(opts?) / .fallback / .pose(model, yaw, pitch, recoil?) / .aim(model, dir, recoil?) /
	         .spinRadar(model, deg) / .setLight(root, "ready" | "reload" | "fire") / .AimPivot / .MuzzleLocal
	Mesh     Models.Mesh.load(key) (server, YIELDS, pcall + 3 tries) / .get(key) (no yield)
	Tower    Models.Tower.build(opts?) / .Height (platform top; aim pivot = Height + 6.2 = 40)
	Nest     Models.Nest.build("Start" | "Goal", opts?) / .Radius
	Ground   Models.Ground.build()          Fence   Models.Fence.segment(len?, sign?)
	Cover    Models.Cover.hangar(label?) / sandbags(len?) / crates(seed?) / jeep() / waterTower(label?) / radar() /
	         startRadar(model) (after parenting: frees the dish to spin on its motor hinge)
	Scenery  Models.Scenery.tree(h?, seed?) / hill(size, color?)
	Lobby    Models.Lobby.board() / setText(board, text)
	Props    Models.Props.jet / helicopter / bunker / fuelTanks (cover); helipad / windsock / flagpole / targetSign /
	         noPigeonsSign / controlTower / barracks (dressing)
	Looks    Models.Looks: cosmetic look data (Order per kind, Birds, Turrets, Trails, Poofs, Shells, Palette)
	Birds    Models.Birds.dress(model, birdKey) / .Attach      (Pigeon.build(birdKey, hatKey?) calls it)
	Hats     Models.Hats.build(key) / .attach(pigeon, key) / .Keys / .AttachCF
	Shells   Models.Shells.build(key, opts?) / .crate()
	Cosmetics Models.Cosmetics.trail(pigeon, key, enabled?) / .poof(parent, key, pos)
	Util     Models.Util (shared helpers)
	Animation (client, per frame): Models.Turret.aim(World.Tower.Turret, dir, recoil) from TurretYaw/TurretPitch;
	Turret.setLight(World.Tower, state) from TurretReadyAt; Pigeon.pose(look, Pigeon.Poses.Glide / Flap(t) / ...).
]]

local Field = require(script.Field)

return {
	Pigeon = require(script.Pigeon),
	Turret = require(script.Turret),
	Mesh = require(script.Mesh),
	Tower = require(script.Tower),
	Nest = require(script.Nest),
	Ground = Field.Ground,
	Fence = Field.Fence,
	Cover = require(script.Cover),
	Scenery = require(script.Scenery),
	Lobby = require(script.Lobby),
	Props = require(script.Props),
	Util = require(script.Util),
	Looks = require(script.Looks),
	Birds = require(script.Birds),
	Hats = require(script.Hats),
	Shells = require(script.Shells),
	Cosmetics = require(script.Cosmetics),
}
