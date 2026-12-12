--!strict
--[[
	GunAssetIds: group-owned Model assets for the gun meshes (owner: world-builder). Keyed by Config.Guns[tier].key.
	0 = not uploaded yet: Game/Assets falls back to Models.GunParts(tier). Generators: assets/guns/build.py
	(GLB per gun: nodes Body, Barrel, Mag, Detail with a SurfaceAppearance atlas; Glow untextured; Muzzle marker;
	grip at the origin, muzzle -Z, pre-rotated so it lands as authored). Style each loaded gun with Models.Gun(tier, src).
]]
return {
	PopPistol = 99105745802393, -- "003 gun Pop Pistol"
	JabRevolver = 137016937685522, -- "003 gun Jab Revolver"
	ComboSmg = 80762541123001, -- "003 gun Combo SMG"
	KnockdownPump = 0,
	SouthpawRifle = 0,
	StraightRight = 0,
	BellRinger = 0,
	UppercutLauncher = 0,
	Flurry = 0,
	TitleBeltCannon = 0,
}
