#!/bin/bash
# T14 Gen 4 (A7A1): switches the config.plist on the mounted EFI between WEX and XeGfx.
#   sudo bash xegfx-switch.sh xegfx   edits your current config for XeGfx (saves the WEX one first)
#   sudo bash xegfx-switch.sh wex     puts the saved WEX config back
set -u
export LC_ALL=C   # PlistBuddy prints raw data bytes
OC=${OC:-/Volumes/EFI/EFI/OC}; C="$OC/config.plist"; S="$OC/config-wex.plist"; T=$(mktemp /tmp/xegfx-config.XXXXXX)
PB=/usr/libexec/PlistBuddy; NV="NVRAM.Add.7C436110-AB2A-4BBB-A880-FE41995C9F82"; NB=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82"
GPU="PciRoot(0x0)/Pci(0x2,0x0)"
die() { echo "STOPPED: $*. Your config was not changed."; rm -f "$T"; exit 1; }
[ -f "$C" ] || die "no config at $C (is the EFI mounted?)"
case "${1:-}" in
wex)
  [ -f "$S" ] || die "no saved WEX config at $S"
  plutil -lint -s "$S" || die "saved WEX config is damaged"
  cp "$S" "$T" && cp "$T" "$C" && cmp -s "$S" "$C" || { echo "copy failed: copy config-wex.plist over config.plist by hand"; exit 1; }
  rm -f "$S" "$T"; sync; echo "DONE: config is back on WEX. Restart."; exit 0;;
xegfx) ;;
*) echo "use: sudo bash xegfx-switch.sh xegfx | wex"; exit 1;;
esac
$PB -c "Print $NB:boot-args" "$C" 2>/dev/null | grep -q -- "-xegfxteste" && die "this config is already set for XeGfx"
if [ -z "${SKIP_INSTALL_CHECK:-}" ]; then
  for k in XeGfx XeGfxAccel XeGfxIntelFB XeGfxAGDC; do [ -d "/Library/Extensions/$k.kext" ] || die "$k.kext is not installed yet, run instalar.sh first"; done
  [ -d /Library/GPUBundles/NVMTLDriverXe.bundle ] || die "the XeGfx Metal plugin is not installed yet"
fi
cp "$C" "$T" || die "could not copy the config"
# iGPU: only the fake device-id, no framebuffer patches
for k in $($PB -c "Print \":DeviceProperties:Add:$GPU\"" "$T" 2>/dev/null | sed -nE 's/^ +([^ =]+) = .*/\1/p' | grep -aE '^(framebuffer-|AAPL,ig-platform-id|AAPL,GfxYTile|device-id)'); do
  $PB -c "Delete \":DeviceProperties:Add:$GPU:$k\"" "$T" || die "could not remove $k"
done
$PB -c "Print \":DeviceProperties:Add:$GPU\"" "$T" | grep -aqE 'framebuffer-|ig-platform-id|GfxYTile|device-id' && die "old graphics settings are still in the config"
plutil -insert "DeviceProperties.Add.$GPU.device-id" -data "//8AAA==" "$T" || die "could not set device-id"
# kexts
i=0; off=
while p=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$T" 2>/dev/null); do
  case "$p" in WhateverXe.kext|WhateverGreen.kext|AMFIAnchor.kext|AMFIAnchorInjector.kext|AMFIPass.kext|CASyncFix.kext|SharedCacheWire.kext)
    $PB -c "Set :Kernel:Add:$i:Enabled false" "$T" || die "could not disable $p"; off="$off $p";;
  esac; i=$((i+1))
done
case "$off" in *WhateverXe.kext*) ;; *) die "WhateverXe.kext is not in this config";; esac
i=0
while p=$($PB -c "Print :Kernel:Block:$i:Identifier" "$T" 2>/dev/null); do
  [ "$p" = com.apple.iokit.IONDRVSupport ] && { $PB -c "Set :Kernel:Block:$i:Enabled false" "$T" || die "IONDRVSupport"; }; i=$((i+1))
done
# boot-args and SIP
new=
for a in $($PB -c "Print $NB:boot-args" "$T"); do
  case "$a" in -wex*|wex*|-amfipassbeta|-allow3d|-disablegfxfirmware|-igfx*|igfx*|-s0ixrefclk|amfi=*|amfi_get_out_of_my_way=*|ipc_control_port_options=*) ;; *) new="$new $a";; esac
done
new="${new# } -xegfxteste xegfxboot=1 amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0"
plutil -replace "$NV.boot-args" -string "$new" "$T" || die "boot-args"
plutil -replace "$NV.csr-active-config" -data "QwoAAA==" "$T" || die "csr-active-config"
plutil -lint -s "$T" || die "the new config is not valid"
cp "$C" "$S" && cmp -s "$C" "$S" || die "could not save the WEX config"
cp "$T" "$C" && cmp -s "$T" "$C" || { cp "$S" "$C"; die "could not write the new config"; }
rm -f "$T"; sync
echo "disabled:$off"; echo "boot-args: $new"
echo "DONE: config is set for XeGfx. Your WEX config is saved as config-wex.plist. Restart."
