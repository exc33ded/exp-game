#!/usr/bin/env bash
# Plays all seven routes through the game, three at a time, and checks every card can be found.
# Usage: climb-tests/playtest.sh [routes]   for example: climb-tests/playtest.sh "0 3"
cd "$(dirname "$0")/../climb" || exit 1
godot=$(find "$LOCALAPPDATA/Microsoft/WinGet/Packages" -iname "Godot*console.exe" | head -1)
out=$(mktemp -d)
export godot out
printf '%s\n' ${1:-0 1 2 3 4 5 6} | xargs -P 3 -I{} sh -c \
  'timeout 100 "$godot" --headless --path . --time-scale 5 --max-fps 60 -- --playtest={} > "$out/{}" 2>&1 || echo "route {} exit $?" >> "$out/{}"'
grep -hE "^PASS|PLAYTEST FAILED|^  (hero|offers)|ERROR|Exception|exit [0-9]|\.cs:line" "$out"/* | awk '!seen[$0]++' | head -40
echo "routes passed: $(grep -l "PLAYTEST PASSED" "$out"/* | wc -l)"
echo "cards found: $(grep -h "^CARDS" "$out"/* | tr ' ' '\n' | grep -v CARDS | sort -u | wc -l) of 17"
