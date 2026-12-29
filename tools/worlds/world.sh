#!/bin/bash
# world.sh NAME [x,y,w,h,label ...]   draw a world, write it with its canvas copy, and photograph it lit
D=~/CyberSand-Assessments/Collapse24; cd "$(dirname "$0")"; k=$1; shift
python -c "
import sys, importlib; sys.path.insert(0,'.'); import kit
from art import *
m=importlib.import_module('$k').draw(); a=m.P.a&255; bad=[MAT[int(i)]['name'] for i in np.unique(a) if int(i) and not MAT[int(i)]['valid']]; print('bad',bad)
print(write(m, REPO/'godot/data/exemplar_maps'))" 2>&1 | tail -3 || exit 1
bash $D/build/sync.sh; cd ../exemplar_maps; MAP_LIT=1 REACTION_ATLAS_PLAYER=$(cygpath -m $D/dev) timeout 80 python maps.py shots $k "$(cygpath -m $D/runs/w-$k)" "$@" 2>&1 | grep "DONE\|rror" | cut -c1-200
