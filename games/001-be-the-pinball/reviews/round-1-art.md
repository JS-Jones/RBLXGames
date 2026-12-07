# Round 1 art review (build v47)

Renders: top, side, iso, hero, hero_alt, model_gallery, model_rex. Renderer limits (wedges and cylinders drawn as boxes, no SurfaceGui text, flat fixed light) are not flagged.

**Verdict:** the models are good. The ghosts are colourful, tiered and cute, and the Rex reads at once with red eyes and teeth. The world failed the mood: scenery, fog, sky and floor were all the same grey-green value and hue, so lime glows sat on green, the sky read as an overcast day, and nothing in the world says "ghost". I fixed the palette in Theme. What's left is ghost presence and a few read-order items.

## Fixed by art-director (Theme.luau + style.md, check.sh passes)
- [x] **BLOCKER, art-director (Theme): monochrome grey-green world, no night.** Scenery now uses a cool blue-slate night: Mist 84,104,128; Stone 68,78,98; StoneDark 48,56,74; StoneLight 96,110,134; MossDeep 28,36,44; Bark 26,28,40. Calm Atmosphere is 78,100,128 / decay 28,36,64. OutdoorAmbient is 92,106,130, Ambient 70,80,98, ColorShift_Top 176,196,230, and CC saturation goes from -0.12 to -0.02 with a cool tint. Surge fog is now teal-green (70,132,118), so the ghost phase visibly changes hue. Rising is dusty violet-grey. Green now belongs only to the table floor and the glows. An offline preview with the remapped colours shows a night sky, a green table that pops, and bone fossils and lime as the brightest things. **Environment-artist:** rebuild only. All colours come from `C.*`, and the Valley/Landmark `Lerp(C.Mist)` tints follow automatically.

## Open issues
1. **BLOCKER, environment-artist: no ghost in the world at rest, so "ghost dinos" isn't sold.** Fix:
   - Put 2 RexEye Neon balls (1.6 studs, Transparency 0) in the landmark skeleton's skull sockets, plus a PointLight (RexEye, Brightness 1, Range 14).
   - Place 3–4 ambient ghost silhouettes on cliff ledges facing the table, using existing `Models.Ghost*` at tiers Fog, Moss and Moon. Set body Transparency 0.7, keep the eyes Neon, add no Highlight, set CanCollide false, and keep them outside the playfield so they don't compete in the read order. Tag them `AmbientGhost` so Rampage can hide them.
2. **MAJOR, modeler: the stone Rex Skull Gate reads as a plain box** (upper-left of the table), even allowing for the renderer. Fix: make the brow and snout Blocks with 1.5-stud steps, add 4 BoneShade Block teeth along the jaw edge (Blocks, so they render), and make the eye sockets Tar Blocks behind the Glow eyes. Keep it at or under 40 parts.
3. **MAJOR, environment-artist: the Tar Pit reads as one emerald line, not a black pool (read-order #3).** Fix: raise the `Pool` top to h -0.05 (it's at -0.3 now, hidden by the floor edge). Add a second `Glow` strip 0.3 thick along the top edge (y 10) of the pool, so the pit is framed by two emerald lines. Add `TarBubbles` at Rate 8 (Theme already has them) if they aren't emitting.
4. **MAJOR, environment-artist: empty potion pads (6 pale squares mid-field) compete with footprints (read-order #4).** Fix: empty pad `Ring` uses `C.Tar` with Transparency 0.3 instead of Mist. Only filled pads glow. The `PedestalEmpty`/Mist token is fine elsewhere.
5. **MINOR, environment-artist: HeroCamera crops the landmark skeleton at the top of the frame** (hero.png). Fix: aim the target 12 studs higher, or move the eye back 15 studs, so the full arch and skull are in frame. This matters for store art.
6. **MINOR, environment-artist: far rings were lerped toward a lighter Mist, so the farthest rocks were the brightest.** This is now fixed by the darker Mist. Keep `mist` at 0.0 / 0.3 / 0.55 and don't add light caps to the far ring.
7. **MINOR, ui-engineer: hardcoded colours in UI and fallbacks.** These are `Podium.luau:82` (white label), `UI/Reveal.luau:146` (gold gradient), `Reveal.luau:427` (PlateColor) and `Kit.luau:322` (ViewportFrame Ambient 170,180,175, which is the old grey-green). Fix: use `Theme.UI` / `Theme.Colors` tokens. Set the ViewportFrame Ambient to `Theme.Lighting.Base.OutdoorAmbient` lifted to 150,160,180 so ghost cards match the new night.
8. **MINOR, art-director (Theme), FIXED: the Fog-tier ghost read as default grey in the gallery.** Fog Body and CompanionColor are now 205,220,240 and HighlightFill is 190,205,228, a cool pale ghost. Modeler: nothing to do, because the values come from Theme.

No floating or clipping parts were seen. No default-grey (163,162,165) parts were found in the dump.

## Round 1 fixes check (build v50, renders top/iso/hero/hero_alt)
The night palette works. The sky is navy, the cliffs are blue-slate, the green table and lime glows pop, and the bone fossils and moon are the brightest things in the frame. No default-grey parts and no floating or clipping parts were seen.
- [x] **Night / monochrome world (Theme):** resolved.
- [x] **1. Ghost presence:** resolved. Ambient ghosts stand on the ledges (lime, pale Fog, violet Moon, and a pale one on the right in hero.png), and the landmark skull has red RexEye sockets (iso, hero_alt).
- [x] **2. Skull Gate:** resolved. It now reads as a dark stone skull with Glow eyes and teeth at the top-left of the table. It's no longer a box.
- [~] **3. Tar Pit:** mostly resolved. Its emerald edge line reads clearly along the bottom rail in hero.png and hero_alt.png. No render angle shows the black pool face-on, so I can't confirm the pool itself, and I'm not flagging it further.
- [x] **4. Empty potion pads:** resolved. They're dark slate squares that no longer compete with footprints. Theme `Potions.PedestalEmpty` is now `P.Tar`, plus `PedestalEmptyTransparency = 0.3`, so emptied pads stay dark at runtime.
- [~] **5. HeroCamera:** improved. The ribcage arch is in frame, but the scoreboard covers its lower half and the skull (with the red eyes) is off-frame to the right. **REQUEST, environment-artist, MINOR:** move the HeroCamera target about 20 studs toward the landmark skull (+X in world) so the skull and eyes are in frame. This isn't blocking: Phase 7 store art will use a custom `--shot`.
- [x] **6. Far rings:** resolved. The far ring is not brighter than the near ones.
- [x] **7. UI hardcoded colours:** resolved. The Kit ViewportFrame Ambient is 150,160,180. Podium and Reveal have no literals left. The remaining `fromRGB` calls are only nil-fallbacks behind Theme lookups, which is fine.
- [x] **8. Fog-tier ghost:** resolved through Theme.

**Theme follow-ups:** none needed this round.
