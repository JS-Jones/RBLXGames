#!/usr/bin/env python3
"""Run the client's PURE modules offline on the local Luau CLI (owner: ui-engineer).

    python3 games/007-spud-gets-up/tests/30_client_offline.py [tests/31_flow.luau ...]   (default: tests/3[1-9]_*.luau)

Bundles src/client/{InputMap,CamMath,FlowMath,ZonesMath,HudSlots,PadMap}.luau, lib/Kit/UI/HudLayout.luau and
src/shared/Course/house.json behind a tiny shim (test, expect, game:GetService) and runs the test files. The same
test files run on a real server too (luau_test.py): they only touch these modules. The CLI: $LUAU, else
~/.cache/luau/build/luau (tools/build_luau.sh makes it). Exit code 0 only if every test passed.
"""
import json
import os
import pathlib
import subprocess
import sys

GAME = pathlib.Path(__file__).resolve().parent.parent
REPO = GAME.parent.parent
PURE = ["InputMap", "CamMath", "FlowMath", "ZonesMath", "HudSlots", "PadMap"]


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
local function node(name, children)
  local o = { __name = name, __children = children or {} }
  return setmetatable(o, { __index = function(t, k)
    if k == "FindFirstChild" or k == "WaitForChild" then return function(self, n) return rawget(self, "__children")[n] end end
    local c = rawget(t, "__children")[k]; if c == nil then error("no child " .. tostring(k)) end; return c end })
end
local Client = node("Client", {})
local UI = node("UI", {})
local CourseF = node("Course", {})
local RS = { Lib = node("Lib", { Kit = node("Kit", { UI = UI }) }), Shared = node("Shared", { Course = CourseF }) }
local SP = { StarterPlayerScripts = { Client = Client } }
local function __require(o)
  local n = rawget(o, "__name")
  if __cache[n] == nil then __cache[n] = __src[n]() end
  return __cache[n]
end
require = __require
task = { wait = function() end }
game = { GetService = function(_, s)
  if s == "StarterPlayer" then return SP end
  if s == "ReplicatedStorage" then return RS end
  return {}
end }
local results = { pass = 0, fail = 0 }
function expect(c, m) if not c then error(m or "expectation failed", 2) end end
function test(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if ok then results.pass += 1 else results.fail += 1 end
  print((ok and "PASS  " or "FAIL  ") .. name)
  if not ok then print("      " .. tostring(err)) end
end
'''


def bundle(tests):
    parts = [PRELUDE]
    for n in PURE:
        f = GAME / "src/client" / f"{n}.luau"
        parts.append(f'Client.__children["{n}"] = node("client:{n}")\n')
        parts.append(f'__src["client:{n}"] = function()\nlocal script = {{ Parent = Client }}\n{f.read_text()}\nend\n')
    f = REPO / "lib/Kit/UI/HudLayout.luau"
    parts.append('UI.__children["HudLayout"] = node("kit:HudLayout")\n')
    parts.append(f'__src["kit:HudLayout"] = function()\nlocal script = {{ Parent = UI }}\n{f.read_text()}\nend\n')
    house = json.loads((GAME / "src/shared/Course/house.json").read_text())
    parts.append(f'CourseF.__children["house"] = node("course:house")\n__src["course:house"] = function() return {lua(house)} end\n')
    for t in tests:
        p = pathlib.Path(t)
        parts.append(f'do\nprint("== {p.name}")\n{p.read_text()}\nend\n')
    parts.append('print(string.format("RESULT passed=%d failed=%d", results.pass, results.fail))\n')
    return "".join(parts)


def main():
    tests = sys.argv[1:] or sorted(str(p) for p in (GAME / "tests").glob("3[1-9]_*.luau"))
    exe = os.environ.get("LUAU") or str(pathlib.Path.home() / ".cache/luau/build/luau")
    if not pathlib.Path(exe).exists():
        print(f"no Luau CLI at {exe}: run games/007-spud-gets-up/tools/build_luau.sh")
        return 2
    out = pathlib.Path(os.environ.get("TMPDIR", "/tmp")) / f"client_offline_{os.getpid()}.luau"
    out.write_text(bundle(tests))
    r = subprocess.run([exe, str(out)], capture_output=True, text=True)
    sys.stdout.write(r.stdout + r.stderr)
    out.unlink()
    ok = any(l.startswith("RESULT ") and l.strip().endswith("failed=0") for l in r.stdout.splitlines())
    return 0 if ok and r.returncode == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
