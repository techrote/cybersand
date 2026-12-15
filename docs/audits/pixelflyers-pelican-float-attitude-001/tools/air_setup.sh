#!/bin/bash
# Isolated WSL worktree of codex/recover-air at the exact commit (Pelican investigation).
set -euo pipefail
H=/home/i/air-001; B=ee90cffef15b116de2c8416861fa249ed8b7e4b3
rm -rf $H/src; mkdir -p $H/{runs,builds}
cd /home/i/hydro-002/src && git worktree prune && git fetch -q origin codex/recover-air && git cat-file -t $B
GIT_LFS_SKIP_SMUDGE=1 git worktree add -q --detach $H/src $B
cd $H/src && git rev-parse HEAD
git lfs pull --include="godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so,godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so" || echo lfs-pull-failed
sha256sum godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so
[ -d godot/.godot ] || cp -a /home/i/hydro-003/src/godot/.godot godot/.godot
timeout 1500 /home/i/hydro-002/godot-bin/Godot_v4.7-stable_linux.x86_64 --headless --path godot --editor --quit > $H/runs/import.log 2>&1; echo import=$?
git status --short | head; du -sh $H/src
