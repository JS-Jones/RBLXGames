#!/usr/bin/env python3
"""Upload Coo & Carry's audio in priority order with scripts/upload_asset.py; results go to audio/uploads.json.

    python3 games/006-coo-and-carry/audio/upload.py            # upload new or changed files (by sha1)
    python3 games/006-coo-and-carry/audio/upload.py --status   # refresh moderation states
Stops at the first quota or permission error and says so (the rest stay 0 = silent).
"""

import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PRIORITY = [  # most important first (the brief's order)
    "FlapLight", "FlapHeavy", "Wind", "Ribbon", "RibbonEnter", "Dash", "SellCrate", "SellStamp", "TubeClick", "Paper",
    "Shutters", "Delivered", "Voice_deadpan", "Voice_boaster", "Voice_worrier", "Voice_excitable", "Voice_grumpy",
    "Voice_gossip", "Voice_fussy", "React_Deadpan", "React_Cheer", "React_Gasp", "React_Stomp", "React_Faint",
    "React_Laugh", "React_HappyCry", "React_Sniff", "HawkScreech", "HawkDive", "Dodge", "Bonk", "CrateTumble", "Catch",
    "Shatter", "Ting", "FlashBell", "Bell", "Coins", "Upgrade", "Click", "Deny", "LowSky", "HighSky", "BigOrder",
    "StoryFinale", "Fanfare", "AmbCountry", "AmbHigh", "AmbTown", "AmbSea", "CrateStack", "Coo", "Puffed", "HomeWhoosh",
    "Splash", "Dizzy", "Yoink", "OrderTick", "OrderFizzle", "Town_Crumbsby", "Town_Millwhistle", "Town_Gullhaven",
    "Town_Saucerton", "Town_Rindleford",
]


def run(args):
    p = subprocess.run([sys.executable, str(ROOT / "scripts" / "upload_asset.py"), *args], cwd=ROOT,
                       capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr


def main():
    man = json.loads((HERE / "manifest.json").read_text())
    up_path = HERE / "uploads.json"
    ups = json.loads(up_path.read_text()) if up_path.exists() else {}
    if "--status" in sys.argv:
        for n, u in ups.items():
            if u.get("assetId"):
                _, out = run(["--status", str(u["assetId"])])
                m = re.search(r"moderation=(.+)", out)
                u["moderation"] = m.group(1).strip() if m else "unknown"
                print(f"{n:18s} {u['assetId']} {u['moderation']}")
        up_path.write_text(json.dumps(ups, indent=1))
        return
    for n in PRIORITY + [k for k in man if k not in PRIORITY]:
        if n not in man:
            continue
        f = HERE / man[n]["file"]
        sha = hashlib.sha1(f.read_bytes()).hexdigest()
        if ups.get(n, {}).get("sha1") == sha and ups[n].get("assetId"):
            continue
        label = n.replace("_", " ")
        code, out = run([str(f.relative_to(ROOT)), "--name", f"Coo and Carry - {label}"[:50],
                         "--description", "Original audio for Coo & Carry, made by RBLXGames studio."])
        aid = re.search(r"assetId=(\d+)", out)
        mod = re.search(r"moderation=(.+)", out)
        if code != 0 or not aid:
            ups[n] = {"file": f.name, "sha1": sha, "assetId": 0, "error": out.strip()[-300:]}
            up_path.write_text(json.dumps(ups, indent=1))
            print(f"FAILED {n}: {out.strip()[-300:]}")
            if re.search(r"HTTP (401|403|429)|quota|limit", out, re.I):
                print("Stopping: quota or permission problem.")
                break
            continue
        ups[n] = {"file": f.name, "sha1": sha, "assetId": int(aid.group(1)),
                  "moderation": mod.group(1).strip() if mod else "unknown"}
        up_path.write_text(json.dumps(ups, indent=1))
        print(f"{n:18s} {aid.group(1)} {ups[n]['moderation']}")


if __name__ == "__main__":
    main()
