#!/usr/bin/env python3
"""Run game 007's pure fork code (src/shared/Fork) and course data offline, on a local Luau CLI (owner: gameplay-engineer).

    python3 games/007-spud-gets-up/tools/offline.py TEST.luau [TEST2.luau ...] [--set KEY=VALUE ...] [--keep out.luau]

Bundles every src/shared/Fork/*.luau module, every src/shared/Course/*.json (as Shared.Course.<name>) every
tools/probes/*.json (as Shared.Course.probe_<name>) and src/server/Routes/*.json (as Server.Routes.<name>) with a tiny test shim (test, expect, game:GetService, task.wait)
and runs the test files in order. --set puts values into the bundle's _G (e.g. --set FLING_SEARCH=true, --set
ZONE=zone1), which the same test files read as (_G :: any).KEY on a real server too (nil there).
The CLI: $LUAU, else ~/.cache/luau/build/luau (tools/build_luau.sh makes it). About 3 us per sim step (--codegen).
Exit code 0 only if every test passed.
"""
import json
import os
import pathlib
import subprocess
import sys

GAME = pathlib.Path(__file__).resolve().parent.parent


def lua(v):
    if isinstance(v, dict):
        return "{" + ",".join(f"[{json.dumps(k)}]={lua(x)}" for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "{" + ",".join(lua(x) for x in v) + "}"
    if isinstance(v, bool):
        return "true" if v else "false"
    if v is None:
        return "nil"
    if isinstance(v, str):
        return json.dumps(v)
    return repr(v)


PRELUDE = r'''
local __src, __cache = {}, {}
local function mkobj(name, children)
  local o = { __name = name, __children = children or {} }
  return setmetatable(o, { __index = function(t, k)
    if k == "FindFirstChild" or k == "WaitForChild" then return function(self, n) return rawget(self, "__children")[n] end end
    local c = rawget(t, "__children")[k]; if c == nil then error("no child " .. tostring(k)) end; return c end })
end
local Fork = mkobj("Fork", {})
local CourseF = mkobj("Course", {})
local Shared = mkobj("Shared", { Fork = Fork, Course = CourseF })
local RoutesF = mkobj("Routes", {})
local Server = mkobj("Server", { Routes = RoutesF })
local function __require(o)
  local n = rawget(o, "__name")
  if __cache[n] == nil then __cache[n] = __src[n]() end
  return __cache[n]
end
task = { wait = function() end }
game = { GetService = function(_, s) return { Shared = Shared, Server = Server } end }
local results = { pass = 0, fail = 0 }
function expect(c, m) if not c then error(m or "expectation failed", 2) end end
function test(name, fn)
  local t0 = os.clock()
  local ok, err = xpcall(fn, debug.traceback)
  if ok then results.pass += 1 else results.fail += 1 end
  print((ok and "PASS  " or "FAIL  ") .. name .. string.format("  (%.0f ms)", (os.clock() - t0) * 1000))
  if not ok then print("      " .. tostring(err)) end
end
'''


def bundle(tests, sets):
    parts = [PRELUDE]
    parts.append("local _G = { OFFLINE = true, " + ", ".join(f"[{json.dumps(k)}] = {v}" for k, v in sets.items()) + " }\n")
    for f in sorted((GAME / "src/shared/Fork").glob("*.luau")):
        n = f.stem
        parts.append(f'Fork.__children["{n}"] = mkobj("{n}")\n')
        parts.append(f'__src["{n}"] = function()\nlocal script = setmetatable({{ Parent = Fork }}, {{}})\nlocal require = __require\n{f.read_text()}\nend\n')
    courses = [(f.stem, f) for f in sorted((GAME / "src/shared/Course").glob("*.json"))]
    courses += [("probe_" + f.stem, f) for f in sorted((GAME / "tools/probes").glob("*.json"))]
    for name, f in courses:
        key = "course:" + name
        parts.append(f'CourseF.__children["{name}"] = mkobj("{key}")\n__src["{key}"] = function() return {lua(json.loads(f.read_text()))} end\n')
    for f in sorted((GAME / "src/server/Routes").glob("*.json")):
        key = "routes:" + f.stem
        parts.append(f'RoutesF.__children["{f.stem}"] = mkobj("{key}")\n__src["{key}"] = function() return {lua(json.loads(f.read_text()))} end\n')
    parts.append('setmetatable(Fork, { __index = function(t, k) if k == "Parent" then return Shared end; '
                 'if k == "FindFirstChild" then return function(self, n) return rawget(self, "__children")[n] end end; '
                 'return rawget(t, "__children")[k] end })\n')
    parts.append("require = __require\n")
    for t in tests:
        p = pathlib.Path(t)
        parts.append(f'do\nprint("== {p.name}")\n{p.read_text()}\nend\n')
    parts.append('print(string.format("RESULT passed=%d failed=%d", results.pass, results.fail))\n')
    return "".join(parts)


def main():
    args = sys.argv[1:]
    tests, sets, keep = [], {}, None
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--set":
            k, v = args[i + 1].split("=", 1)
            sets[k] = v if v in ("true", "false") or v.replace(".", "", 1).lstrip("-").isdigit() else json.dumps(v)
            i += 2
        elif a == "--keep":
            keep = args[i + 1]
            i += 2
        else:
            tests.append(a)
            i += 1
    if not tests:
        print(__doc__)
        return 2
    exe = os.environ.get("LUAU") or str(pathlib.Path.home() / ".cache/luau/build/luau")
    if not pathlib.Path(exe).exists():
        print(f"no Luau CLI at {exe}: run games/007-spud-gets-up/tools/build_luau.sh")
        return 2
    out = keep or str(pathlib.Path(os.environ.get("TMPDIR", "/tmp")) / f"offline_{os.getpid()}.luau")
    pathlib.Path(out).write_text(bundle(tests, sets))
    r = subprocess.Popen([exe, "-O2", "--codegen", out], stdout=subprocess.PIPE, text=True)
    ok = False
    for line in r.stdout:
        sys.stdout.write(line)
        sys.stdout.flush()
        if line.startswith("RESULT ") and line.strip().endswith("failed=0"):
            ok = True
    r.wait()
    if not keep:
        os.unlink(out)
    return 0 if ok and r.returncode == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
