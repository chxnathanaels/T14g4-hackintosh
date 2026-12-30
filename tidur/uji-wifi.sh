#!/bin/bash
# ThinkPad T14 Gen 4: does the Wi-Fi chip keep the chipset awake because it is stopped while still connected?
#   sudo bash uji-wifi.sh      four short sleeps. Installs nothing; Wi-Fi ends as it was, Bluetooth is left alone
set -u; export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
S=${T_SEC:-75}; U=${SUDO_USER:-}; stop() { echo "BERHENTI: $*"; exit 1; }
[ "$(id -u)" = 0 ] && [ -n "$U" ] || stop "jalankan dengan sudo: sudo bash \"$0\""
H=$(dscl . -read "/Users/$U" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }'); OUT=${T_OUT:-${H:-/tmp}/Desktop/tidur-wifi.txt}
reg() { ioreg -rd1 -c S0ixStandby -w0; }
num() { echo "$1" | sed -n "s/.*\"$2\" = \([0-9]*\).*/\1/p" | head -1; }
sysctl -n kern.bootargs | grep -q -- -s0ixpmcdump && [ -n "$(num "$(reg)" "Sleep count")" ] || stop "pencatatnya belum jalan. Pasang T14-Tidur dulu, lalu restart."
pmset -g batt | grep -q "Battery Power" || stop "cabut charger dulu."
IF=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/ { getline; print $2 }'); [ -n "$IF" ] || stop "Wi-Fi tidak ditemukan."
wifi() { networksetup -getairportpower "$IF" | awk '{ print tolower($NF) }'; }
wset() { [ "$(wifi)" = "$1" ] || networksetup -setairportpower "$IF" "$1" >/dev/null; }
link() { ifconfig "$IF" 2>/dev/null | awk '/status:/ { s = $2 } END { print s ? s : "none" }'; }
waitlink() { local i; for i in $(seq 1 "$2"); do [ "$(link)" != "$1" ] || return 0; sleep "${T_TICK:-1}"; done; return 1; }
leave() { sudo -u "$U" osascript -l JavaScript -e "ObjC.import('CoreWLAN'); \$.CWWiFiClient.sharedWiFiClient.interface.disassociate; 1" >/dev/null 2>&1; }
W0=$(wifi); [ "$W0" = on ] && [ "$(link)" = active ] || stop "sambungkan Wi-Fi dulu, lalu jalankan lagi."
restore() { trap - EXIT INT TERM; wset "$W0"; [ -z "${CAF:-}" ] || kill "$CAF" 2>/dev/null; chown "$U" "$OUT" 2>/dev/null; }
trap restore EXIT; trap 'restore; exit 1' INT TERM
words() { local h i; h=$(echo "$1" | sed -n 's/.*"PMC page after halt" = <\([0-9a-f]*\)>.*/\1/p'); for i in 0 1 2 3 4 5; do printf '%s ' "$(echo "${h:$(( (0xC3C + 4 * i) * 2 )):8}" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/')"; done; }
round() {                                         # name, what the screen says
  local r n0 n i us l w; l=$(link) w=$(wifi); n0=$(num "$(reg)" "Sleep count")
  echo "Tes $((++N)) dari 4: $2. Laptop tidur sekarang..."
  pmset relative wake "$S" >/dev/null 2>&1 || stop "tidak bisa memasang alarm bangun."; pmset sleepnow >/dev/null
  for i in $(seq 1 150); do sleep "${T_STEP:-2}"; n=$(num "$(reg)" "Sleep count"); [ "${n:-0}" -le "$n0" ] || break; done
  caffeinate -u -t 25 & CAF=$!; sleep "${T_WAKE:-6}"; r=$(reg); n=$(num "$r" "Sleep count"); us=$(num "$r" "Last residency us")
  { echo "== $1: wifi=$w link=$l sleeps=$((n - n0)) slp_s0_us=$us"; echo "latched: $(words "$r")"; echo "$r" | grep -E '"(Last SLP_S0 blockers at halt|Last LPM substates|Last wake source)"'; } >>"$OUT"
  if [ "${n:-0}" -le "$n0" ]; then echo "       laptopnya tidak jadi tidur."; elif [ "${us:-0}" -gt 1000000 ]; then echo "       DALAM: $((us / 1000000)) detik"; else echo "       belum dalam"; fi
}
connected() { wset on; waitlink active "${T_JOIN:-90}" || { echo "Wi-Fi tidak tersambung lagi."; echo "not connected" >>"$OUT"; }; sleep "${T_SET:-15}"; }
N=0; { date; echo "wifi=$W0 link=$(link)"; } >"$OUT"
echo "Mulai. Sekitar 8 menit, layar akan mati dan nyala sendiri 4 kali. Biarkan terbuka, jangan disentuh, tidak perlu login."
echo "Kalau layar tetap gelap lebih dari 3 menit, tekan satu tombol keyboard."
round connected "Wi-Fi tersambung, seperti biasa"
connected; leave; if waitlink inactive 8; then X=left; else X=not-left; fi; wset off; sleep "${T_SET2:-3}"
round "$X-then-off" "sambungan diputus dulu, baru Wi-Fi mati"
wset on; sleep "${T_FRESH:-12}"
round fresh "Wi-Fi baru dinyalakan"
connected
round connected-again "Wi-Fi tersambung lagi"
restore; { echo "== akhir: wifi=$(wifi)"; pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake" | tail -14 | cut -c1-180; } >>"$OUT" 2>/dev/null; chown "$U" "$OUT" 2>/dev/null
echo; echo "SELESAI. Kirim ke Claude: $OUT"
