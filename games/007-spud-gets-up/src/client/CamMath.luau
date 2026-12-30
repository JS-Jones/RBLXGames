--!strict
--[[
	CamMath: the fair side-on camera as pure maths (ui-engineer; style.md "Camera framing", Theme.Camera). PURE, so
	tests/12_camera.luau frames five screens headless. Cam.luau applies it to workspace.CurrentCamera.

	Modes (fixed zoom per state, never a cut, never a rotation):
	  "rest"  Theme.Camera.RestHeight studs of world visible vertically; chair at ChairScreenY (phones ChairScreenYPhone)
	  "hang"  HangHeight (tine dug in, chair off the ground)
	  "fall"  FallHeight, chair high on screen (FallScreenY) so the landing below is visible, follow lag FallLag
	Every mode also keeps the visible WIDTH at least MinWidth (portrait phones zoom out instead of cropping the fork's
	reach) and at least MinAbove studs above the chair.
	Horizontal: centre on the chair biased TipBias toward the fork tip, with a DeadZone; soft follow.
	Hard rule: the chair never leaves the middle Keep fraction of the screen, however fast it moves.

	CamMath.config(theme, tuning): Config
	CamMath.new(cfg, x, y): State                  State = { x, y, h, mode } (sim plane, studs)
	CamMath.goal(cfg, mode, chairX, chairY, tipX, tipY, vw, vh): (gx, gy, gh)
	CamMath.step(cfg, st, dt, mode, chairX, chairY, tipX, tipY, vw, vh)   moves st toward the goal
	CamMath.dist(cfg, h): number                   camera distance for h studs visible at the configured FOV
	CamMath.view(st, vw, vh): (halfW, halfH)
	CamMath.screen(st, x, y, vw, vh): (u, v)       a sim point -> screen fraction (u 0 left..1 right, v 0 bottom..1 top)
]]

local CamMath = {}

export type Config = { [string]: any }
export type State = { x: number, y: number, h: number, mode: string }

function CamMath.config(theme: any, tuning: any): Config
	local c = theme.Camera
	local reach = tuning.ReachMax or 9
	return {
		fov = c.FieldOfView or 30,
		heights = { rest = c.RestHeight or 50, hang = c.HangHeight or 70, fall = c.FallHeight or 90 },
		screenY = c.ChairScreenY or 0.4,
		screenYPhone = c.ChairScreenYPhone or 0.36,
		fallScreenY = 0.6,
		minAbove = c.MinAbove or 25,
		tipBias = c.TipBias or 0.3,
		deadZone = c.DeadZone or 3,
		zoomTau = (c.ZoomTime or 0.6) / 3,
		followTau = 0.18,
		fallTau = c.FallLag or 0.15,
		minWidth = 2 * (reach + (c.DeadZone or 3)) + 4,
		keep = 0.8,
	}
end

function CamMath.new(cfg: Config, x: number, y: number): State
	return { x = x, y = y + cfg.heights.rest * (0.5 - cfg.screenY), h = cfg.heights.rest, mode = "rest" }
end

local function phone(vw: number, vh: number): boolean
	return math.min(vw, vh) <= 500
end

local function chairFrac(cfg: Config, mode: string, vw: number, vh: number): number
	if mode == "fall" then
		return cfg.fallScreenY
	end
	-- landscape phones are short: the chair sits a little lower (style.md)
	if phone(vw, vh) and vw > vh then
		return cfg.screenYPhone
	end
	return cfg.screenY
end

local function height(cfg: Config, mode: string, vw: number, vh: number): number
	local h = cfg.heights[mode] or cfg.heights.rest
	local aspect = vw / math.max(vh, 1)
	h = math.max(h, cfg.minWidth / math.max(aspect, 0.05))
	local f = chairFrac(cfg, mode, vw, vh)
	return math.max(h, cfg.minAbove / (1 - f))
end

-- the hard floor: the fork's reach always fits across (MinAbove is kept by moving the camera up, never by a cut)
local function floorHeight(cfg: Config, vw: number, vh: number): number
	return cfg.minWidth / math.max(vw / math.max(vh, 1), 0.05)
end

function CamMath.goal(cfg: Config, mode: string, chairX: number, chairY: number, tipX: number, _tipY: number, vw: number, vh: number): (number, number, number)
	local h = height(cfg, mode, vw, vh)
	local gx = chairX + cfg.tipBias * (tipX - chairX)
	local gy = chairY + h * (0.5 - chairFrac(cfg, mode, vw, vh))
	return gx, gy, h
end

local function ease(cur: number, target: number, dt: number, tau: number): number
	if tau <= 0 then
		return target
	end
	return cur + (target - cur) * (1 - math.exp(-dt / tau))
end

function CamMath.step(cfg: Config, st: State, dt: number, mode: string, chairX: number, chairY: number, tipX: number, tipY: number, vw: number, vh: number)
	if dt ~= dt or dt < 0 then
		dt = 0
	end
	local gx, _, gh = CamMath.goal(cfg, mode, chairX, chairY, tipX, tipY, vw, vh)
	st.mode = mode
	-- the zoom eases between states; the fork's reach (min width) is a hard floor
	st.h = math.max(ease(st.h, gh, dt, cfg.zoomTau), floorHeight(cfg, vw, vh))
	-- horizontal dead zone: only move when the goal leaves it
	local ex = gx - st.x
	local dz = cfg.deadZone
	local tx = st.x
	if ex > dz then
		tx = gx - dz
	elseif ex < -dz then
		tx = gx + dz
	end
	local tau = if mode == "fall" then cfg.fallTau else cfg.followTau
	st.x = ease(st.x, tx, dt, tau)
	-- vertical: the goal moves with the zoom (the chair's screen height), so ease toward the goal at the CURRENT zoom
	local f = chairFrac(cfg, mode, vw, vh)
	local gyNow = chairY + st.h * (0.5 - f)
	st.y = ease(st.y, gyNow, dt, tau)
	-- hard keep: the chair stays inside the middle `keep` of the screen
	local aspect = vw / math.max(vh, 1)
	local halfH = st.h / 2
	local halfW = halfH * aspect
	local k = cfg.keep
	st.x = math.clamp(st.x, chairX - halfW * k, chairX + halfW * k)
	st.y = math.clamp(st.y, chairY - halfH * k, chairY + halfH * k)
	-- and the rule above all: at least minAbove studs over the chair
	local above = st.y + halfH - chairY
	if above < cfg.minAbove then
		st.y += cfg.minAbove - above
	end
end

function CamMath.dist(cfg: Config, h: number): number
	return (h / 2) / math.tan(math.rad(cfg.fov) / 2)
end

function CamMath.view(st: State, vw: number, vh: number): (number, number)
	local halfH = st.h / 2
	return halfH * vw / math.max(vh, 1), halfH
end

function CamMath.screen(st: State, x: number, y: number, vw: number, vh: number): (number, number)
	local halfW, halfH = CamMath.view(st, vw, vh)
	return 0.5 + (x - st.x) / (2 * halfW), 0.5 + (y - st.y) / (2 * halfH)
end

return CamMath
