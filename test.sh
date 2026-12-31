#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
CFLAGS=(-std=c11 -ISources -O2 -ffp-contract=off -fno-fast-math -fno-vectorize -fno-slp-vectorize -Wall -Wextra)
clang "${CFLAGS[@]}" -c Sources/Cloud.c -o "$dir/cloud.o"
clang "${CFLAGS[@]}" "$dir/cloud.o" Tests/Rows.c -o "$dir/rows"
clang "${CFLAGS[@]}" "$dir/cloud.o" Tests/Frame.c -o "$dir/frame"
clang "${CFLAGS[@]}" "$dir/cloud.o" Sources/Runner.c Tests/Timing.c -o "$dir/time"
verify() {
    local actual
    actual=$(shasum -a 256 "$dir/rgba" | cut -d ' ' -f 1)
    if [[ "$actual" != "$1" ]]; then echo "RGBA mismatch: $actual" >&2; exit 1; fi
    echo "RGBA OK $actual"
}
"$dir/rows" > "$dir/rgba"
verify 9afb1a9acbf9bf5cad0e6d800bca4fccfd482bdb2c27c947df148fb3dc362466
"$dir/frame" 0 > "$dir/rgba"
verify 7cc6874c8f0b20d109e74c0ca81581683eaf7c826e4239d8476b62f5fa1042c8
"$dir/frame" 1 > "$dir/rgba"
verify af3f0efa037b5cfc39f90f8019e68401363bdf6ccc2713e506fac750f31213ee
"$dir/frame" 20 > "$dir/rgba"
verify 0d813944c3d6af30b61070e72fe60d21041d0bc704906830baf93e5a09790af8
if [[ "${1:-}" != "--pixels" ]]; then
    "$dir/time" 1
    "$dir/time" 2
    "$dir/time" 3
fi
