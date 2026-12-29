#!/bin/bash
# is the new binary the same kext as his, apart from what was meant to change, and does the kernel's linker take it?
set -eu; T=$RUNNER_TEMP; K=$GITHUB_WORKSPACE/EFI/OC/Kexts; H=$K/VoodooI2C.kext/Contents/MacOS/VoodooI2C; O=$T/old/build/Build/Products/Release/VoodooI2C.kext/Contents/MacOS/VoodooI2C; N=$T/new/build/Build/Products/Release/VoodooI2C.kext/Contents/MacOS/VoodooI2C
shasum -a 256 "$H" "$O" "$N" | cut -c1-16
{ for p in "his:$H" "old:$O" "new:$N"; do n=${p%%:*}; f=${p#*:}; nm -gU "$f" | awk '{print $NF}' | sort >$T/$n.exp; nm -u "$f" | awk '{print $NF}' | sort >$T/$n.imp; otool -l "$f" | grep -A3 -E "VERSION_MIN|BUILD_VERSION" | tr -s ' \n' ' '; echo "$n: $(wc -l <$T/$n.exp) exported, $(wc -l <$T/$n.imp) imported"; done
echo "-- exports, his against the same commit built here:"; diff $T/his.exp $T/old.exp | head -20 || true
echo "-- exports, that against new:"; diff $T/old.exp $T/new.exp | head -20 || true
echo "-- imports, his against the same commit built here:"; diff $T/his.imp $T/old.imp | head -20 || true
echo "-- imports, that against new:"; diff $T/old.imp $T/new.imp || true
echo "-- plist, his against the same commit built here:"; diff <(plutil -convert xml1 -o - $K/VoodooI2C.kext/Contents/Info.plist) <(plutil -convert xml1 -o - $T/old/build/Build/Products/Release/VoodooI2C.kext/Contents/Info.plist) | head -40 || true; } | tee $T/report.txt
KE=; [ ! -f /System/Library/Kernels/kernel ] || KE="--kernel /System/Library/Kernels/kernel"
KB=/System/Library/KernelCollections/BootKernelExtensions.kc; KS=/System/Library/KernelCollections/SystemKernelExtensions.kc
for w in his new; do R=$T/kx-$w; sudo rm -rf "${R:?}"; mkdir "$R"; cp -R $K/VoodooI2C.kext $K/VoodooI2CHID.kext "$R/"; [ $w = his ] || cp "$N" "$R/VoodooI2C.kext/Contents/MacOS/VoodooI2C"; sudo xattr -cr "$R"; for k in $(find "$R" -name "*.kext" | awk '{print length, $0}' | sort -rn | cut -d' ' -f2); do codesign -f -s - "$k" 2>/dev/null; done; sudo chown -R root:wheel "$R"; sudo chmod -R 755 "$R"
  echo "== link, $w"; ids=""; for p in VoodooI2C.kext/Contents/PlugIns/VoodooGPIO.kext VoodooI2C.kext/Contents/PlugIns/VoodooI2CServices.kext VoodooI2C.kext/Contents/PlugIns/VoodooInput.kext VoodooI2C.kext VoodooI2CHID.kext; do ids="$ids -b $(plutil -extract CFBundleIdentifier raw "$R/$p/Contents/Info.plist")"; done
  if sudo kmutil create -n aux --volume-root / --allow-missing-kdk $KE -B $KB -S $KS --repository "$R" $ids -A $T/$w.kc -z >$T/$w.txt 2>&1; then echo "linked: $(kmutil inspect -a x86_64 -A $T/$w.kc | grep -ci voodoo) kexts" | tee -a $T/report.txt; else tail -15 $T/$w.txt; [ $w = his ] || exit 1; fi; done
cp "$N" $T/VoodooI2C; codesign --remove-signature $T/VoodooI2C || true; shasum -a 256 $T/VoodooI2C | tee -a $T/report.txt
