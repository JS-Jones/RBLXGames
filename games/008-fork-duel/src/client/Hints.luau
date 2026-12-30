--!strict
--[[
	Hints: the one-line hint for each of the first three actions, shown only until that action is done once
	(ui-engineer). PURE. Order: Aim (move the fork), Stab (hook the cake), Pull (drag it towards you).
	Hints.new(): Hints      Hints.done(h, name)      Hints.text(h, device, Content): string?   (nil when all done)
]]

local Hints = {}

Hints.Order = { "Aim", "Stab", "Pull" }

export type Hints = { seen: { [string]: boolean } }

function Hints.new(): Hints
	return { seen = {} }
end

function Hints.done(h: Hints, name: string)
	h.seen[name] = true
	-- doing a later step means the earlier ones are known too (a hook proves you can aim)
	local idx = table.find(Hints.Order, name)
	if idx then
		for i = 1, idx - 1 do
			h.seen[Hints.Order[i]] = true
		end
	end
end

function Hints.text(h: Hints, device: string, content: any): string?
	for _, name in Hints.Order do
		if not h.seen[name] then
			local set = content.Hints[name]
			return set[device] or set.Keyboard
		end
	end
	return nil
end

return Hints
