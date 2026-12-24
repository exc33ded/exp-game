#!/bin/bash
# usage: preview.sh "clips view tag [frames]" ...   each argument renders one sheet to mocks/_<tag>.png, three at a time
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c 'set -- {}; "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b kit_game.blend --python-exit-code 1 -P animate.py -- preview "$1" "${4:-8}" "$2" "$3" 2>&1 | grep -E "LIMIT|Error|line [0-9]+, in"'
