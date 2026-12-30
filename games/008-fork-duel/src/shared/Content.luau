--!strict
--[[
	Content: every player-facing string in Fork It Over! (ui-engineer for the first playable). DATA ONLY.
	Placeholders are string.format specifiers; each template's comment lists its arguments.
	Limits: popups <= 12 chars, hints <= 40, buttons <= 10. Family friendly: munch, bonk, splat. Never kill or hurt.
]]

local Content = {}

Content.GameName = "Fork It Over!"

Content.Intro = {
	Title = "FORK IT OVER!",
	Steps = {
		"Sit at a table",
		"Stab the cake",
		"Drag it to your plate",
	},
	Goal = "First to 3 cakes wins!",
	Skip = "Tap to start",
}

Content.Lobby = {
	Objective = "Sit at a table to duel for cake!",
	SeatSign = "SIT TO DUEL",
	SeatSignBot = "BEAT THE BOT",
	Wins = "Wins: %d", -- wins
}

Content.Hud = {
	You = "YOU",
	BotTag = "BOT",
	Waiting = "Waiting for an opponent...",
	WaitingBot = "Bot joins in %d", -- seconds
	Get = "Get the cake!",
	Leave = "Leave",
	Stab = "STAB",
	Grip = "GRIP",
	Timer = "%d", -- seconds left on this cake
	Countdown = { "3", "2", "1", "FORK!" },
}

-- One line per first action, shown until it is done once. [device] = text
Content.Hints = {
	Aim = { Keyboard = "Move the mouse to aim your fork", Touch = "Drag anywhere to aim your fork", Gamepad = "Left stick to aim your fork" },
	Stab = { Keyboard = "Hold the mouse button over the cake", Touch = "Hold STAB over the cake", Gamepad = "Hold RT over the cake" },
	Pull = { Keyboard = "Pull it back to your plate!", Touch = "Drag down to pull it to you!", Gamepad = "Pull the stick back to you!" },
}

Content.Pops = {
	Hook = "GOT IT!",
	Slip = "SLIPPED!",
	Knocked = "KNOCKED!",
	Knock = "BONK!",
	Tug = "TUG!",
	Splat = "SPLAT!",
	Point = "+1",
	Munch = "MUNCH!",
	Timeout = "TIME!",
	Replay = "Again!",
	MatchPoint = "MATCH POINT",
	TheirCake = "They got it!",
	Joined = "%s sits down!", -- opponent name
}

Content.Results = {
	Win = "YOU WIN!",
	Lose = "SO CLOSE!",
	WinSub = "Cake champion!",
	LoseSub = "Get them back!",
	Score = "%d - %d", -- yours, theirs
	Wins = "Wins: %d", -- wins
	Rematch = "Rematch",
	Leave = "Leave",
	WaitingRematch = "Waiting for them...",
	RematchIn = "Rematch (%d)", -- seconds left to press it
	TheyWant = "They want a rematch!",
	TheyLeft = "They left the table",
}

return Content
