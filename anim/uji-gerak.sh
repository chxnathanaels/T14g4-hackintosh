#!/bin/bash
# T14: daya dan CPU WindowServer waktu jendela bergerak sendiri, dengan animasi dan dengan Reduce motion. Cuma mengukur, tidak memasang apa pun.
#   sudo bash uji-gerak.sh
set -u; export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin; A=$(cd "$(dirname "$0")" && pwd); U=${SUDO_USER:-}; S=${T_SEC:-20}
stop() { echo "BERHENTI: $*"; exit 1; }
[ "$(id -u)" = 0 ] && [ -n "$U" ] && [ "$U" != root ] || stop "jalankan dari akunmu dengan sudo: sudo bash \"$0\""
pmset -g batt | grep -q "Battery Power" || stop "cabut charger dulu."
xattr -cr "$A" 2>/dev/null; B="$A/Gerak.app/Contents/MacOS/gerak"; chmod 755 "$B" "$A/Pasangan.app/Contents/MacOS/gerak"; G=$(id -u "$U"); as() { launchctl asuser "$G" sudo -u "$U" ${GERAK_TES:+GERAK_TES=1} "$@"; }
H=$(dscl . -read "/Users/$U" NFSHomeDirectory | awk '{ print $2 }'); O=${T_OUT:-$H/Desktop/uji-gerak.txt}
T=$(mktemp -d /tmp/gerak.XXXXXX) || stop "tidak bisa membuat folder sementara"; chmod 755 "$T"; CAF=
trap '[ -z "$CAF" ] || kill "$CAF" 2>/dev/null; chown "$U" "$O" 2>/dev/null; case "$T" in /tmp/gerak.??????) rm -rf "${T:?}";; esac' EXIT
trap 'echo; echo "Dihentikan."; pkill -x gerak; exit 1' INT TERM HUP
animasi() { as "$B" motion 2>/dev/null; }
case "$(animasi)" in on|off) ;; *) stop "alat geraknya tidak bisa jalan.";; esac
tunggu() {     # on or off
  [ "$(animasi)" != "$1" ] || return 0
  if [ "$1" = on ]; then printf '\n>> MATIKAN Reduce motion'; else printf '\n>> NYALAKAN Reduce motion'; fi; echo ' (System Settings > Accessibility > Motion). Tesnya lanjut sendiri.'
  while [ "$(animasi)" != "$1" ]; do sleep 1; done; echo "Oke. Jangan sentuh laptopnya."; sleep "${T_CALM:-8}"; }
{ date; echo "macOS $(sw_vers -productVersion) | $(pmset -g batt | tail -1)"; } >"$O"
satu() {       # setting round movement
  local i q; : >"$T/g"; chmod 666 "$T/g"; as open -n -W --stdout "$T/g" ${GERAK_TES:+--env GERAK_TES=1} "$A/Gerak.app" --args "r-$3" $((S + 4)) & q=$!
  for i in $(seq 1 120); do grep -q MULAI "$T/g" && break; sleep 0.25; done; sleep 1
  powermetrics -n 1 -i $((S * 1000)) --samplers cpu_power,tasks >"$T/p" 2>/dev/null; wait $q
  awk -v s="$1" -v r="$2" -v k="$3" 'FNR == NR { if ($1 == "GERAK") { n = $2; f = $4; sp = $6 } next } $1 == "WindowServer" { w = $3 / 10 } /package power/ { p = $NF; sub(/W/, "", p) } END { if (n == "" || p == "" || w == "") { print s, r, k, "gagal"; exit } if (k == "space" && sp + 0 < n / 2) { print s, r, k, "space tidak berpindah", sp, "dari", n; exit } print s, r, k, p, w, f, n, sp }' "$T/g" "$T/p" >>"$O"; printf '.'; }
ronde() { tunggu "$1"; printf 'Putaran %s dari 4, %s ' "$2" "$([ "$1" = on ] && echo "animasi nyala" || echo "Reduce motion")"; for k in diam kecil mission space; do satu "$1" "$2" $k; done; echo; }
echo "Sekitar 9 menit. Jendela akan bergerak sendiri, jangan sentuh laptopnya kecuali diminta."; caffeinate -dis -t 1500 & CAF=$!
X=$(animasi); [ "$X" = on ] && Y=off || Y=on; sleep "${T_CALM:-3}"
ronde "$X" 1; ronde "$Y" 2; ronde "$Y" 3; ronde "$X" 4
echo; awk '$3 ~ /^(diam|kecil|mission|space)$/ && NF == 8 { i = $1 " " $3; c[i]++; p[i] += $4; w[i] += $5; f[i] += $6 }
  END { split("diam kecil mission space", k); split("layar diam|kecil, besar|Mission Control|pindah space", n, "|"); printf "%-16s | %-24s | %s\n%-16s | %-24s | %s\n", "", "ANIMASI NYALA", "REDUCE MOTION", "", "daya   WS     gambar/dtk", "daya   WS     gambar/dtk"
    for (j = 1; j <= 4; j++) { printf "%-16s", n[j]; for (m = 1; m <= 2; m++) { i = (m == 1 ? "on " : "off ") k[j]; if (c[i]) printf " | %5.2fW %5.1f%% %6.1f    ", p[i] / c[i], w[i] / c[i], f[i] / c[i]; else printf " | %-24s", "tidak terbaca" } print "" } }' "$O" >"$T/t"; cat "$T/t"; cat "$T/t" >>"$O"
echo; echo "SELESAI. Kirim uji-gerak.txt dari Desktop. Reduce motion sekarang: $([ "$(animasi)" = on ] && echo mati || echo nyala)."
