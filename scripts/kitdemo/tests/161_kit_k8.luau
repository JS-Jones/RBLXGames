--!strict
-- QA: kit fix K8 for game 006: Shop canBuy runs before the spend, onBuy (pcall) after the owned write; nil = old path.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Kit.Test

test("K8 canBuy refuses before the spend (coins kept, not owned, reason passed through)", function()
	T.reset()
	Demo.Test.clear()
	Config.Shop.canBuy = function(_h: any, item: any)
		if item.id == "skin_sunset" then
			return false, "tier"
		end
		return true
	end
	local bought = {}
	Config.Shop.onBuy = function(_h: any, item: any)
		table.insert(bought, item.id)
	end
	local h = T.addFake("Ladder")
	Kit.Currency.credit(h, 1000, "Test")
	local r = T.action(h, "Buy", "skin_sunset")
	expect(not r.ok and r.reason == "tier", "refused with the hook's reason: " .. tostring(r.reason))
	expect(Kit.Currency.balance(h) == 1000 and not Kit.Shop.owns(h, "skin_sunset"), "no spend, not owned")
	r = T.action(h, "Buy", "skin_mint")
	expect(r.ok and Kit.Shop.owns(h, "skin_mint") and Kit.Currency.balance(h) == 900, "allowed buy works")
	expect(#bought == 1 and bought[1] == "skin_mint", "onBuy after the owned write, once")
	-- a throwing canBuy refuses safely; a throwing onBuy never breaks the buy
	Config.Shop.canBuy = function()
		error("boom")
	end
	r = T.action(h, "Buy", "trail_comet")
	expect(not r.ok and r.reason == "error" and Kit.Currency.balance(h) == 900, "throwing canBuy refuses")
	Config.Shop.canBuy = nil
	Config.Shop.onBuy = function()
		error("boom")
	end
	r = T.action(h, "Buy", "trail_comet")
	expect(r.ok and Kit.Shop.owns(h, "trail_comet"), "throwing onBuy keeps the buy")
	Config.Shop.onBuy = nil
end)

test("K8 nil hooks = the old path (funds, owned, unknown)", function()
	T.reset()
	Demo.Test.clear()
	Config.Shop.canBuy = nil
	Config.Shop.onBuy = nil
	local h = T.addFake("Plain")
	Kit.Currency.credit(h, 99, "Test")
	expect(T.action(h, "Buy", "skin_mint").reason == "funds", "funds")
	Kit.Currency.credit(h, 1, "Test")
	expect(T.action(h, "Buy", "skin_mint").ok, "buy")
	expect(T.action(h, "Buy", "skin_mint").reason == "owned", "owned")
	expect(T.action(h, "Buy", "nope").reason == "unknown", "unknown")
end)
