#!/usr/bin/env python3
"""Run Luau tests on a real, headless Roblox server (Open Cloud Luau Execution API).

Usage:
    python3 scripts/luau_test.py <game> [--version N] [--slot N] <test files...>
    e.g. python3 scripts/luau_test.py 002-fossil-flipper --version 7 games/002-fossil-flipper/tests/*.luau

First upload the build as a Saved version: `scripts/publish.py <game> --saved` prints version=N.
Without --version, the slot's latest version is used.

Test files are plain Luau using two harness globals:
    test("name", function() ... end)      -- an error inside fails the test
    expect(condition, "message")          -- fails the current test when condition is falsy
Files run in order, in one script, on a server with the place loaded and NO players.
Get modules from the DataModel, e.g. require(game.ServerScriptService.Server.World).

Exit code 0 only if every test passed.
"""

import json
import re
import sys
from pathlib import Path

from roblox_api import game_dir, run_luau, slot_for_tests

PRELUDE = r"""
local HttpService = game:GetService("HttpService")
local __results = {}
local __file = "?"
function expect(cond, msg)
	if not cond then
		error(msg or "expectation failed", 2)
	end
end
function test(name, fn)
	local t0 = os.clock()
	local ok, err = xpcall(fn, debug.traceback)
	table.insert(__results, { file = __file, name = name, ok = ok, err = if ok then nil else tostring(err), ms = math.floor((os.clock() - t0) * 1000) })
	print((if ok then "PASS  " else "FAIL  ") .. __file .. " :: " .. name)
	if not ok then
		print("      " .. tostring(err))
	end
end
"""

EPILOGUE = r"""
local passed, failed = 0, 0
for _, r in __results do
	if r.ok then passed += 1 else failed += 1 end
end
return HttpService:JSONEncode({ passed = passed, failed = failed, results = __results })
"""


def build_script(files: list[Path]) -> str:
    parts = [PRELUDE]
    for f in files:
        src = "\n".join(line for line in f.read_text().splitlines() if not line.startswith("--!"))
        name = json.dumps(f.name)
        parts.append(f"__file = {name}\ndo\n{src}\nend\n")
    parts.append(EPILOGUE)
    return "\n".join(parts)


def main() -> int:
    argv = sys.argv[1:]
    opts = {}
    for flag in ("--version", "--slot"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = int(argv[i + 1])
            del argv[i:i + 2]
    if len(argv) < 2:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    files = [Path(a) for a in argv[1:]]
    missing = [str(f) for f in files if not f.is_file()]
    if missing:
        print("Missing test files:", ", ".join(missing))
        return 2

    slot = slot_for_tests(gdir.name, opts.get("--slot"))
    print(f"Running {len(files)} test file(s) on place {slot['placeId']} version {opts.get('--version', 'latest')}...")
    out = run_luau(slot, build_script(files), opts.get("--version"))

    for line in out["logs"]:
        print(line)
    if out["state"] != "COMPLETE":
        print(f"\nRESULT: ERROR, task state {out['state']}: {out['error']}")
        return 1
    try:
        summary = json.loads(out["results"][0])
    except (IndexError, ValueError, TypeError):
        print(f"\nRESULT: ERROR, no summary returned: {out['results']!r:.500}")
        return 1
    print(f"\nRESULT: {summary['passed']} passed, {summary['failed']} failed")
    for r in summary["results"]:
        if not r["ok"]:
            err = re.sub(r"\s+", " ", r.get("err") or "")[:400]
            print(f"  FAIL {r['file']} :: {r['name']}: {err}")
    return 0 if summary["failed"] == 0 and summary["passed"] > 0 else 1


if __name__ == "__main__":
    sys.exit(main())
