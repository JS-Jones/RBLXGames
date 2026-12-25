--!strict
--[[
	UI/MailMath: PURE mail helpers for the HUD and DeliveryView (no services, no Instances; QA tests them headlessly).
	Letters here are the server's public views (Game/Mail.publicView): { uid, kind, from, to, town, postage, tip,
	deadline?, parcel? { good, qty, price }, story, newArc, second, title?, step?, of?, text, say, react }.

	MailMath.target(tube, from: Vector3, sill: (to) -> Vector3?): (index?, letter?)   the red compass target: the
	                         tube letter whose window is nearest (story letters first on a tie within 50 studs)
	MailMath.par(letter, now): (string, number?)   Content.Hud key "Par" | "ParMissed" | "" and seconds left
	MailMath.card(letter, names): { to, place, from, pay, parcel?, tag? }   the letter card / board card lines;
	                         names = { recipient = (id) -> string, town = (id) -> string, good = (id) -> string,
	                         spot = (id) -> string, fmt = (template, params) -> string, Board = Content.Board }
	MailMath.stripes(tube): { string? }      the destination town per tube slot (envelope stripe colour)
	MailMath.script(react, textLen, cps, readSeconds): Script   the delivery beat timings (seconds from start):
	                         { open, lean, bubble, readEnd, react, say, coins, close }; the reaction lands AFTER
	                         the reading and a deadpan Hold, so the pose carries the joke for kids who don't read
	MailMath.hint(id, keyboard): string      the Content.Hints key to show (keyboard variants: Flap, Dash, Buy, Snatch)
	MailMath.stolen(letter): boolean        caught from another bird's tube (state STOLEN / stolen = true): postage only
	MailMath.wrap(text, maxChars): { string }   speech-bubble pages of at most 2 lines x maxChars
]]

local MailMath = {}

function MailMath.target(tube: { any }, from: Vector3, sill: (string) -> Vector3?): (number?, any)
	local bestI, best, bestD = nil, nil, math.huge
	for i, l in tube do
		if type(l) == "table" and type(l.to) == "string" then
			local p = sill(l.to)
			if p then
				local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
				if l.story or l.kind == "intro" then
					d -= 50
				end
				if d < bestD then
					bestI, best, bestD = i, l, d
				end
			end
		end
	end
	return bestI, best
end

function MailMath.par(letter: any, now: number): (string, number?)
	if type(letter) ~= "table" or type(letter.deadline) ~= "number" then
		return "", nil
	end
	local left = letter.deadline - now
	if left <= 0 then
		return "ParMissed", 0
	end
	return "Par", math.ceil(left)
end

function MailMath.card(l: any, names: { [string]: any }): { [string]: any }
	local B = names.Board
	local fmt = names.fmt
	local toN, fromN, townN = names.recipient(l.to), names.recipient(l.from), names.town(l.town)
	local out: { [string]: any } = {
		to = fmt(B.To, { to = toN, town = townN }),
		from = fmt(B.From, { from = fromN }),
		place = names.spot(l.to),
		pay = fmt(B.Pay, { coins = l.postage or 0 }),
	}
	if type(l.parcel) == "table" then
		out.parcel = fmt(B.Parcel, { qty = l.parcel.qty or 0, good = names.good(l.parcel.good), coins = l.parcel.price or 0 })
	end
	if MailMath.stolen(l) then
		-- caught from someone else's tube: it pays postage only, and it isn't yours
		out.tag = B.Stolen
		out.pay = fmt(B.StolenPay or B.Pay, { coins = l.postage or 0 })
		out.parcel = nil
	elseif l.second then
		out.tag = B.SecondCopy
	elseif l.newArc then
		out.tag = B.NewArc
	elseif l.story then
		out.tag = B.Story
	end
	return out
end

-- a letter caught from another bird's tube (4B): the server's public view says state STOLEN (or stolen = true)
function MailMath.stolen(l: any): boolean
	return type(l) == "table" and (l.stolen == true or l.state == "STOLEN")
end

function MailMath.stripes(tube: { any }): { string? }
	local out = {}
	for i = 1, 3 do
		local l = tube[i]
		out[i] = if type(l) == "table" then l.town else nil
	end
	return out
end

export type Script = { open: number, lean: number, bubble: number, readEnd: number, react: number, say: number, coins: number, close: number }

function MailMath.script(react: string?, textLen: number, cps: number, readSeconds: number): Script
	local open, lean, bubble = 0, 0.3, 0.5
	-- the reading: typed at cps, but at least readSeconds on screen (kids read slowly), capped at 7 s
	local typing = textLen / math.max(1, cps)
	local readEnd = bubble + math.clamp(typing + 1.2, readSeconds, 7)
	-- the beat before the reaction: a deadpan hold is the joke
	-- a stolen letter's Sniff: the reading stops, a long sniff-sniff pause, THEN the side-eye (same care as Deadpan)
	local beat = if react == "Deadpan" then 1.0 elseif react == "Sniff" then 1.6 else 0.25
	local reactAt = readEnd + beat
	local say = reactAt + 0.35
	local coins = reactAt + 0.2
	local close = say + 2.6
	return { open = open, lean = lean, bubble = bubble, readEnd = readEnd, react = reactAt, say = say, coins = coins, close = close }
end

function MailMath.hint(id: string, keyboard: boolean): string
	if keyboard and (id == "Flap" or id == "Dash" or id == "Buy" or id == "Snatch") then
		return id .. "Keyboard"
	end
	return id
end

function MailMath.wrap(text: string, maxChars: number): { string }
	local pages, lines, line = {}, {}, ""
	local function flushLine()
		if line ~= "" then
			table.insert(lines, line)
			line = ""
		end
		if #lines >= 2 then
			table.insert(pages, table.concat(lines, "\n"))
			lines = {}
		end
	end
	for word in string.gmatch(text, "%S+") do
		if line == "" then
			line = word
		elseif #line + 1 + #word <= maxChars then
			line ..= " " .. word
		else
			flushLine()
			line = word
		end
	end
	flushLine()
	if #lines > 0 then
		table.insert(pages, table.concat(lines, "\n"))
	end
	return pages
end

return MailMath
