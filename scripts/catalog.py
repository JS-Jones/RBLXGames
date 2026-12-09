#!/usr/bin/env python3
"""Draft a game's element catalog (Markdown) for studio/catalog/.

    python3 scripts/catalog.py games/NNN-slug > studio/catalog/NNN-slug.md

Lists every Luau module (grouped: server systems, world, client/UI, shared/config, models, sim), the uploaded
audio and image asset IDs, and the tests. For each it gives the line count and the first line of the module's
header comment. The Producer then edits the descriptions and sets the Reuse tag: Kit / Adaptable / Game-specific.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GROUPS = [
    ("Server systems", "src/server/Game"),
    ("World and level", "src/server/World"),
    ("Models", "src/shared/Models"),
    ("Shared logic, config and content", "src/shared"),
    ("Client and UI", "src/client"),
    ("Server bootstrap", "src/server"),
]


def describe(path: Path) -> str:
    text = path.read_text(errors="replace")
    m = re.search(r"--\[=*\[(.*?)\]=*\]", text, re.S)
    lines = []
    if m:
        lines = [ln.strip() for ln in m.group(1).splitlines() if ln.strip()]
    else:
        lines = [ln.strip("- ").strip() for ln in text.splitlines()[:12] if ln.startswith("--") and not ln.startswith("--!")]
    first = next((ln for ln in lines if len(ln) > 3), "")
    return first.replace("|", "/")[:140]


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    g = Path(sys.argv[1]).resolve()
    name = g.name
    meta = {}
    for f in ("game.json", "idea.json"):
        p = g / f
        if p.is_file():
            meta.update(json.loads(p.read_text()))
    out = [f"# Catalog: {name}", ""]
    if meta.get("name"):
        out.append(f"**{meta['name']}**: {meta.get('tagline', '')}")
    roll = meta.get("roll")
    if roll:
        out.append("Roll: " + " / ".join(str(v) for v in roll.values()))
    out += ["", "Reuse tags: **Kit** (already in lib/Kit), **Adaptable** (copy and adjust), **Game-specific**.",
            "Paths are relative to the game folder.", ""]
    seen: set[Path] = set()
    for title, rel in GROUPS:
        base = g / rel
        if not base.is_dir():
            continue
        files = [p for p in sorted(base.rglob("*.luau")) if p not in seen]
        if rel == "src/server":
            files = [p for p in files if p.parent == base]
        if not files:
            continue
        seen.update(files)
        out += [f"## {title}", "", "| Element | Lines | What it does | Reuse |", "|---|---|---|---|"]
        for p in files:
            n = sum(1 for _ in p.open(errors="replace"))
            out.append(f"| `{p.relative_to(g)}` | {n} | {describe(p)} | ? |")
        out.append("")
    for kind, fname in (("Audio", "AudioIds.luau"), ("Images", "ImageIds.luau")):
        p = g / "src/shared" / fname
        if not p.is_file():
            continue
        ids = re.findall(r"(\w+)\s*=\s*(\d{6,})", p.read_text())
        if ids:
            out += [f"## {kind} assets (group-owned, reusable by ID)", "", "| Name | Asset ID |", "|---|---|"]
            out += [f"| {k} | {v} |" for k, v in ids]
            out.append("")
    tests = sorted((g / "tests").glob("*.luau")) if (g / "tests").is_dir() else []
    if tests:
        out += ["## Tests", ""] + [f"- `tests/{t.name}`: {describe(t)}" for t in tests] + [""]
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
