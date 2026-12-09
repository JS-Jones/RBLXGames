# Element catalog: every game's parts, for reuse

One file per game lists every element: systems, world pieces, models, UI, audio and image asset IDs, and tests.
Each element has a path, what it does, and a reuse tag:
- **Kit**: in `lib/Kit` already, so use the kit version.
- **Adaptable**: copy it into the new game and adjust it.
- **Game-specific**: only for reference.

**Check here before building anything new.** The tech plan, the model list and the audio plan must list what they reuse.
Uploaded audio and images are group-owned, so a later game can use the same asset ID.

The Producer writes each game's file in Phase 8: run `python3 scripts/catalog.py games/NNN-slug > studio/catalog/NNN-slug.md`, then tag it.

| Game | Genre | Notable reusable elements |
|---|---|---|
| [001 Be the Pinball](001-be-the-pinball.md) | Pinball + collection | 2D pinball sim and bot, ball PvP and knockouts, hidden-enemy reveal with rarity tiers, size potions, crown steal, neon signs, 20 original audio tracks, primitive dinosaur models |
