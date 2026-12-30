#!/bin/bash
# Only if the Mac does not start any more. In Recovery, Terminal:   bash /Volumes/*Data/Library/XeGfx-G15/t14/tidur/kembali.sh    then: reboot
# Puts back the mic driver and the driver collection from before. The boot-arg only makes a log; it may stay.
set -u
V=$(cd "$(dirname "$0")" && pwd -P); R=${V%/Library/XeGfx-G15/t14/tidur}; [ "$R" != "$V" ] || { echo "Not in its place."; exit 1; }
E=$R/Library/Extensions/LatSOFAudio.kext; KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc
[ -s "$V/aux.kc" ] || { echo "Nothing to put back."; exit 1; }
if [ -d "$V/LatSOFAudio.kext" ]; then [ ! -e "$E" ] || mv "$E" "$V/keluar.$RANDOM$RANDOM" || exit 1; mv "$V/LatSOFAudio.kext" "$E" || exit 1; fi
cp -p "$V/aux.kc" "$KC.t14" && [ "$(wc -c <"$V/aux.kc")" = "$(wc -c <"$KC.t14")" ] && mv -f "$KC.t14" "$KC" && sync && echo "Kembali seperti semula. Ketik: reboot"
