#!/bin/bash
# ThinkPad T14 Gen 4: earphones in the jack lose the voices after a sleep.
#   sudo bash jack.sh          put the fix in the EFI, then restart
#   sudo bash jack.sh balik    take it out again
# AppleALC sends the audio chip a few settings after each sleep. The ones for layout 11 leave out the jack's mic pin (0x19) and the
# headphone amplifier (0x21), which the layouts for the ThinkPad T480, T490 and L390 with the same chip send. One line in one text file
# of AppleALC.kext in the EFI is changed; the old file stays beside it.
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
REL=EFI/OC/Kexts/AppleALC.kext/Contents MINE=
WAS=AUcMAg== NOW=AUcMAgIXDAIBlwcl          # 01470c02 | 01470c02 02170c02 01970725
stop() { echo "BERHENTI: $*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-64; }
parts() { [ -z "${T_PARTS:-}" ] || { echo "$T_PARTS"; return; }; diskutil list | awk '$2 == "EFI" { print $NF }'; }
info() { diskutil info "$1" 2>/dev/null | sed -n "s|^ *$2: *||p" | head -1; }
finish() { [ -z "$MINE" ] || diskutil unmount "$MINE" >/dev/null 2>&1; }
trap finish EXIT
find_efi() {   # sets M: where the EFI that started this Mac is mounted
  local p m boot uuid mine n=0 found= fmine=; M=
  boot=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | tr 'a-f' 'A-F')
  for p in $(parts); do
    m=$(info "$p" "Mount Point"); mine=
    [ -n "$m" ] || { diskutil mount "$p" >/dev/null 2>&1 || continue; mine=$p; m=$(info "$p" "Mount Point"); }
    if [ -f "$m/$REL/Info.plist" ]; then
      uuid=$(info "$p" "Disk / Partition UUID" | tr 'a-f' 'A-F')
      if [ -n "$boot" ] && [ -n "$uuid" ] && case "$boot" in *"$uuid"*) true;; *) false;; esac; then
        [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; M=$m MINE=$mine; return 0; fi
      n=$((n + 1)); [ -z "$fmine" ] || { diskutil unmount "$fmine" >/dev/null 2>&1; }; found=$m fmine=$mine
    else [ -z "$mine" ] || diskutil unmount "$mine" >/dev/null 2>&1; fi
  done
  MINE=$fmine
  [ "$n" = 0 ] && stop "AppleALC tidak ditemukan di EFI mana pun. Tidak ada yang diubah."
  [ "$n" = 1 ] || stop "ada lebih dari satu EFI. Cabut USB, lalu jalankan lagi. Tidak ada yang diubah."
  M=$found
}
put() {        # from, to: the whole file first, then its name
  cat "$1" >"$2.tmp" && sync && [ "$(sum "$1")" = "$(sum "$2.tmp")" ] || { rm -f "$2.tmp"; return 1; }
  mv -f "$2.tmp" "$2" && sync && [ "$(sum "$1")" = "$(sum "$2")" ]
}
swap() {       # file, old data, new data: only in the entry for this chip and layout 11; says how many lines it changed
  awk -v a="$2" -v b="$3" -v cnt="$T/count" '
    function out(  i, c, l, k) {
      for (i = 1; i <= n; i++) { if (x[i] ~ /<integer>283902551<\/integer>/ && x[i - 1] ~ /<key>CodecID</) c = 1; if (x[i] ~ /<integer>11<\/integer>/ && x[i - 1] ~ /<key>LayoutID</) l = 1 }
      for (i = 1; i <= n; i++) { if (c && l) { if (x[i] ~ /<key>WakeConfigData</) k = 1; else if (x[i] ~ /<key>/) k = 0; if (k && match(x[i], "(^|[ \t>])" a "([ \t\r]*$|<)")) { k = 0; done++; p = index(x[i], a); x[i] = substr(x[i], 1, p - 1) b substr(x[i], p + length(a)) } } print x[i] }
      n = 0 }
    /<dict>/ { out() } { x[++n] = $0 } /<\/dict>/ { out() } END { out(); print done + 0 > cnt }' "$1"
}
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\""
T=$(mktemp -d /tmp/jack.XXXXXX) || stop "tidak bisa membuat folder sementara"; find_efi; F=$M/$REL/Info.plist
[ ! -e "$M/EFI/OC/vault.plist" ] || stop "EFI ini dikunci. Tidak ada yang diubah."
case "${1:-pasang}" in
pasang) a=$WAS b=$NOW;;
balik) a=$NOW b=$WAS;;
*) stop "pilihannya: (kosong) atau balik";;
esac
has() { swap "$F" "$1" "$1" >/dev/null; [ "$(cat "$T/count")" = 1 ]; }
if has "$b"; then echo "Sudah begitu dari tadi. Kalau baru dijalankan, tinggal restart."; exit 0; fi
has "$a" || stop "setelan AppleALC di EFI ini bukan yang kukenal. Tidak ada yang diubah."
swap "$F" "$a" "$b" >"$T/new"; [ "$(cat "$T/count")" = 1 ] || stop "tidak bisa mengubah setelannya. Tidak ada yang diubah."
plutil -lint -s "$T/new" || stop "hasilnya tidak sah. Tidak ada yang diubah."
[ "$(diff "$F" "$T/new" | grep -c '^>')" = 1 ] || stop "yang berubah lebih dari satu baris. Tidak ada yang diubah."
[ "$(df -k "$M" | awk 'END { print $4 }')" -gt 2048 ] || stop "EFI-nya penuh. Tidak ada yang diubah."
put "$F" "$T/old" || stop "tidak bisa membaca berkas lama. Tidak ada yang diubah."
[ "$b" != "$NOW" ] || put "$F" "$F.old" || stop "berkas lama tidak bisa disimpan. Tidak ada yang diubah."
put "$T/new" "$F" || { put "$T/old" "$F"; stop "tidak bisa ditulis. Yang lama sudah kembali."; }
rm -f "$M/$REL"/._* 2>/dev/null; rm -rf "$T"
echo "SELESAI. Restart supaya berlaku."
