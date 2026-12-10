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
