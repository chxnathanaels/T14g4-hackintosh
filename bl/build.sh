#!/bin/bash
# build.sh <folder of .metal> <out folder>: the same options Blender gives the runtime compiler
S=${1:?}; O=${2:?}; mkdir -p "$O"; export O
one() {
  f=$1; b=$(basename "$f" .metal); l=$(sed -n '1s/.*lang=\([0-9]*\.[0-9]*\).*/\1/p' "$f")
  case "$l" in 2.*|1.*) std=macos-metal$l;; *) std=metal$l;; esac
  xcrun metal -c -x metal -std=$std -ffast-math -fpreserve-invariance -w "$f" -o "$O/$b.air" 2>"$O/$b.err" || echo "METAL $b $(grep -m1 error "$O/$b.err" | cut -c1-200)"
}
export -f one
ls "$S"/*.metal | xargs -P 4 -I{} bash -c 'one "$1"' _ {}
echo "built $(ls "$O"/*.air | wc -l) of $(ls "$S"/*.metal | wc -l)"
