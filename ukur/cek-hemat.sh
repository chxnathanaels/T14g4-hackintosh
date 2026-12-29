#!/bin/bash
# ThinkPad T14 Gen 4 on XeGfx: what keeps the chip from its deep idle (C8) while the screen is on?
#   sudo bash cek-hemat.sh          about 3 minutes, on battery. Writes cek-hemat.txt to the Desktop.
#   sudo bash cek-hemat.sh simpan   after a good test AND one sleep: use the setting at every start
#   sudo bash cek-hemat.sh balik    back to the setting from before
# Nothing is installed. The test only changes debug.xefb_power, which lives in memory: a restart always undoes it.
set -u
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
SEC=${T_SEC:-12} SET=${T_SET:-4} PRE=${T_PRE:-15}
S=${T_ROOT:-}/Library/XeGfx-G15/t14
DMC=8 WELLS=16 BLANK=128
stop() { echo; echo "BERHENTI: $*"; exit 1; }
get() { sysctl -n "$1" 2>/dev/null; }
num() { case "${1:-}" in ''|*[!0-9]*) return 1;; esac; }
put() { sysctl "debug.xefb_power=$1" >/dev/null 2>&1; [ "$(get debug.xefb_power)" = "$1" ]; }
downs() { get debug.xefb_sleep_info | sed -nE 's/.* downs ([0-9]+) .*/\1/p'; }
boot() { get kern.bootsessionuuid; }                                      # kern.boottime moves when the clock is set
onac() { pmset -g batt 2>/dev/null | head -1 | grep -q "AC Power"; }
# the picture ran out of data (sticky bit of the pipe); reads the screen's registers, so only while it is on
starved() { get debug.xefb_power_info | sed -nE 's/.* arb [0-9a-f]+ status ([0-9a-f])[0-9a-f]+ .*/\1/p' | grep -q '[89a-f]'; }

[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\" ${1:-}"
NOW=$(get debug.xefb_power); num "$NOW" || stop "driver layar XeGfx tidak jalan. Tidak ada yang diubah."

save() { # new bits: written next to it first, then swapped
  local g; g=$(awk '{ print $2 }' "$S/bits"); echo "$1 ${g:-1}" >"$S/bits.new" && mv -f "$S/bits.new" "$S/bits" && sync
  [ "$(awk '{ print $1 }' "$S/bits")" = "$1" ]
}
case "${1:-tes}" in
  simpan)
    [ -s "$S/hemat" ] || stop "belum ada hasil tes yang bagus. Jalankan dulu tanpa kata simpan."
    [ -s "$S/bits" ] && [ -x "$S/power.sh" ] || stop "setelan daya yang lama tidak ditemukan. Tidak ada yang diubah."
    read -r want b d <"$S/hemat"
    [ "$b" = "$(boot)" ] || stop "laptopnya sudah restart sejak tes. Ulangi tesnya dulu."
    [ "$(downs)" -gt "$d" ] 2>/dev/null || stop "tidurkan laptopnya sekali dulu, bangunkan, lalu jalankan ini lagi."
    [ "$NOW" = "$want" ] || stop "setelan tesnya sudah tidak aktif ($NOW). Ulangi tesnya."
    [ -f "$S/bits.lama" ] || cp "$S/bits" "$S/bits.lama" || stop "tidak bisa menyimpan cadangan. Tidak ada yang diubah."
    save "$want" || stop "tidak bisa menulis setelan"
    echo "SELESAI. Setelan $want dipakai tiap start, sekitar setengah menit setelah desktop muncul."
    echo "Kalau mau balik: sudo bash \"$0\" balik"; exit 0;;
  balik)
    old=229445; [ ! -s "$S/bits.lama" ] || old=$(awk '{ print $1 }' "$S/bits.lama")
    num "$old" || stop "cadangannya rusak"
    put "$old" || echo "Belum bisa diganti sekarang. Restart, nanti jadi $old."
    if [ -s "$S/bits.lama" ]; then save "$old" || stop "tidak bisa menulis setelan"; rm -f "$S/bits.lama"; fi
    rm -f "$S/hemat"; echo "SELESAI. Kembali ke $old."; exit 0;;
  tes) ;;
  *) stop "pilihannya: (kosong), simpan, atau balik";;
esac

! onac || stop "cabut chargernya dulu, lalu jalankan lagi"
u=${SUDO_USER:-}; home=$(eval echo "~${u:-root}"); D=$home/Desktop; [ -d "$D" ] || D=/tmp
F=$D/cek-hemat.txt; T=$(mktemp -d /tmp/hemat.XXXXXX) || stop "tidak bisa membuat folder sementara"
B=$((NOW & ~(DMC | WELLS | BLANK)))
P= CAF= KEEP=$B
cur() { { printf '\033[?25%s' "$1" >/dev/tty; } 2>/dev/null; }         # a blinking cursor wakes the screen
finish() { local i; [ -z "$P" ] || kill "$P" 2>/dev/null; for i in 1 2 3 4 5 6; do put "$KEEP" && break; sleep 5; done; cur h; [ -z "$CAF" ] || kill "$CAF" 2>/dev/null; rm -rf "$T"; }
trap finish EXIT
trap 'KEEP=$B; echo; echo "Dihentikan. Setelan sudah kembali."; exit 1' INT TERM HUP
caffeinate -dis -w $$ >/dev/null 2>&1 & CAF=$!
put "$B" || stop "setelan awal tidak bisa dipasang. Kalau HDMI tercolok, cabut dulu."

: >"$T/sum"; : >"$T/raw"
W= C8= OK=
measure() { # name
  local cst ln
  powermetrics -n 1 -i $((SEC * 1000)) --samplers cpu_power,tasks,interrupts >"$T/p" 2>/dev/null & P=$!; wait "$P"; P=
  W=$(sed -nE 's/.*package power[^:]*: *([0-9.]+) *W.*/\1/p' "$T/p" | head -1)
  cst=$(sed -nE 's/^Package 0 C-state residency: *(.*)/\1/p' "$T/p" | head -1)
  C8=$(echo "$cst" | sed -nE 's/.*C8: *([0-9.]+)%.*C9: *([0-9.]+)%.*C10: *([0-9.]+)%.*/\1 \2 \3/p' | awk '{ printf "%.1f", $1 + $2 + $3 }')
  ln=$(printf '%-34s %6s W | C8 atau lebih dalam %5s%% | %s' "$1" "${W:-?}" "${C8:-?}" "${cst:-?}")
  echo "$ln" >>"$T/sum"
  { echo; echo "== $1"; awk '/^Name /{ p = 1; n = 0 } p && n++ < 12 { print } /^$/ { if (n > 1) p = 0 } /package power|Package 0 C-state|Cores Active|GPU Active|as fraction of nominal/' "$T/p"
    grep -E "Vector" "$T/p" | sort -t: -k2 -rn | head -12; } >>"$T/raw"
}
round() { # name, bits
  OK=; W=; C8=
  if ! put "$2"; then put "$B"; echo "$1: tidak bisa di laptop ini" >>"$T/sum"; return 1; fi
  sleep "$SET"; measure "$1"; OK=1
}
note() { ioreg -l -w0 2>/dev/null | sed -nE 's/.*("XeFBPower" = .*)/\1/p' | head -1; }

echo "Laptopnya jangan disentuh sama sekali sampai ada tulisan SELESAI, sekitar 3 menit."
echo "Tutup dulu app lain, cabut HDMI. Di tengah tes layarnya HITAM sekitar 1 menit: itu bagian dari tes, balik sendiri."
echo "Mulai $PRE detik lagi. Ctrl+C untuk batal."
sleep "$PRE"; cur l
starved && dry=1 || dry=
round "1 seperti sekarang" "$B"; w1=$W c1=$C8
round "2 bagian layar tak terpakai mati" $((B | WELLS)); w2=$W c2=$C8 k2=$OK; n2=$(note); [ -n "$dry" ] || ! starved || { k2=; echo "  gambar sempat kehabisan data di nomor 2" >>"$T/sum"; }
round "3 sama, plus firmware layar" $((B | WELLS | DMC)); w3=$W c3=$C8 k3=$OK; n3=$(note); [ -n "$dry" ] || ! starved || { k3=; echo "  gambar sempat kehabisan data di nomor 3" >>"$T/sum"; }
round "4 seperti sekarang, ulang" "$B"; w4=$W c4=$C8
round "5 layar hitam (batas FBC)" $((B | BLANK))
round "6 layar hitam, bagian lain mati" $((B | WELLS | BLANK))
put $((B | WELLS)) || put "$B"
if sysctl debug.xefb_panel_test=$((SEC + 6)) >/dev/null 2>&1; then t0=$(date +%s); sleep 3; measure "7 panel mati total"
  while [ $(($(date +%s) - t0)) -lt $((SEC + 10)) ]; do sleep 1; done; else echo "7 panel mati total: tidak bisa" >>"$T/sum"; fi

# better by a clear margin than both plain rounds, in deep idle or in watts
better() { awk -v ok="$1" -v w="$2" -v c="$3" -v w1="$w1" -v c1="$c1" -v w4="$w4" -v c4="$c4" 'BEGIN {
  if (ok == "" || w == "" || c == "" || w1 == "" || w4 == "") exit 1
  lw = w1 < w4 ? w1 : w4; hc = c1 > c4 ? c1 : c4
  exit !((c - hc >= 10 && w <= lw + 0.1) || w <= lw - 0.3) }'; }
BEST=; if better "$k2" "$w2" "$c2"; then BEST=$((B | WELLS)); fi
if better "$k3" "$w3" "$c3" && { [ -z "$BEST" ] || awk -v a="$w3" -v b="$w2" 'BEGIN { exit !(a <= b - 0.2) }'; }; then BEST=$((B | WELLS | DMC)); fi
KEEP=${BEST:-$B}
for i in 1 2 3 4 5 6; do put "$KEEP" && break; sleep 5; done
[ "$(get debug.xefb_power)" = "$KEEP" ] || { BEST=; KEEP=$B; put "$B"; }
if [ -n "$BEST" ] && [ -d "$S" ]; then echo "$BEST $(boot) $(downs)" >"$S/hemat"; else rm -f "$S/hemat"; fi

{ echo "== $(date) | macOS $(sw_vers -productVersion 2>/dev/null) | setelan awal $NOW, sekarang $(get debug.xefb_power), pilihan ${BEST:-tidak ada}"
  echo "started: $(get kern.boottime) | $(pmset -g batt 2>/dev/null | tail -1)"
  echo "hc_mode $(get debug.hc_mode) | freq $(get debug.xegfx_freq) | sleep: $(get debug.xefb_sleep_info)"
  echo; cat "$T/sum"; echo
  echo "nomor 2: $n2"; echo "nomor 3: $n3"; echo "akhir: $(get debug.xefb_power_info)"
  echo; echo "== S0ixStandby"; ioreg -rd1 -c S0ixStandby -w0 2>/dev/null | grep -E '"(D3 devices|PKG_CST_CONFIG_CONTROL|TBT|TCSS RTD3|Wi-Fi PCI PM|Wi-Fi PCI power state|LPSS PCI power state|Live SLP_S0 blockers|CPU model|PCIe link PM \(awake\)|LTR ignore|IOClass|CFBundleShortVersionString)"' | cut -c1-1500
  echo; echo "== kext"; kmutil showloaded 2>/dev/null | grep -v com.apple | awk '{ print $6, $7 }'
  cat "$T/raw"; } >"$F" 2>&1
[ -z "$u" ] || chown "$u" "$F" 2>/dev/null
cur h; echo; cut -c1-78 "$T/sum"; echo
if [ -n "$BEST" ]; then
  echo "SELESAI. Ada yang lebih hemat, dan sekarang sedang dipakai sampai restart."
  echo "Tidurkan laptopnya sekali, bangunkan. Kalau layarnya normal: sudo bash \"$0\" simpan"
else echo "SELESAI. Tidak ada yang jelas lebih hemat, jadi setelannya kembali seperti semula."; fi
echo "Kirim cek-hemat.txt dari Desktop."
