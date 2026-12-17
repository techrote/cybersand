#!/bin/bash
# usage: run_lab.sh <repo-root> <witness logs...>   (WSL; builds into /tmp-free ~/sleepload/out)
set -e
root=$1; shift
out=${LAB_OUT:-$HOME/sleepload/out}
g++-13 -std=c++20 -O2 -I"$root/native/include" "$root/tools/objectshard_m5/dense_contact/chain_quantization_lab.cpp" -o "$out/chain_quantization_lab"
cat "$@" | python3 "$root/tools/objectshard_m5/dense_contact/flatten_witness.py" > "$out/chain_records.txt"
wc -l < "$out/chain_records.txt"
"$out/chain_quantization_lab" "${LAB_FUZZ:-200000}" < "$out/chain_records.txt"
