#!/bin/bash
# Films the game played by tests/reel.gd, silent and off screen.   tests/reel.sh <folder> [part ...]
cd "$(dirname "$0")/.."; G="${GODOT:-/c/Users/sarim/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine.Mono_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}"
O="$1"; shift; mkdir -p "$O"; [ $# = 0 ] && set -- white whitefight villagewalk forestwalk wrecksclimb fight
[ -e override.cfg ] && { echo "override.cfg is in the way"; exit 1; }
trap 'rm -f override.cfg' EXIT; printf '[display]\nwindow/size/no_focus=true\n[editor]\nmovie_writer/video_quality=0.9\n' > override.cfg
for p in "$@"; do ("$G" --write-movie "$O/$p.avi" --fixed-fps 60 --resolution 1600x900 --position -4000,-4000 --path . $([[ $p = white* ]] && echo res://tests/white.tscn) -- reel $p > "$O/$p.log" 2>&1
  ffmpeg -y -loglevel error -i "$O/$p.avi" -c:v libx264 -crf 25 -preset medium -pix_fmt yuv420p -c:a aac -b:a 160k "$O/$p.mp4" && rm "$O/$p.avi"; grep -E "REEL|SCRIPT ERROR|rror:" "$O/$p.log") & done; wait
