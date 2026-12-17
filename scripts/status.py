#!/usr/bin/env python3
"""Keep a game's status.json small: the state NOW and what's NEXT; history goes to log.md (append-only).

Usage (from the repo root):
    python3 scripts/status.py <game>                                     # print the status (what a resume reads)
    python3 scripts/status.py <game> --phase 4B --now "..." --next "..." [--log "..."] [--good 47] [--round 2]
    python3 scripts/status.py <game> --log "QA round 2: 88/90, 2 MAJOR to the engineer"
    python3 scripts/status.py <game> --waive A,B                          # record the owner's gate waivers

status.json = { phase, round, conceptTries, updated, slot?, lastGoodVersion, published?, waivers, now, next }
    now   <= 400 chars: where the game stands (build, tests, blockers). Overwritten each time.
    next  <= 400 chars: the very next steps. Overwritten each time.
games/NNN-slug/log.md: one dated line per event (`--log`), newest at the bottom. Old status.json "notes" are moved
there automatically on the first write (so legacy games migrate themselves).
"""

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from roblox_api import ROOT, game_dir as _game_dir


def game_dir(arg: str) -> Path:
    """Like roblox_api.game_dir, but also accepts a pre-production folder (idea.json, no Rojo project yet)."""
    for cand in (Path(arg), ROOT / arg, ROOT / "games" / arg):
        if (cand / "idea.json").is_file() and not (cand / "default.project.json").is_file():
            return cand.resolve()
    return _game_dir(arg)

CAP = 400


def load(gdir: Path) -> dict:
    p = gdir / "status.json"
    return json.loads(p.read_text()) if p.is_file() else {}


def append_log(gdir: Path, line: str) -> None:
    log = gdir / "log.md"
    head = "" if log.is_file() else f"# {gdir.name}: log (append-only; status.json holds only now/next)\n\n"
    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%MZ")
    with log.open("a") as f:
        f.write(head + f"- {stamp} {line.strip()}\n")


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    st = load(gdir)
    opts: dict[str, str] = {}
    for flag in ("--phase", "--now", "--next", "--log", "--good", "--round", "--waive", "--published"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = argv[i + 1]
    if not opts:
        for k in ("phase", "round", "lastGoodVersion", "published", "waivers", "updated"):
            if k in st:
                print(f"{k}: {st[k]}")
        print(f"now: {st.get('now', '')}")
        print(f"next: {st.get('next', '')}")
        if st.get("notes"):
            print(f"(legacy notes: {len(st['notes'])} chars; the next write moves them to log.md)")
        return 0
    for k in ("--now", "--next"):
        if k in opts and len(opts[k]) > CAP:
            print(f"{k} is {len(opts[k])} chars; keep it under {CAP} (put the detail in --log)")
            return 1
    if st.get("notes"):
        append_log(gdir, "(migrated status.json notes) " + str(st.pop("notes")))
    if "--log" in opts:
        append_log(gdir, opts["--log"])
    if "--phase" in opts:
        st["phase"] = opts["--phase"]
    if "--now" in opts:
        st["now"] = opts["--now"]
    if "--next" in opts:
        st["next"] = opts["--next"]
    if "--good" in opts:
        st["lastGoodVersion"] = int(opts["--good"])
    if "--published" in opts:
        st["published"] = int(opts["--published"])
    if "--round" in opts:
        st["round"] = int(opts["--round"])
    if "--waive" in opts:
        st["waivers"] = sorted(set(st.get("waivers", [])) | {w.strip() for w in opts["--waive"].split(",") if w.strip()})
    st["updated"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%MZ")
    order = ["phase", "round", "conceptTries", "updated", "slot", "lastGoodVersion", "published", "waivers", "now", "next"]
    out = {k: st[k] for k in order if k in st}
    out.update({k: v for k, v in st.items() if k not in out})
    (gdir / "status.json").write_text(json.dumps(out, indent=2) + "\n")
    print(f"status.json updated ({len(json.dumps(out))} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
