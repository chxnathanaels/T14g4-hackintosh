#!/bin/bash
# the parts of macOS 13.7.8 (22H730) that the checks need, straight from Apple's installer, into $1. Nothing of it leaves the build machine.
set -euo pipefail; D=$1; W=$RUNNER_TEMP/ia; mkdir -p "$D" $W; cd $W
U=$(python3 $GITHUB_WORKSPACE/v/get13.py 22H730 2>/dev/null); curl -fsSL --retry 3 -o ia.pkg "$U"; pkgutil --check-signature ia.pkg | grep -q "signed Apple Software"
xar -xf ia.pkg SharedSupport.dmg; rm ia.pkg; mkdir ss; hdiutil attach -quiet -readonly -nobrowse -mountpoint $W/ss SharedSupport.dmg
Z=$(ls -S ss/com_apple_MobileAsset_MacSoftwareUpdate/*.zip | head -1); unzip -l $Z | awk '{print $1,$4}' | grep -vE "AssetData/boot/(EFI|Firmware)|\.(plist|im4m)$" | tail -120 | sed -n 1,120p > $W/list.txt
mkdir z; [ -z "${KEEP:-}" ] || cp $Z $W/ota.zip; unzip -qo $Z 'AssetData/payloadv2/*' -d z; hdiutil detach -quiet $W/ss; rm SharedSupport.dmg
for p in z/AssetData/payloadv2/payload.[0-9]*; do case $p in *.ecc) continue;; esac; sudo aa extract -i $p -d "$D" -enable-dedup -ignore-eperm >/dev/null 2>$W/aa.err || { head -3 $W/aa.err; }; rm -f $p; done
sudo chmod -R u+rwX,a+rX "$D" 2>/dev/null || true
ls "$D" "$D/System/Library/KernelCollections" "$D/System/Library/Kernels" 2>&1 | head -60 || true
