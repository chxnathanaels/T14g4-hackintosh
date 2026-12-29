#!/bin/bash
# OpenCore 1.0.8's own injector, on this Mac's kernel collection, with the kexts in the order of his config
set -u; K=$1; NEW=$2; I=$3; KC=/System/Library/KernelCollections/BootKernelExtensions.kc; V=$K/VoodooI2C.kext/Contents
for w in his new; do B=$V/MacOS/VoodooI2C; [ $w = his ] || B=$NEW
  "$I" $KC $V/PlugIns/VoodooI2CServices.kext/Contents/MacOS/VoodooI2CServices $V/PlugIns/VoodooI2CServices.kext/Contents/Info.plist $V/PlugIns/VoodooGPIO.kext/Contents/MacOS/VoodooGPIO $V/PlugIns/VoodooGPIO.kext/Contents/Info.plist \
    "$B" $V/Info.plist $V/PlugIns/VoodooInput.kext/Contents/MacOS/VoodooInput $V/PlugIns/VoodooInput.kext/Contents/Info.plist $K/VoodooI2CHID.kext/Contents/MacOS/VoodooI2CHID $K/VoodooI2CHID.kext/Contents/Info.plist >inj-$w.txt 2>&1; echo "== OpenCore, $w: exit $?"
  grep -a -E "injected|Got version|FAIL|not found|Failed" inj-$w.txt | cut -c1-200 | tail -12; done
for k in VoodooI2CServices VoodooGPIO VoodooI2C VoodooInput VoodooI2CHID; do grep -a -q "\[OK\].*/$k injected - Success" inj-new.txt || { echo "$k was not injected"; exit 1; }; done; echo "all five injected"
