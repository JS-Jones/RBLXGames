# Build rating, round 1: Mega Ball Drop (Saved v61, slot 2)

## Re-rate (Saved v64+, 128/128 tests)
| Score | /10 | Was | What moved it |
|---|---|---|---|
| Popularity | **7.5** | 7 | The new icon finally sells the hook: an avatar holding a giant ball overhead, the lit machine behind, and ×1,000. It's readable at phone size. Overhead tags and the plaza wall (Biggest Drops, Highest Floor, Supersize) give players something to show off and some social proof. Still co-op only, and the boards still look the same on every floor. |
| Addictiveness | **8** | 8 | Unlimited Supersize removes the hard end, and the tier is now visible over every player's head, which gives a long-term chase. It holds at 8, not 8.5, because of the cost cap below. |
| **Overall** | **8** | 7.5 | Gaps 1, 2 and 4 are closed. The core loop was already at 8+. |

**New issue: the prestige cost stops growing** (owner: game-designer). `Formula.supersizeCost` clamps at `CostCap = 2^52`. With Base 5e9 × 5^S, the cost stops rising at about S9, while the bonus (1 + 0.5S) keeps growing.
- Late Supersizes get cheaper and cheaper relative to income, so the chase flattens into a quick tier farm.
- **Fix:** once costs are near the cap, switch to a slower-growing currency measure (for example a tier requirement such as "reach floor N"), or make the bonus diminishing (×1.1 per tier) past S9.
- Separately, the ball colour stops changing after S5 (`BallTier = min(S, MaxTier)`). Add 3-5 more tier colours (a prism or animated look) so high tiers still look different on the ball.

**Remaining gaps (ranked):**
1. **Per-floor peg tints** in the gem colour, with round pegs (gap 3, world-builder). This is now the biggest visual lever: it would make the storm and the thumbnails pop, and make every new floor feel new.
2. **The prestige cost and tier visuals** above (game-designer, then ui-engineer).
3. **Plain buildings and a small plaza** (gap 5, world-builder): neon windows or signage, or swap them for trees.

The Robux items aren't scored here (the owner handles monetization). They don't change the rating, though no paid random rewards should be added later.
**Expected:** fixing gap 1 above → about 8.5 overall.

---

Rater: game-rater. Sources:
- Docs: owner-notes.md (binding), sheet rev 8/9, decisions.md, round-1.md, round-4-qa.md (v56 re-run)
- Images: store/icon.png and thumb_1-3, renders (hero, hero_alt, iso, play_*, summit, showcase/)
- Code and audio: audio.md, and a skim of src/ (Config, Content, Boards, the client modules)

Monetization is out of scope (owner).
Benchmarks: top Roblox simulators (strength and carry sims, rebirth sims) and incremental drop/luck games.

## Scores
| Score | /10 | Evidence |
|---|---|---|
| Popularity | **7** | A clear title. thumb_1 sells the hook in 2 s (a carried stack, a gold storm, ×1,000), and the 10-floor neon tower is a strong landmark. The icon is a generic ball with no character or tower. The board and the world look samey (see the gaps). Co-op only, by the owner's choice, so there's less "come fight me" friend pull. |
| Addictiveness | **8** | A tight 18-42 s loop with no dead time. The pour sweeps while the rail moves, so every trip has an aim decision (it pays 1.37× on average). Every hit scores with a chained plink. The jackpot comes 1 in 25-40 on timed trips, a strong variable reward. There's a cheap upgrade in the first 0.4 min, a gap of 80 s or less between new things, plus quests, daily rewards, events, FEVER and Supersize. |
| **Overall** | **7.5** | The concept was rated 8. The build delivers the loop and the fall almost fully. It stays short of 8+ because of the endgame ceiling, visual sameness and the icon, not the core. |

Compared with the idea (8): the owner's changes (co-op only, no hazards, no collection) removed some PvP and collection pull. Floors you buy, the height map and the gem rings put some of that back as a vertical goal. The net effect is about neutral.

## Strengths
- **The fall is the product, and it's finished.** The vignette builds in stages, combo rungs and the pentatonic plink chain climb, and the slam flash, the jackpot freeze and the cup dash make an excellent 5 seconds. That's the clip.
- **The goal is legible.** "Reach Star Summit" is shown by the tower itself, the height map, gates with prices, and a sky that turns to space as you climb. Kids understand "go higher" instantly.
- **Readable aim without fake randomness.** The ring markers, the sweep band and the HOME ×3 lane are the twist, and it's real mechanics, not decoration.
- **Shared-machine spectacle.** Other players' skinned balls rain down while you climb, and jackpot fountains make social proof.
- **Robust.** 127/127 real-server tests pass, all remotes are spam-safe, and there are no softlocks.

## Gaps to 10 (ranked by impact)
1. **There's a hard endgame ceiling** (owner: game-designer). `Config.Supersize.MaxTier = 5`, and the Summit is reachable in 2.5-4 h. Top rebirth sims never cap.
   - **Fix:** make Supersize unlimited, using the same 5^S cost curve with ×(1+0.5S) value.
   - Show the tier on the player: a BillboardGui badge, and a carried ball that gets visibly bigger or a different colour per tier.
   - The Supersize top-10 board then becomes the long-term chase.
2. **The icon doesn't sell the game** (owner: Producer, store_art). The ball reads as a billiard ball or an ornament; the tower and the player aren't in it.
   - **Fix:** show an avatar holding a giant glowing ball overhead, the neon tower behind, and the ×1,000 badge.
   - Re-crop thumb_1's composition to 512x512 as a baseline. The icon decides click-through more than anything else.
3. **The boards look samey** (owner: world-builder). About 90% of the elements on every floor are identical cyan bars, so floor 7 looks like floor 1 in the renders. The gem rings carry all the per-floor identity.
   - **Fix:** tint each floor's pegs to its ring's gem colour (emerald, ruby, sapphire...) in Neon.
   - Make pegs short round cylinders instead of bars.
   - Give the new element on each floor a bigger, brighter silhouette.
   - The storm then lights up a rainbow tower, and every new floor feels like a reward.
4. **There's no status on the player** (owner: ui-engineer). In the plaza nobody can see who reached Star Summit or Supersized.
   - **Fix:** an overhead tag showing the top floor name and the Supersize tier, in the floor's gem colour.
   - A world leaderboard wall by the Pile with Highest Floor, Supersize and Best Drop. The boards exist in `Boards.luau`; surface them in the world, not only in the HUD.
5. **The world around the tower is bland** (owner: world-builder). The iso and hero_alt renders show plain blue boxes as buildings on flat green, and the plaza is small next to the tower.
   - **Fix:** give the buildings neon window strips or arcade signage in the palette (or cut them for trees).
   - Widen the plaza, and put the Pile, gym and shop under one lit arcade canopy.

**Quick wins (under half a day each):** 2 (the icon), 1 (lift the tier cap and add the badge), 4 (the overhead tag; the board data already exists). Gap 3 is mostly a colour and shape pass in the peg builder.
**Risk:** the rev 8 HUD (height map, GOALS, tooltips) has had only code review plus the owner's spot check. A real mobile check would protect the onboarding score.

**Expected:** gaps 1, 2 and 4 → about 8. Adding 3 and 5 → about 8.5.

## Lessons
- **The endgame must be uncapped.** A sim with a fixed prestige cap has a visible end. Make rebirth tiers infinite and show the tier on the avatar.
- **Each tier of progression needs its own look** (colour or shape), or players stop noticing it in the renders and in play.
- **Make the icon from the best thumbnail moment,** with a character holding the hook. A lone object rarely gets clicks.
