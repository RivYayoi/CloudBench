#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
app="$out/CloudBench.app"
mkdir -p "$out/ModuleCache" "$app/Contents/"{MacOS,Resources}
CFLAGS=(-std=c11 -ISources -O2 -ffp-contract=off -fno-fast-math -fno-vectorize -fno-slp-vectorize -Wall -Wextra)
if [ ! -f Resources/Clouds.png ]; then
    xcrun clang "${CFLAGS[@]}" Sources/Cloud.c Tools/Sky.c -framework CoreGraphics -framework ImageIO -framework CoreFoundation -o "$out/sky"
    "$out/sky" Resources/Clouds.png
fi
if [ ! -f Resources/CloudBench.icns ]; then sh Tools/MakeIcon.sh; fi
cp Resources/Info.plist "$app/Contents/"
cp Resources/CloudBench.icns Resources/Clouds.png "$app/Contents/Resources/"
build_arch() {
    local arch="$1"
    local target="$arch-apple-macos13.0"
    for src in Cloud Runner; do
        xcrun clang -target "$target" "${CFLAGS[@]}" -c "Sources/$src.c" -o "$out/$src-$arch.o" || return 1
    done
    xcrun swiftc -swift-version 5 -module-name CloudBench -target "$target" -O -whole-module-optimization \
      -module-cache-path "$out/ModuleCache" -import-objc-header Sources/Runner.h \
      Sources/*.swift "$out/Cloud-$arch.o" "$out/Runner-$arch.o" -o "$out/CloudBench-$arch"
}
build_arch arm64 &
first=$!
build_arch x86_64
wait "$first"
xcrun lipo -create "$out/CloudBench-arm64" "$out/CloudBench-x86_64" -output "$app/Contents/MacOS/CloudBench"
codesign --force --sign - --timestamp=none "$app"
codesign -vv --strict --all-architectures "$app"
file "$app/Contents/MacOS/CloudBench"
