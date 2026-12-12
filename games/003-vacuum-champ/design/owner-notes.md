# Owner notes: game 003

## 2026-12-12: villain look (owner, in chat)
- Owner: "Please use the reference material link when making models, as close as possible ... Mike Tyson but as a vacuum cleaner ... You can use imitation face mark, etc. but it should be a reflection of Mike Tyson."
- The Instagram references can't be opened here (the host can't be reached, and the posts need a login). Screenshots go in `inspiration/003/` if the owner adds them.
- The Producer warned about Roblox's rules on real people's likeness and the moderation and takedown risk. **The owner chose "Closer caricature" and accepts that risk.**
- **Ruling (this replaces "fully original" in the pitch):** the vacuum villain is a clear CARTOON CARICATURE of a famous heavyweight champ. It has:
  - a stylised tribal-style face mark over the left eye (our own drawing in that spirit, not a traced copy)
  - a heavy brow, a stocky neck and a shaved-head look on the vacuum's "head" housing
  - black trunks and boots, a gold belt and red gloves
  - a peek-a-boo guard, a bob-and-weave bounce and a gold tooth
- **Still never, anywhere:** the real name (not in game text, store page, asset names, code or files uploaded to Roblox), real photos or traced likeness, his real voice or voice clips, verbatim catchphrases, and references to real incidents (no ear-biting, legal or crime jokes). The villain keeps its own name. Violence stays cartoony: KOs, bagging, ragdoll and respawn.

## 2026-12-12: owner reference screenshot (`inspiration/003/owner-reference-grid.webp`)
The owner sent a grid of AI "pun hybrid" images: a burger, a thumb, a porcupine, a sneaker, a bison, a vacuum and a bike, each fused with the same boxer's face. **The key reference is the vacuum one (bottom left).** Read it like this:
- **Body:** a hugely muscular, bald, brown-skinned figure crawling on ALL FOURS like a gorilla or quadruped. It has big arms planted on the floor and a heavy brow, a scowl and the face mark over the left eye/temple.
- **Vacuum fusion:** a cordless STICK vacuum is built into the body. The handle and trigger sit on the upper back. A cyclone canister (ribbed cones, a clear dust bin showing dust) forms the torso and back. A long chrome wand runs down the front to a floor head (motor-bar brush) with little LEDs, under the front hands. The back legs end in chunky wheel/caster hubs.
- **Arena / setting** (shared by every image): a warm, cozy **living room or den** at **golden hour**, with sunset through big windows. It has a patterned rug, wood floors, leather armchairs, a lamp, and **framed black-and-white boxing photos and trophies on the walls**. The other images are the same pun format ("<Thing> Tyson"), which shows the owner's comedy taste: deadpan, realistic, absurd fusion.

**Producer rulings for the build:**
- In Roblox's blocky low-poly style, the villain is that silhouette: a muscular quadruped "boxer body" fused with a stick vacuum. Its boxing gloves can go on the front hands when it rears up to punch, plus the belt.
- **No brands:** don't use the vacuum maker's name, logo or exact purple-and-grey trade dress, and no sneaker or burger brands. Use our own colors on a generic cyclone canister.
- **No name puns that contain the real person's name** (that's the same rule as before). The villain gets its own punny name.
- The map is the golden-hour living room or den, with a boxing-memorabilia wall. Use our own generic boxing art, not real photos.

## 2026-12-12 ~15:50Z: OWNER REDESIGN (owner, in chat, verbatim)
> "I hate it. lets do a complete redeisgn. Make it a shooter, different guns. Make a high poly model that resembles the photos i gave you. Simple is best --> more damge you do, the more money you make to buy better guns. Make sure the gun models also look good."

**What this means (Producer):**
- **Concept:** the run/hide survival concept is replaced (archived in `design/rejected/v1-survival/`). The new core is a SHOOTER: players shoot the giant vacuum-boxer boss. **Damage dealt = money**, and money buys better guns. Simple is best.
- **Villain model:** HIGH POLY, resembling the owner's reference (`inspiration/003/owner-reference-grid.webp`, the vacuum panel), as a real mesh (MeshPart), not blocky parts. That needs a new asset pipeline: generate the mesh in Python, export GLB/FBX, upload as a group-owned Model asset (Open Cloud), and load it in game.
- **Guns:** several distinct guns that LOOK GOOD (detailed meshes), each clearly better than the last.
- **Still binding:** no real name anywhere, no brands, no real incidents, cartoony (no gore). The boss gets KO'd, not killed. The owner's earlier "closer caricature" choice still stands, risk accepted.
- **Producer call (owner can override):** the guns are stylised, chunky sci-fi/arcade blasters, not real-world firearms. That keeps the Roblox maturity rating low for a game about shooting a caricature, and they read better at Roblox scale.

## 2026-12-12 ~16:10Z: owner changes to concept v2 (verbatim)
> "Just one big boss. No levels to the boss. Everyone is just trying to work together to kill him. His attacks are sucking people in, punching, etc. the game is meant to be difficult with most attacks ragdolling or one shot killing. The game will be called beat Mike Tyson. So make sure it resembles Mike Tyson as detailed as can be. Specifically the image I sent"

**Rulings:**
- **ONE big boss, NO levels.** No level-ups, no Title Fight ladder and no "comes back bigger". The whole server works together to KO him. Each fight is one boss battle: the boss's HP scales with the number of players, and a KO gives the payout, the MVP and the Final Blow; then a short break and a fresh fight against the same boss.
- **HARD:** suction, punches, slams and more; most attacks ragdoll you or one-shot you (KO'd, then respawn after a delay). Danger must be very real.
- **Kept from v2:** damage = cash = better guns (10 guns, Mix style), the floating damage numbers, the damage board, MVP, Final Blow, Hot Gun drops, the weak spots and the monetization.
- **Name: "Knock Out the Vacuum"** (the owner picked it after the Producer declined the real name). The owner asked for "Beat Mike Tyson"; the Producer declined. A monetized game that uses a real person's name and face as the target is commercial use of his identity without consent, and a takedown risk for the group. The owner then chose this title.
- **Likeness:** match the owner's reference image (the vacuum panel) as closely as possible as a CARICATURE in the spirit of the image: the silhouette, the muscular bald boxer body, the heavy brow, the scowl, the stylised face mark over the left eye/temple and the gold tooth. It is not a portrait-accurate copy of a real face. The earlier rules still hold: no real name anywhere (title, store, assets, code), no brands, no real incidents.

## 2026-12-12: owner's close-up reference (`inspiration/003/owner-reference-vacuum.jpg`): "Make it look more like this"
This is now THE model reference: a full-size version of the vacuum panel. Read it like this:
- **Body:** a HUMAN-proportioned, extremely muscular man on all fours, push-up style, not a gorilla. Straight arms, hands planted flat on top of the floor head. Visible veins and muscle striations, and a warm brown, sweaty skin sheen.
- **Head:** human, bald and rounded, with a heavy brow, a hard stare and a flat-lipped scowl. A tribal face mark curls from the left eyebrow up over the temple.
- **Vacuum fusion:**
  - a cordless stick vacuum is embedded in the back and torso
  - a looped handle with a red trigger stands up off the upper back
  - a ring of cyclone cones sits over the shoulders
  - a CLEAR dust bin full of grey dust forms the belly/side
  - a motor cylinder with vents is at the rear, where the hips would be
  - a ribbed hose collar sits at the neck, and a chrome wand with a red button runs down under the chest to a wide floor head with a striped brush roll and 3 white LEDs at the front
- **Back legs:** muscular thighs kneeling straight onto big wheel hubs (no feet). Note there are NO boxing gloves and NO belt in this image.
- **Arena:** the same golden-hour living room: patterned rug, leather armchair, lamp, framed boxing photos, sunset through the window.

**Rulings:** match this image. Bare hands in the crawl; the gloves appear only on the punch poses (he's a boxer, and that's the attack read). Use gunmetal and chrome with our OWN accent colour (copper/red) instead of the purple. No logo, no wordmark, no "Mike Dyson" text. The leg tattoo is left out. Same likeness limits as before: our own face-mark drawing, a high-poly caricature, no real name.
