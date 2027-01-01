--!strict
--[[
	InputMap: how mouse, touch and gamepad move the hand, as pure functions (gameplay engineer).
	Every device drives one screen-space cursor; the hand goes where the cursor's ray meets the hand's depth plane.

	InputMap.clamp(cursor, viewport): Vector2
	InputMap.touchMove(cursor, delta, gain, viewport): Vector2       relative drag (no jump on touch-down)
	InputMap.touchAt(pos, inset): Vector2                            a touch as a viewport point
	InputMap.padMove(cursor, stick, dt, speed, viewport): Vector2    stick in -1..1 (y up), speed in screen heights/s
	InputMap.rayPlaneZ(origin, dir, z): Vector3?                     where a ray meets the plane at depth z
	InputMap.depthStep(cur, want, rate, dt): number                  the hand's depth easing toward what's under the cursor
	InputMap.newTouch(): Touch                                       one-finger tracker:
	  t:began(id, onButton): boolean      tracks the first finger that isn't on a button; true if now tracked
	  t:moved(id, delta): Vector2         the delta for the tracked finger, zero for any other
	  t:ended(id)
]]

local InputMap = {}

local DEAD = 0.15

function InputMap.clamp(c: Vector2, vp: Vector2): Vector2
	return Vector2.new(math.clamp(c.X, 0, vp.X), math.clamp(c.Y, 0, vp.Y))
end

function InputMap.touchMove(c: Vector2, delta: Vector2, gain: number, vp: Vector2): Vector2
	return InputMap.clamp(c + delta * gain, vp)
end

-- A touch's place in the viewport: touches are measured from under the top bar, the viewport from the very top.
function InputMap.touchAt(pos: Vector3, inset: Vector2): Vector2
	return Vector2.new(pos.X + inset.X, pos.Y + inset.Y)
end

function InputMap.padMove(c: Vector2, stick: Vector2, dt: number, speed: number, vp: Vector2): Vector2
	local m = stick.Magnitude
	if m < DEAD then
		return c
	end
	local s = stick.Unit * math.clamp((m - DEAD) / (1 - DEAD), 0, 1)
	-- a gentle curve: fine control near the centre
	s = s * s.Magnitude
	local v = Vector2.new(s.X, -s.Y) * speed * vp.Y * dt
	return InputMap.clamp(c + v, vp)
end

function InputMap.rayPlaneZ(origin: Vector3, dir: Vector3, z: number): Vector3?
	if math.abs(dir.Z) < 1e-6 then
		return nil
	end
	local t = (z - origin.Z) / dir.Z
	if t <= 0 then
		return nil
	end
	return origin + dir * t
end

function InputMap.depthStep(cur: number, want: number, rate: number, dt: number): number
	local k = 1 - math.exp(-rate * dt)
	return cur + (want - cur) * k
end

export type Touch = { id: any, began: (Touch, any, boolean) -> boolean, moved: (Touch, any, Vector2) -> Vector2, ended: (Touch, any) -> () }

function InputMap.newTouch(): Touch
	local t: Touch = {
		id = nil,
		began = function(self: Touch, id: any, onButton: boolean): boolean
			if self.id == nil and not onButton then
				self.id = id
				return true
			end
			return false
		end,
		moved = function(self: Touch, id: any, delta: Vector2): Vector2
			if self.id ~= nil and id == self.id then
				return delta
			end
			return Vector2.zero
		end,
		ended = function(self: Touch, id: any)
			if id == self.id then
				self.id = nil
			end
		end,
	}
	return t
end

return InputMap
