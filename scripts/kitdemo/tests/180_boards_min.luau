--!strict
-- K1: Kit.Boards "min" mode (game 007's Fastest Climb): lower wins, only falls, 0 = no entry, ascending store reads,
-- two servers through one (fake) ordered store; the "current" and "max" boards behave as before.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
require(SSS.Server.Demo).Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test
local B = Kit.Boards

-- a fake OrderedDataStore per name, shared by "servers"
local function fakeStores()
	local all: { [string]: any } = {}
	return function(name: string): any
		local st = all[name]
		if not st then
			st = { data = {}, writes = 0 }
			function st:UpdateAsync(key: string, fn: (any) -> any)
				self.data[key] = fn(self.data[key])
				self.writes += 1
			end
			function st:SetAsync(key: string, v: any)
				self.data[key] = v
				self.writes += 1
			end
			function st:GetSortedAsync(asc: boolean, n: number)
				local list = {}
				for k, v in self.data do
					table.insert(list, { key = k, value = v })
				end
				table.sort(list, function(a, b)
					if asc then
						return a.value < b.value
					end
					return a.value > b.value
				end)
				local page = {}
				for i = 1, math.min(n, #list) do
					page[i] = list[i]
				end
				return { GetCurrentPage = function()
					return page
				end }
			end
			all[name] = st
		end
		return st
	end, all
end

local function setFastest(h: any, v: number)
	Kit.Store.update(h, function(d: any)
		d.game.fastest = v
	end)
end

test("180 min board: lower wins, 0 is no entry, a slower run never replaces a faster one", function()
	T.reset()
	local a, b, c = T.addFake("Ann"), T.addFake("Ben"), T.addFake("Cat")
	setFastest(a, 500)
	setFastest(b, 300)
	for _, h in { a, b, c } do
		B.update(h)
	end
	T.step(0.1)
	local top = B.top("Fastest")
	expect(#top == 2 and top[1].name == "Ben" and top[1].rank == 1 and top[2].name == "Ann", "order")
	local sv = RS.KitState:FindFirstChild("Board_Fastest")
	expect(sv and #HttpService:JSONDecode(sv.Value) == 2, "KitState")
	setFastest(a, 700)
	B.update(a)
	expect(B.top("Fastest")[2].score == 500, "a slower run replaced a faster one")
	setFastest(a, 200)
	B.update(a)
	expect(B.top("Fastest")[1].name == "Ann" and B.top("Fastest")[1].score == 200, "a faster run didn't count")
	setFastest(a, 0)
	B.update(a)
	expect(B.top("Fastest")[1].score == 200, "0 erased a time")
end)

test("180 min board through a store: min on write, 0 never written, two servers, ascending reads", function()
	T.reset()
	local factory, all = fakeStores()
	B.useStore(factory)
	local a, c = T.addFake("Ann", -1101), T.addFake("Cat", -1102)
	setFastest(a, 400)
	B.update(a, true)
	B.update(c, true)
	local st = all.KitDemo_Fastest_v1
	expect(st.data["-1101"] == 400 and st.data["-1102"] == nil, "store contents")
	-- server 2: its own memory, the same store; Ann is slower there
	B.reset()
	setFastest(a, 450)
	B.update(a, true)
	expect(st.data["-1101"] == 400, "the store took the slower time")
	B.refreshNow()
	T.step(0.1)
	expect(B.top("Fastest")[1].score == 400, "the board shows the slower time: " .. B.top("Fastest")[1].score)
	-- the other modes are unchanged: max keeps the higher, current takes the latest
	Kit.Currency.credit(a, 50, "test")
	B.update(a, true)
	expect(all.KitDemo_Coins_v1.data["-1101"] == Kit.Currency.balance(a), "current board write")
	expect(all.KitDemo_Prestige_v1.data["-1101"] == 0, "max board write")
	B.useStore(nil)
end)
