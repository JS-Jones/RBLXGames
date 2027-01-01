--!strict
--[[
	Driver: the test hook (gameplay engineer). Runs a Session on the server's own physics, stepping it every
	Heartbeat, with a scripted hand. Every wait has a time limit.

	Driver.new(session): Driver           starts stepping (Heartbeat)
	d:wait(seconds)                       let the room run
	d:waitUntil(pred, timeout): boolean
	d:tipTo(where, speed, timeout, tol?, stop?)  holding the fork: glide its tip to where() (a live point); stop()
	                                      true ends it early
	d:moveTo(pos, speed?, timeout?): boolean   glide the hand's target to pos (clamped to reach) at speed studs/s;
	                                      true when the real hand got within 0.6 of the clamped target
	d:path(points, speed?)                moveTo each point in turn
	d:grab(): boolean / d:release()
	d:stop()                              stop stepping (the session stays)
	d.session
]]

local RunService = game:GetService("RunService")

local Driver = {}
Driver.__index = Driver

export type Driver = typeof(setmetatable({} :: { session: any, conn: RBXScriptConnection?, target: Vector3, tip: Vector3? }, Driver))

function Driver.new(session: any): Driver
	local self = setmetatable({ session = session, conn = nil, target = session.rig:Target(), tip = nil }, Driver)
	self.conn = RunService.Heartbeat:Connect(function(dt: number)
		local s = self.session
		if self.tip and s.rig:TipPosition() then
			s.rig:SetTipTarget(self.tip)
		else
			s.rig:SetTarget(self.target)
		end
		s:Step(math.min(dt, 0.1))
	end)
	return self
end

function Driver.wait(_self: Driver, seconds: number)
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		task.wait()
	end
end

function Driver.waitUntil(_self: Driver, pred: () -> boolean, timeout: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < timeout do
		if pred() then
			return true
		end
		task.wait()
	end
	return pred()
end

-- Holding the fork: glide its TIP to where() (re-read every frame, so it can follow a moving table), correcting
-- by eye for sag like a person; true when the tip got within tol.
function Driver.tipTo(self: Driver, where: () -> Vector3, speed: number, timeout: number, tol: number?, stop: (() -> boolean)?): boolean
	local s = self.session
	local start = s.rig:TipPosition()
	if not start then
		return false
	end
	local t0 = os.clock()
	local last = t0
	local travel = 0
	local corr = Vector3.zero
	local ok = false
	while os.clock() - t0 < timeout and s.rig:Held() do
		local now = os.clock()
		local p = where()
		local dist = (p - start).Magnitude
		travel = math.min(dist, travel + speed * (now - last))
		last = now
		local want = if dist > 1e-3 then start:Lerp(p, travel / dist) else p
		self.tip = want + corr
		task.wait()
		local tip = s.rig:TipPosition()
		if not tip then
			break
		end
		local e = want - tip
		corr += Vector3.new(math.clamp(e.X, -0.3, 0.3), math.clamp(e.Y, -0.3, 0.3), math.clamp(e.Z, -0.3, 0.3)) * 0.1
		if travel >= dist and (p - tip).Magnitude < (tol or 0.25) then
			ok = true
			break
		end
		if stop and stop() then
			ok = true
			break
		end
	end
	self.target = s.rig.hand.Position
	self.tip = nil
	return ok
end

function Driver.moveTo(self: Driver, pos: Vector3, speed: number?, timeout: number?): boolean
	local sp = speed or 12
	local limit = timeout or 8
	local t0 = os.clock()
	local last = os.clock()
	local from = self.target
	local dist = (pos - from).Magnitude
	local travel = 0
	while os.clock() - t0 < limit do
		local now = os.clock()
		travel = math.min(dist, travel + sp * (now - last))
		last = now
		self.target = if dist > 1e-3 then from:Lerp(pos, travel / dist) else pos
		task.wait()
		if travel >= dist then
			local clamped = self.session.rig:Target()
			if (self.session.rig.hand.Position - clamped).Magnitude < 0.6 then
				return true
			end
		end
	end
	return false
end

function Driver.path(self: Driver, pts: { Vector3 }, speed: number?)
	for _, p in pts do
		self:moveTo(p, speed, 6)
	end
end

function Driver.grab(self: Driver): boolean
	return self.session.rig:Grab()
end

function Driver.release(self: Driver)
	self.session.rig:Release()
end

function Driver.stop(self: Driver)
	if self.conn then
		self.conn:Disconnect()
		self.conn = nil
	end
end

return Driver
