# Owner notes on game 002 (binding; they override the general [USER] lessons for this game)

## Gate A, 2026-12-09: concept approved with changes (verbatim)
"i dont like the underwater theme, lets keep it a low poly arcade vibe. or as just a literal giant machine outisde. simple is better here. the climb should be simple with no obstructions from players or envrionement. I like what you wrote for the fall. reallly hone in on the screen affect throughout the fall and addicitive noises. player should only start with 1 ball. and make it a giant ball that they have to carry on their head with both arms. I like the idea of a slide. I like the idea of server events but may need some work. I like the server meter idea for frenzy, but change the theme. no sea buddies, and this is not a competition between players. Everyone is droppign from the same machine and you should be able to see other players balls as they drop when you arent dropping (aka climbing up) or at the bottom to by upgrades. Continue with the development with this information. If I run out of usage, continue when the limit resets anytime between 11pm to 9am, you can waive my decisions and do what is best in your eyes."

## What it means
- **Theme:** no ocean. A low-poly arcade look, or a literal giant machine standing outside. **Simple is better.**
- **The climb:** simple, with no obstructions from players or the environment. Remove the stair hazards, bumping, stealing and the Crown Perch.
- **The fall (kept and strengthened):** the pearl-storm fall, the camera on the swarm and the live tally. Hone the screen effects through the whole fall, and make the sounds addictive.
- **The start:** 1 ball. It's a GIANT ball carried overhead with both arms (a two-arm carry animation).
- **Kept:** the slide back down. Server events (they need rework). The server meter that triggers a Frenzy, with a new theme.
- **Removed:** Sea Buddies. All PvP competition.
- **Shared machine:** everyone drops into the same machine, and you see other players' balls falling while you climb or shop at the bottom.
- **For this game,** the owner's words override the general [USER] PvP, lives and danger lessons.
- **Autonomy:** if usage runs out, resume when the limit resets (11pm-9am owner time). During that window Gates B and C are waived, and the Producer decides. An overnight check runs every 2 h (11:07pm-7:07am ET, the owner is in US Eastern time).

## Gate C playtest, 2026-12-09 (Saved v19-v28): "exactly what i was envisioning" (verbatim)
"this looks great, I playtested it. The concept is exactly what i was envisioning. Lets expand the whole area even more, so low/mid/high/extra high/really high/ crazy high/ sky high/ over the moon/ in space/ at the top. For each section i think it would be nice to have a golden ring, so that players have more bonuses they can get. These golden rings can stack, so going through 2 will give double the amount. Lets also rename them different things, so first floor can be golden, second can be emerald, ruby, obsidian, diamond, etc. I also want these to be continuously moving like the jackpot section ( but each at different speeds).

I dont think there is a point in the spiral staircase/slide. it might just be better to duplicate the regular stairs on both sides. and just teleport the player to the balls when they finish dropping like you do right now.

Lets increase the max of 40 balls - unlimited growth, I like how players train as they climb the stairs. Lets also create a treadmill and exercise section, so people can choose to train speed or strenght individually while they AFK.

I think after they reach a speed for the mid level, then we allow them to unlock the jump training stat, so they can skip floors by just jumping to them. Once again, have a way to afk train this like jumping jacks

Lets have the values (so x2, or x0.5, etc.) at the bottom of the plinko machine and these should change as you upgrade them.

In the store, lets also create abilities. So these may be things like slowing down the moving circles and jackpot temporarily, doubling each ball per hit on a stud as they come down (this one shoudl be the final and more expensive upgrade- like millions of tickets), have like 5 of these that players can buy. We can also have a section in the shop called tools, this shoudl be stuff like the classic roblox speed coil or jump coil (This might all me monetized with robux, so lets hold off on it)

I want to make the more addictive- do what you need to do to achieve this."

## What it means (binding for 4B)
1. **10 floors** (decks): Low, Mid, High, Extra High, Really High, Crazy High, Sky High, Over the Moon, In Space, At the Top. The machine and the world grow to match: sky → moon → space backdrop as you climb.
2. **A moving ring on every floor's section,** each with a gem name: Golden, Emerald, Ruby, Obsidian, Diamond, and so on. Each moves continuously at its own speed, like the jackpot cup. **Rings stack:** passing through 2 rings gives double the bonus, and so on.
3. **No spiral slide.** Straight stairs on BOTH sides of the machine. After a drop, the player is teleported back to the Ball Pile.
4. **No 40-ball cap:** unlimited growth. Climbing keeps training stats.
5. **AFK training:** a treadmill (Speed) and an exercise station (Strength), plus **Jump** as a third stat that unlocks after the Speed needed for Mid. Jump lets you skip floors by jumping up to them, and trains AFK with jumping jacks.
6. **Bin multipliers shown on the bins** at the bottom, updating as you upgrade.
7. **Shop abilities (about 5),** bought with Tickets, e.g. temporarily slowing the rings and the jackpot. The final and most expensive one (millions of Tickets): each ball doubles per peg hit on the way down. **Tools** (speed coil, jump coil) are ON HOLD (possible Robux later).
8. **"Make it more addictive: do what you need to do."** The Producer and team have a free hand.

## Owner note on the stairs, 2026-12-09 (verbatim)
"i like the redesign of the yellow stairs, i think its good how its easier to climb especially for the first floor. The stairs look like they get broken up as they approach the second, so just keep an eye on it"
→ Keep the straight, easy stair style (and mirror it on both sides). **4B must-fix for the world-builder:** the stairs look broken or discontinuous between floor 1 and floor 2. Every flight and landing must read as one continuous staircase up to the top floor. QA and the review check this with a stairs render.

## Owner note on the slide, 2026-12-09 (verbatim). It reverses part of the Gate C note.
"I actually do like the slide, it makes sense, so lets bring it back in and just expand it as you expand the whole plinko machine"
→ **The slide comes back.** It runs down from the top deck along the machine, with an entry at every floor, scaled to the 10-floor tower, and ends by the Ball Pile. Keep the stairs on both sides. The slide is the way down; whether the post-drop teleport stays as an option or the slide replaces it is the Producer's call (decisions.md).

## Owner request: Robux monetization, 2026-12-09 (verbatim)
"Is background music already added? Let's also work on robux monetization. So things to buy tickets, items like the speed or jump coil and flying carpet, x2 tickets, x2 balls, etc"
→ **Tools are now in scope** (they were on hold). Monetization:
- Developer Products: Ticket packs.
- Game Passes: ×2 Tickets, ×2 Balls, Speed Coil, Jump Coil, Flying Carpet, and others the designer proposes.
- Family-friendly and fair: no paid random rewards. Purchases are server-validated with an idempotent ProcessReceipt.

## Owner request, 2026-12-09 (verbatim)
"Make sure server events are also in, daily reward, inviting friends , etc"
→ Already built: Golden Hour (every 5 min), the FEVER meter, Daily streak, the friend-in-server bonus. **To add:** an Invite Friends button (SocialService:PromptGameInvite), with a reward when an invited friend joins (Roblox's supported invite/referral flow), and **2-3 rotating server event types** (not only Golden Hour), each with a visible countdown and co-op only.

## Owner playtest #2, 2026-12-10 (verbatim; BINDING, overrides earlier notes)
"i want you to get rid of the super jump and any sort of jump related exercise- it doesnt add anything to the game and is irrelevant.

In the stair case as I walk up and about to turn the corner, there is always an invisible wall that you have to jump over- get rid of that invisible wall.

The trails for the balls dont do anything yet. Lets also create ball skins that other players can see when you drop the balls.

When a player releases the balls, lets add like a 0.1 seconds cooldown between each ball, and the player should still be sliding ascross while they drop - not stationary

The whole point of the game is to reach the top of the dropper. For a player to access the next platform of the dropper, lets say that the player has to spend a certain amount of money to get on that floor. Lets do that instead of basing it off of speed.

Lets make the speed stat actually make you faster.

The rings on the each floors dont really show up anymore. they still exist, but are transparent for some reason. I like what you did for the indicators of where each ring is on the platform. Make sure rings are all movign at different speeds.

Lets make sure the number of pegs on each floors is still the same or about the same, I think it makes it more satisfying to see it hit more elements on the way down. You can create different types of elements aside from pegs in higher floors.

Lets have a height map at the right side of the players screen, which basically shows where they are  and others in relation to the top of the plinko and each floor.

Lets have a clear spot where all the milestones and quests or whatever are laid out so players can read what they do/give.

Lets also have a description (like a hover over text) for each of the ablility/ server event. i think the current desciriptsion fade away too fast that i cant read them.

Dont worry about monetization, I will cover all of that myself.

I want the floor names to be better and i want the environment to be immersive as people climb up, so maybe clouds pass by at a certain level, and maybe the sky turns darker client based at another level, etc."

### What it means
1. **Remove Jump completely:** the Jump stat, Super Jump, Jump Pads and jumping-jacks stations. The Jump Coil stays only as owner-managed monetization, a plain higher jump.
2. **Stairs:** remove the invisible wall at the stair corners. You must never have to jump on the climb.
3. **Ball cosmetics:** trails must work, and **ball skins** must be visible to everyone on dropped balls.
4. **The pour:** a 0.1 s gap between balls, and the **rail keeps moving while you pour**. This reverses decisions.md, which paused the rail.
5. **Floors are unlocked by spending Tickets**, not by Speed. Reaching the top is the goal.
6. **Speed** visibly makes you faster.
7. **Rings:** visible again (they're transparent now: a bug). Keep the lane indicators. Every ring moves at a distinct speed.
8. **Pegs:** every floor has about the same peg density as the bottom board. Higher floors add new element types (bumpers, spinners and so on).
9. **A height map HUD** on the right: you, other players, each floor, and the top.
10. **A Quests and Milestones board:** one clear place listing what each gives.
11. **Hover/tap tooltips** for every ability and server event; current descriptions fade too fast.
12. **Monetization is out of scope:** the owner handles it. Leave the existing framework with ids 0 ("Soon") and do no more work on it.
13. **Better floor names** and an **immersive climb:** clouds drift past at one height, and the sky darkens client-side higher up.

## Owner note, 2026-12-10 (verbatim)
"player is still stationary when they are releasing the balls. We should have the player continue to slide as they release. Lets also add a little more of a delay between each ball's release."
→ The player's CHARACTER keeps riding the rail while pouring; the rail and the player must never stop. The release gap goes from 0.1 s to **0.2 s** (Producer decision).

## Owner patch request, 2026-12-11 (verbatim)
"this is good, have this as a save state. Some quick edits: please make sure that every peg is collidable with the ball. Some of the balls just phase through some pegs which i dont want. After you do that I think you can make the surrounding environment a little bit better- still simple, but more filled in. It is slighly too vibrant so lower the brightness a bit."
→ Save state: git branch `save/002-v65-shipped` (Roblox Published v65). Fixes: (1) EVERY visible peg and element must collide in the sim, (2) a fuller but still simple environment, (3) slightly lower brightness and saturation.

## Owner request, 2026-12-11 (verbatim)
"can we spread the upgrade and shops throughout the plaza, its all crowded in the left"
→ Spread the booths and stations evenly around the plaza and keep them near the walking loop.

## Owner request, 2026-12-11, relayed by the studio lead (verbatim). Monetization is IN SCOPE again (reverses playtest #2 note 12)
"please make sure all the monetization works like the flying carpet and VIP. Get rid of auto pour. Please re organize the Ui so they dont overlap each other without changing them because i like how they look. Move the tower map all the way to the edge of the screen whether on the right side middle. Supersize should be listed in leaderboards and visible to everyone. I also want monetization prompts be present to incite players to spend money - so anything from signs with interactive features that activate the purchase sequence, or special offers, early bird offers, etc. If a player can afford something, then it automatically says not enough, waits 0.5 sec and then sends a purchase sequence for the robux ticket amount- make sure this isn't too crazy.
Lets also take another look at the bottom levels/ early game. Make sure they progress through the first couple of levels pretty fast till about the middle of the tower."

### Binding reading (as told to the owner by the studio lead)
1. **Every pass and product works end to end:**
   - Flying Carpet and VIP especially.
   - Ownership at join, and a mid-session purchase granted at once.
   - Each ProcessReceipt grants exactly once.
   - Each perk is visible and usable.
   - Tested with stubs and fake receipts; no live-purchase claims.
2. **Remove Auto-Pour** everywhere. Take the pass off sale through the API if possible (don't delete it); otherwise give the owner the Creator Hub step.
3. **UI layout only:** no overlaps at 1920×1080, 1366×768, phone landscape (about 844×390, with the top bar and touch controls) and tablet. Don't restyle anything.
4. **Height map** flush to the RIGHT edge, centred vertically.
5. **Supersize** in the player list (leaderstats) and above the head, visible to everyone.
6. **Honest spending prompts:**
   - interactive plaza signs and booths that open purchases
   - a special offer and an early-bird or starter bundle (a NEW dev product)
   - any timer or "limited" claim must be real and server-tracked
7. **"Can't afford" → Robux:** on clicking Buy without enough Tickets, show "Not enough Tickets", then after 0.5 s prompt the smallest pack that covers the shortfall. Guardrails:
   - only on a click
   - never during a drop or fall
   - at most once per 60 s
   - after a decline, not again for the same item for 5 min
   - never in the first 2 min of a player's first session
   - within Roblox's rules, never misleading
8. **Early pacing:** fast up to about floor 5 of 10. Targets: F2 in about 1-2 min, the middle in about 10-12 min, slower after that, first Supersize around 30+ min. Report a before/after table of time per floor.

## Owner note, 2026-12-11 (verbatim)
"Move first super size to about 15 min fo gameplay"
→ The first Supersize lands at about 15 minutes of play. This overrides the "30+ min" target in the relayed reading above. Supersize.Base gets retuned and measured.

## Owner note, 2026-12-11 (verbatim)
"Make sure flying carpet works, and maybe a pass that immediately unlocks all the floors"
→ The Flying Carpet gets a verified end-to-end test plus a live-check note. A NEW game pass, **All Floors**, instantly unlocks every floor. This overrides the earlier "paying never unlocks floors" rule. It's created on Roblox with create_products.py.

## Owner note, 2026-12-11 (verbatim)
"No need to publish the game just make sure the latest game is pushed to Roblox"
→ No live Publish for this patch. Upload every passing build as a **Saved** version (publish.py --saved). The live Published version stays v65 until the owner publishes.

## Owner patch 3, 2026-12-11 (verbatim)
"Lets make the carpet button at all times right underneath the speed coil and jump coil buttons.

Make sure the number of balls that actually drop match the number. so if i drop 96, then i expect to see 96 individual fall. If it becomes too laggy, we can cap it to 75 balls or something and immitate the system that you have right now.

When I drop balls, can we make everyone elses go invivsible until im back on the ground. Otherwise I want to see everyone's balls.

If someone gets a jackpot can you put a text in the chat
"player 1 hit a jackpot of $xxx" or something  more exciting that that

I think the ring multipliers need to be better- lets do x2 to x4 to x8 - always double because the change they hit them is low anyways. No need to change any other reach value - i am fine with the inflation here."

### What it means
1. **The CARPET button** is always shown (for pass owners) directly under the Speed Coil and Jump Coil buttons. It can launch from anywhere on the ground, not just the Pile. It's still refused while on a rail, on the slide, at a station or mid-flight.
2. **One ball per ball:** drop N and see N individual balls, up to a cap of about 75 per pour. Above the cap, use weighted representatives as now. The server keeps a dynamic cap so lag stays low.
3. **While your own balls are falling**, other players' balls are hidden on YOUR screen. They come back once your drop has landed.
4. **A jackpot chat message** for everyone, exciting, with the player's name and amount.
5. **Rings double per ring:** pay ×2^n (×2, ×4, ×8, … ×1024 for 10). Everything else, reach values included, is unchanged. The owner accepts the inflation.

## Owner layout, 2026-12-11
"I want to redesign the organization of the shops a little bit. attached are the images of what i made it look like. here is also a model id code (132075481274623) with everything in its respective spot. Use what you need to make it match the images."
→ References: design/owner-ref/1-6.webp (screenshots) and design/owner-ref/model-132075481274623.txt (a dump of every model's pivot from the owner's model). The model is the whole world, shifted (the machine is at (12, -154.8, -81.5) in it). Match the stall and sign layout exactly.

## Owner request, 2026-12-11 (verbatim)
"can we we add more impactful guide to show where the mega balls are for new first time players. When I spawn in, arrows come out of me to the mega balls that point me where they are. Disappear after they get them once"
→ First-time players see a bold animated arrow path from their character to the Ball Pile. It disappears for good after their first pickup (saved, so it never comes back).

## Owner requests, 2026-12-12 (verbatim)
"(keep the current overhead sign also)" [for the first-time arrow guide]
"On the leaderboard board, you can also change highest floor to current ticket count on the leaderboard."
"I also sometimes see an error that says "climb to the deck" even though im at the deck. It looks like it comes up if i jump up the stairs. Lets get rid of that, as long as they bought the floor they can drop from it. Unless there is a good reason to have it let me know."
→ (1) The arrow guide keeps the existing overhead Pile sign. (2) The Highest Floor board becomes a Tickets (current balance) board. (3) The climb-height gate on deck entry is removed: a player who owns the floor and is physically on that deck can drop. Climb XP still comes only from real climbing.

## Owner last-minute changes, 2026-12-13 (verbatim)
"Here are some last minute changes I want you to make:
* after the they first drop their set of balls in the tutorial, instead of ending the tutorial there, point with the same arrows to show them towards the stenght trraining area until they hit a strenght of 5. After they get a strenght of 5, point to the balls again for another drop.
* After they drop, I want a UI arrow to pop up clinent side to point at the upgrades. No need to say buy a specfic thing. As long as they can open the upgrade menu then that is good.
* Next, I want the player's first supersize to be within the first 5-10 minutes. I think you need to lower the requirements of the first supersize, and as soon as they get enough money, then have the same arrows from the tutorial point toward the supersize thing until they do it. End tutorial after this.
* Right now the tasks and rewards/ quests give too much money for achieving them. Lets cut the reward to a quarter of its current amount. This should make the flow of game exactly how i want it.
* The UI for the phone is way too crowded (attached file), I cant see the center of my screen:
- Scale down everything (but not too small)
- maybe move daily streak, goals, and starertbundle below store and invite buttons.
- Get rid of all hover effect on smalls crens.
* There is also a general notifications on all devices "Spend your jackpot! Try BUY Max". I dont like this, You can get rid of it and make that announcement UI transparent until a notification comes up like an event of something.
* I also want gamepass UI prompts to show up every 10 minutes. So choose a random gamepass and have a prompt that says buy now slide down the screen every 10 minutes when they arent ball dropping. Start with the Flying carpet always and then go random. Have a small description with each prompt. Players can x out of this screen without buying them.
Lastly, if I'm trying to make a purchase and I don't have enough money, then the dev ex for the robux pops up which is good. But make sure it keeps popping up if I continue to clicking something I can't buy. Right now it shows up once and then ever other time it just says I don't have enough money. Make sure this is also the case when buying upgrades or items in the shops like trials and skins and abilities. Let's also raise all the prices of these items significantly. I want some items to be really late game"
(Attached: a phone screenshot, the crowded HUD with the "Spend your jackpot! Try BUY MAX!" banner.)
→ Tutorial chain (saved): drop 1 → ground arrows to Strength training until Strength 5 → arrows to the Pile, drop 2 → a UI arrow at UPGRADES until the menu opens → when affordable, ground arrows to the Supersize pad until the first Supersize → done.
→ First Supersize in 5-10 min. Quest, task and daily rewards ×0.25. Upgrade, shop, skin, trail and ability prices raised a lot, with some late-game items.
→ Phone: smaller HUD, the daily/GOALS/STARTER row below STORE/INVITE, no hover effects on touch or small screens. The jackpot BUY MAX banner is removed; the announcement bar is hidden until a real notice.
→ A pass promo slides down every 10 min when not dropping: Flying Carpet first, then random, with a short description, BUY NOW and X.
→ Can't afford: the Robux pack prompt fires on EVERY click on an unaffordable item (all kinds). This overrides the 60 s / decline / first-2-min throttles.

## Owner request, 2026-12-13 (verbatim)
"Reset datastores please"
→ All player stats are reset again through fresh v3 stores: MegaBallDrop_v3, MBD_BestDrop_v3, MBD_Tickets_v3, MBD_Supersize_v3, MBD_Invites_v3. The v2 stores (and v1) are kept on Roblox, untouched. Receipts stay on MBD_Receipts_v1, so past purchases are never double-granted. Saved v109.

## Owner playtest, 2026-12-13 on v109, phone (verbatim)
"*During the tutorial let's have the arrow effect also point to the weight lifting machine
* make first supersize only 1 million and make sure it tells you how much money you need to supersize in the UI. Right now there is a bar but no number
* make the gamepass UI appear way more frequently. Every 5 min
* phone layout can be scaled down some more. The hover/click effect still shows up when you click the tower map."
Screenshots: design/owner-ref/8-phone-drop.png (during a drop) and 9-phone-ground.png (on the ground at Strength 4).
→ Producer observations from the screenshots:
  (a) At Strength 4 there are NO ground arrows to the Lift station, so the "train" step isn't visibly working on device.
  (b) The objective reads "Speed 15000000 unlocks CLOUD NINE: 0%". The stale Speed wording should be the Tickets cost.
  (c) During a drop, the bin-value column (800…10) and "1 · TIPPY TOES x1" overlap STORE/INVITE/GOALS, and "+2.7K" / "x50 HITS" pop-ups cover Tickets and the stats.
  (d) The whole HUD is still large on a ~870x400 pt phone.
→ Supersize.Base 2e6 → 1e6 (Producer, applied). The Supersize UI shows the Tickets needed as a number. The promo interval is 300 s.

## Owner requests, 2026-12-13 (verbatim, follow-up)
"Let's get rid of that ui pop up that says 10, 25, etc when you drop the ball- doesn't really add anything
When you first get on the deck, I always find myself zooming out to get a better look. Can you automatically do this for players. Still keep the camera movement and zoom when they drop the balls but just when they are sliding
Let's get rid of the floor stage names on the tower map for small screen. And maybe push it a little bit more to the side.
Let's push all the UI more towards the edge of the screen
Let's also just completely get rid of the text underneath the hype meter after the tutorial. It doesn't add anything at all after it.
Let's move the serve event ui countdown to be underneath the upgrade and shop Ui
Can we get rid of the starter bundle ui button for just small screens also. It takes up a bit of space"
→ (1) The bin-value column (800…10) shown during a drop is removed. (2) Arriving on a deck zooms the camera out automatically; the existing drop camera (move and zoom while your balls fall) is unchanged; the normal zoom comes back when they slide or go down. (3) Small screens: the height map has no floor names and sits further right. (4) All HUD pushed closer to the screen edges. (5) The objective line under the HYPE meter is hidden after the tutorial (guide "done"). (6) The server-event countdown pill goes under UPGRADES/SHOP. (7) Small screens: no STARTER BUNDLE button (the offer stays in the STORE).

## Owner playtest, 2026-12-13 on v111 (verbatim)
"revert the scale to the last iteration, reset data stores, get rid of this floating text 1.3/5m"
→ (1) HUD sizes go back to patch 4 (dcb5c40); the other patch 5 changes stay. (2) Player data is reset through fresh v4 stores (MegaBallDrop_v4, MBD_BestDrop_v4, MBD_Tickets_v4, MBD_Supersize_v4, MBD_Invites_v4); receipts stay on MBD_Receipts_v1. (3) The world billboard over the Supersize Pad is removed; the panel keeps the count.

## Owner request, 2026-12-13 (verbatim)
"Let's make the requirement for level 4 and 5 strength a little bit lower so the training is faster . And does the systems work for afk?"
→ XP to go from level 3 to 4 is 45 (was 70), and from 4 to 5 is 60 (was 98) (Config.Training.XpEarly; it also applies to Speed). Level 1→5 takes about 27% less XP.
→ AFK: the training stations pay XP every second with no input, and the rail auto-pours after 20 s on a deck. Added: an anti-idle handler (LocalPlayer.Idled → VirtualUser click), so Roblox's 20-minute idle kick doesn't end AFK sessions.
→ Side effect: with the 1M first Supersize and the faster training, the guided bot reaches the first Supersize at 3.0-6 min (test 29's band is now 2.5-10 min).

## Owner bug, 2026-12-13 (verbatim)
"the arrow effect are still now coming out of the player to the weight lifting statiion when it says to train strenght to 5"
→ Root cause: the server sets the player attribute Station = "" when not training, and the client guide tested `if GetAttribute("Station") then` (an empty string is truthy in Luau), so the train arrows were always treated as "already training" and hidden. Fixed in client Guide.luau and Tutorial.luau. Saved v117.

## Owner request, 2026-12-13 (verbatim)
"Can you make an animation from the weight lifting, Treadmil and going down slides."
→ Code-driven (Motor6D) character animations, seen by every player: the Lift station (a real lift with a barbell that moves with the hands), the treadmill (a proper run plus a moving belt) and riding the slide (a seated, arms-up ride that leans into the turns). No uploads needed.

## Owner request, 2026-12-13 (verbatim)
"IM still seeing the test under the hype meeter say stuff like buy ball value 9 or buy bin space. I dont want any of that. only what was in the tutorial"
→ The objective line under HYPE shows only tutorial text: the trip 1-2 steps, train, pile2, upgrades, and during the Supersize step "SUPERSIZE: x / 1M Tickets". There are no next-goal suggestions at any time.

## Owner requests, 2026-12-13 (verbatim)
"can we make it so that you can't grab any balls when you need to supersize during the tutorial, and also when you need to train to strenght 5 in the tutorial. Otherwise they can still grab balls even if they can supersize"
"And for the tutorial, please also have arrows effct point up the stairs to the deck to drop the ball"
→ The server closes the Pile while guide == "train", and while guide == "supersize" and the Supersize is affordable. A toast says why ("Train STRENGTH to 5 first!" / "SUPERSIZE first! Head to the pad!"). Outside the tutorial, picking up is never blocked.
→ While carrying balls in the tutorial's drops (guide pile / pile2), the ground chevrons lead up the stairs to the nearest floor 1 deck entry.

## Owner requests, 2026-12-13 (verbatim)
"animations look great, can you create some sort of animation and effect for when people supersize"
"reset stats afterward also"
→ Supersize spectacle, seen by everyone within 250 studs: a power-up pose (crouch, burst, arms-up roar, settle; Shared/PowerPose via Poser), a glow in the new tier's colour, a 140-stud light pillar, a ground shockwave, a star burst, and a rising "S<n> SUPERSIZE!". Nearby players get a camera shake and the sound. The existing banner, confetti and flash stay for the player.
→ Player data reset again: fresh v5 stores (receipts stay on v1).

## Owner request, 2026-12-13 (verbatim)
"if the player is carrying balls, and then they hop on the treadmill or weightlighting then just remove the balls and let them do it. Same with supersizing."
→ A station start while carrying, and a Supersize while carrying, now drop the stack (Trips.returnStack) and go ahead instead of refusing with "carrying". Deck, slide and funds checks run first, so balls are dropped only when the action really happens.

## Owner request, 2026-12-13 (verbatim)
"the pop down gamepass messages need to show up more frequently, i dont see enough of them. 30 seconds after the player supersizes the notice for the starter pack should show up. and then 2 minutes after that the flying carpet. And then every 3-5 minutes somethign should show up always. unless the player already owns the gamepass"
→ Promo cards: one every 3-5 min (random) of non-dropping time, always, skipping owned passes. After the local player's Supersize, the Starter Bundle card comes 30 s later (only while that offer is open, i.e. not bought and inside its 24 h window), then the Flying Carpet card 2 min after that (if not owned). Cards still wait while you're dropping.

## Owner request, 2026-12-13 (verbatim)
"Let's lower first supper size to 500k"
→ Supersize.Base is 500e3 (was 1e6); later tiers are still ×5 each (2.5M, 12.5M, …).

## Owner request, 2026-12-13 (verbatim)
"I took care of the description. Can we make the ball at the supersize thing glow and float with some simple animation to signify that jts ready to supersize?"
→ Client PadGlow: while YOU can afford your next Supersize, the pad's giant ball floats up, bobs, spins, glows gold (pulsing Highlight + light + sparkles) and its 8 Halo blocks orbit it. It eases back when you can't afford it. Each player sees their own state.

## Owner request, 2026-12-13 (verbatim)
"Let's also boost the daily rewards dramatically. Like a 100x each reward. Don't change the first day though- keep that the same"
→ The daily streak (gift button) on days 2-7 pays ×100: fixed 125K, 625K, 2.5M, 12.5M, 50M, 250M, and the ×avg-drop top-up multiplier is also ×100 for those days. Day 1 is unchanged (250 or 1.25 × avg). Daily challenges and GOALS are unchanged.

## Owner requests, 2026-12-13 (verbatim)
"Make sure to save this point. I am happy with the game as is here."
"To build extra features afterward: I want to add some more twists and elements to the game. For example, in the shop let's have another section called shapes, and those are the shapes that are picked up and dropped by the player. Squares, ovals, smiling faces, stars, octogon etc, whatever works. Make sure these shapes don't get stuck between pegs though as they fall. They all cost different amount and the higher shapes give a multiplier. I also want the trials and skins to give multipliers nothing too crazy maybe from 1.1x to 5x. Make sure these are written in the UI"
"After you apply all of this, incorporate the tutorial to ask the player to buy the next shape"
"Also on the upgrades screen, ring reach is going off the screen, can we make it a scrolling screen instead"
→ Save point: branch save/002-v132-happy.
→ Shapes tab in the SHOP:
  | Shape | Price | Multiplier |
  |---|---|---|
  | Mega Ball | free | x1 |
  | Cube | 50K | x1.25 |
  | Egg | 1M | x1.5 |
  | Octagon | 50M | x2 |
  | Smiley | 2.5B | x3 |
  | Star | 100B | x4 |
  | Diamond | 5T | x6 |
  The shapes are visual only: the server still simulates a ball, so a shape can never get stuck. They tumble as they fall.
→ Skins pay x1.1-x5 and trails x1.1-x5, by price (Config.CosmeticMult). Skin x trail x shape multiply every Ticket (Robux.boost). Every skin, trail and shape card shows "xN TICKETS".
→ The tutorial gets a "shape" step after UPGRADES: an on-screen arrow at SHOP and "Buy a new SHAPE in the SHOP!" until any shape beyond the ball is owned. Then the Supersize step.
→ The Upgrades panel is a scrolling list with fixed-height rows.

## Owner requests, 2026-12-14 (verbatim)
"I dont want the Event status Ui (the things like Goldern hour and fever UI )anymore, i think it takes up too much space. please remove it, but still keep the events running. So the only thing you are removing is the notice, dont change naything with the events. Please also get rid of the golden hour leaderboard Ui on the right, we dont need it.
Is there any change we can change the ball pit and what the player carries to match the shape they have selected?"
"I sitll want the fever countdown"
→ The GOLDEN HOUR / FEVER / effect status chips are hidden (Events.luau EffectChips). The FEVER countdown stays, and so do the next-event pill and all event logic, banners, sounds and effects.
→ The live Golden Hour round scoreboard (Kit Leaderboard, Playing/Results phases) is off.
→ The carried stack shows each player's equipped shape (everyone sees it). The Ball Pile shows YOUR shape (local only).

## Owner request, 2026-12-14 (verbatim)
"Lets make the environment more interactive as we climb the tower - so what we have for level 10 right now - all the space stuff should appear at around level 8. We are bascially bringing everything down. Then for level 9 and 10 do something new whether that is deep space, or heaven or something"
→ Sky keys compressed: dusk at 180, night at 196, full space by Y 212 (floor 8, Edge of the Sky). Stars, the Moon, planets and shooting stars now start at floors 7-8.
→ Floor 9 (Moonwalk) is DEEP SPACE: a violet nebula night, glowing nebula clouds that pulse, a close ringed giant planet, and asteroids tumbling past both sides of the tower.
→ Floor 10 (Star Summit) is HEAVEN: daylight gold sky, a golden sun with slow-turning light rays, a cloud floor below you, golden halos rising around the tower, and gold sparkles drifting around you.
→ All client-side, outside the board's playfield strip, faded by camera height.

## Owner request, 2026-12-14 (verbatim)
"lets also decrease the threshold for level 4 and level 5 stenght some more, i want them to get through these levels quickly for the tutorial"
→ Config.Training.XpEarly: level 3→4 takes 25 XP (was 45, originally 70) and 4→5 takes 30 (was 60, originally 98). Level 1→5 is now 119 XP (from 232 originally).

## Owner bug, 2026-12-14 (verbatim)
"the moon seems to be jumping around a lot when i climb the stairs. this is especially true between floors 8 and 9."
→ Cause: the sky keys interpolated ClockTime from 23.5 (floor 8) to 0 (floor 9), which ran backwards through a whole day over about 24 studs of climbing, so Roblox's built-in sun and moon swept across the sky. Fix: the clock keys never go backwards (24, then a one-step switch to 36 = noon for heaven at Y 252; applySky wraps % 24), and Roblox's sky moon is hidden (Sky.MoonAngularSize = 0). The fixed client Moon part is the only moon.

## Owner request, 2026-12-14 (verbatim)
"I want to make the tutorial more in depth and fine tuned. So everything from smoother arrows, to pointing out which buttons to click in the UI, etc."
→ Smoother ground arrows:
  - the path's corners are rounded (Chaikin)
  - each chevron glides toward its spot instead of snapping when the route changes
  - a gentle hover wave runs along the trail
  - the whole trail fades in and out instead of popping
  - the route re-plans every 0.5 s
→ A new on-screen Pointer (client Pointer.luau): a gliding, bouncing arrow with a label and a pulsing gold ring around the button to tap. It sits on whichever side of the button has room, above every menu. What it points at:
  - on a deck in a tutorial drop: DROP ("Hold DROP!")
  - the "upgrades" step: UPGRADES, then inside the panel the cheapest affordable BUY ("Tap BUY!"), then the panel's close button ("Close, then SHOP!")
  - the "shape" step: SHOP, then the SHAPES tab, then the cheapest unowned shape's BUY ("Buy this shape!")
  - the "supersize" step: in the Supersize panel, SUPERSIZE and then the confirm button
→ The objective shows progress ("3/6  Grab more Mega Balls!"), and each finished step gives a "✓ Step done!" toast and chime.

## Owner bug, 2026-12-14 (verbatim)
"thats pretty good, only thing i see a problem with is that the helper inside the UIs is alawys above the actual button. see the images attached."
→ The pointer added the top-bar inset to every target, but the menus' ScreenGuis use different inset settings from the HUD. Now the pointer's ScreenGui copies the target ScreenGui's IgnoreGuiInset / ScreenInsets / SafeAreaCompatibility each frame and uses AbsolutePosition 1:1, so the ring and arrow line up with any button.
"the highlight is still offset" (2026-12-14, on v145)
→ Copying the insets wasn't enough. The pointer now measures the target relative to its own full-screen frame (target.AbsolutePosition - holder.AbsolutePosition), which cancels any inset difference. Saved v147.

## Owner requests, 2026-12-14 (verbatim)
"its fixed, can we also have a quick thing in the tutorial before the supersize to show players to go to milestones and get the first reward.
lets also reduce the first supersize to 200k"
→ New guide step "goals" between "shape" and "supersize": the pointer goes GOALS → the MILESTONES tab → the first CLAIM ("CLAIM your reward!"). It's done when any milestone has been claimed, and skipped if none is claimable. The progress counter is now n/7.
→ Supersize.Base 200e3 (was 500e3); later tiers ×5 (1M, 5M, …).

## Owner decision, 2026-12-17 (verbatim)
"Let's do 3 +4 +5 like you suggested. The taste of the top can be after the player trains their strength to 5."
(The problem, from the owner: new players climb straight to the top after their first drop.)
→ 3, locked stairs (client StairLock): every stair part above your highest owned floor is see-through (LocalTransparencyModifier 0.75) and can't be stood on (CanCollide off, local).
→ 4, gates: across the inner lane at your top deck's landing, where the next flight starts (both sides), a gold force-field gate shows "🔒 <NEXT FLOOR> / <cost> Tickets" with an Unlock prompt (FloorBuy; can't afford → the Robux pack prompt). Gates move up as you buy.
→ 5, the taste of the top: after Strength 5 the guide step "taste" shows a FREE RIDE TO THE TOP button (the pointer shows it). The server (Tools.taste, TasteTop remote) picks up the stack and flies you with the carpet ride to floor 10 for ONE drop. That drop:
  - has no jackpot roll and uses no held jackpot
  - gets no first-visit bonus
  - gives no climb XP
  - pays at most Tutorial.TasteCap 150K
  - doesn't count for Best Drop, quests or the reward average
  Then a banner: "That was STAR SUMMIT x60! Unlock floors to climb back up!", and the guide moves on to UPGRADES. Saved topTaste.

## Owner request, 2026-12-31 (verbatim)
"Lets have all the costs of the gamepasses and dev products cut in half"
→ Prices are halved (rounded down) on Roblox via scripts/set_prices.py and in Config.Monetization. The Ticket amounts the packs grant are unchanged.

| Item | Old price (R$) | New price (R$) |
|---|---|---|
| All Floors | 999 | 499 |
| x2 Tickets | 399 | 199 |
| x2 Balls | 349 | 174 |
| Flying Carpet | 299 | 149 |
| VIP | 199 | 99 |
| Speed Coil | 99 | 49 |
| Jump Coil | 99 | 49 |
| Ticket Handful | 19 | 9 |
| Ticket Bucket | 79 | 39 |
| Ticket Crate | 249 | 124 |
| Ticket Vault | 699 | 349 |
| Server FEVER | 49 | 24 |
| Starter Bundle | 79 | 39 |

Auto-Pour stays off sale.
