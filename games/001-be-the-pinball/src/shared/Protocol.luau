--!strict
-- Protocol: remote names, Play kinds, Hub actions, server event names and the shared payload types
-- (design/contract.md sections 3.9 and 6). Names and types only, no logic. Owner: gameplay-engineer WP-Server.
-- The server never sends player-facing sentences: ids, numbers and player names only; the UI formats with Content.

local Protocol = {}

Protocol.Remotes = {
	BallReport = "BallReport", -- UnreliableRemoteEvent C->S (seq, t, x, y, vx, vy, radius, state, flags)
	Play = "Play", -- RemoteEvent C->S (kind, a..f)
	Hub = "Hub", -- RemoteFunction C->S (action, arg) -> HubResult
	Event = "Event", -- RemoteEvent S->C (name, payload)
	OrbStream = "OrbStream", -- UnreliableRemoteEvent S->all (Wire orb frame)
	GhostStream = "GhostStream", -- UnreliableRemoteEvent S->each (HuntWire frame)
}

-- Section 6.2, in table order.
Protocol.PlayKinds = {
	"Launch",
	"GateReturn",
	"Flip",
	"FlipHit",
	"BumperHit",
	"PostHit",
	"Bump",
	"SlingHit",
	"LaneRoll",
	"RampEnter",
	"KickbackFire",
	"EyeEnter",
	"EggCrack",
	"NestExit",
	"Drain",
	"Rescue",
	"RevealRequest",
	"GhostCatch",
	"PotionTouch",
	"RexBonk",
	"GiantTouch",
	"LanternUse",
	"Input",
	"Resync",
}

-- Section 6.3.
Protocol.HubActions = { "Profile", "Play", "Lobby", "Buy", "Equip", "SetCompanions", "ClaimStreak", "Invite" }

-- HubResult.reason values.
Protocol.HubReasons = {
	"Busy",
	"NotLoaded",
	"InGame",
	"Locked",
	"Owned",
	"NotOwned",
	"TooPoor",
	"Unknown",
	"BadArg",
	"NotClaimable",
	"Wait", -- rev 4: no round to enter now (HubResult.nextAt = the next round start, server time)
	"Entered", -- already entered this round (no fresh balls)
	"InRound", -- only in the lobby (ability equip)
}

-- Section 6.4: every server -> client event name.
Protocol.Events = {
	"GameStart",
	"BallReady",
	"BallSave",
	"GameOver",
	"FossilsEarned",
	"GameState",
	"ScoreUpdate",
	"LaneState",
	"LaneLit",
	"RoarComplete",
	"SkillShot",
	"RampRun",
	"KickbackArmed",
	"ExtraBall",
	"NewBest",
	"BallReset",
	"Impulse",
	"GhostReveal",
	"GhostFlee",
	"GhostFade",
	"GhostGone",
	"GhostCatch",
	"Assist",
	"IndexNew",
	"CompanionSparkle",
	"CompanionChirp",
	"SquadMatch",
	"MasteryStar",
	"LureSpawn",
	"ServerBanner",
	"RexReveal",
	"RexLunge",
	"RexRespawn",
	"Gulp",
	"GulpSpit",
	"RexBonk",
	"RexRescue",
	"PotionSpawn",
	"PotionGrow",
	"PotionShrink",
	"PotionMegaGrow",
	"PotionDenied",
	"SizeWarning",
	"SizeEnd",
	"GiantShove",
	"Shoved",
	"NestEnter",
	"NestDenied",
	"EggCrack",
	"CyclePhase",
	"SurgeStart",
	"SurgeEnd",
	"RampageWarning",
	"RampageStart",
	"RampageEnd",
	"MedalEarned",
	"CycleEnd",
	"Podium",
	"CrownAppear",
	"CrownGain",
	"CrownLost",
	"CrownSteal",
	"CrownShield",
	"FriendBoost",
	"Profile",
	"ShopUnlocked",
	"IndexSkinUnlocked",
	"StreakClaim",
	"ChallengeTick",
	"ChallengeDone",
	"ChallengesAllDone",
	"LanternGain",
	"LanternUse",
	"OnboardStep",
	"AfkOn",
	"AfkOff",
	"TutorialAck",
	-- rev 4 (contract 16)
	"RoundStart",
	"RoundEnd",
	"RoundResults",
	"BallLost",
	"PlayerOut",
	"OpenPanel",
	"PlayPad",
	"RexLoss",
	"Knockout",
	"GhostCallout",
	"RoundBoard",
}

-- Fossil line ids in hub order (= Content.Hub.Lines keys) and the "also earned" extras.
Protocol.FossilLineIds = {
	"Score",
	"Catches",
	"Assists",
	"RexBonk",
	"Squad",
	"FriendBoost",
	"FirstGame",
	"Welcome",
	"Minimum",
	"Total",
}
Protocol.FossilExtraIds = { "Medals", "Stars", "Eggs", "Podium", "Challenges", "Streak" }

export type HubReason =
	"Busy"
	| "NotLoaded"
	| "InGame"
	| "Locked"
	| "Owned"
	| "NotOwned"
	| "TooPoor"
	| "Unknown"
	| "BadArg"
	| "NotClaimable"
	| "Wait"
	| "Entered"
	| "InRound"

export type NextGoal = {
	kind: "Shop" | "Afford" | "Index" | "Mastery" | "Medal" | "Best",
	itemId: string?,
	entryId: string?,
	star: number?,
	n: number?,
	medal: string?,
	owned: number?,
	best: number?,
}

export type ChallengeView = {
	id: string,
	progress: number,
	target: number,
	done: boolean,
	reward: number,
	diff: string,
}

export type StreakView = {
	day: number,
	total: number,
	claimable: boolean,
	nextDay: number,
	nextReward: { fossils: number, lanterns: number?, rareLure: boolean? },
}

export type UnlockedView = {
	shop: boolean,
	streak: boolean,
	invite: boolean,
	challenges: boolean,
	lantern: boolean,
	cycleBar: boolean,
	autoReplay: boolean,
}

export type ProfileView = {
	fossils: number,
	best: number,
	gamesPlayed: number,
	dataSaves: boolean,
	index: { [string]: number },
	stars: { [string]: number },
	companions: { string },
	squadPct: number,
	owned: { [string]: boolean },
	equippedOrb: string,
	equippedTrail: string,
	equippedAbility: string, -- rev 4: "" = none
	lanterns: number,
	streak: StreakView,
	challenges: { ChallengeView },
	challengesResetAt: number, -- server time
	nextGoal: NextGoal,
	friendBoostPct: number,
	unlocked: UnlockedView,
}

export type HubResult = { ok: boolean, reason: string?, profile: ProfileView?, nextAt: number? }

export type FossilLine = { id: string, amount: number, count: number?, pct: number? }

export type FossilsEarned = {
	lines: { FossilLine },
	extras: { FossilLine },
	total: number,
	balance: number,
	companionsEarned: number,
}

return Protocol
