# Genre checklist: tycoon (pad builder) + simulator extras, for Rock Tycoon
Copied from `studio/genres/tycoon.md` (new this cycle); the simulator items that apply are added at the end.

## Core conventions
- [x] Step-on ground pads with name and price above; touch on every device — GDD §5.1 (+ a Buy prompt for accessibility)
- [x] Cheap chain early — §4, §7: first pad ≤ 60 s from spawn, 13 pads by ~3 min ($5 → $40)
- [x] Only the next pad per chain exists, next to what it upgrades — §7 (chains by tool rack, tank, belt, ledge, trailheads)
- [x] Buying builds something visible — §5.1 build-in animation; belt, gates, rows, bins, areas, producers all physical
- [x] Visible production chain — §5.2-5.7 rock → backpack → tank → furnace → belt → platform → drop → bins
- [x] Upgraders visibly change the product — §5.5 gate flash + "×1.5" pop + "$" label on platform balls
- [x] Areas unlocked by pads, visible before purchase — §6.1, landmarks visible from the plot (style.md), progress map §11
- [x] Clear end goal with resets/keeps — §8 Rebirth Altar from the Elemental Altar on, confirm card
- [x] Late automation — §6.6 Cliff Belt and §6.5 elemental producers (mining/trekking stay manual: owner)
- [x] Exact save incl. factory state — §15 (veins, pack, tank, platform, belt balls → platform)

## Feedback and readability
- [x] Formatted numbers — §1 UI.Format
- [x] Affordable pads glow, others red price — §5.1, style.md "Tycoon pads"
- [x] Money on HUD with pop and sound — §11; every ball slam credits with 002's tally and slam
- [x] Next-goal line — §11
- [x] Opening guide arrows — §4, §11
- [x] Tooltips that stay — §11

## Difficulty and fail states
- [x] Pacing targets measured by a bot — §2, `design/economy.py`
- [x] No softlock — §6.2 derived-price proof (≥ 1.24× per stage) + §6.3 last-resort safety net
- [x] Exponential costs and rewards; longest pad gap ≤ 6 min — §2, §12
- [x] Never only waiting — while saving you mine, trek, drop; events and GOALS fill gaps (§10)

## Multiplayer in this genre
- [x] No griefing — N/A by design: single player server (owner binding rule)
- [x] Rejoin keeps everything — §15, §16
- [x] Mobile buttons for every action — §5.2 MINE, §5.7 DROP, pads by touch, AUTO toggle
- [x] Social / competitive pull — §10 global boards (Best Drop, Richest, Rebirths) with your rank

## Simulator extras that apply
- [x] Trainable stats that visibly change play — backpack slots, boots (walk speed + dust), pickaxe levels (§5.2-5.3)
- [x] Cosmetics others/you see where the action happens — trails on dropped balls, pickaxe skins (§9)
- [x] AFK — N/A as stations (tycoon); the idle path is the Cliff Belt + elementals (§6.6, §6.5)
- [x] Quests / milestones board with CLAIM — §10 GOALS
- [x] Luck shows its odds/cues — best-lane glow on the ledge, bin values on the bin faces (§5.7, §5.9)
- [x] Rare jackpots stay rare — the ×100 jackpot cup drifts along the middle third (2-5% of aimed balls), stage 6 only
- [x] Danger — N/A (no lives in a tycoon); the challenge is finite rocks, the trek and the price curve (§2)
