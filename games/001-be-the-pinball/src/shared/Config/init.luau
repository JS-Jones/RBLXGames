--!strict
-- Config: every tunable number for Be the Pinball: Ghost Rex (GDD section 24; layout in design/contract.md).
-- Read as `Config.<Section>.<Key>`. The sections live in two files so the two gameplay-engineer work packages never
-- edit the same file:
--   TableTuning (WP-Table): Table, Ball, Physics, Flipper, Nudge, Bumper, Sling, ShrinkKickMult, Plunger, Game, Roar,
--                           Ramp, Nest, Camera, Net
--   MetaTuning  (WP-Server): Potion, Eggs, Rarity, Species, SpeciesOrder, Ghost, Rex, Reveal, Cycle, Crown, Social,
--                           Economy, Index, Pity, Shop, Streak, Challenges, Lantern, Onboarding, Afk, Validation, Data
-- This init file only re-exports; it is owned by WP-Server. A new section needs one line here.

local T = require(script.TableTuning)
local M = require(script.MetaTuning)

local Config = {
	-- WP-Table
	Table = T.Table,
	Ball = T.Ball,
	Physics = T.Physics,
	Flipper = T.Flipper,
	Nudge = T.Nudge,
	Bumper = T.Bumper,
	Post = T.Post,
	NestSkull = T.NestSkull,
	Sling = T.Sling,
	ShrinkKickMult = T.ShrinkKickMult,
	Plunger = T.Plunger,
	Game = T.Game,
	Roar = T.Roar,
	Ramp = T.Ramp,
	Nest = T.Nest,
	Camera = T.Camera,
	Net = T.Net,
	OutlaneGate = T.OutlaneGate,
	-- WP-Server
	Potion = M.Potion,
	Eggs = M.Eggs,
	Rarity = M.Rarity,
	Species = M.Species,
	SpeciesOrder = M.SpeciesOrder,
	Ghost = M.Ghost,
	Rex = M.Rex,
	Reveal = M.Reveal,
	Cycle = M.Cycle,
	Round = M.Round,
	Abilities = M.Abilities,
	Pvp = M.Pvp,
	Crown = M.Crown,
	Social = M.Social,
	Economy = M.Economy,
	Index = M.Index,
	Pity = M.Pity,
	Shop = M.Shop,
	Streak = M.Streak,
	Challenges = M.Challenges,
	Lantern = M.Lantern,
	Onboarding = M.Onboarding,
	Afk = M.Afk,
	Validation = M.Validation,
	Data = M.Data,
}

return Config
