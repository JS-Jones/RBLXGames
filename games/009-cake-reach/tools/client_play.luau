local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
test("the whole client runs: every scene, the journeys, a mouse that plays", function()
	__studio = true
	local App = require(Client.App)
	App.Start()
	local Travel = require(Client.Show.Travel)
	local Levels = require(RS.Shared.Sim.Levels)
	local s = App.session
	expect(s ~= nil, "session")
	local function frame(n, x, y)
		for i = 1, n do
			if x then
				__mouse = Vector2.new(x, y)
				__uis.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(x, y, 0), KeyCode = Enum.KeyCode.Unknown })
			end
			__render:Fire(1 / 30)
			__beat:Fire(1 / 30)
		end
	end
	local function press(on)
		local io = { UserInputType = Enum.UserInputType.MouseButton1, KeyCode = Enum.KeyCode.Unknown, Position = Vector3.zero };
		(if on then __uis.InputBegan else __uis.InputEnded):Fire(io, false)
	end
	for n = 1, Levels.Count do
		expect(App.LoadLevel(n), "load " .. n)
		frame(20, 700, 400)
		press(true)
		frame(10, 640, 380)
		frame(10, 820, 470)
		press(false)
		frame(20, 500, 300)
		print("PLAY scene", n, s.state, s.act and s.act.mode or "-", s.attempt.pulls, "cam", __cam.CFrame.Position.X)
		expect(s.level == n and s.visiting == nil, "still in scene " .. n)
		-- win it and travel on
		s.goalDone = true
		local seen = {}
		local i = 0
		s.fresh = false
		while i < 1400 and not (s.level == n % Levels.Count + 1 and not Travel.active) do
			frame(1)
			i += 1
			if s.visiting then seen[s.visiting] = true end
		end
		local v = ""
		for k in seen do v ..= k end
		print("PLAY   after", n, "->", s.level, string.format("%.0f s", i / 30), v)
		expect(s.level == n % Levels.Count + 1, "scene " .. n .. " leads on, now " .. s.level)
	end
	-- L in Studio: the secret ending
	App.LoadLevel(1)
	frame(5, 600, 300)
	__uis.InputBegan:Fire({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.L }, false)
	frame(300)
	expect(s.act ~= nil and #s.guests == 5, "the ending's stage")
	press(true)
	frame(200)
	press(false)
	expect(s.act == nil or s.act.up >= 1, "up")
	frame(1100)
	expect(s.visiting == nil and s.level == 1, "home")
end)
