# Genre checklist: Coo & Carry (studio/genres/trading.md + the simulator.md ladder items)

## Trading: core conventions
- [x] Makes/wants at a glance: town signs, pile size (cheap) and want bubbles (pays), town colour masses (gdd 5, style.md).
- [x] Prices move per unit and regrow (piles 180 s, bubbles 150 s); per-unit price shown before FILL (gdd 5).
- [x] One-tap FILL; selling is automatic on the Post Chute (gdd 5).
- [x] Several routes: each good has an adjacent buyer and a far buyer paying x1.35 (gdd 5, route table gdd 3).
- [x] Solved route broken by Market Flash (90-120 s) and the Big Order (8 min) (gdd 5, 12).
- [x] Visible risk: low sky safe/slow (76 % of high-sky earnings) vs high sky x1.60 with hawks and snatchers; the Cloud Line is shown 4 ways (gdd 3, 9).
- [x] Each Satchel tier raises coins/min, proven in the worked table and economy.py (gdd 6).
- [x] Second career: person-to-person mail with parcels, tips and arcs; letters-first earns 90 % of a trader (gdd 6-7).
- [x] Impact cap 30 units per player per 60 s, parcels count toward it; [4B] personal impact sticks 60 s (gdd 5, 7.2).

## Trading: feedback and readability
- [x] Gold best-buyer ring with "+profit", red letter diamond, ON THE WAY + chip (gdd 5, 7.1).
- [x] Crate-by-crate "+11" pops and ka-ching down the chute (gdd 5).
- [x] The wobbling crate tower is visible to all; the top crate glints in the high sky (style.md).
- [x] Flash and Big Order announced with timers; the Big Order has a gold beacon and tally (gdd 5, 12).
- [x] Readable cues: pile/bubble sizes, the hawk ring telegraph (hawks appear behind and above, off screen, then warn), the snatch glint, the shifty eye (gdd 9, 10).

## Trading: difficulty and fail states
- [x] Cargo can be lost (hawks, Snatch, sea); coins, upgrades and roost never (gdd 9, 10, 16).
- [x] Fledglings (until Satchel II and 10 min) can't be snatched; no hawk dives on new players for 3 min (gdd 9, 10).
- [x] Bot proof: economy.py (tiers, sky, careers, pacing, busy server) (gdd 6).
- [x] No softlock: letters pay with an empty satchel, so a broke bird always earns (gdd 7.2).

## Trading: multiplayer
- [x] Shared piles and bubbles for everyone (gdd 5).
- [x] Snatch counterplay: the target's DASH (even on cooldown) makes the snatcher Dizzy and pops its crate; the snatcher must carry 3+ (gdd 10).
- [x] Anti-farming: 5-min pair cooldown, victim-wide Ruffled 45 s, NPC loot sells at 70 %, no snatch board; [4B] Second Copy pays no postage (gdd 7.3, 10).
- [x] Big Order need scales 18-60 for 1-8 players; NPCs deliver too (gdd 12).
- [x] Solo: 3 NPC Postbirds trade from real piles and get hit by hawks (gdd 11).
- [x] Cargo, tiers and arcs saved; mobile FLAP / DASH / HOME / FILL / TAKE buttons (gdd 4, 17).

## Simulator ladder items (simulator.md)
- [x] First upgrade affordable fast: Satchel II at ~4.6 min (the first trip pays in ~1:20) (gdd 6).
- [x] Always one visible next goal: next Satchel/Wings/Roost cost on the HUD; [4B] Postmaster's Jobs (gdd 1, 6).
- [x] Stats visibly change play: a bigger tower, faster wings, extra leg tubes, the roost model (gdd 6).
- [ ] Rebirth/prestige: N/A in M1/4B; a 4-hour ladder plus arcs carries the long loop. Revisit in M2.
- [x] AFK station: [4B] Sorting Desk at the roost, capped (gdd 1). N/A in M1 (the economy is flying).
- [x] Big numbers formatted (Content uses pre-formatted {coins}); level-up pops via Kit Feedback.
- [x] Upgrade panel now → next and cost (Kit Shop booths); tooltips stay until dismissed (Content.Tooltips).
- [x] Progress shown: altimeter bar (style.md); [4B] Kit ProgressMap for the Satchel ladder.
- [x] Cosmetics visible to others: towers, roosts; [4B] skins and trails.
- [x] Motion never freezes: perching is optional to leave, reading never locks you, delivery is a fly-through sill zone (gdd 4, 7.3).
- [x] Clean traversal: soft EdgePush only, no invisible walls on routes (gdd 3).
- [x] Pacing targets measured by a bot (economy.py; QA re-measures in game).
- [x] Saving safe: Kit Data autosave + on leave + BindToClose (gdd 16, 17).
- [x] Shared server events: Market Flash and the Big Order (gdd 5, 12).
