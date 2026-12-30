--!strict
--[[
	InputMap: every device's input turned into the same thing, an aim offset (studs, sim frame, from the fork pivot)
	plus HOLD (ui-engineer). PURE: no services, no Instances, so tests/11_input.luau checks every case headless.
	The sim quantises the aim itself (Sim.setInput); InputMap.quantise mirrors it for tests.

	Settings = { mouse: number, touch: number, stick: number, invert: boolean }   (sensitivity multipliers)
	InputMap.StudsPerScreen   aim studs for one full viewport height of relative movement at sensitivity 1
	InputMap.clamp(ax, ay, reachMax): (ax, ay)         keep the aim inside the reach circle (+ a small margin)
	InputMap.relative(ax, ay, dxPx, dyPx, viewH, sens, invert, reachMax): (ax, ay)
	    relative mouse or drag: screen pixels (y down) -> sim studs (y up), scaled by the viewport HEIGHT so a
	    phone and a 4K monitor feel the same
	InputMap.stick(x, y, ax, ay, reachMin, reachMax): (ax, ay)
	    right stick, ABSOLUTE: radial deadzone 0.15 (inside it the aim stays where it was), then a precision curve
	    from ReachMin to ReachMax along the stick's direction
	InputMap.curve(u): number                          the precision curve, 0..1 -> 0..1, slope 0.4 at 0
	Touch (multi-touch safe; ids are any key, e.g. the InputObject):
	    InputMap.touchNew(): TouchState
	    InputMap.touchBegan(st, id, x, y, onHold)      a finger down; onHold = it started on the HOLD button
	    InputMap.touchMoved(st, id, x, y, viewH): (dx, dy)   pixels the AIM finger moved (0, 0 for any other)
	    InputMap.touchEnded(st, id)
	    InputMap.touchHold(st): boolean                any HOLD finger is down (sliding off the button keeps it)
	    Rules: the first free finger aims; later free fingers never move the aim; when the aim finger lifts, the
	    oldest other free finger takes over from where IT is (relative, so nothing jumps); one event never moves
	    more than MaxTouchJump of the viewport height (a lost or recycled touch id can't fling the fork).
	InputMap.device(inputTypeName): "Keyboard" | "Touch" | "Gamepad" | nil
	InputMap.quantise(ax, ay, q, reachMax): (ix, iy)   what Sim.setInput stores
]]

local InputMap = {}

InputMap.StudsPerScreen = 32
InputMap.Deadzone = 0.15
InputMap.MaxTouchJump = 0.3
InputMap.ReachMargin = 0.5
InputMap.Defaults = { mouse = 1, touch = 1.3, stick = 1, invert = false }
InputMap.Range = { 0.25, 3 }

export type TouchState = {
	aim: any?,
	holds: { [any]: boolean },
	free: { [any]: { x: number, y: number, t: number } },
	last: { [any]: { x: number, y: number } },
	seq: number,
}

function InputMap.clamp(ax: number, ay: number, reachMax: number): (number, number)
	local lim = reachMax + InputMap.ReachMargin
	local l = math.sqrt(ax * ax + ay * ay)
	if l ~= l then
		return 0, 0
	end
	if l > lim then
		return ax * lim / l, ay * lim / l
	end
	return ax, ay
end

function InputMap.relative(ax: number, ay: number, dxPx: number, dyPx: number, viewH: number, sens: number, invert: boolean, reachMax: number): (number, number)
	if viewH <= 0 or dxPx ~= dxPx or dyPx ~= dyPx then
		return ax, ay
	end
	local k = InputMap.StudsPerScreen * sens / viewH
	local dy = if invert then dyPx else -dyPx
	return InputMap.clamp(ax + dxPx * k, ay + dy * k, reachMax)
end

function InputMap.curve(u: number): number
	local c = math.clamp(u, 0, 1)
	return 0.4 * c + 0.6 * c * c * c
end

function InputMap.stick(x: number, y: number, ax: number, ay: number, reachMin: number, reachMax: number): (number, number)
	local m = math.sqrt(x * x + y * y)
	if m ~= m or m <= InputMap.Deadzone then
		return ax, ay
	end
	local u = (math.min(m, 1) - InputMap.Deadzone) / (1 - InputMap.Deadzone)
	local len = reachMin + (reachMax - reachMin) * InputMap.curve(u)
	return x / m * len, y / m * len
end

function InputMap.touchNew(): TouchState
	return { aim = nil, holds = {}, free = {}, last = {}, seq = 0 }
end

function InputMap.touchBegan(st: TouchState, id: any, x: number, y: number, onHold: boolean)
	if st.holds[id] or st.free[id] then
		return -- a repeated began for a finger we already track
	end
	if onHold then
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

function InputMap.quantise(ax: number, ay: number, q: number, reachMax: number): (number, number)
	local lim = reachMax * q
	return math.clamp(math.floor(ax * q + 0.5), -lim, lim), math.clamp(math.floor(ay * q + 0.5), -lim, lim)
end

return InputMap
