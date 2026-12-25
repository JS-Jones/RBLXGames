--!strict
-- QA: Kit.UI.Feedback.dock (game 006: toasts docked in a HudLayout-placed holder, so they never cover the game's
-- top-centre panels). Feedback is client-only; on the headless server we check the API is there and that docking
-- before Start (no column yet) is a safe no-op, with and without a holder.
local RS = game:GetService("ReplicatedStorage")

test("K9 Feedback.dock exists and is safe before Start", function()
	local Feedback = require(RS.Lib.Kit.UI.Feedback) :: any
	expect(type(Feedback.dock) == "function", "Feedback.dock is a function")
	local holder = Instance.new("Frame")
	local ok1, e1 = pcall(Feedback.dock, holder, 2)
	expect(ok1, "dock(holder, 2) before Start: " .. tostring(e1))
	local ok2, e2 = pcall(Feedback.dock, nil)
	expect(ok2, "dock(nil) before Start: " .. tostring(e2))
	expect(#holder:GetChildren() == 0, "nothing moved before Start")
	holder:Destroy()
end)
