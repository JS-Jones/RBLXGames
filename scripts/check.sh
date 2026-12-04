#!/usr/bin/env bash
# Lint and build one game: scripts/check.sh 001-prism-drop
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"

game="${1:?usage: scripts/check.sh <game-folder>}"
test -d "games/$game" || { echo "No such game: games/$game"; exit 1; }

echo "== Selene =="
selene "games/$game/src"

echo "== Rojo build =="
mkdir -p build
rojo build "games/$game" -o "build/$game.rbxl"
ls -l "build/$game.rbxl"
