--!strict
-- Audio asset IDs for Rock Tycoon (owner: audio-composer; plan in design/audio.md).
-- The drop sounds (Plink .. Supersize) are game 002's group-owned original uploads, unchanged (owner: keep 002's drop noises).
-- Rock Tycoon's own sounds (Main, Mine .. ElemVoid) come from games/005-rock-tycoon/audio/compose.py. Whoosh came from 001.
-- 0 = not uploaded (lib/Sfx stays silent).
return {
	Music = {
		Main = 71136970034279, -- calm plot loop, 92 BPM C major, 63 s (002's Main was 137744992984833)
		Deep = 121820690534991, -- from the Magma Vent unlock on: A minor, 100 BPM, 58 s
	},
	-- Per-area ambience beds: seamless 24 s loops, play Looped at about 0.12 under the music.
	Amb = {
		Cave = 102355858036746, -- Crystal Cave: drips
		Magma = 114882847309667, -- Magma Vent: rumble and bubbles
		Diamond = 74349371153970, -- Diamond Core: glassy drone and twinkles
	},
	Sfx = {
		Mine = 79318487597954,
		MineCrit = 85460474994637,
		RockBreak = 92107014364394,
		BackpackFull = 101852495605615,
		TankLoad = 83497772965774,
		Smelt = 115568538390985,
		Gate = 73441725614524,
		BeltHum = 80355056741133, -- 2 s seamless loop (Looped, volume <= 0.15)
		PadBuy = 120234201192665,
		AreaUnlock = 77830124358044,
		Rebirth = 130613912623528,
		RichRocks = 111781855864735,
		DoubleSmelt = 71245637300577,
		GoldHour = 114696983611888,
		ElemWater = 127419543817869,
		ElemFire = 135525570323952,
		ElemSpark = 127384246993228,
		ElemVoid = 88642120089622,
		Plink = 74800002678038,
		Glug = 98474006082394,
		Chime = 79314557151425,
		Shimmer = 91027406033513,
		Whoosh = 108235262990383,
		Riser = 133132788635934,
		BinSoft = 107268866554730,
		BinTwo = 84171793413444,
		BinTriad = 135083564070456,
		BinBig = 80751400648361,
		Sparkle = 110860467382996,
		Slam = 94200610351678,
		CoinRoll = 88743844504462,
		Fanfare = 92851803759170,
		Bell = 103438071991451,
		Arpeggio = 117321629646992,
		TicketRain = 134585106420283,
		SlideWhistle = 81011452735640,
		Whump = 126876934408197,
		LevelUp = 140320537600067,
		Unlock = 109202585661570,
		Buy = 127273950766564,
		Deny = 112606429071080,
		Click = 137329164250190,
		Now = 78282645290478,
		Siren = 85752112226465,
		RingPass = 128528933853601,
		FloorUnlock = 89586449532942,
		JumpPad = 85300075794000,
		Treadmill = 120784592826658,
		Lift = 71407231379675,
		JumpingJack = 88775139893330,
		AbilityActivate = 137226921688887,
		FeverStart = 118901304895829,
		GoldenHourStart = 101911481544661,
		Supersize = 126883082698065,
	},
}
