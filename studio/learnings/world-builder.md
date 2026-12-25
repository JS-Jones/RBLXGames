# World builder lessons (modeler + environment artist, merged)


Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.


Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Parts made at runtime with no Anchored = true fall into the void. Anchor all static scenery.
- Lighting.Technology can't be set from scripts; use Atmosphere, ColorCorrection, Bloom and ClockTime instead.
- (006) A town of one repeated house reads as sparse even with 34 houses; plan 4+ house shapes, height variety and ground clutter from the start, and check the parts used against the budget before calling a town done.
- (006) Export GLBs rotated 180 degrees about Y (negate X and Z): Roblox then imports nodes exactly as authored (measured on the server).
- (006) Load mesh packs in parallel in a background task and swap them in for part fallbacks, so World.Build never waits (4 packs in 0.42 s).
- (006) Check faces on every skin tone: dark ink mouths vanish on dark skin. And look at small props as a parent would (a white whistle with an orange tip read as a cigarette).
- (006) Count triangles for the whole scene in view (houses x copies + ground + countryside), not per asset: 62 houses of 4k each blew a 300k phone budget on their own.
