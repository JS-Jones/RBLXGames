--!strict
--[[
	Smash: china breaks into shards on a hard knock (gameplay engineer). Every frame it compares each breakable's
	velocity with the last 3 frames'; a jump of Config.SmashSpeed or more (a hard landing, a throw into a wall, a whack
	with the fork) smashes it. A gentle set-down never does. Nothing smashes for Config.SmashGrace after a reset.
	Shards scatter for show (off the play plane, not grabbable); the oldest are cleared past Config.MaxShards.

	Smash.new(folder, cfg, props): Smash     props = Props module (builds "Shard")
	smash:Track(model)                       watch a Breakable prop
	smash:Step(dt, now, held?): { Model }    smashes this frame (their models are already destroyed); the held piece is exempt
	smash:Break(model)                       smash now (tests, and the step itself)
	smash.shards: { Model }
]]

local Smash = {}
Smash.__index = Smash

export type Smash = typeof(setmetatable({} :: {
	folder: Instance,
	cfg: any,
	props: any,
	tracked: { [Model]: { Vector3 } },
	shards: { Model },
	born: number,
	onBreak: ((Model, Vector3) -> ())?,
}, Smash))

function Smash.new(folder: Instance, cfg: any, props: any): Smash
	return setmetatable({ folder = folder, cfg = cfg, props = props, tracked = {}, shards = {}, born = os.clock(), onBreak = nil }, Smash)
end

function Smash.Track(self: Smash, m: Model)
	local p = m.PrimaryPart
	self.tracked[m] = { if p then p.AssemblyLinearVelocity else Vector3.zero }
end

function Smash.Break(self: Smash, m: Model)
	local p = m.PrimaryPart
	self.tracked[m] = nil
	if not p or not m.Parent then
		return
	end
	local cf = p.CFrame
	local vel = p.AssemblyLinearVelocity
	local size = m:GetExtentsSize()
	local radius = math.max(size.X, size.Z) * 0.35
	local n = self.cfg.ShardsPerPiece
	m:Destroy()
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = cf.Position + out * radius + Vector3.new(0, (i % 2) * 0.15, 0)
		local s = self.props.Build("Shard", CFrame.new(pos) * CFrame.Angles(0, -a, (i % 3) * 0.6), self.folder)
		local sp = s.PrimaryPart :: BasePart
		sp.AssemblyLinearVelocity = vel * 0.35 + out * 6 + Vector3.new(0, 4, 0)
		sp.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 12
		table.insert(self.shards, s)
	end
	while #self.shards > self.cfg.MaxShards do
		local old = table.remove(self.shards, 1)
		if old then
			old:Destroy()
		end
	end
	if self.onBreak then
		self.onBreak(m, cf.Position)
	end
end

function Smash.Step(self: Smash, _dt: number, now: number, held: Model?): { Model }
	local broke = {}
	local live = now - self.born >= self.cfg.SmashGrace
	for m, hist in self.tracked do
		local p = m.PrimaryPart
		if not p or not m.Parent then
			self.tracked[m] = nil
		else
			local v = p.AssemblyLinearVelocity
			-- the knock over the last 3 frames (a bounce can split one impact across frames)
			local dv = 0
			for _, old in hist do
				dv = math.max(dv, (v - old).Magnitude)
			end
			-- a held piece only follows the hand's spring (frame-rate dependent jolts): it smashes after it's let go
			if live and m ~= held and dv >= self.cfg.SmashSpeed then
				table.insert(broke, m)
			else
				table.insert(hist, 1, v)
				if #hist > 3 then
					table.remove(hist)
				end
				if m == held then
					table.clear(hist)
					table.insert(hist, v)
				end
			end
		end
	end
	for _, m in broke do
		self:Break(m)
	end
	return broke
end

return Smash
