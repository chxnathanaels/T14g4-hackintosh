#!/bin/bash
# Mengeluarkan XeGfx dan mic dari Ventura. Sesudahnya layar tetap jalan, tanpa akselerasi.
# Di Recovery > Terminal, kalau Mac tidak mau start:   bash /Volumes/*Data/Library/XeGfx-G15/t14/lepas.sh        lalu: reboot
# Hanya memindahkan, jadi bisa diulang kalau terputus. Yang keluar ada di /Library/XeGfx-G15/keluar.
set -u; export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
V=$(cd "$(dirname "$0")" && pwd -P); R=${V%/Library/XeGfx-G15/t14}; [ "$R" != "$V" ] || { echo "Tidak di tempatnya."; exit 1; }
B=$R/Library/XeGfx-G15; KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc; O=$B/keluar/lepas-$(date +%Y%m%d-%H%M%S)-$$; bad=0; n=0
mkdir -p "$O" || exit 1
out() { [ ! -e "$1" ] || { n=$((n + 1)); mv "$1" "$O/$n-$(basename "$1")" || bad=1; }; }
# koleksinya dulu: tanpa itu tidak satu pun kext ini dimuat, walaupun sisanya belum sempat pindah
out "$KC"; sync
for k in XeGfx XeGfxAccel XeGfxIntelFB XeGfxAGDC LatSOFAudio; do out "$R/Library/Extensions/$k.kext"; done
out "$R/Library/GPUBundles/NVMTLDriverXe.bundle"; out "$R/Library/GPUBundles/nvmtl-xe"; out "$R/Library/GPUBundles/nvmtl-xe-allow.txt"
out "$R/Library/LaunchDaemons/g15.xegfx.plist"; out "$R/Library/LaunchDaemons/local.t14.hdmi.plist"; out "$B/hdmi"; out "$V/build13"; sync
[ $bad = 0 ] || { echo "Belum semuanya keluar. Jalankan sekali lagi."; exit 1; }
# kext lain dari pihak ketiga, kalau ada, dimuat lagi. Hanya bisa di Mac yang sedang jalan, bukan di Recovery
rest=; for k in "$R"/Library/Extensions/*.kext; do [ ! -d "$k" ] || rest=1; done
[ -z "$rest" ] || [ -n "$R" ] || kmutil install --volume-root / --update-all >/dev/null 2>&1 || echo "Kext lain di /Library/Extensions perlu dipasang ulang."
echo "Sudah keluar. Restart sekarang."
