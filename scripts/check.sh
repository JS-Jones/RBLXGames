#!/usr/bin/env bash
# Lint and build one game: scripts/check.sh 001-slug   (or a path to any Rojo project folder)
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"

arg="${1:?usage: scripts/check.sh <game-folder>}"
if [ -f "$arg/default.project.json" ]; then dir="$arg"; else dir="games/$arg"; fi
test -f "$dir/default.project.json" || { echo "No Rojo project at $dir"; exit 1; }
name="$(basename "$dir")"

# Remove the old build first: if lint or build fails, publish.py must not ship a stale place file (game 006, v79)
rm -f "build/$name.rbxl"
trap 'echo "FAILED: build/$name.rbxl was NOT built (publish.py will refuse until this passes)"' ERR

echo "== Selene ($dir/src + lib) =="
selene "$dir/src" lib

echo "== Rojo build =="
mkdir -p build
rojo build "$dir" -o "build/$name.rbxl"
ls -l "build/$name.rbxl"
