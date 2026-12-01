#!/usr/bin/env bash
# Builds ThinkPerf.kext with the Command Line Tools and MacKernelSDK (DEPS/MacKernelSDK).
set -euo pipefail
S=$(cd "$(dirname "$0")" && pwd); OUT=${1:-$S/build}
SDK=${DEPS:?set DEPS}/MacKernelSDK
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; cd "$W"
NAME=ThinkPerf; BID=io.github.chxnathanaels.ThinkPerf; VER=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$S/Info.plist")
FLAGS=(-arch x86_64 -mkernel -nostdinc -fno-builtin -fno-common -fno-stack-protector -mmacosx-version-min=13.0
       -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT -isystem $SDK/Headers -O2 -g)
cat > info.c <<EOC
#include <mach/mach_types.h>
#include <mach/kmod.h>
extern kern_return_t _start(kmod_info_t *ki, void *data);
extern kern_return_t _stop(kmod_info_t *ki, void *data);
__attribute__((visibility("default"))) KMOD_EXPLICIT_DECL($BID, "$VER", _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = 0;
__private_extern__ kmod_stop_func_t *_antimain = 0;
__private_extern__ int _kext_apple_cc = __APPLE_CC__;
EOC
clang "${FLAGS[@]}" -c info.c -o info.o
clang++ "${FLAGS[@]}" -std=gnu++17 -nostdinc++ -fno-exceptions -fno-rtti -fapple-kext -Wall -Wno-unused-parameter -c "$S/src/ThinkPerf.cpp" -o tp.o
K=$NAME.kext; mkdir -p $K/Contents/MacOS; cp "$S/Info.plist" $K/Contents/
clang++ -arch x86_64 -mkernel -nostdlib -static -Xlinker -kext -Xlinker -export_dynamic -mmacosx-version-min=13.0 \
  info.o tp.o $SDK/Library/x86_64/libkmod.a -lcc_kext -o $K/Contents/MacOS/$NAME
codesign -f -s - $K >/dev/null 2>&1 || true
plutil -lint $K/Contents/Info.plist >/dev/null
mkdir -p "$OUT"; rm -rf "$OUT/$K"; cp -R $K "$OUT/"; echo "$OUT/$K"
nm -u "$OUT/$K/Contents/MacOS/$NAME" | head -40
