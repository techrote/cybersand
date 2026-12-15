#!/bin/bash
H=/home/i/hydro-003; T=${1:-cand}
for d in native godot/native_extension godot/scripts godot/tests godot/track_lab tools/pixelboats; do [ -d /mnt/c/cs-hydro-003/src/$d ] && rsync -a --checksum /mnt/c/cs-hydro-003/src/$d/ $H/$T/$d/; done
cd $H/$T && git status --short | grep -v '^??' | head
