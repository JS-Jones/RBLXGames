#!/usr/bin/env python3
"""Collect the routes the offline proofs found into src/server/Routes/<course>.json (owner of the files: game-designer;
this tool writes them on the designer's behalf; contract 7, decisions 15).

    python3 games/007-spud-gets-up/tools/routes.py <course> LOG [LOG ...]

Reads "[route] <obstacle> = { x = {..}, y = {..}, h = {..} }" and "PROOF | <obstacle> | <how> | ..." lines from the
offline logs (tests/20_bot_proofs.luau), keeps routes whose proof found one, merges them into the course's file and
stamps it with the current Tuning.Id (tests/21 refuses routes recorded on another Tuning.Id).
"""
import json
import pathlib
import re
import sys

GAME = pathlib.Path(__file__).resolve().parent.parent


def main():
    course, logs = sys.argv[1], sys.argv[2:]
    tid = int(re.search(r"Id = (\d+)", (GAME / "src/shared/Fork/Tuning.luau").read_text()).group(1))
    out = GAME / "src/server/Routes" / f"{course}.json"
    data = json.loads(out.read_text()) if out.exists() else {"tuningId": tid, "obstacles": {}}
    if data.get("tuningId") != tid:
        data = {"tuningId": tid, "obstacles": {}}
    for log in logs:
        text = pathlib.Path(log).read_text()
        how = {m.group(1): m.group(2).strip() for m in re.finditer(r"^PROOF \| (\S+) \| (\S+) \|", text, re.M)}
        for m in re.finditer(r"^\[route\] (\S+) = \{ x = \{ ([^}]*) \}, y = \{ ([^}]*) \}, h = \{ ([^}]*) \} \}", text, re.M):
            ob = m.group(1)
            if how.get(ob) not in ("search", "scripted"):
                continue
            ints = lambda s: [int(float(v)) for v in s.split(",") if v.strip()]
            data["obstacles"][ob] = {"how": how[ob], "x": ints(m.group(2)), "y": ints(m.group(3)), "h": ints(m.group(4))}
    out.parent.mkdir(exist_ok=True)
    out.write_text(json.dumps(data, separators=(",", ":")))
    print(f"{out}: {len(data['obstacles'])} routes, Tuning.Id {tid}")


if __name__ == "__main__":
    main()
