#!/bin/bash
# usage: run_people.sh draft|final views name...   (three at a time: the graphics card has 4 GB)
export BLENDER_USER_RESOURCES="C:/Users/sarim/AppData/Local/Temp/claude/s/984806538929/scratchpad/blenderhome"
q=$1; v=$2; shift 2
printf '%s\n' "$@" | xargs -P 3 -I{} sh -c '"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b -P mock_people.py -- {} '"$v $q"' 2>&1 | grep -E "DONE|LAP|Error|line [0-9]+, in" | sed "s/^/{}: /"'
