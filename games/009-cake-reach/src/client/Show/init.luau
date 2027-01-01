--!strict
--[[
	Show: everything Cake Too Far says, sounds and shows around the physics (ui-engineer).
	Show.Start(app)   app = { session, gui, reset: () -> (), busy: (() -> boolean)? }
	Show.step(dt)     call every Heartbeat right after session:Step
	Show.winHold      seconds App waits on a win before its own auto-reset (math.huge: the win card's button resets)
]]

local Show = {}

Show.winHold = 4

function Show.Start(_app: any) end

function Show.step(_dt: number) end

return Show
