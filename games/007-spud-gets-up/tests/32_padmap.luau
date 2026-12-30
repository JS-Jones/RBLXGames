--!strict
-- 32_padmap (ui-engineer): every on-screen action has a gamepad button and a key, presses do the right thing for
-- what is on screen, and the prompts follow the device. Pure: runs offline (tests/30_client_offline.py) and on a server.
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local PadMap = require(Client.PadMap) :: any

local ACTIONS = { "menu", "close", "plant", "yes", "no", "stay", "skip", "wiggle" }

test("32 every on-screen action has a gamepad button and a key, with a prompt on both", function()
	for _, a in ACTIONS do
		local m = PadMap.Actions[a]
		expect(m and type(m.pad) == "string" and string.sub(m.pad, 1, 6) == "Button", a .. " has a gamepad button")
		expect(type(m.key) == "string" and m.key ~= "", a .. " has a key")
		expect(PadMap.prompt(a, "Gamepad") ~= nil and PadMap.prompt(a, "Keyboard") ~= nil, a .. " shows a prompt")
		expect(PadMap.prompt(a, "Touch") == nil, a .. " shows no prompt on touch (tap the button)")
	end
	expect(PadMap.prompt("plant", "Gamepad") == "Y" and PadMap.prompt("plant", "Keyboard") == "P", "PLANT ME prompts Y / P")
	-- never a HOLD button or the aim stick
	for _, a in ACTIONS do
		local p = PadMap.Actions[a].pad
		expect(p ~= "ButtonR2" and p ~= "ButtonR1" and p ~= "Thumbstick2", a .. " is not on HOLD or aim")
	end
end)

test("32 presses follow what is on screen", function()
	local A = PadMap.action
	-- nothing on screen: only the menu
	expect(A("ButtonSelect", {}) == "menu" and A("Tab", {}) == "menu", "menu opens from anywhere")
	for _, n in { "ButtonA", "ButtonB", "ButtonX", "ButtonY", "P", "Space", "R" } do
		expect(A(n, {}) == nil, n .. " does nothing with nothing on screen")
	end
	-- Settings open: B / Backspace / Select / Tab close it; nothing else leaks through
	expect(A("ButtonB", { settings = true, plant = true }) == "menu" and A("Backspace", { settings = true }) == "menu", "B closes Settings")
	expect(A("ButtonY", { settings = true, plant = true }) == nil and A("ButtonX", { settings = true, wiggle = true }) == nil, "Settings blocks the rest")
	-- the summit scene: Y = PLANT ME, X = STAY; then the confirm owns A / B
	local scene = { plant = true, stay = true }
	expect(A("ButtonY", scene) == "plant" and A("P", scene) == "plant", "Y / P: PLANT ME")
	expect(A("ButtonX", scene) == "stay" and A("Space", scene) == "stay", "X / Space: STAY")
	local conf = { plant = true, stay = true, confirm = true }
	expect(A("ButtonA", conf) == "yes" and A("Return", conf) == "yes", "A / Enter: plant")
	expect(A("ButtonB", conf) == "no" and A("Backspace", conf) == "no", "B / Backspace: not now")
	expect(A("ButtonY", conf) == nil and A("ButtonX", conf) == nil, "the confirm blocks the rest")
	-- roaming after STAY: PLANT ME only
	expect(A("ButtonX", { plant = true }) == nil and A("ButtonY", { plant = true }) == "plant", "roam: Y plants, X is free")
	-- the turn's SKIP and WIGGLE
	expect(A("ButtonX", { skip = true }) == "skip" and A("Space", { skip = true }) == "skip", "X / Space: SKIP")
	expect(A("ButtonX", { wiggle = true }) == "wiggle" and A("R", { wiggle = true }) == "wiggle", "X / R: WIGGLE")
	-- a note card: B closes it, and B never closes it when it isn't there
	expect(A("ButtonB", { note = true }) == "close" and A("Backspace", { note = true }) == "close", "B closes a note")
	-- the intro card: Flow skips it (A, a click or a tap); Pad stays out of its way
	expect(A("ButtonSelect", { intro = true }) == nil and A("ButtonX", { intro = true, wiggle = true }) == nil, "intro: nothing")
end)
