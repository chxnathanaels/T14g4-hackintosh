#!/bin/bash
# the same kext as his apart from what was meant to change? does the kernel's linker take it, and OpenCore's injector?
set -u; T=$RUNNER_TEMP; K=$GITHUB_WORKSPACE/EFI/OC/Kexts; P=build/tahoe/products/Release/Tahoe/AirportItlwm.kext; X=Contents/MacOS/AirportItlwm
{ for p in "his:$K/AirportItlwm.kext" "old:$T/old/$P" "new:$T/new/$P"; do n=${p%%:*}; f=${p#*:}/$X; echo "$n $(shasum -a 256 "$f" | cut -c1-16) $(stat -f %z "$f") bytes"; nm -gU "$f" | awk '{print $NF}' | sort >$T/$n.exp; nm -u "$f" | awk '{print $NF}' | sort >$T/$n.imp; plutil -convert xml1 -o $T/$n.plist "${p#*:}/Contents/Info.plist"; done
for k in exp imp; do echo "-- $k, his against the same source built here:"; diff $T/his.$k $T/old.$k | head; echo "-- $k, that against new:"; diff $T/old.$k $T/new.$k; done
echo "-- plist, his against new:"; diff $T/his.plist $T/new.plist | head -30; } | tee $T/report.txt
cp -R $T/new/$P $T/AirportItlwm.kext
# as in his EFI: his own Info.plist stays, only the binary changes
cp "$K/AirportItlwm.kext/Contents/Info.plist" $T/AirportItlwm.kext/Contents/Info.plist; rm -rf $T/AirportItlwm.kext/Contents/_CodeSignature
U=https://github.com/dortania/OpenCore-Legacy-Patcher/raw/3.0.0-rc.5/payloads/Kexts/Wifi; mkdir $T/ap; cd $T/ap; for z in IOSkywalkFamily-v1.2.0 IO80211FamilyLegacy-v1.0.0; do curl -fsSLO $U/$z.zip && unzip -q $z.zip; done; ls -d *.kext
cd $T; git clone -q --depth 1 -b 1.0.8 https://github.com/acidanthera/OpenCorePkg.git oc 2>/dev/null; git clone -q --depth 1 https://github.com/acidanthera/audk.git oc/UDK; (cd oc/Utilities/TestKextInject; make -j4 >$T/make.txt 2>&1) || { grep -E "rror:" make.txt | head; exit 1; }
I=oc/Utilities/TestKextInject/KextInject; KC=/System/Library/KernelCollections/BootKernelExtensions.kc; a() { echo "$1/Contents/MacOS/$(basename "$1" .kext) $1/Contents/Info.plist"; }
for w in his new; do A=$K/AirportItlwm.kext; [ $w = his ] || A=$T/AirportItlwm.kext
  $I $KC $(a $K/Lilu.kext) $(a ap/IOSkywalkFamily.kext) $(a ap/IO80211FamilyLegacy.kext) $(a $A) >inj-$w.txt 2>&1; echo "== OpenCore's injector, $w: exit $?" | tee -a report.txt; grep -a -E "injected|not found|Failed|FAIL" inj-$w.txt | cut -c1-200 | tail -8 | tee -a report.txt; done
grep -a -q "\[OK\].*AirportItlwm injected - Success" inj-new.txt || { echo "AirportItlwm was not injected"; tail -30 inj-new.txt | cut -c1-200; exit 1; }
shasum -a 256 AirportItlwm.kext/$X | tee -a report.txt
