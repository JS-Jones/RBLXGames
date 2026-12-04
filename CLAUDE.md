# Roblox games: one new game every other day

Each run of the scheduled task makes **one new, finished, original Roblox game** and publishes it.

## Layout

- `games/NNN-slug/`: one Rojo project per game (`default.project.json`, `src/{server,client,shared}`, `game.json`)
- `slots.json`: the pre-made Roblox experiences that games publish into, one game per slot
- `scripts/publish.py`: uploads `build/<game>.rbxl` to the next free slot and records it
- `scripts/check.sh <game>`: lint (Selene) and build (Rojo) one game
- `build/`: compiled place files (git-ignored)

## Each run, in order

1. **Pick a concept.** Read every `games/*/game.json` first. Choose a genre and core mechanic
   that differs from the last 3 games (rotate: obby/platformer, tycoon/simulator, PvP/minigame,
   puzzle, racing, survival, co-op, rhythm, tower defense, exploration...). The idea, name,
   characters and look must be original. Never recreate a specific existing game, even renamed.
2. **Build it** in `games/NNN-slug/`, NNN being the next number. Copy the structure of
   `games/001-prism-drop`.
   - All geometry, UI and effects are made in code or in `default.project.json`. **Do not use
     asset IDs** (meshes, decals, sounds, animations): they may be missing or moderated.
   - Server-authoritative: the server owns game state and validates every RemoteEvent arg.
   - Wrap DataStore calls in `pcall`. Save on PlayerRemoving and BindToClose.
   - It must be playable **solo** and with several players, with a clear goal, a win state,
     a HUD, a lobby or spawn, and an in-world sign or intro explaining how to play.
   - Keep it focused: one polished core loop beats many half-features.
3. **Check it**: `scripts/check.sh NNN-slug` must report 0 errors and 0 parse errors and build.
   Then re-read the server script end to end, looking for logic bugs (round never ending,
   players stuck, nil indexing, a race with character loading).
4. **Write `game.json`** with name, genre, description (≤ 1000 chars, family-friendly) and created date.
5. **Publish**: `python3 scripts/publish.py NNN-slug`.
   - If no free slot or the key is missing (HTTP 401/403), don't fake it: commit the game anyway
     and say clearly in the final message what's blocking publishing.
6. **Commit and push** to `main`: `git add -A && git commit -m "Game NNN: <Name>" && git push`.
7. Final message: game name, one-line pitch, how to play, the Roblox link (or what blocked it).

## Tooling

Rojo and Selene come from `cargo install rojo selene --locked` (the environment setup script
does this). Selene uses `roblox_min.yml` (Roblox globals only) because the full Roblox standard
library needs a download that's blocked here.
