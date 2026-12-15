--!strict
-- Audio asset IDs for Don't Shoot the Pigeons! (owner: audio-composer; design/audio.md). Group-owned, original
-- synth audio (audio/compose.py). 0 = not uploaded (lib/Sfx stays silent). Click, Buy, Error, Whoosh reuse game 002/001
-- assets; Coin/Score/Results/Claim/Found are kit-name aliases of this game's sounds.
return {
	Music = {
		Lobby = 73467409007471,
		Match = 78660037382265,
		MatchFinal = 115712319883715,
	},
	Sfx = {
		Hover = 133044251572610,
		Equip = 97947514440191,
		Ready = 80891005245932,
		Hint = 126049680659080,
		Tick = 88133893425041,
		Go = 114949978709531,
		YouTurret = 114012072079960,
		Draft = 110010060730774,
		CardDeal = 100772735321795,
		CardFlip = 96454372505338,
		CardFlipEpic = 129395485723147,
		Legendary = 85012320577975,
		CardPick = 71457363349527,
		Reveal = 126583407106240,
		Recap = 126432480740818,
		Siren = 97150607473342,
		GateDrop = 136113483798225,
		Alarm = 112746073876385,
		Sweep = 99117374867786,
		Crossed = 130858962552043,
		Crumb = 81941536281019,
		Win = 85277827503785,
		Lose = 78311388387670,
		Flap = 115200946124750,
		Coo = 99747256390951,
		Poof = 73026603585790,
		PoofYou = 89386509618893,
		Dash = 135010724060339,
		ShieldPop = 132213665897691,
		PoopThrow = 82812383860151,
		Splat = 71454408064256,
		Ability = 136713695212894,
		AbilityMove = 126573071514634,
		AbilitySneak = 97215285626606,
		AbilityShield = 82190240436473,
		AbilityParty = 120901934448913,
		Fire = 127761759831742,
		ShellWhoosh = 98965834738252,
		Thud = 117008160066201,
		DomeBonk = 106946387259709,
		PartyHorn = 109093069975493,
		HitPoof = 85071687906241,
		HitPop = 89143760889748,
		Targeted = 130662465424699,
		Ping = 112970583848781,
		Servo = 104202262742535,
		AbilityTurret = 138010031478966,
		AbilityJam = 126261695177976,
		-- reused (game 002 / 001, Approved)
		Click = 137329164250190,
		Buy = 127273950766564,
		Error = 112606429071080,
		Whoosh = 108235262990383,
		-- kit-name aliases
		Coin = 81941536281019, -- = Crumb
		Score = 81941536281019, -- = Crumb
		Results = 126432480740818, -- = Recap
		Claim = 127273950766564, -- = Buy
		Found = 129395485723147, -- = CardFlipEpic
	},
}
