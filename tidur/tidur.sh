#!/bin/bash
# ThinkPad T14 Gen 4: battery during sleep.
#   sudo bash tidur.sh          mic driver 1.0.4, and a read-only log of what keeps the chipset awake (boot-arg -s0ixpmcdump). Then restart
#   sudo bash tidur.sh cek      after a sleep: how deep it was, with a report on the Desktop
#   sudo bash tidur.sh balik    both back to how they were. Then restart
# Nothing is unloaded and nothing starts before the restart. What is replaced is kept in /Library/XeGfx-G15/t14/tidur.
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); R=${T_ROOT:-}; EXT=$R/Library/Extensions; V=$R/Library/XeGfx-G15/t14/tidur; K=LatSOFAudio.kext
KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc; KB=/System/Library/KernelCollections/BootKernelExtensions.kc
KS=/System/Library/KernelCollections/SystemKernelExtensions.kc; KER=/System/Library/Kernels/kernel; KARG=(--allow-missing-kdk); [ ! -f "$KER" ] || KARG+=(--kernel "$KER")
CFG=EFI/OC/config.plist ARG=-s0ixpmcdump MINE=
stop() { echo "BERHENTI: $*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-64; }
ver() { /usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$1/Contents/Info.plist" 2>/dev/null; }
trap '[ -z "$MINE" ] || diskutil unmount "$MINE" >/dev/null 2>&1' EXIT
# --- the EFI this Mac started from (as in jack.sh)
parts() { [ -z "${T_PARTS:-}" ] || { echo "$T_PARTS"; return; }; diskutil list | awk '$2 == "EFI" { print $NF }'; }
info() { diskutil info "$1" 2>/dev/null | sed -n "s|^ *$2: *||p" | head -1; }
find_efi() {
  local p m boot uuid mine n=0 found= fmine=; M=
  boot=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | tr 'a-f' 'A-F')
  for p in $(parts); do
    m=$(info "$p" "Mount Point"); mine=
    [ -n "$m" ] || { diskutil mount "$p" >/dev/null 2>&1 || continue; mine=$p; m=$(info "$p" "Mount Point"); }
    if [ -f "$m/$CFG" ]; then
      uuid=$(info "$p" "Disk / Partition UUID" | tr 'a-f' 'A-F')
      if [ -n "$boot" ] && [ -n "$uuid" ] && case "$boot" in *"$uuid"*) true;; *) false;; esac; then
        [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; M=$m MINE=$mine; return 0; fi
      n=$((n + 1)); [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; found=$m fmine=$mine
    else [ -z "$mine" ] || diskutil unmount "$mine" >/dev/null 2>&1; fi
  done
  MINE=$fmine
  [ "$n" = 0 ] && stop "config.plist tidak ditemukan di EFI mana pun. Tidak ada yang diubah."
  [ "$n" = 1 ] || stop "ada lebih dari satu EFI. Cabut USB, lalu jalankan lagi. Tidak ada yang diubah."
  M=$found
}
put() { cat "$1" >"$2.tmp" && sync && [ "$(sum "$1")" = "$(sum "$2.tmp")" ] || { rm -f "$2.tmp"; return 1; }; mv -f "$2.tmp" "$2" && sync && [ "$(sum "$1")" = "$(sum "$2")" ]; }
# the one <string> right after <key>boot-args</key>; $1 on or off
edit() { awk -v on="$1" -v a=" $ARG" '
  k && /<string>.*<\/string>/ { i = index($0, a); if (on == "on") { if (!i) { sub(/<\/string>/, a "</string>"); d++ } } else if (i) { $0 = substr($0, 1, i - 1) substr($0, i + length(a)); d++ } }
  { k = ($0 ~ /<key>boot-args<\/key>/); print } END { exit d != 1 }' "$F" >"$T/cfg"; }
prepare_efi() {                                   # $1 on or off. Leaves $T/cfg, or EDIT= when there is nothing to do
  find_efi; F=$M/$CFG; EDIT=1
  [ ! -e "$M/EFI/OC/vault.plist" ] || stop "EFI ini dikunci. Tidak ada yang diubah."
  [ "$(grep -c '<key>boot-args</key>' "$F")" = 1 ] && grep -A1 '<key>boot-args</key>' "$F" | grep -q -- '-s0ixd3' || stop "boot-args di EFI ini bukan yang kukenal. Tidak ada yang diubah."
  if grep -A1 '<key>boot-args</key>' "$F" | grep -q -- " $ARG"; then [ "$1" = off ] || EDIT=; else [ "$1" = on ] || EDIT=; fi
  [ -n "$EDIT" ] || return 0
  edit "$1" && plutil -lint -s "$T/cfg" && [ "$(diff "$F" "$T/cfg" | grep -c '^>')" = 1 ] || stop "boot-args tidak bisa diubah dengan aman. Tidak ada yang diubah."
  [ "$(df -k "$M" | awk 'END { print $4 }')" -gt 2048 ] || stop "EFI-nya penuh. Tidak ada yang diubah."
  put "$F" "$T/cfg.old" || stop "config.plist tidak bisa dibaca. Tidak ada yang diubah."
}
# --- the driver collection (as in the XeGfx T14 app)
list() { kmutil inspect -a x86_64 -A "$1" 2>/dev/null | awk -F'\t' '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ {print $1}' | sort -u; }
outside() { kmutil inspect -a x86_64 -A "$KC" 2>/dev/null | awk -F'\t' -v e="$EXT/" '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ && $3 ~ /^\// && index($3, e) != 1 {print $3}' | sort -u; }
build() {                                         # folder with the kexts, new collection: the same drivers as now must be in it
  local more=() k
  while IFS= read -r k; do [ ! -d "$k" ] || more+=(--bundle-path "$k"); done < <(outside)
  kmutil create -n aux --volume-root / "${KARG[@]}" -B "$KB" -S "$KS" --repository "$1" ${more[@]+"${more[@]}"} -A "$2" -z >"$T/kmutil.txt" 2>&1 || { tail -4 "$T/kmutil.txt"; return 1; }
  list "$KC" >"$T/was"; list "$2" >"$T/now"
  [ -s "$T/was" ] && cmp -s "$T/was" "$T/now" || { echo "daftar driver-nya tidak sama: $(diff "$T/was" "$T/now" | grep '^[<>]' | tr '\n' ' ')"; return 1; }
}
own() { xattr -cr "$1"; chown -R root:wheel "$1"; chmod -R go-w,a+rX "$1"; }
trial() {                                         # $1: the kext that is to go in. Builds the collection from copies first
  local k; mkdir -p "$T/ext"
  for k in "$EXT"/*.kext; do [ "$(basename "$k")" = "$K" ] || ditto "$k" "$T/ext/$(basename "$k")" || stop "driver tidak bisa disalin. Tidak ada yang diubah."; done
  ditto "$1" "$T/ext/$K" || stop "driver tidak bisa disalin. Tidak ada yang diubah."; own "$T/ext"
  build "$T/ext" "$T/try.kc" || stop "driver-nya tidak bisa dirakit di sini. Tidak ada yang diubah."
}
swap() {                                          # $1: the kext that goes in, $2: where the present one goes. All of it, or nothing
  mv "$EXT/$K" "$2" && ditto "$1" "$EXT/$K" && own "$EXT/$K" && codesign --verify --strict "$EXT/$K" 2>/dev/null && build "$EXT" "$KC.t14-new" && sync && mv -f "$KC.t14-new" "$KC" && return 0
  [ ! -d "$2" ] || { [ ! -e "$EXT/$K" ] || mv "$EXT/$K" "$T/gagal.kext"; mv "$2" "$EXT/$K"; }
  [ ! -e "$KC.t14-new" ] || mv "$KC.t14-new" "$T/"; sync; return 1
}
pasang() {
  local v; (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || stop "ada berkas yang rusak. Unduh lagi zip-nya. Tidak ada yang diubah."
  case "$(sw_vers -productVersion)" in 26.*) ;; *) stop "ini untuk macOS 26. Tidak ada yang diubah.";; esac
  v=$(ver "$EXT/$K"); case "$v" in 1.0.3|1.0.4) ;; *) stop "driver mic yang terpasang '${v:-tidak ada}', bukan 1.0.3. Tidak ada yang diubah.";; esac
  [ "$(df -k "$EXT" | awk 'END { print $4 }')" -gt 1500000 ] || stop "ruang kosong kurang dari 1,5 GB. Tidak ada yang diubah."
  prepare_efi on
  if [ "$v" = 1.0.3 ]; then
    trial "$A/$K"
    mkdir -p "$V" || stop "folder cadangan tidak bisa dibuat. Tidak ada yang diubah."
    [ ! -e "$V/$K" ] || mv "$V/$K" "$T/cadangan-lama.kext"
    cp -p "$KC" "$V/aux.kc" && cmp -s "$KC" "$V/aux.kc" && cp -X "$A/kembali.sh" "$V/kembali.sh" && chown -R root:wheel "$V" && chmod 755 "$V/kembali.sh" || stop "cadangan tidak bisa disimpan. Tidak ada yang diubah."
    swap "$A/$K" "$V/$K" || stop "driver mic tidak jadi dipasang. Semuanya seperti semula."
    echo "Driver mic   : 1.0.4 (1.0.3 disimpan)"
  else echo "Driver mic   : sudah 1.0.4"; fi
  if [ -n "$EDIT" ]; then
    { put "$F" "$F.t14-old" && put "$T/cfg" "$F"; } || { put "$T/cfg.old" "$F"; stop "pencatat di EFI tidak jadi dipasang, config.plist seperti semula. Driver mic tetap 1.0.4."; }
    rm -f "$M/EFI/OC"/._* 2>/dev/null; echo "Pencatat     : dipasang (config.plist lama disimpan)"
  else echo "Pencatat     : sudah ada"; fi
  echo; echo "SELESAI. Restart supaya berlaku."
}
balik() {
  prepare_efi off
  if [ "$(ver "$EXT/$K")" = 1.0.4 ]; then
    [ "$(ver "$V/$K")" = 1.0.3 ] || stop "driver mic 1.0.3 tidak ada di cadangan. Tidak ada yang diubah."
    trial "$V/$K"; swap "$V/$K" "$T/104.kext" || stop "driver mic tidak jadi dikembalikan. Semuanya seperti semula."
    echo "Driver mic   : kembali 1.0.3"
  else echo "Driver mic   : memang bukan 1.0.4"; fi
  if [ -n "$EDIT" ]; then put "$T/cfg" "$F" || { put "$T/cfg.old" "$F"; stop "config.plist tidak bisa ditulis, tetap seperti tadi."; }; rm -f "$M/EFI/OC"/._* 2>/dev/null; echo "Pencatat     : dilepas"; else echo "Pencatat     : memang tidak ada"; fi
  echo; echo "SELESAI. Restart supaya berlaku."
}
cek() {
  local u h out s us sec n; u=${SUDO_USER:-$USER}; h=$(dscl . -read "/Users/$u" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }'); out=${T_OUT:-${h:-/tmp}/Desktop/tidur-cek.txt}
  s=$(ioreg -rd1 -c S0ixStandby -w0); [ -n "$s" ] || stop "S0ixStandby tidak jalan."
  { date; sysctl -n kern.boottime kern.bootargs; echo "== driver"; kmutil showloaded --list-only 2>/dev/null | grep -v com.apple; echo "== mic"; ioreg -rw0 -c LatSOFAudioDevice | head -60; echo "== s0ix"; echo "$s"
    echo "== baterai"; ioreg -rw0 -c AppleSmartBattery | grep -E '"(AppleRawCurrentCapacity|AppleRawMaxCapacity|Voltage|Amperage|ExternalConnected)"'
    echo "== bluetooth"; system_profiler SPBluetoothDataType 2>/dev/null | head -20
    echo "== tidur"; pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake|Start  " | tail -40 | cut -c1-200; } >"$out" 2>/dev/null
  [ "$(id -u)" != 0 ] || chown "$u" "$out" 2>/dev/null
  n=$(echo "$s" | sed -n 's/.*"Sleep count" = \([0-9]*\).*/\1/p'); us=$(echo "$s" | sed -n 's/.*"Last residency us" = \([0-9]*\).*/\1/p'); sec=$((${us:-0} / 1000000))
  if ! sysctl -n kern.bootargs | grep -q -- "$ARG"; then echo "Pencatatnya belum jalan: restart dulu."
  elif [ "${n:-0}" = 0 ]; then echo "Belum ada sleep sejak restart. Tutup layar 5 menit, buka, lalu jalankan lagi."
  elif [ "$sec" -gt 0 ]; then echo "Sleep terakhir: $sec detik di tingkat paling dalam."
  else echo "Sleep terakhir: belum sampai tingkat paling dalam. Penyebabnya ada di laporan."; fi
  echo "Kirim ke Claude: $out"
}
T=$(mktemp -d /private/tmp/tidur.XXXXXX 2>/dev/null || mktemp -d) || stop "tidak bisa membuat folder sementara"; chmod 755 "$T"
[ "${1:-pasang}" != cek ] || { cek; exit 0; }
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo."
case "${1:-pasang}" in pasang) pasang;; balik) balik;; *) stop "pilihannya: (kosong), cek atau balik";; esac
