# Idea rating: Cliff Drop Tycoon (game 005)

Rated on the core loop and hook, against top Roblox tycoons and sims (button-chain tycoons, ore-to-machine, plinko).
Kit v2 is assumed to supply the shop, collection, boards, prestige, events, daily rewards and offers.

## Try 1 (superseded): overall 7 (popularity 7, addictiveness 8, originality 6)
- **What held it back:**
  - Mining could become a chore.
  - Deeper boards meant longer drops.
  - Boards on different faces of a ring hid the neighbours from each other.
  - The dive was optional, so it read as a gimmick.
- **My 5 fixes:** tap-to-balls in 3 s or less, Ride the Drop, drops capped at 6-8 s, one curved cliff, jackpot bins.
- **The pick was right:** candidate 2 (eruption) has dead time and invites stealing; candidate 3 (dig) blows the part budget and makes mining a chore.

## Try 2: scores
| Axis | Score | Evidence |
|------|-------|----------|
| Popularity | **8** | The thumbnail has a story kids get in 2 s: "a kid riding a waterfall of gold balls toward a ×100 bin". It's a tycoon plus plinko in a top genre, with neighbours' boards and riders always in view, and server toasts for depth, jackpots and Avalanche to show off. Short of 9 because the title "Cliff Drop Tycoon" still sells the old, passive idea, and nothing pulls friends in mechanically. |
| Addictiveness | **8** | The rewards are dense: a 15% crit when mining, Geodes, a sliding jackpot bin and cracking pegs in every drop, and a "ride or mine?" call on every pour. The capped drop length keeps the loop fast as the board deepens. Short of 9 because riding is pure upside (funnel rails guarantee at least ×2), so there's little mastery or tension in the ride itself, and the first session has a lot of systems to take in. |
| Originality | **8** | "Ride your own production line" is a mechanic I don't know of in any Roblox tycoon. It turns the factory's output into a skill moment. The parts around it (ore, button pads, plinko bins) are familiar, but the core is fresh. |
| **Overall** | **8** | It now matches 002's idea score, with a stronger long-term gradient (depth to the Vault, then Avalanche) and a true signature mechanic. It reaches 9 or more if the ride has skill and pulls in friends (below). |

## Ride the Drop: M1, as a lean version
Put it in **M1 (the core playtest)** as the lean version below. Keep the cave in M2.
- **Why M1:** the ride is the hook, the thumbnail and the twist. Testing the core playtest without it would mean the owner judges a me-too tycoon, and the risk is exactly why it should be tested early.
- **Lean version:**
  - the RIDE pad, server knockback pegs and funnel rails, left/right steering (touch arrows), the bin multiplier and the Cliff Lift;
  - no rider-only rings and no cave.
- **Fallback:** if the ride fails 2 honest fixes, run Gate C without it and flag it to the owner. Don't stall M1.

## Top 3 remaining make-it-a-10 points (ranked by impact)
1. **Give the ride skill and tension, not a guaranteed ×2.**
   - Rider-only gold rings build a **combo meter** (each ring adds ×0.5 to the landing multiplier), so good steering visibly beats lazy steering.
   - Make the outer bins ×1 (no penalty, just nothing extra) so aim matters, and the sliding jackpot bin becomes the thing riders chase.
   - That gives a mastery curve and the near-miss feeling, which are what make players want "one more ride".
2. **Make friends part of the ride (an invite pull).**
   - Anyone may hop into a neighbour's pour from that plot's RIDE pad, as a "guest rider".
   - The owner's pour gets +×1 per guest who lands, and the guest earns a share.
   - Add a "Ride with a friend: ×2" invite prompt (Kit Invites).
   - This is co-op, with no stealing and no new system, and it turns visible neighbours into a reason to bring friends.
3. **Pace the first session's reveals and align the name.**
   - The first 60 s already has mining, a crit, the forge, a drop, a pad and a ride. Hold back Geodes, Mother Lode, FEVER and the Collection until about 3, 5 and 8 min, each with one HUD callout, so nothing competes with the ride.
   - Consider a title that sells the twist (for example "Ride the Drop Tycoon"), and make the ride the thumbnail's focal action.

## Watch-outs for pre-production
- **Pacing (002 rule):** first Extend Down by about 1 min, zone 3 by about 10 min, Gold Valley at about 60-90 min.
- **The pad path:** all buttons are on the summit, so group the pads by zone with a "next" arrow.
- **Every peg collides:** jackpot bins, cracking pegs and rider rings must all pass 002's sim collision test.
- **Mobile:** the steering arrows and the HUD must never overlap on any device (owner rule).
