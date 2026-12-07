#!/usr/bin/env python3
"""Roll a random game idea: Goal, Setting, Genre, Art Style, Twist, Bonus (+ Mode).

Usage:
    python3 scripts/roll_idea.py            # print a roll
    python3 scripts/roll_idea.py --save NNN-slug   # also write games/NNN-slug/idea.json

No re-rolling: weird combinations are the point. The creative director may drop answers that would hurt the game
(with reasons), and the Producer challenges every drop. See studio/PIPELINE.md Phase 1.
Answers used by any of the last 3 games are excluded, so consecutive games feel different.
Options live in scripts/idea_table.json (50+ per category). All art styles can be done with Roblox parts, materials, lighting and UI (no asset IDs).
"""

import json
import random
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

TABLE = json.loads((ROOT / "scripts" / "idea_table.json").read_text())

LABELS = {
    "goal": "Goal",
    "setting": "Setting",
    "genre": "Genre",
    "art_style": "Art Style",
    "twist": "Twist",
    "bonus": "Bonus",
    "mode": "Mode",
}


def recent_rolls(n: int = 3) -> list[dict]:
    rolls = []
    for path in sorted((ROOT / "games").glob("*/idea.json"))[-n:]:
        try:
            rolls.append(json.loads(path.read_text())["roll"])
        except (KeyError, ValueError):
            pass
    return rolls


def roll() -> dict:
    rng = random.SystemRandom()
    recent = recent_rolls()
    result = {}
    for key, options in TABLE.items():
        used = {r.get(key) for r in recent}
        fresh = [o for o in options if o not in used] or options
        result[key] = rng.choice(fresh)
    return result


def main() -> int:
    result = roll()
    for key, value in result.items():
        print(f"{LABELS.get(key, key):>10}: {value}")

    if "--save" in sys.argv:
        idx = sys.argv.index("--save")
        if idx + 1 >= len(sys.argv):
            print("--save needs a game folder name, e.g. 002-slug")
            return 2
        game_dir = ROOT / "games" / sys.argv[idx + 1]
        game_dir.mkdir(parents=True, exist_ok=True)
        out = game_dir / "idea.json"
        if out.exists():
            print(f"{out} already exists: the roll is final, not overwriting.")
            return 1
        out.write_text(json.dumps({"rolled": date.today().isoformat(), "roll": result}, indent=2) + "\n")
        print(f"Saved {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
