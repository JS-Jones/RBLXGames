#!/usr/bin/env python3
"""Pick only the test files a change can affect (for owner patches and fix rounds).

Usage:
    python3 scripts/affected_tests.py <game> [--since REF]      # prints the test files, one per line
    python3 scripts/luau_test.py <game> --version N --affected [REF]   # runs them (per file)

The change set is `git diff --name-only REF` (default HEAD: uncommitted edits) plus untracked files, inside the game
folder and lib/. Each changed .luau file gives a token: its file name (init.luau -> its folder's name). A test file is
affected when it mentions a token as a whole word, or when it changed itself. Load / boot tests (file names with
"load" or "boot") always run. If more than 60% of the tests are hit, all of them run (a core module changed).
This is a fast filter, not a proof: the full suite still runs once at the end of every patch round and before ship.
"""

import re
import subprocess
import sys
from pathlib import Path

from roblox_api import ROOT, game_dir


def changed_files(gdir: Path, since: str) -> list[Path]:
    rel = [str(gdir.relative_to(ROOT)), "lib"]
    out = subprocess.run(["git", "diff", "--name-only", since, "--", *rel], cwd=ROOT, capture_output=True, text=True, check=False)
    new = subprocess.run(["git", "ls-files", "--others", "--exclude-standard", "--", *rel], cwd=ROOT,
                         capture_output=True, text=True, check=False)
    names = set(out.stdout.split()) | set(new.stdout.split())
    return sorted(ROOT / n for n in names)


def token(p: Path) -> str | None:
    if p.suffix != ".luau":
        return None
    stem = p.name.split(".")[0]
    if stem == "init":
        stem = p.parent.name
    if stem in ("Main",):
        return None
    return stem


def affected(gdir: Path, since: str = "HEAD") -> tuple[list[Path], list[str]]:
    tests = sorted((gdir / "tests").glob("*.luau"))
    changed = changed_files(gdir, since)
    tokens = sorted({t for t in (token(p) for p in changed) if t})
    picked = []
    for t in tests:
        text = t.read_text()
        hit = t.resolve() in [c.resolve() for c in changed]
        hit = hit or re.search(r"load|boot", t.name) is not None and bool(changed)
        hit = hit or any(re.search(r"\b" + re.escape(tok) + r"\b", text) for tok in tokens)
        if hit:
            picked.append(t)
    if tests and len(picked) > 0.6 * len(tests):
        picked = tests
    return picked, tokens


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    since = argv[argv.index("--since") + 1] if "--since" in argv else "HEAD"
    gdir = game_dir(argv[0])
    picked, tokens = affected(gdir, since)
    print(f"# changed modules: {', '.join(tokens) or '(none)'}", file=sys.stderr)
    for p in picked:
        print(p.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
