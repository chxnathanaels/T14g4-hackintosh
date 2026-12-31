#!/bin/bash
# ThinkPad T14 Gen 4: IntelHybridCores dimatikan atau dinyalakan di EFI. Cuma satu baris di config yang berubah.
#   sudo bash hybrid.sh mati    dimatikan. Restart sesudahnya
#   sudo bash hybrid.sh nyala   dinyalakan lagi. Restart sesudahnya
#   sudo bash hybrid.sh cek     sesudah restart: jalan atau tidak
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); C=EFI/OC/config.plist; B=EFI/OC/config-sebelum-hybrid.plist; N=IntelHybridCores.kext; MINE= M=; PB=/usr/libexec/PlistBuddy
stop() { echo "BERHENTI: $*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-16; }
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\" ${1:-mati}"
xattr -cr "$A" 2>/dev/null; chmod 755 "$A/ocvalidate" 2>/dev/null; "$A/ocvalidate" --version >/dev/null 2>&1; [ -x "$A/ocvalidate" ] || stop "ada file yang hilang. Unduh ulang T14-Hybrid.zip."
parts() { [ -z "${T_PARTS:-}" ] || { echo "$T_PARTS"; return; }; diskutil list | awk '$2 == "EFI" { print $NF }'; }
info() { diskutil info "$1" 2>/dev/null | sed -n "s|^ *$2: *||p" | head -1; }
T=$(mktemp -d /tmp/hybrid.XXXXXX) || stop "tidak bisa membuat folder sementara"
clean() { [ -z "$MINE" ] || diskutil unmount "$MINE" >/dev/null 2>&1; case "$T" in /tmp/hybrid.??????) rm -rf "${T:?}";; esac; }
trap clean EXIT
efi() {        # M: where the EFI that started this Mac is mounted
  local p m boot uuid mine n=0 found= fmine=
  boot=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | tr 'a-f' 'A-F')
  for p in $(parts); do
    m=$(info "$p" "Mount Point"); mine=
    [ -n "$m" ] || { diskutil mount "$p" >/dev/null 2>&1 || continue; mine=$p; m=$(info "$p" "Mount Point"); }
    if [ -n "$m" ] && [ -f "$m/$C" ]; then
      uuid=$(info "$p" "Disk / Partition UUID" | tr 'a-f' 'A-F')
      if [ -n "$boot" ] && [ -n "$uuid" ] && case "$boot" in *"$uuid"*) true;; *) false;; esac; then [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; M=$m MINE=$mine; return 0; fi
      n=$((n + 1)); [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; found=$m fmine=$mine
    else [ -z "$mine" ] || diskutil unmount "$mine" >/dev/null 2>&1; fi
  done
  MINE=$fmine; [ "$n" = 1 ] || stop "$([ "$n" = 0 ] && echo "EFI-nya tidak ditemukan" || echo "ada lebih dari satu EFI, cabut USB dulu"). Tidak ada yang diubah."; M=$found
}
put() { cat "$1" >"$2.tmp" && sync && [ "$(sum "$1")" = "$(sum "$2.tmp")" ] || { rm -f "${2:?}.tmp"; return 1; }; mv -f "$2.tmp" "$2" && sync && [ "$(sum "$1")" = "$(sum "$2")" ]; }
check() { "$A/ocvalidate" "$1" 2>&1 | sed -E 's/^Completed validating .* in [0-9]+ ms\./Selesai:/' | grep -v '^$'; }
cari() { local i=0 b; while b=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$1" 2>/dev/null); do [ "$b" != $N ] || { echo $i; return 0; }; i=$((i + 1)); done; return 1; }
ubah() {       # true or false
  local i now; efi; [ ! -e "$M/EFI/OC/vault.plist" ] || stop "EFI ini dikunci dengan vault. Tidak ada yang diubah."
  cp "$M/$C" "$T/new.plist" && i=$(cari "$T/new.plist") || stop "$N tidak ada di config. Tidak ada yang diubah."
  now=$($PB -c "Print :Kernel:Add:$i:Enabled" "$T/new.plist")
  if [ "$now" = "$1" ]; then echo "Sudah $([ "$1" = true ] && echo nyala || echo mati) di config. Tidak ada yang diubah."; return; fi
  [ "$1" = false ] || [ -f "$M/EFI/OC/Kexts/$N/Contents/MacOS/IntelHybridCores" ] || stop "file $N tidak ada di EFI. Tidak ada yang diubah."
  plutil -replace "Kernel.Add.$i.Enabled" -bool "$1" "$T/new.plist" && plutil -lint -s "$T/new.plist" && [ "$($PB -c "Print :Kernel:Add:$i:Enabled" "$T/new.plist")" = "$1" ] || stop "config-nya tidak bisa disiapkan. Tidak ada yang diubah."
  plutil -convert xml1 -o "$T/a" "$M/$C"; plutil -convert xml1 -o "$T/b" "$T/new.plist"; [ "$(diff "$T/a" "$T/b" | grep -c '^[<>]')" = 2 ] || stop "ada yang ikut berubah di config. Tidak ada yang diubah."
  check "$M/$C" >"$T/v1"; check "$T/new.plist" >"$T/v2"; [ -s "$T/v1" ] && cmp -s "$T/v1" "$T/v2" || stop "ocvalidate menemukan masalah baru. Tidak ada yang diubah."
  put "$M/$C" "$M/$B" || stop "cadangan config tidak bisa dibuat. Tidak ada yang diubah."
  put "$T/new.plist" "$M/$C" || { put "$M/$B" "$M/$C"; stop "config tidak bisa ditulis, yang lama sudah kembali."; }
  echo "SELESAI. IntelHybridCores $([ "$1" = true ] && echo nyala || echo mati). Restart sekarang."
}
case "${1:-}" in
  mati) ubah false;; nyala) ubah true;;
  cek) if v=$(sysctl -n debug.hc_mode 2>/dev/null); then echo "IntelHybridCores masih jalan, mode $v."; else echo "IntelHybridCores tidak jalan."; fi;;
  *) stop "pilihannya: mati, nyala, atau cek";;
esac
