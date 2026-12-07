# Publishing a game yourself (e.g. while Claude is on a usage cooldown)

Every game lives in its own experience (see `slots.json`). Game 001 "Be the Pinball" is **slot 1**:
universe `10782014337`, place `94781409845660`, owned by group `917179301`.
The studio always keeps a tested, playable **Saved** version uploaded (`lastGoodVersion` in the game's `status.json`).
A Saved version isn't live yet. It's what opens in Studio.

## Play it and publish it (Roblox Studio)
1. Go to create.roblox.com, open **Creations**, switch the owner to the group, and find the experience (it may be called "Place1").
2. Click **Edit in Studio**. Studio opens the latest Saved version.
3. Press **Play** (F5) to test it. Use **Test → Clients and Servers** to try more than one player.
4. Publish: **File → Publish to Roblox** (Alt+P). This makes the current version live.
5. Make it visible. Either:
   - in Studio, **Home → Game Settings → Permissions**, set Playability to **Public** and Save; or
   - in Creator Hub, open the experience, then **Configure → Basic Settings**, then Privacy: Public.
6. Store page (Creator Hub → the experience → Configure):
   - **Name and description:** the text is in `games/NNN-slug/game.json` if it exists, or the pitch in `design/pitch.md`.
   - **Icon and thumbnails:** in `games/NNN-slug/store/`, if they were made yet.

## Older versions
Creator Hub → the experience → the place → **Version History**: any version can be restored, then published.

## Editing the code yourself (optional)
The game's source is in `games/NNN-slug/src`, synced into Studio with Rojo.
1. Install the Rojo Studio plugin.
2. Run `rojo serve games/NNN-slug/default.project.json` from the repo.
3. Click **Connect** in the plugin.

Changes made directly in Studio aren't in the repo. Tell Claude what you changed (or commit the files) so the next
run doesn't overwrite your work.
