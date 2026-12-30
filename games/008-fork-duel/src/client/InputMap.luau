--!strict
--[[
	InputMap: every device turned into the same intent, a fork tip target (table space) plus HOLD (ui-engineer).
	PURE: no services, no Instances, so tests/21_input.luau checks every case headless. After game 007's InputMap.

	Touch (multi-touch safe; ids are any key, e.g. the InputObject):
	    InputMap.touchNew(): TouchState
	    InputMap.touchBegan(st, id, x, y, onStab)      a finger down; onStab = it started on the STAB button
	    InputMap.touchMoved(st, id, x, y, viewH): (dx, dy)   pixels the AIM finger moved (0, 0 for any other)
	    InputMap.touchEnded(st, id)
	    InputMap.touchHold(st): boolean                any STAB finger is down (sliding off the button keeps it)
	    Rules: the first free finger aims; later free fingers never move the aim; when the aim finger lifts, the
	    oldest other free finger takes over from where IT is (relative, so nothing jumps); one event never moves
	    more than MaxTouchJump of the viewport height (a lost or recycled touch id can't fling the fork).
	InputMap.stick(x, y, dt): (sx, sy)   left stick -> screen-space speed in "viewport heights per second"
	    (radial deadzone, a precision curve); the caller turns it into a table move with DuelMath.dragDelta
	InputMap.curve(u): number            0..1 -> 0..1, gentle near the centre
	InputMap.device(inputTypeName): "Keyboard" | "Touch" | "Gamepad" | nil
	InputMap.Defaults                    sensitivity multipliers { touch, stick }
]]

local InputMap = {}

InputMap.Deadzone = 0.15
InputMap.MaxTouchJump = 0.3
InputMap.StickSpeed = 1.1 -- viewport heights per second at full tilt
InputMap.TriggerOn = 0.35
InputMap.Defaults = { touch = 1.25, stick = 1 }

export type TouchState = {
	aim: any?,
	holds: { [any]: boolean },
	free: { [any]: { x: number, y: number, t: number } },
	last: { [any]: { x: number, y: number } },
	seq: number,
}

function InputMap.curve(u: number): number
	local c = math.clamp(u, 0, 1)
	return 0.35 * c + 0.65 * c * c
end

function InputMap.stick(x: number, y: number, dt: number): (number, number)
	local m = math.sqrt(x * x + y * y)
	if m ~= m or m <= InputMap.Deadzone or dt ~= dt then
		return 0, 0
	end
	local u = (math.min(m, 1) - InputMap.Deadzone) / (1 - InputMap.Deadzone)
	local sp = InputMap.curve(u) * InputMap.StickSpeed * dt
	-- stick y is up-positive; screen y is down-positive
	return x / m * sp, -y / m * sp
end

function InputMap.touchNew(): TouchState
	return { aim = nil, holds = {}, free = {}, last = {}, seq = 0 }
end

function InputMap.touchBegan(st: TouchState, id: any, x: number, y: number, onStab: boolean)
	if st.holds[id] or st.free[id] then
		return -- a repeated began for a finger we already track
	end
	if onStab then
		st.holds[id] = true
		return
	end
	st.seq += 1
	st.free[id] = { x = x, y = y, t = st.seq }
	st.last[id] = { x = x, y = y }
	if st.aim == nil then
		st.aim = id
	end
end

function InputMap.touchMoved(st: TouchState, id: any, x: number, y: number, viewH: number): (number, number)
	local last = st.last[id]
	if not last then
		return 0, 0
	end
	local dx, dy = x - last.x, y - last.y
	last.x, last.y = x, y
	if id ~= st.aim then
		return 0, 0
	end
	local cap = InputMap.MaxTouchJump * math.max(viewH, 1)
	local l = math.sqrt(dx * dx + dy * dy)
	if l ~= l then
		return 0, 0
	end
	if l > cap then
		dx, dy = dx * cap / l, dy * cap / l
	end
	return dx, dy
end

function InputMap.touchEnded(st: TouchState, id: any)
	st.holds[id] = nil
	st.free[id] = nil
	st.last[id] = nil
	if st.aim == id then
		st.aim = nil
		local best, bestT = nil, math.huge
		for fid, f in st.free do
			if f.t < bestT then
				best, bestT = fid, f.t
			end
		end
		st.aim = best
	end
end

function InputMap.touchHold(st: TouchState): boolean
	return next(st.holds) ~= nil
end

function InputMap.device(name: string): string?
	if name == "Touch" then
		return "Touch"
	elseif string.sub(name, 1, 7) == "Gamepad" then
		return "Gamepad"
	elseif name == "Keyboard" or string.sub(name, 1, 5) == "Mouse" then
		return "Keyboard"
	end
	return nil
end

return InputMap
