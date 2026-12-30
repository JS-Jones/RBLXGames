--!strict
--[[
	PadMap: which gamepad button or key runs which on-screen action, and the prompt shown on its button (ui-engineer).
	PURE: no services, no Instances (tests/32 runs it offline on the Luau CLI and on a server).
	Every on-screen action has a gamepad button and a key, so nothing needs a free mouse cursor:
	  menu    Settings open / close        ButtonSelect   Tab
	  close   close Settings or a note     ButtonB        Backspace
	  plant   PLANT ME (opens the confirm) ButtonY        P
	  yes/no  the PLANT ME confirm         ButtonA / B    Return / Backspace
	  stay    STAY A WHILE                 ButtonX        Space
	  skip    SKIP the turn                ButtonX        Space
	  wiggle  WIGGLE                       ButtonX        R
	(HOLD stays RT / R1, the left mouse button and the touch HOLD button: Input.)

	PadMap.Actions: { [action]: { pad: string, key: string } }   KeyCode names
	PadMap.action(keyName, ctx): string?   the action a press runs now, or nil. ctx (all optional):
	    { settings: boolean (Settings open), confirm (PLANT ME confirm open), intro (intro card), note (note card open),
	      plant (PLANT ME on screen), stay (STAY on screen), skip (SKIP on screen), wiggle (WIGGLE on screen) }
	    Order: Settings, then the confirm, then the intro card (Flow skips it), then the rest.
	PadMap.prompt(action, device): string?   "Y", "Tab" ... for "Gamepad" / "Keyboard"; nil on "Touch" (tap it)
]]

local PadMap = {}

PadMap.Actions = {
	menu = { pad = "ButtonSelect", key = "Tab" },
	close = { pad = "ButtonB", key = "Backspace" },
	plant = { pad = "ButtonY", key = "P" },
	yes = { pad = "ButtonA", key = "Return" },
	no = { pad = "ButtonB", key = "Backspace" },
	stay = { pad = "ButtonX", key = "Space" },
	skip = { pad = "ButtonX", key = "Space" },
	wiggle = { pad = "ButtonX", key = "R" },
}

local GLYPH: { [string]: string } = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonSelect = "View",
	Tab = "Tab",
	Backspace = "Bksp",
	Return = "Enter",
	Space = "Space",
}

local function is(name: string, action: string): boolean
	local a = PadMap.Actions[action]
	return a ~= nil and (a.pad == name or a.key == name)
end

function PadMap.action(name: string, ctx: { [string]: any }): string?
	if ctx.settings then
		if is(name, "menu") or is(name, "close") then
			return "menu" -- both close it
		end
		return nil -- A and the D-pad drive the panel's own selection
	end
	if ctx.confirm then
		if is(name, "yes") then
			return "yes"
		elseif is(name, "no") then
			return "no"
		end
		return nil
	end
	if ctx.intro then
		return nil
	end
	if is(name, "menu") then
		return "menu"
	end
	if ctx.note and is(name, "close") then
		return "close"
	end
	if ctx.plant and is(name, "plant") then
		return "plant"
	end
	if ctx.stay and is(name, "stay") then
		return "stay"
	end
	if ctx.skip and is(name, "skip") then
		return "skip"
	end
	if ctx.wiggle and is(name, "wiggle") then
		return "wiggle"
	end
	return nil
end

function PadMap.prompt(action: string, device: string): string?
	local a = PadMap.Actions[action]
	if not a then
		return nil
	end
	local name = if device == "Gamepad" then a.pad elseif device == "Keyboard" then a.key else nil
	if not name then
		return nil
	end
	return GLYPH[name] or name
end

return PadMap
