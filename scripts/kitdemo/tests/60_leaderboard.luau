--!strict
-- QA: the live round board (KitState.Board), the all-time top 10 (memory backend), best scores and the podium.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Lobby = require(RS.Lib.Kit.World.Lobby) :: any
local T = Kit.Test

local function fresh()
	T.reset()
	Demo.Test.clear()
end

local function board(): { any }
	T.flush()
	return HttpService:JSONDecode(RS.KitState.Board.Value)
end

local function top(): { any }
	T.flush()
	return HttpService:JSONDecode(RS.KitState.Top.Value)
end

local function ids(list: { any }): string
	local out = {}
	for _, e in list do
		table.insert(out, tostring(e.id))
	end
	return table.concat(out, ",")
end

test("round board: score descending, ties stable (first to reach the score ranks higher)", function()
	fresh()
	local a = T.addFake("Ann")
	local b = T.addFake("Ben")
	local c = T.addFake("Cal")
	local d = T.addFake("Dee")
	expect(T.toPhase("Playing", 30), "not playing")
	local bd = board()
	expect(#bd == 4 and ids(bd) == ids({ a, b, c, d }), "all at 0 should keep join order: " .. ids(bd))
	Kit.Score.add(c, 30)
	T.step(0.1)
	Kit.Score.add(a, 30)
	T.step(0.1)
	Kit.Score.add(b, 50)
	bd = board()
	expect(ids(bd) == ids({ b, c, a, d }), "order " .. ids(bd))
	for i, e in bd do
		expect(e.rank == i, "rank " .. i)
		expect(e.lives == 3 and e.out == false, "board lives/out")
	end
	expect(bd[1].score == 50 and bd[2].score == 30 and bd[4].score == 0, "scores")
	expect(a.attrs.KitScore == 30 and a.stats.Score == 30, "KitScore / leaderstat")
	-- lives show up on the board
	local id = Demo.Test.spawn(d)
	Demo.Test.expire(id)
	bd = board()
	expect(bd[4].lives == 2, "board lives after a miss " .. tostring(bd[4].lives))
	expect(Kit.Score.add(a, 0 / 0) == 30 and Kit.Score.add(a, math.huge) == 30, "NaN/inf score accepted")
	expect(Kit.Score.add(a, -100) == 0, "negative clamps at 0")
end)

test("top 10 (memory backend): capped at 10, sorted, keeps bests", function()
	fresh()
	local list = {}
	for i = 1, 12 do
		table.insert(list, T.addFake("Top" .. i))
	end
	expect(T.toPhase("Playing", 30), "not playing")
	for i, h in list do
		Kit.Score.add(h, i * 10)
	end
	T.endRound()
	local tp = top()
	expect(#tp == 10, "top size " .. #tp)
	expect(tp[1].score == 120 and tp[1].id == list[12].id, "top[1] " .. tostring(tp[1].score))
	expect(tp[10].score == 30, "top[10] " .. tostring(tp[10].score))
	for i = 2, #tp do
		expect(tp[i - 1].score >= tp[i].score and tp[i].rank == i, "top order at " .. i)
	end
	expect(Kit.Score.best(list[12]) == 120 and list[12].attrs.KitBest == 120 and list[12].stats.Best == 120, "best attrs")
	local you = T.results(list[12]).you
	expect(you.newBest == true and you.rank == 1, "newBest flag")
	-- a weaker round doesn't lower anyone's best or the top
	expect(T.toPhase("Playing", 30), "round 2")
	Kit.Score.add(list[12], 5)
	T.endRound()
	tp = top()
	expect(tp[1].score == 120, "top lost a best")
	expect(Kit.Score.best(list[12]) == 120, "best lowered")
	expect(T.results(list[12]).you.newBest == false, "newBest on a worse round")
end)

test("leaving mid-round commits the best", function()
	fresh()
	local a = T.addFake("Quit", -7501)
	local b = T.addFake("Stay", -7502)
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(a, 70)
	T.removeFake(a)
	local tp = top()
	expect(#tp >= 1 and tp[1].id == -7501 and tp[1].score == 70, "leaver's best not on the top board")
	local a2 = T.addFake("Quit", -7501)
	expect(Kit.Score.best(a2) == 70, "best not saved on leave")
	expect(b.present, "b")
end)

test("podium: current() matches the ranking, figures stand on Lobby.PodiumSpots", function()
	fresh()
	local list = {}
	for i = 1, 4 do
		table.insert(list, T.addFake("Pod" .. i))
	end
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(list[3], 40)
	Kit.Score.add(list[1], 30)
	Kit.Score.add(list[4], 20)
	T.endRound()
	local ranking = T.results(list[1]).ranking
	local pod = Kit.Podium.current()
	expect(#pod == 3, "podium size " .. #pod)
	for i = 1, 3 do
		expect(pod[i].rank == i and pod[i].id == ranking[i].id, "podium " .. i .. " id " .. tostring(pod[i].id))
	end
	expect(pod[1].id == list[3].id and pod[2].id == list[1].id and pod[3].id == list[4].id, "podium order")
	local model = workspace:FindFirstChild("KitPodium")
	expect(model and Kit.Podium.model() == model, "KitPodium model")
	local lobby = workspace.World.KitLobby
	local spots = Lobby.PodiumSpots(lobby)
	expect(#spots == 3, "PodiumSpots size")
	local figures = {}
	for _, ch in model:GetChildren() do
		if ch:IsA("Model") and ch.Name == "Figure" then
			table.insert(figures, ch)
		end
	end
	expect(#figures == 3, "figures " .. #figures)
	for rank = 1, 3 do
		local tag = model:FindFirstChild("Tag" .. rank)
		expect(tag, "Tag" .. rank)
		local want = (spots[rank] * CFrame.new(0, 4, 0)).Position
		expect((tag.Position - want).Magnitude < 0.05, "Tag" .. rank .. " not above spot " .. rank)
		local gui = tag:FindFirstChild("KitPodiumName")
		local label = gui and gui:FindFirstChildWhichIsA("TextLabel")
		expect(label and string.find(label.Text, ranking[rank].name, 1, true), "name tag " .. rank)
		-- a figure whose torso is at the spot, feet on the step's top
		local step = lobby:FindFirstChild("Podium" .. rank, true)
		local stepTop = step.Position.Y + step.Size.Y / 2
		local hit = false
		for _, fig in figures do
			local torso = fig.PrimaryPart
			if torso and (torso.Position - spots[rank].Position).Magnitude < 0.05 then
				hit = true
				expect(math.abs((torso.Position.Y - 3) - stepTop) < 0.05, "figure " .. rank .. " not standing on the step")
			end
		end
		expect(hit, "no figure at spot " .. rank)
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			expect(p.Anchored, "podium part not anchored " .. p:GetFullName())
		end
	end
	-- the podium is cleared and rebuilt next round with 2 entries
	T.toPhase("Playing", 40)
	Kit.Score.add(list[2], 10)
	T.endRound()
	pod = Kit.Podium.current()
	expect(pod[1].id == list[2].id, "new podium winner")
	local podiums = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "KitPodium" then
			podiums += 1
		end
	end
	expect(podiums == 1, "KitPodium count " .. podiums)
	T.reset()
end)
