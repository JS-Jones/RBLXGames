# Learnings: art-director

Short lessons from past games. Newest at the bottom. Entries marked [USER] come from the user and are never removed.

- Map renders: iso/side views draw balls, cylinders and wedges as their bounding boxes; the top view draws balls as circles. Judge silhouettes with that in mind.
- Judge the whole frame for hue, not just value: a mid-value grey-green world with lime accents and a grey-green sky reads as an overcast day. Keep scenery cool (blue-slate), keep green for the play area and glows, and preview palette changes offline by remapping colours in dump.json and running render_map --from-json.
- (006) Give each colour one job before designing danger cues; if a goal is red, threats need white flash, outline and motion. Put a town's silhouette in its Persistent impostor so it reads before streaming in.
