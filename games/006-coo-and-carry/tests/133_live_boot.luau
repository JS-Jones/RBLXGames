--!strict
-- 133 live boot (qa-playtester, final QA): the REAL server start path, Game.Start() without manual (what
-- Main.server.luau does on a live server): Kit.Start with the real Store / DataStore setup, Heartbeat ticking,
-- Assets.Start, the World built with its mesh tasks. Runs ~8 s of real time with no players and fails on any
-- error or warning from the game in the output log, any tick error, or a World that isn't there. Run this file ALONE
-- (Game.Start is once per server: the other files boot manual).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LogService = game:GetService("LogService")

test("Game.Start() on the live path boots cleanly and ticks for 8 s", function()
	local logs = {}
	local conn = LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError then
			table.insert(logs, kind.Name .. ": " .. msg)
		end
	end)
	local Game = require(SSS.Server.Game) :: any
	local Ctx = require(SSS.Server.Game.Ctx) :: any
	local t0 = os.clock()
	local ok, err = pcall(Game.Start)
	local startS = os.clock() - t0
	task.wait(8)
	conn:Disconnect()
	local world = workspace:FindFirstChild("World")
	print(string.format("[133] Start %.2f s, ok %s, errors %d, World %s, parts %s", startS, tostring(ok), Ctx.stats.errors, tostring(world ~= nil), tostring(world and world:GetAttribute("Parts"))))
	if world then
		for k, v in world:GetAttributes() do
			if k ~= "HeroCamera" then
				print("[133] world attr", k, tostring(v))
			end
		end
	end
	print("[133] Remotes", RS:FindFirstChild("Remotes") and #RS.Remotes:GetChildren() or 0)
	for _, l in logs do
		print("[133] LOG", l)
	end
	expect(ok, "Game.Start errored: " .. tostring(err))
	expect(world ~= nil, "no workspace.World")
	expect(Ctx.stats.errors == 0, "tick errors " .. Ctx.stats.errors)
	expect(#logs == 0, #logs .. " warnings / errors in the log: " .. table.concat(logs, " | "))
end)
