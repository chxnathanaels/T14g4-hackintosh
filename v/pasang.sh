#!/bin/bash
# XeGfx 0.3.1 dan mic internal untuk ThinkPad T14 Gen 4 di macOS Ventura 13.7.8. Dijalankan oleh "T14 Ventura.app".
#   pasang.sh pasang    memasang semuanya, atau memperbarui      pasang.sh lepas    mengeluarkan semuanya
#   pasang.sh state     kosong, lama, terpasang atau lain        pasang.sh report <file>
# Di Recovery, kalau Mac tidak mau start:   bash /Volumes/*Data/Library/XeGfx-G15/t14/lepas.sh
# Tidak ada yang dihapus: yang keluar pindah ke /Library/XeGfx-G15/keluar.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); P=$A/pkg; R=${T_ROOT:-}; EXT=$R/Library/Extensions; GB=$R/Library/GPUBundles; B=$R/Library/XeGfx-G15; S=$B/hdmi; V=$B/t14
KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc
KB=${T_KB:-/System/Library/KernelCollections/BootKernelExtensions.kc}; KS=${T_KS:-/System/Library/KernelCollections/SystemKernelExtensions.kc}
XK="XeGfx XeGfxAccel XeGfxIntelFB XeGfxAGDC"; KX="$XK LatSOFAudio"; TOOLS="guarda.sh xgprobe mtlprobe mtlbench VERSAO"
L1=Library/LaunchDaemons/g15.xegfx.plist; L2=Library/LaunchDaemons/local.t14.hdmi.plist
IDS="org.watchthelight.XeGfx org.watchthelight.XeGfxAccel org.watchthelight.XeGfxIntelFB org.watchthelight.XeGfxAGDC com.hackintosh.LatSOFAudio"
stop() { echo "$*"; exit 1; }
build_id() { shasum -a 256 <"$A/SHA256SUMS" | cut -c1-16; }
state() {
  if [ -f "$V/build13" ] && [ -d "$EXT/XeGfx.kext" ]; then if [ "$(cat "$V/build13")" = "$(build_id)" ]; then echo terpasang; else echo lama; fi
  elif [ -d "$EXT/XeGfx.kext" ]; then echo lain; else echo kosong; fi
}
list() { kmutil inspect -a x86_64 -A "$1" 2>/dev/null | awk -F'\t' '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ {print $1}' | sort -u; }
build() {   # folder with the kexts, new collection; all of ours must be in it
  local i a=()    # the same call that put the microphone driver into this laptop's Ventura in November (from WhateverXe Graphics)
  for i in "$1"/*.kext; do [ ! -d "$i" ] || a+=(-p "$i"); done; [ -z "${T_KER:-}" ] || a+=(--kernel "$T_KER")
  kmutil create -n aux -x -z -V release -r "$1" --allow-missing-kdk "${a[@]}" -B "$KB" -S "$KS" -A "$2" --no-authentication >"$T/kmutil.txt" 2>&1 || { tail -6 "$T/kmutil.txt"; return 1; }
  list "$2" >"$T/now"; for i in $IDS; do grep -qx "$i" "$T/now" || { echo "$i tidak masuk ke koleksi kernel."; return 1; }; done
}
own() { xattr -cr "$@"; chown -R root:wheel "$@"; chmod -R go-w,a+rX "$@"; }
items() {
  local k; for k in $KX; do echo "Library/Extensions/$k.kext"; done
  printf 'Library/GPUBundles/%s\n' NVMTLDriverXe.bundle nvmtl-xe nvmtl-xe-allow.txt
  for k in $TOOLS hdmi; do echo "Library/XeGfx-G15/$k"; done; echo $L1; echo $L2
}
job() { cat <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$1</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$2</string></array>
  <key>RunAtLoad</key><true/>$3
</dict></plist>
X
}
stage() {
  local k f
  mkdir -p "$N/Library/Extensions" "$N/Library/GPUBundles" "$N/Library/XeGfx-G15/hdmi" "$N/Library/LaunchDaemons" || return 1
  for k in $KX; do ditto "$P/kexts/$k.kext" "$N/Library/Extensions/$k.kext" || return 1; done
  ditto "$P/NVMTLDriverXe.bundle" "$N/Library/GPUBundles/NVMTLDriverXe.bundle" && ditto "$P/nvmtl-xe" "$N/Library/GPUBundles/nvmtl-xe" || return 1
  echo '!*' >"$N/Library/GPUBundles/nvmtl-xe-allow.txt"
  for f in xe-live video-direct ml-on-intel; do [ ! -f "$GB/nvmtl-xe/$f" ] || cp "$GB/nvmtl-xe/$f" "$N/Library/GPUBundles/nvmtl-xe/$f" || return 1; done
  mkdir -p "$N/Library/GPUBundles/nvmtl-xe/aircache" "$N/Library/GPUBundles/nvmtl-xe/spvcache"
  for k in $TOOLS; do cp -X "$P/$k" "$N/Library/XeGfx-G15/$k" || return 1; done
  cp -X "$A/boot.sh" "$N/Library/XeGfx-G15/hdmi/boot.sh" || return 1
  if [ -d "$S" ]; then for f in first boot.log failed; do [ ! -e "$S/$f" ] || cp "$S/$f" "$N/Library/XeGfx-G15/hdmi/$f"; done; else date >"$N/Library/XeGfx-G15/hdmi/first"; fi
  job g15.xegfx /Library/XeGfx-G15/guarda.sh "" >"$N/$L1" && job local.t14.hdmi /Library/XeGfx-G15/hdmi/boot.sh "
  <key>ProcessType</key><string>Interactive</string>" >"$N/$L2" && plutil -lint -s "$N/$L1" "$N/$L2" || return 1
  own "$N"; chmod 644 "$N/$L1" "$N/$L2"; for k in $TOOLS; do chmod 755 "$N/Library/XeGfx-G15/$k"; done; chmod 644 "$N/Library/XeGfx-G15/VERSAO"
  chown _windowserver:wheel "$N/Library/GPUBundles/nvmtl-xe/aircache" "$N/Library/GPUBundles/nvmtl-xe/spvcache"
  for k in "$N"/Library/Extensions/*.kext "$N/Library/GPUBundles/NVMTLDriverXe.bundle" "$N"/Library/GPUBundles/nvmtl-xe/*.dylib; do
    codesign --verify --strict "$k" 2>/dev/null || { echo "$(basename "$k") tidak lolos pemeriksaan."; return 1; }; done
}
pasang() {
  local st v ba p k ok had
  (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || stop "Ada file yang rusak di app ini. Unduh ulang zip-nya. Tidak ada yang diubah."
  st=$(state); case "$st" in terpasang) stop "Versi ini sudah terpasang.";; lain) stop "XeGfx versi lain sudah terpasang di sini. Tidak ada yang diubah.";; esac
  v=${T_VER:-$(sw_vers -buildVersion)}; [ "$v" = 22H730 ] || stop "Ini khusus macOS 13.7.8 (22H730). Mac ini $v. Tidak ada yang diubah."
  ba=" ${T_BA:-$(sysctl -n kern.bootargs)} "; for p in xegfxboot=1 amfi_get_out_of_my_way=0x1; do case "$ba" in *" $p "*) ;; *) stop "Mac ini tidak start dari EFI yang ada di paket ini ($p tidak ada). Tidak ada yang diubah.";; esac; done
  [ "$(df -k "$R/Library" | awk 'NR == 2 { print $4 }')" -gt 1500000 ] || stop "Ruang kosong kurang, butuh 1,5 GB. Tidak ada yang diubah."
  mkdir -p "$B" "$V" "$EXT" "$GB" "$(dirname "$KC")" "$R/Library/LaunchDaemons" || stop "Folder kerja tidak bisa dibuat."
  N=$V/new; [ ! -e "$N" ] || mv "$N" "$T/new.stale"
  stage || { mv "$N" "$T/"; stop "File-nya tidak bisa disiapkan. Tidak ada yang diubah."; }
  # dicoba dulu di folder sementara, bersama kext lain yang sudah ada
  mkdir -p "$T/ext"; for k in "$EXT"/*.kext; do [ -d "$k" ] || continue; case " $KX " in *" $(basename "$k" .kext) "*) ;; *) ditto "$k" "$T/ext/$(basename "$k")" || stop "$k tidak bisa disalin. Tidak ada yang diubah.";; esac; done
  for k in $KX; do ditto "$N/Library/Extensions/$k.kext" "$T/ext/$k.kext" || stop "$k tidak bisa disalin. Tidak ada yang diubah."; done; own "$T/ext"
  build "$T/ext" "$T/try.kc" || { mv "$N" "$T/"; stop "Driver-nya tidak cocok dengan kernel Mac ini. Tidak ada yang diubah."; }
  O=$B/keluar/$(date +%Y%m%d-%H%M%S); mkdir -p "$O" && cp -X "$A/lepas.sh" "$V/lepas.sh" && chown root:wheel "$V/lepas.sh" && chmod 755 "$V/lepas.sh" || stop "Tidak bisa menyiapkan jalan mundur. Tidak ada yang diubah."
  [ ! -f "$KC" ] || cp -p "$KC" "$O/aux.kc" || stop "Koleksi kernel yang lama tidak bisa dicadangkan. Tidak ada yang diubah."
  ok=1; : >"$O/list"
  while IFS= read -r p; do had=-; if [ -e "$R/$p" ]; then had=+; mkdir -p "$O/$(dirname "$p")"; mv "$R/$p" "$O/$p" || { ok=; break; }; fi; echo "$had $p" >>"$O/list"
    mv "$N/$p" "$R/$p" || { ok=; break; }; done < <(items)
  [ -z "$ok" ] || build "$EXT" "$KC.t14-new" || ok=
  [ -z "$ok" ] || { chown root:wheel "$KC.t14-new"; chmod 644 "$KC.t14-new"; build_id >"$V/build13" && sync && mv -f "$KC.t14-new" "$KC"; } || ok=
  if [ -z "$ok" ]; then
    while read -r had p; do [ ! -e "$R/$p" ] || { mkdir -p "$T/un/$(dirname "$p")"; mv "$R/$p" "$T/un/$p"; }; [ "$had" = - ] || mv "$O/$p" "$R/$p"; done <"$O/list"
    if [ -f "$O/aux.kc" ]; then cp -p "$O/aux.kc" "$KC"; else rm -f "$KC"; fi; rm -f "$KC.t14-new" "$V/build13"; mv "$N" "$T/" 2>/dev/null; sync; stop "Gagal dipasang. Semuanya sudah kembali seperti semula."
  fi
  mv "$N" "$T/new.empty"; chflags nohidden "$B" 2>/dev/null
  [ -n "$R" ] || { for k in hibernatemode standby autopoweroff powernap tcpkeepalive; do pmset -a $k 0 >/dev/null 2>&1; done; rm -f /var/vm/sleepimage; nvram xegfx-boot-starts=%00; nvram xeintelfb-starts=%00; nvram -s; }
  sync; echo "Terpasang. Restart sekarang. Start pertama lebih lama dari biasanya karena shader-nya disiapkan dulu."
}
case "${1:-}" in state) state; exit 0;; report) /bin/bash "$A/report.sh" "${2:?}"; exit 0;; esac
[ "$(id -u)" = 0 ] || stop "Ini butuh password Mac kamu."
T=$(mktemp -d /private/tmp/xt.XXXXXX) || stop "Tidak bisa membuat folder sementara."; chmod 755 "$T"
case "${1:-}" in
  pasang) pasang;;
  lepas) [ -x "$V/lepas.sh" ] || stop "Paket ini belum terpasang."; /bin/bash "$V/lepas.sh";;
  *) stop "pasang, lepas, state atau report";;
esac
