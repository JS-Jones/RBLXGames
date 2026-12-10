# Build rating, round 1: Mega Ball Drop (Saved v61, slot 2)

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
