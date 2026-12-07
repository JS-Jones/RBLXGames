# Idea rating: Be the Pinball: Ghost Rex (candidate A)

Rated by the game-rater, Phase 1, 2026-12-07. Pitch: `design/pitch.md` (concept try 3, Producer-approved), with the
rulings in `design/decisions.md`. Scale: 10 is a front-page hit, and an average Roblox game is a 4 or 5. The studio's
bar is an overall of 8.

## Try 3 (current)

### Scores

| Axis | Try 1 | Try 2 | Try 3 | One-line evidence |
|------|-------|-------|-------|-------------------|
| **Popularity potential** | 6 | 7 | **7.5** | The Friend Boost and Catch Assists finally reward bringing a friend, Cycle Medals give solo players the 5-minute goal, and the store art brief (face-in-orb icon, a hook thumbnail, a Mythic reveal, a crown steal) is clickable. Pinball still has no built-in Roblox audience, which caps this axis below 8. |
| **Addictiveness** | 5 | 7.5 | **8** | The results hub's "Next Goal" is never empty, there are 42 Mastery stars, the 15-item shop lasts 10 to 15 hours, a medal is up for grabs every 5 minutes, and a new system unlocks after each of the first 3 games. That's a complete Roblox retention stack on top of a strong 30-second loop. It's held at 8 by having no power progression and no weekly or limited content, which is deliberate and within scope. |
| **Originality** | 8 | 8 | **8** | The core twist and the hint ladder are unchanged. The new layers are well-made standard Roblox parts that add no originality. |
| **Overall** | 6 | 7.5 | **8** | The weighted result is about 7.8, and I round it up to 8 because the staged onboarding removes the dilution risk I flagged in try 2. **It clears the bar.** The remaining distance to 10 is mostly in execution (table feel, reveal juice, economy tuning), not in the concept, so I don't recommend another concept try. |

### What moved since try 2
- **Popularity, 7 to 7.5:**
  - **Friend Boost and Catch Assists** turn "my friend took my Golden" into "we both got it", and give players a reason to invite someone. This was the biggest social gap.
  - **Medals plus "Podium and crown need 2 or more players"** remove the hollow solo crown.
  - **The store art brief** gives one clear message per image.
  - **Not higher**, because the genre ceiling is unchanged and no concept change can fix it. Only the thumbnail and the first 10 seconds can beat it.
- **Addictiveness, 7.5 to 8:**
  - The **Next Goal** line gives every game a target you can always reach.
  - **Mastery stars** fill the gap between Ember and Shadow.
  - **Prestige shop items** give Fossils a use after 3 hours.
  - **Staged unlocks** after games 1 to 3 are themselves a reason to play "one more".
  - **Not higher:** I said in try 2 that all 7 items would reach about 8.5. That was too generous. Items 4 to 7 are polish: they protect retention more than they add to it.
- **Dilution: resolved on paper.**
  - Game 1 teaches 5 ideas with one prompt each, and the HUD is capped at 5 items. That's exactly what was needed.
  - The concept now has about 15 systems. The risk has moved from the design to the build. The Producer's scope guard (the core beats the extras) is essential. Below I suggest a Must / Should / Could tiering so production knows what to cut first.

### Checking the three adaptations
1. **Companions react on a species *or* tier match: accepted, but it needs grading.**
   - There are only 2 species. With 3 companions equipped, almost every catch will match at least one companion and often 2 or 3, so the spin and chirp will fire on nearly every catch.
   - A reaction that fires every time stops feeling like a reward and turns into noise.
   - The +1 Fossil is harmless to the economy, but the *feedback* needs grading. See item 3 below.
2. **Prestige items go in the shop (15 items), not behind Mastery: agreed.**
   - Better than my suggestion: there's one currency and one sink, so Fossils never become useless.
   - The stars still have a visible payoff (the ring colour and the companion %).
3. **The crown is only available from game 2: agreed.**
   - It keeps game 1 clean. Excluding the Rex Echo from cycle points also closes the Podium fairness hole.

### Problems found in the pitch (for the game-designer to fix in the GDD)
- **The numbers in the first-game hub don't match.**
  - Game 1 pays "about 160 Fossils" and the Next Goal reads "Bone Orb: 40 Fossils to go", which means the Bone Orb costs 200.
  - But the shop says prices start at **150**, and the hub after game 2 says "You can afford Bone Orb!".
  - **Fix:** make the cheapest item exactly **200**, so game 1 ends at "40 to go" and game 2 always affords it. Or lower game 1's payout. Either way, write one source of truth for the numbers in Config.
- **Name clash:** "Bone" is a rarity tier (Bone Raptor or Trike) *and* "Bone Orb" is the first shop skin. A kid will think the skin is linked to the ghost. **Fix:** rename the skin, for example "Fossil Orb" or "Ivory Orb".
- **Game 1 can overlap Rex Rampage.**
  - A new player may see the real server Rex visible and charging, plus their private Rex Echo: two Rexes, with no UI explaining either.
  - **Fix:** if a game-1 player's Rex Echo beat would fall inside Rampage, hide the server Rex on that client for game 1 only, and suppress the server jackpot banner for them.

### What would make it a 10 (try 3, ranked by impact, for pre-production, all within the scope guard)
1. **Lock in the core feel before anything else. (Protects the whole score: a weak table makes this a 4.)**
   - **Owners:** game-designer, with the gameplay-engineer in the contract.
   - **Write numeric feel targets into the GDD and Config:**
     - ball top speed and table tilt force;
     - flipper response, which must fire on the same frame as input;
     - Perfect Flip window in ms;
     - nudge acceleration as a % of gravity;
     - the camera rule (flippers always on screen in the lower third, plus the mobile FOV);
     - drain to relaunch in under 2 s.
   - **Make the first production milestone a playable table only:** launch, flip, bumpers and the drain, with no ghosts and no UI. Judge it on a phone-sized viewport before building any layers.
2. **Make the reveal the best second in the game.**
   - **Owners:** game-designer, audio-designer and ui-engineer.
   - **Scale the reveal juice by tier:**
     - Common: a small puff and a mid-pitch shriek.
     - Rare and above: a coloured burst, a camera punch and a rising pitch.
     - Epic and above: a 0.2 s slow-motion on the owning client, and a nameplate that slams in.
     - Golden and Mythic: a full-screen flash, a unique sting, a server banner and confetti.
   - The variable reward is only as addictive as its presentation. This is the moment players will clip and share.
3. **Grade the companion reactions.** (Owner: game-designer.)
   - Species-only match: a silent sparkle and +1.
   - Tier match: a spin with a chirp, +tier-index Fossils (1 to 7).
   - Species *and* tier match (the exact entry): a big spin, a "SQUAD MATCH!" toast and +10.
   - This keeps the try-3 rule that a reaction is always felt, makes the rare match a moment, and gives players a real reason to pick which companions to equip.
4. **Add a one-tap invite to the results hub.** (Owners: ui-engineer and gameplay-engineer.)
   - Add an INVITE button that calls `SocialService:PromptGameInvite`, labelled "Invite a friend: +10% Fossils".
   - Show it from the hub after game 2 onward, and only when the Friend Boost is below +30%.
   - The Friend Boost only spreads the game if inviting takes one tap. It's a UI step, so it's within scope.
5. **Write an economy and RNG pacing table in the GDD.** (Owner: game-designer.)
   - Include: expected catches per game, Fossils per game at minutes 5, 30, 120 and 600, the first Epic, Legendary, Golden and Mythic in expected games, and the time to each shop tier and to 14/14.
   - Target a first Epic in game 1 or 2 (outside the script), a first Legendary within about 30 minutes, and a first Golden within about 2 hours. Tune spawn counts, not odds, if the table misses.
   - Add a **bad-luck guarantee:** a hidden counter that makes the next spawn near you Legendary or better after 150 catches without one. It's a counter on an event that already fires.
6. **Fix the three pitch problems above.** (Owner: game-designer.)
   - The 150 vs 200 price, the Bone Orb name clash, and the overlap between game 1 and Rampage.
   - All three are cheap, but each would confuse a new player in their first 5 minutes.
7. **End every session with a reason to come back tomorrow.** (Owner: ui-engineer.)
   - Put one line on the results hub, from the hub after game 2 onward: "Tomorrow: Day 3 chest, 100 Fossils + LANTERN".
   - Refresh the challenges at a fixed daily time and show the countdown on the challenges card.
8. **Tier the scope for production.** (Owners: game-designer and Producer.)
   - **Must:** the table and feel, the reveal and rarity, the Index and companions, Fossils, the hub and Next Goal, staged onboarding, the Rex and GROW/SHRINK, and leaderboards.
   - **Should:** the Haunt Cycle, medals, the Podium, the crown, Friend Boost and assists, the streak and dailies.
   - **Could:** Mastery stars, prestige items, companion reactions and LANTERN.
   - If production runs short, cut from the bottom, so the hook and the collection loop always ship strong.

Past this point, more concept work won't raise the score. A build at **9 or more** needs items 1 and 2 done
excellently (a table that feels great on a phone and reveals kids want to clip) plus the store art. A **10** also needs a trend window,
which nobody controls.

### Lessons (try 3)
1. Retention polish protects a score more than it raises it. After the core retention stack (collection, currency, next goal, dailies) is in place, the genre's audience ceiling and the build's feel decide the rest.
2. "One Next Goal line that's never empty" on the results screen is the cheapest universal one-more-game hook. Every game should have one.
3. If a reward trigger fires on almost every event, it becomes noise. Grade the feedback so the rarer condition gets the bigger moment.

---


## Try 2 (history)

### Scores

| Axis | Try 1 | Try 2 | One-line evidence |
|------|-------|-------|-------------------|
| **Popularity potential** | 6 | **7** | The new title says the hook in 2 seconds, and rarity reveals, a crown to steal, a Podium every 5 minutes and companions on your orb give players something to show off and fit the RNG-collection trend. But pinball still has no Roblox audience, nothing rewards *bringing* a friend, and the crown and Podium are hollow when you play solo. |
| **Addictiveness** | 5 | **7.5** | The pitch now has a real long loop: a 14-entry Index with visible odds, Fossils from every game (at least 20), a shop goal a few games away, a streak, 3 dailies and a 5-minute countdown that's always running. But the shop runs out after about 3 hours, companion bonuses can't be felt during play, and the first game risks drowning the hook in toasts. |
| **Originality** | 8 | **8** | The core twist hasn't changed, and the plain/warm/rumble hint ladder adds a fresh layer of reading the fog. The added systems (Index, shop, dailies, crown, podium) are standard Roblox parts, which is fine but adds no originality. |
| **Overall** | 6 | **7.5** | This is a big, real improvement: it's now a game with a reason to come back, not just a one-session novelty. It's still just under the bar, because friend pull and solo social play are weak and the long tail is short. Those are small, buildable fixes (below), not concept problems. |

### What moved each score
- **Popularity, 6 to 7:**
  - **Up:**
    - The title now leads with the hook.
    - Rarity nameplates ("EPIC! Moon Trike") and Golden and Shadow server banners tap the collecting trend.
    - Companions, skins, the crown and your own avatar on the Podium are persistent things to show off.
    - The Podium gives the server a winner every 5 minutes.
  - **Holding it back:**
    - Both friend-interaction ideas were cut: the friend save and send-a-haunt. I accept the reasons in `decisions.md`, especially the cost to drain time. But nothing replaced them, so playing with a friend still gives you nothing you wouldn't get alone, apart from racing them.
    - Racing a friend for a shared 1-in-200 Golden can feel *bad*, because your friend takes your chase.
    - In a 1-player server you are always crowned, there's no one to steal from, and you always win the Podium.
- **Addictiveness, 5 to 7.5:**
  - **Up:**
    - The rarity roll on every reveal turns each footprint into a variable reward.
    - The Index fraction (x/14), the "next unlock" line on the results hub and the guaranteed minimum payout fix the empty goal gradient.
    - The streak and dailies add a reason to come back tomorrow, which try 1 lacked.
    - The skill shot and the ramp add mastery and speed.
  - **Holding it back:**
    - Fossils have no use after about 3 hours (the 8,000 item).
    - After that, the only goal left is completing the Index, which is pinned to a 1-in-2,857-spawns Shadow Trike. That's a fine chase, but there's nothing in between.
    - Companions are a flat Fossil %, so you can't see or feel them during a game.
    - There's still no power progression. That's deliberate and right for skill leaderboards, but it caps the simulator-style "number goes up" pull, so the cosmetic and collection tail has to work harder.
- **Originality, 8 to 8:** the score is unchanged, as explained in the table.

### Does the added scope dilute the hook?
**Not in the thumbnail or the first 5 seconds. Possibly in the first 60 seconds and on the mobile HUD.**
- **The first game is overloaded.** It now fires, in under 60 s: a skill shot, a Perfect Flip, a rare catch with an Index popup, GROW, a Rex bonk, a crown drop, an outlane kickback, a daily tracker and a Rampage countdown. A 10-year-old can take in about one new idea per 10 seconds. If every system announces itself in game 1, "I'm the ball and there are invisible ghosts" gets buried under UI. See item 3 below.
- **The HUD has too many items for a phone.** Score, balls, multiplier, best, the challenge tracker, the cycle phase and countdown, the jackpot, FLIP, LANTERN and the nudge stick are 10 items on a phone screen that also has to show the table.
- **The twist is softened but intact.** The tint at mid-range, LANTERN and a visible Rex for 30 s out of every 5 minutes all weaken "invisible until close". That's acceptable while LANTERN stays scarce (at most 3 charges, 5 s each) and the tint only appears inside 45 studs. If playtests show players using LANTERN constantly, cut the charge sources before cutting anything else.
- **Build risk.** The Producer's scope guard is the right safeguard. My rating assumes the core feel (flip, launch, camera, nudge, reveal) ships strong. If the core is weak, none of the layers above matter, and the build will rate a 4.

### What would make it a 10 (try 2, ranked by impact, all within the scope guard)
These are cheap layers on events the game already fires: no new models, no new physics and no new potion or ramp.

1. **Give players a reason to bring a friend: a Friend Boost and Catch Assists. (+0.3)**
   - **Friend Boost:** +10% Fossils for each Roblox friend in the same server, up to +30%. Show it as a HUD chip ("FRIENDS +20%") and in the results hub. This is the standard, proven Roblox invite lever, and it's one multiplier in the Fossil payout.
   - **Catch Assist:** when a ghost is caught, every *other* ball within the 25-stud reveal radius gets the Index entry and that tier's Fossils (but not the points, so the score race stays fair). Show "ASSIST! Moon Trike" on their screen.
   - This turns "my friend stole my Golden" into "we both got it", and it makes playing near each other the smart move. That's what the pitch's own social pitch ("light up ghosts for each other") promises.
   - It replaces the cut friend save at a fraction of the cost: no drain timing and no new UI beyond one toast.
2. **Make the Haunt Cycle matter solo: Cycle Medals. (+0.25)**
   - At the end of each 5-minute cycle, **every** player who reached a cycle-points threshold gets a medal: Bronze at 15,000, Silver at 40,000 and Gold at 80,000. They pay +20 / +40 / +80 Fossils. Tune the thresholds in Config so a median player gets Bronze, and Gold takes skill.
   - The Podium stays for the top 3 when 2 or more players are in the server. With 1 player, skip the Podium and show only the medal plus "Cycle best: 52,300 (yours)".
   - The HUD cycle bar shows the next medal threshold ("Silver in 6,200"). That's a second goal gradient inside every 5 minutes, even when you're alone, which is when most first sessions happen.
   - The crown only appears with 2 or more players.
3. **Stage the onboarding: one new system per moment, and the rest after game 1. (+0.25, protects the hook)**
   - **Game 1 teaches only** launch and skill shot, flip, the ghost reveal (with a rarity nameplate), GROW, and the Rex bonk (the tutorial Rex Echo).
   - **Hide in game 1:** the daily tracker, the cycle countdown, the crown and LANTERN. Use the outlane kickback, but without a toast.
   - **Unlock the rest in the results hub** after game 1, one item at a time:
     - INDEX glows: "1/14, pick a companion!";
     - the SHOP shows "you can afford Bone Orb";
     - the daily challenges card appears.
   - The crown and cycle bar introduce themselves in game 2, the first time they're relevant.
   - **Mobile HUD budget:** at most 5 always-on items during play: score with multiplier, balls, a thin cycle bar, FLIP and the stick. Best score, the challenge tracker and the jackpot appear as brief slide-ins when they change, or on the cliff board.
4. **Lengthen the tail without new content: Index Mastery stars. (+0.2)**
   - Each of the 14 entries earns stars at 1 / 10 / 50 catches (42 milestones). A star border shows on the Index card and on that companion's glow.
   - Each star pays Fossils on a rising scale (10 / 50 / 200), and a companion's Fossil bonus goes up by +1% per star.
   - That gives players hundreds of small goals between the Ember and the Shadow, and a reason to keep catching Fog Raptors. It also makes companion choice matter, without abilities and still within the scope guard.
   - Add 2 to 3 more prestige skins at 20,000 to 50,000 Fossils, to stretch the shop to about 10 to 15 hours. Each is just a palette preset, so the shop grows from 12 to 15 items. That needs a CD ruling, because the pitch caps the shop at 12.
5. **Make companions visible in play. (+0.15)**
   - When one of your companions matches the species *and* tier of a ghost you catch, it does a quick spin and gives +1 Fossil, with a chirp. This is a visual reaction, not an ability.
   - At the end of each game, the results hub shows "Companions earned you +34 Fossils".
   - Players should feel their collection working, not just read a % in a menu.
6. **Make the crown easy to find and steal. (+0.1)**
   - The crowned orb gets a tall rarity-gold Beam (a pillar of light) visible from anywhere on the table.
   - While you're GIANT, an arrow on your HUD points to the crown.
   - GIANT lasts 10 s, so without a pointer, crown steals will be rare outside Rampage and nobody will learn the mechanic.
7. **Keep the store art about the hook. (+0.1)**
   - **Icon:** the avatar's face in the orb plus the Rex jaws only. No companions, because they're unreadable at icon size.
   - **First thumbnail:** "BE THE PINBALL" with the orb launching off a bone flipper and the Rex bursting out of the fog.
   - **Second thumbnail:** a rarity reveal ("MYTHIC! Shadow Raptor" with a burst), aimed at collectors.
   - **Third thumbnail:** the Podium and crown, to show the social side.

If items 1 to 3 are done, I'd rate the idea **8** (Popularity 7.5, Addictiveness 8, Originality 8). With all 7 done, about **8.5**. Above that, it depends on the build: how the table feels, the camera, and the juice.

### Note to the Producer on the bar
The overall is **7.5**, which is under 8. The remaining gaps are small, specific and additive. Items 1 to 3 are a
Fossil multiplier, an Index credit rule, three thresholds and a UI staging plan, not a rethink of the concept.
Whether they come back as concept try 3 or go to pre-production as required changes is your call. I'd score them the
same either way, and I'll re-rate at 8 if they're adopted as written.

### Lessons (try 2)
1. A collection layer only works if it pays the whole group: shared credit (assists) turns friend competition for rare drops into a reason to play together.
2. Every server-wide social system (crown, podium, leaderboard) needs a solo version, because most first sessions are in near-empty servers.
3. Each system added to fix retention must be staged in after the first game. If they all launch in the first 60 seconds, they bury the hook.

---

## Try 1 (history)

Rated on concept try 1, titled "Ghost Rex Pinball".

### Scores

| Axis | Score | One-line evidence |
|------|-------|-------------------|
| **Popularity potential** | **6 / 10** | "YOU are the pinball" with a ghost T-rex bursting out of fog reads in 2 seconds and nothing on the front page looks like it. But pinball is not a genre kids search for, friends play side by side rather than with or against each other, and there's little to show off beyond a score and 6 skins. |
| **Addictiveness** | **5 / 10** | The 30-second loop is strong: drain near-misses, a gamble on every footprint, a jackpot that keeps climbing, Ghost Surge every 2 minutes. The long loop is thin, though: no currency, no collection, no daily hook, no quests, no rebirth, and only 6 unlocks spread over 250 catches. A player who has a bad run comes away with nothing. |
| **Originality** | **8 / 10** | Ball-rolling games exist on Roblox, but playing pinball *as* the ball, with ghosts you can't see on a genre where you normally see everything, is a real twist and not a clone. It loses points because the score-race structure is conventional. |
| **Overall** | **6 / 10** | It's a fresh, very thumbnail-able concept with a good moment-to-moment loop, but in its current form it's a one-session novelty. The retention and social layers are what separate a 6 from an 8 on Roblox, and the pitch's out-of-scope list cuts most of them. |

#### Popularity breakdown
- **Hook readable in 2 s: strong (8).** An avatar in a glowing orb flying off a bone flipper, with a green ghost Rex face behind it, is a great thumbnail. The title "Ghost Rex Pinball" undersells it, because "Pinball" reads as an old arcade game to a 10-year-old. The hook is "YOU are the ball", so the title should say that.
- **Trend fit: medium (5).** Dinosaurs and spooky-but-cute horror are evergreen. Collect-the-rare-one is trending, but the pitch only half uses it (one Golden Raptor). Pinball itself has no audience on Roblox, which helps the game stand out but gives it no built-in search traffic. The top charts (roleplay, anime combat, brainrot or RNG collecting, simulators, light horror) reward collection and show-off, which the game barely has.
- **Invite friends: weak to medium (5).** A shared table, potion races, ghosts lit up for each other and a jackpot to steal are nice. But everyone runs their own 3-ball game with no shared win moment, no team goal and no direct way to beat a friend except having a higher number.
- **Share or show off: weak (5).** The server banner for a Golden Raptor or a Rex Jackpot is good, but it lasts 3 seconds. There's nothing persistent that other players can see on you except one orb skin.
- **Accessibility: good, with a risk (7).** One big button and a thumbstick work on phones. The risk is that kids who don't know pinball drain in 20 seconds and leave. Being the ball *and* the one who flips is a control idea players haven't seen before, and it needs a forgiving first game.

#### Addictiveness breakdown
- **30-second loop: good (7).** Launch, bumper dings, footprints, the reveal gamble, the flip save. This is the best part of the pitch.
- **Visible progression and goal gradient: weak (4).** Personal best and 6 skins at 10/25/50/100/250 catches. The gap from 100 to 250 is long and empty, and the HUD has no "next thing" between games except the best score.
- **Variable rewards: good (6).** Raptor, Golden or Rex on reveal; random eggs; a growing jackpot. But with only 3 outcomes, the reveal stops being a surprise after about 10 minutes.
- **Session hooks: very weak (2).** No daily rewards, no quests, no streak, no rebirth. The leaderboards are the only reason to come back tomorrow, and they only matter to the top 1%.
- **One more round and mastery: good (6).** "4,100 to beat your best" plus an instant replay works. Perfect Flip, nudging and potion routing give real skill depth.

### What would make it a 10 (ranked by impact)

Each item is buildable with Parts, code, PIL and synth, in one cycle. Lifts are my estimate of the effect on the overall score.

1. **Turn ghost catches into a collection: the Ghost Dino Index, with companion ghosts. (+1.0, the biggest lift)**
   - Every reveal rolls a **species and rarity** from a visible odds table. Keep one raptor model and vary its palette, size, Highlight colour and particles, so it stays buildable: Fog Raptor (common), Moss Raptor, Bone Raptor (uncommon), Moon Raptor (rare), Ember Raptor (epic), Golden Raptor (legendary, 1 in 50) and Shadow Raptor (mythic, 1 in 500, server banner).
   - Show the rarity name and colour on the reveal ("RARE! Moon Raptor") before the catch. That turns every footprint into an RNG roll, which is the loop driving the current collecting hits.
   - Caught species fill an **Index panel** (silhouettes for missing ones, with "x/7" and a % next to each).
   - The player **equips up to 3 caught ghosts as tiny companions orbiting their orb**: a visible flex, and the pets-style collection without trading. Each gives a small bonus, for example +5% score, +1 s on potions or a slightly wider reveal radius.
   - This replaces the flat 10/25/50/100/250 Ghost Log with "complete the Index", which has a natural goal gradient.
2. **Add a persistent currency and a reason every game pays out: Fossils. (+0.7)**
   - Earn Fossils from every game: score / 200, plus bonuses for Perfect Flips and catches. A bad run still pays.
   - Spend them on the cliff at a **Bone Shop**, built in Parts: orb skins, trails, flip-burst colours and launch effects (8 to 12 items, priced so the first buy is about 2 games in and the last is about 3 hours in).
   - The results screen shows Fossils earned and "next unlock: 140 Fossils", alongside "X points from your best". This gives the one-more-game moment a second goal that every player can reach.
3. **Add session hooks: a daily streak and 3 daily challenges. (+0.5)**
   - A 7-day login streak chest with Fossils, plus a guaranteed rare ghost lure on day 7.
   - 3 daily challenges from a pool of about 15, for example "Catch 5 ghosts", "Bonk the Rex", "Light R-O-A-R twice in one ball", "Get 3 Perfect Flips in a row", "Crack 2 Egg Nest eggs".
   - A HUD tracker shows progress mid-game. That's cheap to build and it's the single most standard retention hook on Roblox.
   - (The pitch puts daily rewards and quests out of scope. I'd bring this lean version back in; it's a few hundred lines of code.)
4. **Give the server a shared climax with a winner, plus direct friend interaction. (+0.5)**
   - **Rex Rampage**, every 5 minutes, replacing or extending Ghost Surge: the Rex turns visible and charges around for 30 s, 3 GROW potions spawn, and the server races to bonk it.
   - At the end of each 5-minute window, the **top 3 scorers of that window** appear on a podium on the cliff with a crown, a banner and bonus Fossils. That gives friends a real "I beat you" moment every 5 minutes, which side-by-side endless games don't.
   - Give the current server leader a **crown on their orb**. A GIANT ball that shoves the crowned player steals 10% of their current-ball score. That gives everyone a reason to chase the leader, and gives the leader a reason to watch out.
   - Add a **friend save**: if your ball is sinking in the Tar Pit and a friend's ball touches the pit rim within 1 s, you're popped back out ("SAVED BY name!"). That's co-op inside a free-for-all, and it's very shareable.
5. **Add one big ramp: the speed moment that makes being the ball feel amazing. (+0.4)**
   - A **Spine Ramp** along the left cliff, a fossil spine you ride up and over, which drops you through the Rex's open jaws into the upper table. Add a **skill shot** on launch: a lit target, with +5,000 for releasing at the right charge.
   - Rolling around a flat table gets samey. A ramp gives you speed lines, a whoosh, a camera dip and air time. That's the "rollercoaster" feeling kids replay for, and it's a second thumbnail.
   - Ramp combos (two ramps in 6 s) add another mastery skill. In the pure-Luau 2D simulation, the ramp can be a scripted path: an entry trigger, a tweened CFrame along the spine and an exit velocity. It doesn't need collision physics.
6. **Guarantee the first-minute story instead of leaving it to luck. (+0.3)**
   - The "First 60 seconds" in the pitch relies on a GROW potion and the Rex both being nearby.
   - For a player's **first game ever**, script it: spawn a GROW potion on the launch lane's exit path at about 25 s, and steer the Rex towards that player at about 35 s, so every new player gets the giant bonk in the first minute.
   - Also make the first game forgiving: a 20 s ball save, plus an outlane kickback that saves the first two outlane drains.
   - The jackpot bonk is the hook. If 70% of new players never see it, the game is a 4.
7. **Lead the title with the hook. (+0.2, nearly free)**
   - Use something like "Be the Pinball! Ghost Rex Valley" or "I'm a Pinball: Ghost Rex", rather than "Ghost Rex Pinball".
   - The icon should be the avatar's face in the orb plus the Rex jaws, with no table overview. Small icons on a phone can't show a whole table.
8. **Make the reveal a better gamble: add a fourth hint and a bait. (+0.2)**
   - Let footprint colour hint at rarity once you're close (about 40 studs): grey for common, faint gold for rare. Higher rarities move faster, so they're harder to catch.
   - Add a "Lantern" charge, earned from the Egg Nest or the daily streak, that you trigger with a second mobile button. It reveals everything around you for 5 s.
   - This adds a decision, and gives the Egg Nest a reward players will want.

If items 1 to 5 are done well, I'd expect the idea to rate about **8 to 8.5**: Popularity 7.5, Addictiveness 8, Originality 8. Items 6 to 8 protect that score in the build. A 9 or 10 would also need a lucky trend window and a polished, juicy build. The concept has the ceiling for it; its current scope doesn't.

### Risks the build must not get wrong (score killers)
- **Camera and readability.** If players can't see the flippers when they're near the drain, every drain feels unfair and the game drops to a 3. The Producer's chase-camera note is the most important note in the review.
- **The control paradox.** Nudge plus flip plus launch is three verbs for a ball. Nudge must feel like *aiming*, not driving, or players will ignore the flippers. If it's too weak, players feel passive. Test it with real mobile thumbs, not just keyboards.
- **Crowding.** With 12 orbs on a 180 x 320 table, everyone's orb looks alike near the flippers. Show your own orb clearly: a bright rim, an always-on-top name, and dimmed other orbs near your ball.
- **Dead time while draining.** The relaunch must take under 2 s. Pinball's drain-to-relaunch gap is where phone players quit.

### Candidate comparison
- **A (the pick): 6.** It's the right pick, with the best hook and the best solo play.
- **B (Ghost Pinball Royale): 5.** The "send a haunt to your friend" attack/defend structure is the most *social* idea in the pitch, and it's reliable to build. But the avatar doesn't matter, and the thumbnail is just a pinball table. **Steal its best part for A:** catching a Golden Raptor could let you send one invisible "haunt" raptor to chase the current leader.
- **C (Inside the Machine): 4.** It fails solo and has too much dead time.

I agree with the pick. A has the highest ceiling; it needs the retention and social layers above to reach it.

### Lessons
1. A fresh hook gets the click, but the long loop (collection, currency, daily hooks) decides whether a game is a 6 or an 8. Pitches shouldn't put all of it out of scope.
2. Turn every random reveal into a visible-rarity roll with an index to complete. It's the cheapest way to tap the current RNG-collection trend in any genre.
3. Script the hook moment for each player's first game. Don't let the best thing in the game depend on random spawns.

### Sources (trend check)
- [creation.dev: trending Roblox game genres 2026](https://www.creation.dev/learn/trending-roblox-game-genres-2026)
- [ExitLag: Roblox game genres and popularity 2026](https://www.exitlag.com/blog/roblox-game-genres-and-popularity/)
- [Cubix: top 10 most popular Roblox games 2026](https://www.cubix.co/blog/top-10-most-popular-roblox-games/)
- [games.gg: Roblox top games and trends, December 2025](https://games.gg/news/roblox-top-games-and-trends-december-2025/)
