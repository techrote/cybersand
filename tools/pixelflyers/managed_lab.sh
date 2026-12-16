#!/usr/bin/env bash
# The native Flight Lab needs a real window manager on the private Xvfb display.
set -eu
openbox --sm-disable &
wm=$!
trap 'kill "$wm" 2>/dev/null || true; wait "$wm" 2>/dev/null || true' EXIT
for _ in {1..80}; do
    kill -0 "$wm"
    owner=$(xprop -root _NET_SUPPORTING_WM_CHECK | awk '/window id/ {print $NF}')
    if [[ "$owner" =~ ^0x[0-9a-fA-F]+$ ]] &&
        xprop -id "$owner" _NET_WM_NAME | grep -qi openbox &&
        xprop -id "$owner" _NET_SUPPORTING_WM_CHECK | grep -Fq "window id # $owner"; then
        "$@"
        exit 0
    fi
    sleep 0.1
done
echo "Openbox did not acquire the Xvfb display" >&2
exit 1
