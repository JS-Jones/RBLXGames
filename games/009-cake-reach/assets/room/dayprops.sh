#!/bin/bash
# Offline DayProps (world-builder). Needs the standalone luau CLI (github.com/luau-lang/luau releases) as $LUAU.
#   assets/room/dayprops.sh dump  > dump.txt   every kind, variant and cat pose as part lines
#   assets/room/dayprops.sh test              tests/19_dayprops.luau against the mock
# then: python3 assets/room/dayprops.py dump.txt [out.png] [tags]   (a handful of tags per call: memory)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="$HERE/../.."
LUAU="${LUAU:-luau}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
{
	cat "$HERE/roblox_mock.luau"
	echo "local DayProps = (function()"
	grep -v '^--!strict' "$GAME/src/shared/Models/DayProps.luau"
	echo "end)()"
	if [ "${1:-dump}" = "test" ]; then
		cat <<'LUA'
function expect(c, m) if not c then error(m or "expectation failed", 2) end end
function test(name, fn)
	local ok, err = pcall(fn)
	print((ok and "PASS " or "FAIL ") .. name)
	if not ok then print("   " .. tostring(err)) end
end
game = { GetService = function() return {} end }
local require = function(_) return DayProps end
LUA
		grep -v -E '^local (RS|DayProps) = ' "$GAME/tests/19_dayprops.luau"
	else
		echo "local ONLY_KINDS = nil"
		cat "$HERE/dayprops_dump.luau"
	fi
} > "$TMP/run.luau"
"$LUAU" "$TMP/run.luau"
