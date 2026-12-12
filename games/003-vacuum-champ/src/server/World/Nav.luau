--!strict
--[[
	World/Nav: K.O. Nozzle's hand-placed node graph (contract 7; owner: world-builder).

	Nav.Build(den: Model, origin: CFrame): Folder "Nav"   Parts N01..N53 (invisible, anchored, no collide/query/touch,
		1 x 1 x 1 at floor + 0.5) with attributes Links ("N02,N07", symmetric) and Patrol (1..19 = the patrol loop order
		round the den; 0 = not on the loop: the attribute is only set when > 0).
	Nav.Nodes: the den-local table { x, z, links, patrol }.

	Planned offline (2D model of every Den.Solid footprint): every node >= 7 studs from walls/furniture; every link
	clear for a 4.6-radius body sweep; the graph is connected; no node is inside a gap volume; pocket audit: every floor
	cell a Normal player can stand on is within 14 studs (with a clear line) of a node. N01 = the centre of glove 1's
	strike zone (patrol skips armed zones; HUNT lures through). Nozzle start = N18 (-60, 5). Hall: N52, N53, N28, N29.
]]

local Nav = {}

-- { x, z, links, patrol } den-local
Nav.Nodes = {
	{ -10, 27, "N02,N05,N07", 0 }, -- N01
	{ -2, 10, "N01,N04,N07,N24,N30", 6 }, -- N02
	{ -22, -18, "N04,N08,N24,N26", 0 }, -- N03
	{ -24, 3, "N02,N03,N07,N08,N24", 0 }, -- N04
	{ -24, 32, "N01,N06,N07,N10,N11", 5 }, -- N05
	{ -24, 38, "N05,N11", 0 }, -- N06
	{ -25, 10, "N01,N02,N04,N05,N24", 0 }, -- N07
	{ -28, -20, "N03,N04,N12", 0 }, -- N08
	{ -30, -46, "N13,N25", 16 }, -- N09
	{ -40, 44, "N05,N11,N14,N17", 4 }, -- N10
	{ -42, 33, "N05,N06,N10,N14,N17", 0 }, -- N11
	{ -52, -20, "N08,N15,N19,N20,N22", 0 }, -- N12
	{ -52, -48, "N09,N16,N19", 0 }, -- N13
	{ -54, 26, "N10,N11,N17,N18,N21,N23", 3 }, -- N14
	{ -56, -6, "N12,N18,N20,N22", 19 }, -- N15
	{ -60, -47, "N13,N19,N22", 17 }, -- N16
	{ -60, 46, "N10,N11,N14,N23", 0 }, -- N17
	{ -60, 5, "N14,N15,N20,N21", 1 }, -- N18
	{ -67, -32, "N12,N13,N16,N20,N22", 0 }, -- N19
	{ -67, -6, "N12,N15,N18,N19,N21,N22", 0 }, -- N20
	{ -67, 18, "N14,N18,N20,N23", 2 }, -- N21
	{ -68, -26, "N12,N15,N16,N19,N20", 18 }, -- N22
	{ -68, 42, "N14,N17,N21", 0 }, -- N23
	{ -8, -2, "N02,N03,N04,N07,N26", 0 }, -- N24
	{ -8, -46, "N09,N27,N46", 0 }, -- N25
	{ 0, -16, "N03,N24,N31,N46", 0 }, -- N26
	{ 0, -47, "N25,N34,N46", 15 }, -- N27
	{ 102, 34, "N29,N52,N53", 0 }, -- N28
	{ 110, 34, "N28,N53", 0 }, -- N29
	{ 16, 18, "N02,N33,N38,N39,N40", 7 }, -- N30
	{ 22, -20, "N26,N33,N35,N36,N46", 0 }, -- N31
	{ 22, 44, "N37,N41", 0 }, -- N32
	{ 24, -2, "N30,N31,N36,N39", 0 }, -- N33
	{ 24, -46, "N27,N35,N42,N46", 14 }, -- N34
	{ 30, -32, "N31,N34,N42,N43,N46", 0 }, -- N35
	{ 30, -4, "N31,N33,N39,N43", 0 }, -- N36
	{ 32, 40, "N32,N40,N41,N44", 8 }, -- N37
	{ 4, 38, "N30", 0 }, -- N38
	{ 40, 10, "N30,N33,N36,N40,N45,N49", 0 }, -- N39
	{ 40, 24, "N30,N37,N39,N41,N44", 0 }, -- N40
	{ 40, 48, "N32,N37,N40,N44,N50", 0 }, -- N41
	{ 45, -47, "N34,N35,N47,N48", 13 }, -- N42
	{ 50, -20, "N35,N36,N45,N47", 0 }, -- N43
	{ 54, 40, "N37,N40,N41,N50,N51,N52", 9 }, -- N44
	{ 56, -10, "N39,N43,N47,N49", 11 }, -- N45
	{ 6, -32, "N25,N26,N27,N31,N34,N35", 0 }, -- N46
	{ 62, -32, "N42,N43,N45,N48", 12 }, -- N47
	{ 62, -48, "N42,N47", 0 }, -- N48
	{ 62, 10, "N39,N45,N51", 10 }, -- N49
	{ 62, 48, "N41,N44,N52", 0 }, -- N50
	{ 66, 20, "N44,N49", 0 }, -- N51
	{ 76, 34, "N28,N44,N50,N53", 0 }, -- N52
	{ 86, 34, "N28,N29,N52", 0 }, -- N53
}

function Nav.Build(den: Instance, origin: CFrame): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Nav"
	for i, n in Nav.Nodes do
		local p = Instance.new("Part")
		p.Name = string.format("N%02d", i)
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = origin * CFrame.new(n[1] :: number, 0.5, n[2] :: number)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p:SetAttribute("Links", n[3])
		if (n[4] :: number) > 0 then
			p:SetAttribute("Patrol", n[4])
		end
		p.Parent = folder
	end
	folder.Parent = den
	return folder
end

return Nav
