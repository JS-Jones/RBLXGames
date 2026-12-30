# Game 007 plan: Lazy Spud: Fork the Cake (waiting for your approval)

Nothing is built yet. This covers the game first, then how we'd make it.

# Part 1: The game

**The pitch:** you're Spud, a couch potato who sat so long he grew roots into his chair. Mum keeps hiding the cake. You have one giant, wobbly fork. Drag the cake to your mouth and don't drop it. Single player.

**Idea rating: RATING**

**The story:** Mum leaves notes: "GET UP AND GET IT YOURSELF." Spud can't, he's rooted. In the attic waits Great-Grandspud's legendary Midnight Cake. Whoever eats it without standing up may finally nap, and sprout. The story is told only through Mum's short notes and things you see in the rooms.

**The loop**
- **15 seconds:** hook the cake, drag it past the trap, chomp. Drop it and it splats, you lose it and your streak, and Mum writes "I SAW THAT."
- **A few minutes:** deliver enough cakes and Mum wheels you to the next room. The trap there gets worse as you go.
- **20 to 25 minutes:** reach the attic for the Midnight Cake. It has 3 candles, and each drop blows one out. Lose all three and you deliver a few more cakes to try again.

**Five rooms, one trap each:** Kitchen (sticky jam), Hallway (sleeping dog), Laundry (shaking washer), Patio (spinning table), Attic stairs (robot vacuum).

**Rebirth:** eating the Midnight Cake puts Spud to sleep in a flowerpot, and a new sprout takes the chair.
- **You lose:** your cake, your upgrades and your room.
- **You keep:** 25% more cake for every rebirth, a new fork skin, and a new potato type (Russet, Sweet, Purple, Golden, Hash Brown).
- **What changes:** Mum moves the traps to different rooms, and the finale gets harder. Your old Spuds line the windowsill in every room.

**Progression:** cake buys three upgrades. Long Fork reaches cakes worth double, Flick hops a cake over a trap, and Sweet Tooth makes each cake worth more. None of them removes the danger. Some cakes behave differently: bouncy jelly, heavy cheesecake, a tippy tall one, and a rare golden one worth 10 times as much.

**Leaderboards:** most rebirths, and fastest Midnight Cake, where everyone uses the same fork.
**Robux:** nothing is created without your go-ahead. If you want it later: cake and fork skins, priced plainly.
**From the idea generator:** we kept bubblegum pink, midnight, and the combo (as your streak). The rest didn't fit a simple single-player game.

# Part 2: Production

## Build order
The fork comes first, because if dragging the cake isn't fun, nothing else matters. Then one complete small game, then the rest of the content, then polish.

| Milestone | What gets built | Done when |
|---|---|---|
| **Paper** | Exact rules and numbers, the look, the technical plan | The advisor has checked the technical plan and you've OK'd a short summary |
| **M0: fork test** | One plain room, chair, fork, cake, table edge | It works with mouse, touch and controller; the cake never gets stuck or falls through things in automated runs; you've tried it on PC and phone and like the feel |
| **M1: core game** | Kitchen and Hallway, drops and resets, streak, one upgrade, a short test version of rebirth, one finished-looking room | You can play from first cake to rebirth and back without getting stuck; saving works; all tests pass; you've playtested it |
| **M2: full game** | All 5 rooms, the finale, full rebirth, all upgrades and cake types, Mum's notes, skins, leaderboards | A full run and a second, remixed run both work; pacing targets are met; all tests pass |
| **M3: polish and ship** | Music, sound, effects, final art, store page | Our review has no serious issues left; the final tests pass; the store page is set; you say "publish" |

## Who does what
| Stage | Team |
|---|---|
| Paper | Game designer, art director, gameplay engineer; advisor checks the plan |
| M0 | Gameplay engineer (fork and cake), UI engineer (controls), QA |
| M1 | The M0 team plus the world builder; advisor reviews the core before you play |
| M2 | Gameplay engineer, UI engineer, world builder, game designer (notes), QA |
| M3 | Audio composer, art director (store art), creative director (review), game rater, QA |

**Reused from our kit:** saving, currency, shop, rebirth, goals, leaderboards, pop-up messages, and screen layouts for phones. **From earlier games:** Rock Tycoon's single-player setup and its bot that plays full runs, our 3D model pipeline, and our sound tools. **New:** the fork and cake movement, the traps, the rooms and the story.

## Testing
- **Automatic:** real Roblox servers check drops, resets, saving, rebirth, rewards and leaderboards on every build.
- **Physics bugs:** a bot drags cakes hundreds of times per room and flags any that get stuck, fall through a table, vanish or can't be reached.
- **Pacing:** a bot plays whole runs. Targets: first cake 15 seconds, first upgrade under a minute, first rebirth 20 to 25 minutes, later ones 15 to 20.
- **What we can't test ourselves:** our test servers have no screen or touch, so only a real person can judge how the fork feels. That's why we need you at M0 and M1.

## Top 3 risks
1. **The fork feels bad, especially on phones.** Fallback: replace Roblox physics with simpler movement we control ourselves. M0 decides this.
2. **It gets repetitive.** Fallback: fewer cakes per room and faster trap changes. M1 shows us early.
3. **Cheating on the leaderboards.** Movement runs on the player's device, so the server checks every delivery. That limits cheating but can't fully stop it. Fallback: remove suspicious scores, or keep only the rebirth board.

## When we'll ask you for something
1. **Now:** approve this plan.
2. **After Paper:** a quick OK on the look and the details. No building before this.
3. **M0:** try the fork for 5 minutes on PC and phone.
4. **M1:** the main playtest. Your notes come first in M2.
5. **Before launch:** fill in the Maturity & Compliance questionnaire for slot 3 in Creator Hub (Roblox keeps the game Private without it), decide on Robux, and say "publish".

Between those points we work on our own.

# Questions for you
1. **Is a potato OK as the character?** I recommend yes: a couch potato who really is a potato makes the story and the rebirth work.
2. **Is the name OK?** I recommend Lazy Spud: Fork the Cake.
3. **Is 20 to 25 minutes to the first rebirth right?** I recommend it: long enough to earn it, short enough to finish in one sitting.
4. **Launch without Robux at first?** I recommend yes, and adding skins once people are playing.
