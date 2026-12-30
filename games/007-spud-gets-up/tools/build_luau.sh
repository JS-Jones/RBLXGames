#!/usr/bin/env bash
# Builds the open-source Luau CLI (github.com/luau-lang/luau) into ~/.cache/luau for tools/offline.py. About 2 min.
set -euo pipefail
dir="$HOME/.cache/luau"
if [ ! -d "$dir/.git" ]; then
	git clone --depth 1 https://github.com/luau-lang/luau.git "$dir"
fi
cmake -S "$dir" -B "$dir/build" -DCMAKE_BUILD_TYPE=RelWithDebInfo >/dev/null
cmake --build "$dir/build" --target Luau.Repl.CLI -j "$(nproc)" >/dev/null
echo "built $dir/build/luau"
