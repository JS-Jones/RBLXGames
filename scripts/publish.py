#!/usr/bin/env python3
"""Publish a built game to its Roblox experience slot.

Usage:
    python3 scripts/publish.py <game> [--saved] [--slot N] [--dry-run]

    <game>     e.g. 001-slug (looks in games/), or a path to a Rojo project folder
    --saved    upload a Saved (test) version: NOT live, players don't see it. Used for tests and renders.
    --slot N   force slot N (1-based) and don't record anything in slots.json (for tool self-tests)
    --dry-run  show what would happen

Picks the slot already assigned to this game, or the first free one. Uploads build/<name>.rbxl
(run scripts/check.sh first), prints `version=N`, and records the slot in slots.json.
A Published upload then runs store_page.py: name, description, icon, thumbnails, and Public visibility
(pass --no-store to skip).
"""

import json
import sys
from datetime import datetime, timezone

from roblox_api import ROOT, find_slot, game_dir, request, save_slots


def main() -> int:
    argv = sys.argv[1:]
    saved = "--saved" in argv
    dry = "--dry-run" in argv
    slot_index = None
    if "--slot" in argv:
        slot_index = int(argv[argv.index("--slot") + 1])
    positional = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] != "--slot")]
    if len(positional) != 1:
        print(__doc__)
        return 2

    gdir = game_dir(positional[0])
    game = gdir.name
    place_file = ROOT / "build" / f"{game}.rbxl"
    if not place_file.is_file():
        print(f"Build it first: scripts/check.sh {positional[0]}")
        return 1

    data, slot = find_slot(game, slot_index)
    if slot is None:
        print("No free slot in slots.json. Ask the user to create more experiences and add their IDs.")
        return 1
    universe, place = slot["universeId"], slot["placeId"]
    kind = "Saved" if saved else "Published"
    print(f"{kind} upload: {game} -> universe {universe}, place {place}")
    if dry:
        print("(dry run, nothing sent)")
        return 0

    status, body = request(
        "POST",
        f"/universes/v1/{universe}/places/{place}/versions?versionType={kind}",
        place_file.read_bytes(),
        "application/octet-stream",
    )
    if status != 200:
        print(f"Upload failed: HTTP {status} {body[:500]}")
        if "busy" in body.lower() or status in (409, 503):
            print("Hint: 'Server is busy' that lasts usually means the owner has this place open in Studio. Test on the"
                  " spare slot meanwhile (--slot 5 for tests) and ask the owner to close Studio.")
        return 1
    version = json.loads(body).get("versionNumber")
    print(f"version={version}")

    meta_file = gdir / "game.json"
    meta = json.loads(meta_file.read_text()) if meta_file.is_file() else {}

    if slot_index is None:
        now = datetime.now(timezone.utc).isoformat(timespec="seconds")
        slot["game"] = game
        slot["name"] = meta.get("name", game)
        if saved:
            slot.setdefault("status", "testing")
            slot["testVersion"] = version
        else:
            slot["status"] = "published"
            slot["version"] = version
            slot["publishedAt"] = now
        save_slots(data)
    if not saved:
        print(f"Live version uploaded: https://www.roblox.com/games/{place}")
        if meta.get("name") and "--no-store" not in argv:
            import subprocess
            cmd = [sys.executable, str(ROOT / "scripts" / "store_page.py"), str(gdir)]
            if slot_index is not None:
                cmd += ["--slot", str(slot_index), "--keep-private"]
            return subprocess.call(cmd)
    return 0


if __name__ == "__main__":
    sys.exit(main())
