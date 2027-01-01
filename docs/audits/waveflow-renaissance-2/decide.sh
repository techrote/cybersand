#!/usr/bin/env bash
# Standalone replay from the directory containing the paced Windows bench.
# Pass values as arguments before crossing any shell or process boundary.
set -euo pipefail
for round in 1 2 3; do
    for scene in rooms mixed glug; do
        for pressure in 4 8; do
            ./cand_paced.exe "$scene" workers=5,6,7,8,10 ticks=150 warm=60 repeat=2 "frame_ms=$pressure" |
                tr -d '\r' | sed "s/^/round=$round frame=$pressure /"
        done
    done
done
