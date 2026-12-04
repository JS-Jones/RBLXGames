#!/usr/bin/env python3
"""Publish a built game to the next free Roblox experience slot.

Usage:
    python3 scripts/publish.py <game-folder-name>          # e.g. 001-prism-drop
    python3 scripts/publish.py <game-folder-name> --dry-run

Reads slots.json, picks the slot already assigned to this game (re-publish)
or the first empty slot, uploads build/<game>.rbxl as a Published version via
the Roblox Open Cloud Place Publishing API, then records the result in
slots.json.

Auth: the x-api-key header. In the cloud environment the network proxy injects
the saved key; locally, set ROBLOX_API_KEY.
"""

import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SLOTS = ROOT / "slots.json"
API = "https://apis.roblox.com"


def request(method: str, url: str, body: bytes, content_type: str) -> tuple[int, str]:
    req = urllib.request.Request(url, data=body, method=method)
    # Placeholder is replaced by the proxy when a credential is saved for the host.
    req.add_header("x-api-key", os.environ.get("ROBLOX_API_KEY", "proxy-injected"))
    req.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            return resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry_run = "--dry-run" in sys.argv
    if len(args) != 1:
        print(__doc__)
        return 2
    game = args[0]

    game_dir = ROOT / "games" / game
    place_file = ROOT / "build" / f"{game}.rbxl"
    if not game_dir.is_dir():
        print(f"No such game folder: {game_dir}")
        return 1
    if not place_file.is_file():
        print(f"Build it first: rojo build games/{game} -o build/{game}.rbxl")
        return 1

    data = json.loads(SLOTS.read_text())
    slots = data["slots"]
    slot = next((s for s in slots if s.get("game") == game), None)
    if slot is None:
        slot = next((s for s in slots if not s.get("game") and s.get("universeId") and s.get("placeId")), None)
    if slot is None:
        print("No free slot with universeId/placeId in slots.json. Create more experiences and add them.")
        return 1

    meta_file = game_dir / "game.json"
    meta = json.loads(meta_file.read_text()) if meta_file.is_file() else {}

    universe, place = slot["universeId"], slot["placeId"]
    print(f"Publishing {game} -> universe {universe}, place {place}")
    if dry_run:
        print("(dry run, nothing sent)")
        return 0

    url = f"{API}/universes/v1/{universe}/places/{place}/versions?versionType=Published"
    status, body = request("POST", url, place_file.read_bytes(), "application/octet-stream")
    print(f"Publish: HTTP {status} {body}")
    if status != 200:
        return 1
    version = json.loads(body).get("versionNumber")

    # Best effort: set the place's display name and description.
    if meta.get("name"):
        patch = {"displayName": meta["name"], "description": meta.get("description", "")}
        url = f"{API}/cloud/v2/universes/{universe}/places/{place}?updateMask=displayName,description"
        status, body = request("PATCH", url, json.dumps(patch).encode(), "application/json")
        if status == 200:
            print("Name/description updated.")
        else:
            print(f"Warning: could not set name/description (HTTP {status}): {body[:300]}")

    slot["game"] = game
    slot["name"] = meta.get("name", game)
    slot["version"] = version
    slot["publishedAt"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
    SLOTS.write_text(json.dumps(data, indent=2) + "\n")
    print(f"Done: https://www.roblox.com/games/{place}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
