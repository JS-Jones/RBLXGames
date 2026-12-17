# Game 005 plan: Cliff Drop Tycoon (for the owner to approve)

**Your idea, built on game 002.** You live on a ledge at the top of a mountain, and the cliff below you is your own
ball-drop board. It starts almost empty, and you build it with step-on buttons all the way down to the valley.
**Single player (your note, 2026-12-17):** one player per server, so the whole mountain is yours.
Idea rating: **8/10** (popularity 8, addictiveness 8, originality 8; the first try scored 7, so we reworked it).

## 1. The pitch
- **Name:** Cliff Drop Tycoon
- **One-liner:** "Mine rocks to make balls, pour them down your own mountain, then jump in and RIDE your pour into the jackpot."
- **The fantasy:** you own a whole mountain and its mountain-sized ball drop. Every button makes your next drop visibly bigger and deeper,
  and you can dive in with your own balls. That last part is something no other tycoon has.
- **Look:** a chunky low-poly mountain, snow at the top and gold in the valley. Each board is a white marble slab
  with gold pegs and gold-trimmed bins. Simple and readable, slightly muted (your 002 note on brightness).

## 2. The core loops
- **30 seconds:** whack a glowing rock (3 hits, with a 15% CRIT for double ore). The ore stacks on your head (002's
  two-arm carry) and auto-drops into the Forge 8 studs away. Balls stream out in under 3 s. Step on **DROP**: the
  camera falls with the balls, every peg flashes, and the bins slam with Gold. Then step on the next button.
- **5 minutes:** buy pegs, then a new peg type, then bin multipliers, then **Extend Down**. The bin row plunges one
  zone lower, so the next drop falls further and pays more. Ride a pour into the ×5 centre bin. Crack a Mother Lode when it lands.
- **Session:** push through the 6 zones (Snowcap → Pine Ridge → Waterfall → Crystal Cave → Magma Roots → Gold Valley).
  The Gold Valley Vault is visible from the first second, and reaching it unlocks **Avalanche** (prestige).
- **Drops stay 6-8 s at any depth.** Balls speed through zones you've already cleared, and pours can overlap.

## 3. The ball-supply loop (the "scavenge balls" part)
- **Recommended: mine → Forge.** There are 4 rocks on your plot and they respawn fast. Ore tiers glow so you can read
  them from range: Stone, Iron, Gold, Crystal (deeper zones unlock better rocks). A rare **Geode** (hand-mining only)
  cracks into a special ball (Rainbow, Splitter or Magnet) for your Marble Collection.
- **Automation, tycoon style, all bought with buttons:** Auto-Drill on a rock → conveyor to the Forge → Forge Speed
  and Balls-per-Ore → Auto-Pour. Late on, the plot runs while you're AFK, but hand-mining still gets the CRITs and Geodes.
- **Alternatives we considered:**
  - **A volcano that rains rocks on everyone:** luck-based, with dead time and stealing.
  - **Digging the board out block by block:** too many parts, and it becomes a chore.
  - Mining wins because the first balls fall within about 10 s, so it never feels like a chore.

## 4. The unlock tree (button order; all buttons are on your summit plot, and a path of pads grows as you buy)
| Zone | Buttons, in order (about 6-8 per zone) | New in this zone |
|---|---|---|
| 1. Snowcap | Pegs row 1 → Pegs row 2 → Bins ×2 → +1 ball/ore → Rock #5 → **Extend Down** | the RIDE pad (about 0:45) |
| 2. Pine Ridge | Bumpers → Auto-Drill I → Bins ×3 → Pegs rows → Iron rocks → **Extend Down** | bumpers, the first automation |
| 3. Waterfall | Spinners → Conveyor → Forge Speed → Jackpot bin ×25 → **Extend Down** | spinners, the hidden cave (M2) |
| 4. Crystal Cave | Splitters → Crystal rocks → Auto-Pour → Bins ×5 → **Extend Down** | splitters, the AFK loop complete |
| 5. Magma Roots | Portals → Auto-Drill II → Jackpot ×50 → Bins ×8 → **Extend Down** | portals |
| 6. Gold Valley | Moving gem rings (002's doubling rings) → Jackpot ×100 → the Vault → **AVALANCHE** | prestige |
Each zone also has a one-time **zone chest** on its ledge.

## 5. Progression and prestige
- **Pacing targets (002 lesson: a fast early game):** first Extend Down at about 1 min, zone 3 at about 10 min, Gold Valley
  at about 60-90 min. We measure it with a test bot, as in 002.
- **Avalanche:** every peg shakes loose and tumbles down the mountain while the server watches. You restart at the top
  with a permanent ×multiplier, and you keep your Collection, skins and a new banner tier.
- **Also from the Kit:** Goals/Milestones board, 7-day Daily streak, the Marble Collection book, and a Shop (ball skins,
  rider trails, pickaxe skins).

## 6. Single player (was "Multiplayer")
- **One player per server:** the whole mountain is yours. With no part budget to share, the mountain and the board can
  be bigger and more detailed.
- **Solo events every few minutes (Kit Events, run per player):** Mother Lode (a giant rock crashes onto your summit,
  mine it for a big ore haul), Gold Rush (all ore turns Gold) and Meteor Shower (bonus ore rains on your plot). Your own
  peg hits fill a Hype Meter that triggers FEVER.
- **Competition without other players:** global leaderboards across all servers (weekly Deepest Drop, all-time Best
  Pour, Avalanches), shown on a big board on your plot, with your rank.
- **Removed:** neighbours' boards, co-op events, server toasts, Invite Friends. The trade-off: Roblox's discovery favours
  games friends play together, so we lean harder on the solo hooks (Ride the Drop, jackpots, Geodes, global boards).

## 7. Monetization (002's honest setup, already in Kit v2)
- **Passes:**
  - ×2 Gold
  - ×2 Balls per ore
  - Auto-Pour early
  - VIP
  - Golden Pickaxe (more CRITs)
  - Unlock All Zones (like 002's All Floors)
- **Products:** Gold packs, and an instant "Super Ore" crate (fixed contents, not a random paid reward).
- **Pass ideas that suit a solo game:** Faster Forge, Extra Rock slots and a Lucky Geode pass (shown odds).
- **How we sell:** a Starter Bundle, a Daily Deal, purchase signs on the plot, and your guardrailed can't-afford →
  smallest-pack prompt (only on a click, at most every 60 s, never in the first 2 min).
- **Products get created only with your go-ahead.** Until then they show "Soon".

## 8. What's reused, and what's new
- **Forked from game 002:**
  - the deterministic ball sim (every peg collides)
  - the peg and element types (bumper, spinner, splitter, portal), the rings and the sliding jackpot cup
  - the pour, the fall camera, the tally and the slam, and the sounds where they fit
  - the two-arm carry
  - the monetization client, the HUD layout (no overlaps on any device) and the first-time arrow guide
- **From Kit v2:** Robux, Offers, Prestige, Milestones, Events/FEVER, Boards, Daily, Shop, Collection, HUD
  layout, tooltips and booths.
- **New:**
  - one personal board on your own mountain, instead of one shared tower
  - the tycoon buttons
  - mining, the Forge, drills and conveyors
  - Extend Down
  - Ride the Drop and the Cliff Lift
  - the mountain world
  - Avalanche's tumble effect

## 9. Build milestones
- **M1 (core, then your playtest at Gate C):** your plot on the cliff, mining → Forge → DROP, the first two zones of
  buttons, Extend Down, the bins, one jackpot bin, and a lean **Ride the Drop**. Ride the Drop is the hook, so you should
  play it early. If it fights us twice, you get the playtest without it and we tell you.
- **M2 (full build):**
  - all 6 zones and peg types
  - drills, conveyors and Auto-Pour
  - Avalanche
  - solo events, global leaderboards, Shop, Collection and monetization
  - the hidden cave, music and sounds, polish, and the store page, then publish Public on slot 3

## 10. Open questions (my recommendation first)
1. **Name:** "Cliff Drop Tycoon" (recommended) or "Ride the Drop Tycoon"?
2. **Ball supply:** mining → Forge (recommended), or one of the alternatives in section 3?
3. **Ride the Drop in your first playtest (M1)?** Recommended: yes.
4. ~~Server size~~: **answered, single player.** Can a friend ever join you? Recommended: no, keep it purely solo.
5. **Products:** we design the pass list now and create them at ship with your go-ahead (recommended), or will you set them up yourself like late 002?

**Needs you early:** please complete the Maturity & Compliance questionnaire for the slot 3 experience in Creator Hub,
or Roblox keeps it Private. The API scopes check passed.
