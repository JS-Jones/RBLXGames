#!/usr/bin/env python3
"""Export the room from a real Roblox server into tools/scene.json (the MuJoCo mirror's single source).

Usage: python3 games/009-cake-reach/tools/export_scene.py --version N
"""
import json, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

def main() -> int:
    v = sys.argv[sys.argv.index("--version") + 1]
    out = subprocess.run([sys.executable, str(ROOT / "scripts/luau_test.py"), "games/009-cake-reach", "--version", v,
                          str(HERE / "export_scene.luau")], cwd=ROOT, capture_output=True, text=True, timeout=300).stdout
    m = re.search(r"SCENE_JSON_BEGIN(.*?)SCENE_JSON_END", out, re.S)
    if not m:
        print(out[-2000:])
        return 1
    data = json.loads(m.group(1))
    (HERE / "scene.json").write_text(json.dumps(data, indent=1))
    print(f"wrote scene.json: {len(data['bodies'])} bodies")
    return 0

if __name__ == "__main__":
    sys.exit(main())
