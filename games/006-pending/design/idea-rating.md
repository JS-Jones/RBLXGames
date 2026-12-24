# Idea rating: Pigeon Post Panic! (game 006)

## Try 2 (current pitch)

Rated as a fresh pitch on its core loop and hook. The Kit supplies rounds, lobby, shop, currency, collection, boards,
daily, milestones and prestige. The benchmarks are the same as for try 1: steal-and-bank loops (Steal an Egg, Steal a Brainrot), Escape-style
"get back before X" races, territory/paint arenas, and flight and "be an animal" games. Following my try-1 notes earned
no points. What counts is whether the game would be better, and what new problems the changes bring in.

| Score | /10 | Evidence |
|---|---|---|
| Popularity | 7.5 | "Every delivery splashes the house in YOUR colour" plus a half-grey, half-colour town reads in 2 s and is the most screenshot-able thing in the pitch, and "my colour is everywhere" is a friend brag. It's capped by the flying-and-aiming skill wall on phones and a delivery frame that isn't a trending search. |
| Addictiveness | 8 | Now there's a visible greed number, a rush order, a contested jackpot twice a shift and a rain race where unbanked work washes away live. That's real "one more trip" tension with a climax. Repaint churn and a hit that punishes twice could make it feel futile instead of tense (see risks). |
| Originality | 8 | Territory painting exists (paint arenas, Splatoon-likes), but paint that stays wet until a pigeon courier gets home, then washes off in the rain, is a fresh combination where the art style is the mechanic. |
| **Overall** | **7.8** | A clearly better game than try 1: the art style, the goal ("make it home") and the jackpot now serve one loop. What keeps it under 9 are rule problems you can fix on paper (two ways to lose paint, dry paint that doesn't protect anything, a Golden Parcel that can decide the shift) and a solo mode that depends on how good the bot is. |

**Pick check:** A is still the right pick. B and C stay at about 5. No hybrid beats A.

### New problems try 2 introduces
- **Wet/dry rule clarity.** The core rule ("wet until you get home, the rain washes wet paint") is clear. But a hit also washes your
  wet houses, so paint has two ways to vanish, one of them sudden and off-screen. A kid who loses 4 houses to a hawk they
  didn't see won't know why. Wet and dry must also be told apart at a glance from 200 studs: drips and a gloss versus matte.
- **A hit punishes twice, and it lands on the leader.** The hawk dives at the biggest bag. Losing the parcels, the wet houses
  and the tip, all at once, is a triple loss aimed at the player who's having the most fun. Producer correction 3 already
  suspects this. I'd decide it now rather than at the playtest: spare the paint.
- **Repaint churn makes drying meaningless.** 40% of orders land on rivals' houses, dry or not, so banking secures tips but not
  territory. On a full server your dry houses get repainted while you're at home loading, and the board just churns until
  the last 45 s decide it. "I went home and still lost them" is the frustration this rule creates.
- **The Golden Parcel can decide the shift by itself.** A whole street, painted **dry**, at 0:45 is a huge, risk-free swing
  that skips the make-it-home tension right at the climax. It's a good comeback, but it may make the other 3 minutes feel pointless.
- **Two scores.** The bag number is tips (currency), while dry houses decide Pigeon of the Shift. These usually line up, but the
  HUD and the results screen must say which one wins.
- **Solo depends on Gerald.** "Simple rooftop-line flight, no physics" risks a bot you can't bump, steal from or beat. Then
  solo is a lonely chore with a thief. Gerald must play by the same rules: his stack can be stolen, the hawk hunts him, and his paint gets wet.
- **M1 size.** It's still about 14 systems (town, flight weight, chute, live orders, ring and homing, 3 paint states, bank,
  hawk and scramble, dash-steal, slippers, rain, Gerald, granny, Golden Parcel), plus Producer correction 2's "house count set to match the
  server size", which means a variable map. Don't do that: build one map (about 24 houses for 8 players) and scale only the open orders.

### What would make it a 10 (ranked by impact; core, hook and twist only)
1. **Only the rain washes paint.** A hit costs you only the scramble: your parcels tumble out and can be grabbed, and your wet houses stay wet.
   Paint has one enemy, the rain, so the rule fits in a sentence and the hawk stops being a triple penalty. Show "5 WET"
   next to the bag number so the risk you're carrying is one glance. This cuts a rule (the wash-on-hit and the reopen-at-same-tip logic).
2. **Make drying protect something.** A house you just dried can't get a rival order for 20 s, and rival-house orders go to the
   **paint leader's** houses first, wet ones before dry ones. Banking then always feels like securing your work, the
   leader becomes a visible target (put the M2 crown on the paint leader in M1; it's one overhead tag), and the trailing players
   always have orders that hurt the leader. Change the 50/40/10 split to "grey first, then the leader's".
3. **Golden Parcel paints wet, not dry.** It paints a 3-4 house street in your colour, but **wet**: the carrier still has to make it home,
   glowing, with the hawk and every rival on them. The second gold at 0:45 then *is* the rain race, and that's the clip, instead of a
   free win. No new scope, just a flag.
4. **Gerald plays by the same rules.** His stack can be dash-stolen, the hawk hunts him, and his paint is wet until he reaches the pocket (so
   solo players can watch him get caught by the rain). Show a solo race on the HUD ("YOU 7 : GERALD 5") and a personal best ("Best: 31% of town")
   on the results. This makes solo a real match against a character, not a thief you can't touch.
5. **One winner number, and a trimmer M1.** Pigeon of the Shift stays houses, and the payout adds a bonus per dry house at the whistle,
   so tips and territory never disagree. Keep the M1 granny to one crumb cloud with no AI. Slippers only for a missed yard; a
   late rush just expires, because that's one less loss source. Fixed map (see M1 size above).

### Black and white (re-checked)
Try 2 now does what I'd want: warm cream and ink, never mid-grey; colour as the reward; and store art that's at least half colour.
The art-director must make wet versus dry readable without relying on colour alone: a glossy drip outline versus matte, so the
black-and-white base still does work for colour-blind players.

## Try 1 (superseded)

| Popularity | Addictiveness | Originality | Overall | What held it back |
|---|---|---|---|---|
| 6.5 | 7 | 7.5 | 6.9 | Black and white was decoration, rewards were fixed with no jackpot, 12 fixed addresses became a chore, and M1 had five multipliers and four ways to lose parcels. |

## Lessons
- A distinctive art style rated as "spice" should become a mechanic (colour as progress or reward), or it costs clicks for nothing.
- Every push-your-luck loop needs one contested, variable jackpot per round; deterministic tips alone don't make "one more".
- In a bank-or-risk loop, banking must secure something rivals can't take straight away, and unbanked progress should have one clear enemy; a second, sudden way to lose it reads as unfair.

Sources: [Bloxodes, Roblox in November 2026](https://bloxodes.com/stats/reports/roblox-november-2026),
[creation.dev, trending Roblox genres 2026](https://www.creation.dev/learn/trending-roblox-game-genres-2026)
