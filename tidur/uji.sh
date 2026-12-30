#!/bin/bash
# ThinkPad T14 Gen 4: which half of the Wi-Fi/Bluetooth chip keeps the chipset awake in sleep?
#   sudo bash uji.sh      four short sleeps: Wi-Fi and Bluetooth on and off. Installs nothing; both end as they were
set -u; export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
S=${T_SEC:-75}; U=${SUDO_USER:-}; stop() { echo "BERHENTI: $*"; exit 1; }
[ "$(id -u)" = 0 ] && [ -n "$U" ] || stop "jalankan dengan sudo: sudo bash \"$0\""
H=$(dscl . -read "/Users/$U" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }'); OUT=${T_OUT:-${H:-/tmp}/Desktop/tidur-uji.txt}
reg() { ioreg -rd1 -c S0ixStandby -w0; }
num() { echo "$1" | sed -n "s/.*\"$2\" = \([0-9]*\).*/\1/p" | head -1; }
sysctl -n kern.bootargs | grep -q -- -s0ixpmcdump && [ -n "$(num "$(reg)" "Sleep count")" ] || stop "pencatatnya belum jalan. Pasang T14-Tidur dulu, lalu restart."
pmset -g batt | grep -q "Battery Power" || stop "cabut charger dulu."
IF=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/ { getline; print $2 }'); [ -n "$IF" ] || stop "Wi-Fi tidak ditemukan."
wifi() { networksetup -getairportpower "$IF" | awk '{ print tolower($NF) }'; }
wset() { [ "$(wifi)" = "$1" ] || networksetup -setairportpower "$IF" "$1" >/dev/null; }
bt() {  # as the user, not root. Prints 1 or 0
  sudo -u "$U" osascript -l JavaScript -e "ObjC.import('IOBluetooth'); ObjC.bindFunction('IOBluetoothPreferenceGetControllerPowerState', ['int', []]); ObjC.bindFunction('IOBluetoothPreferenceSetControllerPowerState', ['int', ['int']]); $1" 2>/dev/null; }
bget() { case "$(bt '$.IOBluetoothPreferenceGetControllerPowerState()')" in 1) echo on;; 0) echo off;; *) echo '?';; esac; }
bset() { local i n=0; [ "$1" = on ] && n=1; [ "$(bget)" != "$1" ] || return 0; bt "\$.IOBluetoothPreferenceSetControllerPowerState($n); 0" >/dev/null
  for i in 1 2 3 4 5 6 7 8; do sleep 1; [ "$(bget)" != "$1" ] || return 0; done; return 1; }
W0=$(wifi) B0=$(bget); restore() { trap - EXIT INT TERM; wset "$W0"; [ "$B0" = '?' ] || bset "$B0"; [ -z "${CAF:-}" ] || kill "$CAF" 2>/dev/null; chown "$U" "$OUT" 2>/dev/null; }
trap restore EXIT; trap 'restore; exit 1' INT TERM
words() { local h i; h=$(echo "$1" | sed -n 's/.*"PMC page after halt" = <\([0-9a-f]*\)>.*/\1/p'); for i in 0 1 2 3 4 5; do printf '%s ' "$(echo "${h:$(( (0xC3C + 4 * i) * 2 )):8}" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/')"; done; }
round() {
  local w=$1 b=$2 r n0 n i us t0
  wset "$w"; [ "$b" = '?' ] || bset "$b" || { echo "Bluetooth tidak bisa diubah, bagian ini dilewati."; echo "wifi=$w bt=$b: bluetooth tidak bisa diubah" >>"$OUT"; return; }
  sleep "${T_SET:-12}"; n0=$(num "$(reg)" "Sleep count"); t0=$(date +%s)
  echo "Tes $((++N)): Wi-Fi $(wifi), Bluetooth $(bget). Laptop tidur sekarang..."
  pmset relative wake "$S" >/dev/null 2>&1 || stop "tidak bisa memasang alarm bangun."; pmset sleepnow >/dev/null
  for i in $(seq 1 150); do sleep 2; n=$(num "$(reg)" "Sleep count"); [ "${n:-0}" -le "$n0" ] || break; done
  caffeinate -u -t 25 & CAF=$!; sleep "${T_WAKE:-6}"; r=$(reg); n=$(num "$r" "Sleep count"); us=$(num "$r" "Last residency us")
  { echo "== wifi=$w/$(wifi) bt=$b/$(bget) sleeps=$((n - n0)) seconds=$(($(date +%s) - t0)) slp_s0_us=$us"; echo "latched: $(words "$r")"
    echo "$r" | grep -E '"(Last SLP_S0 blockers at halt|Last LPM substates|Last wake source|Wi-Fi PCI power state|Last halt C-state percent|HDA PCI power state)"'; } >>"$OUT"
  if [ "${n:-0}" -le "$n0" ]; then echo "       laptopnya tidak jadi tidur."; elif [ "${us:-0}" -gt 1000000 ]; then echo "       DALAM: $((us / 1000000)) detik"; else echo "       belum dalam"; fi
}
N=0; { date; echo "awal: wifi=$W0 bt=$B0"; } >"$OUT"
echo "Mulai. Sekitar 7 menit, layar akan mati dan nyala sendiri 4 kali. Biarkan terbuka, jangan disentuh."
echo "Kalau layar tetap gelap lebih dari 3 menit, tekan satu tombol keyboard."
O=on; [ "$B0" != on ] || O=off; [ "$B0" != '?' ] || O='?'
round on "$B0"; round off "$B0"
[ "$O" = '?' ] || { round off "$O"; round on "$O"; }
restore; { echo "akhir: wifi=$(wifi) bt=$(bget)"; echo "== driver"; ioreg -rd1 -w0 -c IntelBluetoothFirmware; ioreg -rd1 -w0 -c AirportItlwm | cut -c1-300; system_profiler SPBluetoothDataType 2>/dev/null | head -20; pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake" | tail -14 | cut -c1-180; } >>"$OUT" 2>/dev/null; chown "$U" "$OUT" 2>/dev/null
echo; echo "SELESAI. Kirim ke Claude: $OUT"
