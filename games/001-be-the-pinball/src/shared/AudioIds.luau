--!strict
-- Audio asset IDs for Be the Pinball: Ghost Rex (owner: audio-composer). 0 = not uploaded or approved yet;
-- lib/Sfx stays silent for 0. Keys, pitches, volumes and fallbacks: design/audio.md.
-- All files are original synth renders from audio/compose.py, uploaded 2026-12-07 (group-owned).
return {
	Music = {
		Calm = 84662087226994, -- MUST
		Rampage = 106904447210030, -- SHOULD
	},
	Sfx = {
		-- MUST
		Reveal = 117713843285912,
		Anticipate = 131960590386947,
		Ding = 124363942594324,
		Flip = 79172735061189,
		Catch = 104704472056606,
		Drain = 112631394349226,
		Roar = 111248337120372,
		Potion = 106518026114393,
		Sting = 106266442011568,
		-- SHOULD
		Rumble = 112621901332764,
		Whoosh = 108235262990383,
		Chime = 136979302623236,
		Podium = 73919744059030,
		GameOver = 133198584163784,
		-- COULD
		SurgeRiser = 79765977490101,
		NewBest = 107465931343079,
		EggCrack = 76793023060730,
		Lantern = 123210377671192,
	},
}
