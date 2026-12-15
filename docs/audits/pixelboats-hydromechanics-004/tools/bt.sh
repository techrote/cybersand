#!/bin/bash
# bt.sh <label> : sync, build cand, install into cand
bash /mnt/c/cs-hydro-003/tools/sync.sh cand >/dev/null
bash /mnt/c/cs-hydro-003/tools/build.sh cand $1
[ -f /home/i/hydro-003/builds/$1/libcybersand_native.linux.x86_64.so ] && cp /home/i/hydro-003/builds/$1/libcybersand_native.linux.x86_64.so /home/i/hydro-003/cand/godot/addons/cybersand_native/bin/
