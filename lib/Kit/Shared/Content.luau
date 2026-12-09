--!strict
--[[
	Kit.Shared.Content: the DEFAULT player-facing words for everything the kit sends as ids/keys. The server never
	sends sentences; the UI formats with these. A game overrides any key with Content.merge(gameContent).
	Content.Currency        the currency's display name
	Content.Phases[phase]   banner text per phase;  Content.Waiting  when not enough players
	Content.EndReasons[reason]   Content.CoinLines[key]   Content.Kinds[kind] (shop tabs)
	Content.Reasons[reason] toast text for a failed KitAction (Protocol.Reasons)
	Content.NextGoal[kind]  templates with {name} {progress} {target} {left}
	Content.Results, Content.Daily, Content.Collection   short labels
	Content.format(template, params): string   replaces {key} with params[key]
	Content.merge(override?): table            a copy with override's keys merged (one level deep per table)
]]
local Content = {}

Content.Currency = "Coins"

Content.Phases = {
	Lobby = "Next round soon",
	Countdown = "Get ready!",
	Playing = "GO!",
	Results = "Round over!",
}
Content.Waiting = "Waiting for players"

Content.EndReasons = {
	timeout = "Time's up!",
	allOut = "Everyone's out!",
	lastStanding = "Last one standing!",
	empty = "Round over",
	forced = "Round over",
	error = "Round over",
}

Content.CoinLines = {
	Score = "From your score",
	Minimum = "Played a round",
	Winner = "Round winner!",
	Friends = "Friend bonus",
	Cap = "Round limit",
}

Content.Kinds = { skin = "Skins", trail = "Trails", ability = "Abilities" }

Content.Reasons = {
	loading = "Still loading, one moment!",
	unknown = "That isn't available.",
	bad = "That didn't work.",
	limited = "Slow down a little!",
	error = "Something went wrong. Try again!",
	owned = "You already own that.",
	funds = "Not enough coins yet!",
	notOwned = "Buy it first!",
	slot = "No free slot there.",
	notFound = "You haven't found that one yet.",
	dupe = "That one is already equipped.",
	cooldown = "Ability recharging!",
	none = "Equip an ability first!",
	phase = "Only during a round!",
	blocked = "Can't use that right now.",
	claimed = "Already claimed today. Come back tomorrow!",
	off = "Not available in this game.",
	next = "You'll join the next round!",
	out = "You're out this round!",
}

Content.NextGoal = {
	BuyNow = "You can buy {name} now!",
	Challenge = "Daily challenge: {progress}/{target}",
	Save = "{left} more coins for {name}",
	Collect = "Find them all: {progress}/{target}",
	Best = "Beat your best: {target}",
	Play = "Play another round!",
}

Content.Results = {
	Title = "Results",
	Winner = "Winner",
	YourScore = "Your score",
	NewBest = "New best!",
	PlayAgain = "Play again",
	Total = "Total",
}

Content.Daily = {
	Title = "Daily rewards",
	Claim = "Claim",
	Day = "Day {day}",
	Challenges = "Daily challenges",
}

Content.Collection = {
	Title = "Collection",
	Found = "{found}/{total} found",
	Slot = "Slot {slot}",
	New = "NEW!",
}

function Content.format(template: string, params: { [string]: any }?): string
	if not params then
		return template
	end
	return (string.gsub(template, "{(%w+)}", function(k: string): string?
		local v = params[k]
		return if v ~= nil then tostring(v) else nil
	end))
end

function Content.merge(override: { [string]: any }?): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in Content :: any do
		if type(v) == "table" then
			out[k] = table.clone(v)
		elseif type(v) ~= "function" then
			out[k] = v
		end
	end
	out.format = Content.format
	if override then
		for k, v in override do
			if type(v) == "table" and type(out[k]) == "table" then
				for k2, v2 in v do
					out[k][k2] = v2
				end
			else
				out[k] = v
			end
		end
	end
	return out
end

return Content
