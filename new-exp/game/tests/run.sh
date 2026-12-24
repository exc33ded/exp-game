#!/bin/bash
# Runs the test groups side by side.   tests/run.sh [group ...]
cd "$(dirname "$0")/.."; G="${GODOT:-/c/Users/sarim/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine.Mono_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}"
[ $# = 0 ] && set -- move fight rewind rewindcost broth cards body swim camera ledges ledges2 ledges3 flyers special stamina smooth brain wear wallrun muster village forest forestfights forestedges forestedges2 forestcurrent wreckhulls wreckclimb wreckbrawl wreckbrawl2 wreckbrawl3 wreckbrawl4 wreckbrawl5 wreckbrawl6 wreckfalls wreckfalls2 wrecks wreckstop wrecksfights wrecksedges opening villagelessons villagenew forestlessons forestnew wrecklesson travel
BAD=$(timeout 30 "$G" --headless --path . --quit-after 60 -- test:none 2>&1 | grep -A1 -E "SCRIPT ERROR|Parse Error"); [ -n "$BAD" ] && { echo "$BAD"; exit 1; }  # stop early if a script does not load
T=$(mktemp -d); for g in "$@"; do (timeout 75 "$G" --headless --fixed-fps $([ $g = smooth ] && echo 120 || echo 60) --path . -- test:$g > "$T/$g" 2>&1; echo "exit $?" >> "$T/$g") & done; wait
for g in "$@"; do echo "== $g"; grep -vE "^Godot|^\s*$" "$T/$g" | awk '!s[$0]++' | head -60; done; rm -r "$T"
