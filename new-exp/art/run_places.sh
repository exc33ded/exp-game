#!/bin/bash
# usage: run_places.sh draft|final look place...   (two at a time: these scenes are heavier)
export BLENDER_USER_RESOURCES="C:/Users/sarim/AppData/Local/Temp/claude/s/984806538929/scratchpad/blenderhome"
q=$1; l=$2; shift 2
printf '%s\n' "$@" | xargs -P 2 -I{} sh -c '"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b -P mock_places.py -- {} '"$l $q"' 2>&1 | grep -E "DONE|Error|line [0-9]+, in" | sed "s/^/{}: /"'
