--!strict
--[[
	Lib.Kit.Shared.Protocol: the kit's wire format (names only, no logic). Server: Lib.Kit.Server. Readers: Lib.Kit.UI,
	QA tests. The server never sends player-facing sentences: ids, numbers, keys and names. Words: Kit.Shared.Content.

	REMOTES (ReplicatedStorage.Remotes, created by Kit.Server.Start; a game's own remotes live in the same folder)
		KitAction  RemoteFunction C->S  InvokeServer(action: string, a?, b?) -> ActionResult
		           ActionResult = { ok: boolean, reason: string?, data: any?, state: State? }
		           Never yields on the server (no DataStore calls), runs in a pcall, 12/s burst 24 overall plus a
		           per-action limit. Rejected until the player's data has loaded (reason "loading").
		KitEvent   RemoteEvent S->C  OnClientEvent(name: string, payload: table)   (the server never InvokeClients)

	ACTIONS (KitAction)                           args                          ok data
		Sync          the UI calls this once on load  -                             Catalog
		Buy           buy a shop item                 id: string                    -
		Equip         equip an owned item (1/kind)    id: string                    -
		Unequip       clear a kind's equip            kind: "skin"|"trail"|"ability" -
		CollectEquip  set a collection slot           slot: int 1..slots, id: string ("" = empty)   -
		ClaimDaily    claim today's streak reward     -                             { reward: number }
		Enter         queue / join the round          -                             { next: boolean } (true = joins the next round)
		PlayAgain     same as Enter (Results button)  -                             { next: boolean }
		SitOut        stop being queued (auto entry)  -                             -
		UseAbility    use the equipped ability (not OUT) -                           { readyAt: number } (server time)
		Failure reasons (Protocol.Reasons; Content.Reasons has the words): loading unknown bad limited error owned
		funds notOwned slot notFound dupe cooldown none phase blocked claimed off next out
		World prompts: a ProximityPrompt with attribute KitAction = "Play"|"Enter"|"PlayAgain"|"ClaimDaily"|"SitOut"
		runs that action on the server. KitAction = "Shop" | "Collection" prompts are for the UI to open panels.

	EVENTS (KitEvent name -> payload)
		State       State                         the player's own state changed (also returned by every action)
		RoundStart  { round, lives, roundTime, late: boolean }
		Results     Results                       to every present player when a round ends
		LifeLost    { lives }                     Out  {}
		Coins       { amount, reason, balance }   reason "Round" | "Daily" | "Challenge" | "Duplicate" | game's own
		Found       { id, tier, isNew, coins, found, total }    (collection; coins = duplicate payout)
		Challenge   { id, reward }                (a daily challenge finished)
		Ability     { id, readyAt }               Toast { key, params? } (reserved for games)

	PAYLOADS
		State   = { coins, best, rounds, wins, inRound: boolean, queued: boolean,
		            shop  = { owned = { id }, equipped = { skin = id?, trail = id?, ability = id? }, abilityReadyAt }?,
		            coll  = { found = { [id]: count }, equipped = { id | "" } (exactly `slots`), foundCount, total, slots }?,
		            daily = { streakDay (1..7, the day you'd claim next / just claimed), claimable, nextReward,
		                      rewards = { number x7 }, resetAt (server time), challenges = { { id, stat, progress,
		                      target, reward, done } } }? }      (shop/coll/daily are nil when that module is off)
		Catalog = { currency: string, lives: number (0 = off), roundTime, countdown, entry: "auto" | "queue",
		            shop = { { id, kind, price, name?, look = { color: Color3?, color2: Color3?, ... }?, cooldown?, duration? } },
		            collection = { tiers = { { id, odds, dupeCoins? } }, items = { { id, tier, name?, look? } }, slots },
		            daily = { streak = { number } }? }
		Results = { round, reason: "timeout"|"allOut"|"lastStanding"|"empty"|"forced"|"error",
		            ranking = { { id, name, score, rank } } (top 10), winner = { id, name, score }? (nil if nobody scored),
		            you = { rank, score, best, newBest: boolean }?        (nil for players who weren't in the round)
		            coins = { lines = { { key: "Score"|"Minimum"|"Winner"|"Friends"|"Cap", amount } }, total, balance }?
		                    (the lines always sum to total; "Cap" is negative, only when maxPerRound trims it)
		            ranking/winner/podium list PRESENT players only (leavers drop off; a rejoin restores them),
		            nextGoal = { kind: "BuyNow"|"Challenge"|"Save"|"Collect"|"Best"|"Play"|<game kind>, id?, progress, target } }
		            (nextGoal is ALWAYS present.)

	KIT v2 (each only when its cfg key is set; full API in each Kit.Server module header)
		Actions: RobuxBuy(key) Quote(key) -> { amount, expires }  CantAfford(item) -> { ok, reason?, pack?, amount?, need? }
		         ClaimMilestone(id) -> { reward }  Prestige(confirm?) -> view  Train(id | "")
		Events:  Purchase { key, amount? }  Offer { pack, amount, need, delay }  Milestone { id, index, reward }
		         Prestige { level, mult }  Station { id, on, kind?, why? }  ServerEvent { kind, on, untilT?, count? }
		         Fever { endsAt }  ServerFever { name, endsAt }  Invited { count, amount, names }  InviteGift { amount }
		         Feed { key, params, chat, kind }   (words: Content.Feed[key])
		State:   robux = { passes = { key } }  offers = { starter, deal, boostLeft }  miles = { rows, claimable }
		         prestige = { level, next, cost, max, bonus, nextBonus, can }
		Catalog: robux = { passes = { { key, id, robux, name } }, products = { ... } }
		Player attributes: KitPass_<Key>, KitBoostLeft, KitStarterEnds, KitMilestones, KitPrestige, KitStation,
		         KitInviteBonus.  workspace: KitEventKind, KitEventFrom, KitEventUntil, KitEventActive, KitEventCount,
		         KitHype, KitHypeTarget, KitFeverEndsAt.  KitState: Board_<id> (Kit.Boards).
		World prompts: KitPass = key / KitProduct = key (a Robux prompt), KitStation = id (Train).

	ATTRIBUTES
		workspace: KitPhase ("Lobby"|"Countdown"|"Playing"|"Results"), KitTimeLeft (whole seconds, ceil),
		           KitPhaseEndsAt (server time; use workspace:GetServerTimeNow() for a smooth countdown),
		           KitRound (number), KitWaiting (true = not enough players; KitTimeLeft is 0)
		player:    KitLives, KitOut, KitScore (this/last round), KitBest, KitCoins, KitInRound, KitQueued, KitFound,
		           KitFriendBonus (percent), KitAbilityReadyAt (server time), KitLoaded
		leaderstats (IntValues, in the game's order): any of Score, Lives, Best, Coins

	SHARED STATE (ReplicatedStorage.KitState, JSON StringValues; never per-player data)
		Board  the live round board: [ { id, name, score, rank, lives?, out? } ] sorted, refreshed every 0.5 s
		Top    the all-time top 10:  [ { id, name, score, rank } ]

	TEST API (Lib.Kit.Server.Test; headless, fake players, no task.wait):
		start(cfg) reset() addFake(name?, id?) removeFake(h) step(dt?) run(s, dt?) toPhase(phase, max?)
		simulateRound(max?, dt?) -> ({ [id]: Results }, reason) endRound(reason?) action(h, action, a?, b?) -> ActionResult
		remote(h, name, ...) -> (ok, result) outbox(h, eventName?) -> { payload } clearOutbox(h) results(h) lastReason()
		flush() state(h).  Fakes: h.attrs (attributes), h.stats (leaderstats), h.outbox (every KitEvent/remote sent).
		Kit.Net.stats() -> { rejected, limited, errors }; Kit.Podium.current() -> { { rank, id } }.
]]
local Protocol = {}

Protocol.RemotesFolder = "Remotes"
Protocol.Remotes = {
	KitAction = "KitAction",
	KitEvent = "KitEvent",
}

Protocol.StateFolder = "KitState"
Protocol.State = {
	Board = "Board",
	Top = "Top",
}

Protocol.Actions = {
	Sync = "Sync",
	Buy = "Buy",
	Equip = "Equip",
	Unequip = "Unequip",
	CollectEquip = "CollectEquip",
	ClaimDaily = "ClaimDaily",
	Enter = "Enter",
	PlayAgain = "PlayAgain",
	SitOut = "SitOut",
	UseAbility = "UseAbility",
	-- Kit v2
	RobuxBuy = "RobuxBuy",
	Quote = "Quote",
	CantAfford = "CantAfford",
	ClaimMilestone = "ClaimMilestone",
	Prestige = "Prestige",
	Train = "Train",
}

Protocol.Events = {
	State = "State",
	RoundStart = "RoundStart",
	Results = "Results",
	LifeLost = "LifeLost",
	Out = "Out",
	Coins = "Coins",
	Found = "Found",
	Challenge = "Challenge",
	Ability = "Ability",
	Toast = "Toast",
	-- Kit v2
	Purchase = "Purchase",
	Offer = "Offer",
	Milestone = "Milestone",
	Prestige = "Prestige",
	Station = "Station",
	ServerEvent = "ServerEvent",
	Fever = "Fever",
	ServerFever = "ServerFever",
	Invited = "Invited",
	InviteGift = "InviteGift",
	Feed = "Feed",
}

Protocol.Attr = {
	-- workspace
	Phase = "KitPhase",
	TimeLeft = "KitTimeLeft",
	PhaseEndsAt = "KitPhaseEndsAt",
	Round = "KitRound",
	Waiting = "KitWaiting",
	-- player
	Lives = "KitLives",
	Score = "KitScore",
	Best = "KitBest",
	Coins = "KitCoins",
	Out = "KitOut",
	InRound = "KitInRound",
	Queued = "KitQueued",
	Found = "KitFound",
	FriendBonus = "KitFriendBonus",
	AbilityReadyAt = "KitAbilityReadyAt",
	Loaded = "KitLoaded",
}

Protocol.Phases = { "Lobby", "Countdown", "Playing", "Results" }

Protocol.Reasons = {
	"loading", "unknown", "bad", "limited", "error", "owned", "funds", "notOwned", "slot", "notFound", "dupe",
	"cooldown", "none", "phase", "blocked", "claimed", "off", "next", "out",
	-- Kit v2
	"soon", "notyet", "done", "info", "max", "occupied", "busy", "new", "affordable", "declined", "nopack",
}

return Protocol
