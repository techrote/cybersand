#!/usr/bin/env bash
# WB800 matched physical B-C-C-B spawn campaign (Windows, Git Bash, graphical session).
#
# Usage: run_bccb.sh <B-commit> <C-commit> <work-dir> <godot.exe>
#   Creates detached checkouts of both commits under <work-dir>, expects local DLLs
#   at <work-dir>/native-B and <work-dir>/native-C (build_local_runtime.sh), then runs
#   B1 C1 C2 B2 of the committed spawn witness for Mixed2048 and Wave512, recording
#   on and off. The witness driver is this checkout's tools/pubpres_mainline, so the
#   measurement procedure is identical for both arms; only the runtime custody
#   reader is replaced by run_spawn_local.py. Never commit to the checkouts while
#   it runs. Reduce with reduce_bccb.py.
set -euo pipefail
B="$1"; C="$2"; W="$(cd "$3" && pwd)"; ENGINE="$4"
repo="$(git rev-parse --show-toplevel)"
here="$(cd "$(dirname "$0")" && pwd)"
for arm in B C; do
  commit=$([ $arm = B ] && echo "$B" || echo "$C")
  [ -d "$W/src-$arm" ] || git -C "$repo" worktree add -q --detach "$W/src-$arm" "$commit"
  [ "$(git -C "$W/src-$arm" rev-parse HEAD)" = "$(git -C "$repo" rev-parse "$commit")" ] || { echo "src-$arm is not $commit" >&2; exit 1; }
  [ -f "$W/native-$arm/cybersand_native.windows.x86_64.dll" ] || { echo "missing $W/native-$arm" >&2; exit 1; }
done
for arm in B1:B C1:C C2:C B2:B; do
  name=${arm%%:*}; kind=${arm##*:}
  rm -rf "$W/$name"
  rc=0
  python "$here/run_spawn_local.py" "$repo" "$W/native-$kind" --source-root "$W/src-$kind" \
    --runtime "$W/native-$kind" --engine "$ENGINE" --output "$W/$name" \
    --scene mixed2048 --scene wave512 --recording both > "$W/$name.log" 2>&1 || rc=$?
  echo "$name exit $rc $(date +%T)"
done
echo "remove the checkouts afterwards: git worktree remove $W/src-B; git worktree remove $W/src-C"
