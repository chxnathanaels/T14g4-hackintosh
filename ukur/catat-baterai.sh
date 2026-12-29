#!/bin/bash
# ThinkPad T14 Gen 4 on XeGfx: writes down what uses the battery while the laptop is used as usual.
#   sudo bash catat-baterai.sh [minutes, 30]     Ctrl+C ends it early; the file is written either way.
# It only reads: nothing is installed and no power or driver setting changes.
set -u
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
MIN=${1:-30} STEP=${T_STEP:-30}
stop() { echo "BERHENTI: $*"; exit 1; }
case "$MIN" in ''|*[!0-9]*) stop "jumlah menitnya harus angka";; esac
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\""
u=${SUDO_USER:-}; [ -n "$u" ] && [ "$u" != root ] || stop "jalankan dari akunmu sendiri dengan sudo"
onac() { pmset -g batt 2>/dev/null | head -1 | grep -q "AC Power"; }
! onac || stop "cabut chargernya dulu, lalu jalankan lagi"
get() { sysctl -n "$1" 2>/dev/null; }
num() { local v; v=$(get "$1"); case "$v" in ''|*[!0-9]*) echo 0;; *) echo "$v";; esac; }
video() { get debug.xegfx_busy | awk '{ for (i = 1; i < NF; i++) if ($i == "video") v = $(i + 1) } END { printf "%.0f\n", v }'; }
cell() { ioreg -rn AppleSmartBattery -d1 -w0 2>/dev/null | awk '$1 == "\"CurrentCapacity\"" { c = $3 } $1 == "\"Voltage\"" { v = $3 } END { print c + 0, v + 0 }'; }   # mAh, mV
home=${T_HOME:-$(eval echo "~$u")}; D=$home/Desktop; [ -d "$D" ] || D=/tmp
F=$D/catat-baterai.txt; T=$(mktemp -d /tmp/catat.XXXXXX) || stop "tidak bisa membuat folder sementara"
P= N=0; : >"$T/lines"
read -r C0 V0 <<<"$(cell)"; S0=$(date +%s) A0=$S0
report() {
  trap - EXIT INT TERM HUP
  [ -z "$P" ] || { kill "$P"; wait "$P"; } 2>/dev/null
  local c v s
  if [ "$N" -gt 0 ]; then c=$C1 v=$V1 s=$((S1 - A0)); else c=$C0 v=$V0 s=0; fi
  { echo "== $(date) | $(sw_vers -productVersion 2>/dev/null) | since start: $(get kern.boottime)"
    awk -v a="$C0" -v b="$c" -v x="$V0" -v y="$v" -v s="$s" 'BEGIN { m = s / 60; if (m > 0) printf "%.1f minutes, %d -> %d mAh, average %.1f W for the whole laptop\n", m, a, b, (a - b) * (x + y) / 2 / 1000 / 1000 / (s / 3600) }'
    awk '{ p += $4; w += $7; k += $8; f += $9; n++ } END { if (n) printf "average: package %.2f W, WindowServer %.0f%%, kernel %.0f%%, %.0f frames/s\n", p / n, w / n, k / n, f / n }' "$T/lines"
    echo; echo "time mAh gap_s package_W CPU_MHz GPU_% WindowServer_% kernel_% frames/s copied/s video_% top"; cat "$T/lines"; } >"$F"
  chown "$u" "$F" 2>/dev/null
  echo; sed -n 2,3p "$F"; echo "SELESAI. Kirim file ini: $F"
  exit 0
}
trap report EXIT INT TERM HUP
echo "Mencatat $MIN menit. Kecilkan jendela Terminal ini, lalu pakai laptopmu seperti biasa."
END=$((S0 + MIN * 60))
while [ "$(date +%s)" -lt "$END" ]; do
  f=$(num debug.xeaccel_iop_ok) k=$(num debug.xeaccel_iop_xe_flip_fallback) v=$(video) t=$(date +%s)
  powermetrics -n 1 -i $((STEP * 1000)) --samplers cpu_power,tasks >"$T/p" 2>/dev/null & P=$!
  wait "$P" 2>/dev/null; P=
  f2=$(num debug.xeaccel_iop_ok) k2=$(num debug.xeaccel_iop_xe_flip_fallback) v2=$(video) t2=$(date +%s)
  if onac; then echo "Charger tercolok, pencatatan selesai."; break; fi
  read -r C1 V1 <<<"$(cell)"; S1=$t2 N=$((N + 1)); dt=$((t2 - t)); [ "$dt" -gt 0 ] || dt=1
  awk -v T="$(date +%H:%M:%S)" -v c="$C1" -v dt="$dt" -v f=$((f2 - f)) -v k=$((k2 - k)) -v v="$v" -v v2="$v2" '
    function col(l,  a, m, i, r) { m = split(l, a, " "); r = 0; for (i = 2; i < m - 1; i++) if (a[i] ~ /^-?[0-9]+$/ && a[i + 1] ~ /^[0-9]+\.[0-9]+$/ && a[i + 2] ~ /^[0-9]+\.[0-9]+$/) { r = i; break }
      if (!r) return -1; nm = a[1]; for (i = 2; i < r; i++) nm = nm "_" a[i]; return a[r + 1] / 10 }
    /^\*\*\* Running tasks/ { t = 1; next } /^\*\*\*/ { t = 0 }
    t { x = col($0); if (x >= 0) { if (nm == "WindowServer") w = x; else if (nm == "kernel_task") q = x; else if (nm != "ALL_TASKS") { sum[nm] += x } } }
    /package power/ { p = $0; sub(/.*: */, "", p); sub(/W.*/, "", p) } /^GPU Active/ { g = $3; sub(/%/, "", g) }
    /^System Average frequency/ { h = $0; sub(/.*\(/, "", h); sub(/ .*/, "", h) }
    END { printf "%s %d %d %.2f %.0f %.0f %.0f %.0f %.0f %.1f %.0f", T, c, dt, p, h, g, w, q, f / dt, k / dt, (v2 - v) / (dt * 1e7)
      for (r = 0; r < 5; r++) { b = ""; for (n in sum) if (b == "" || sum[n] > sum[b]) b = n; if (b == "" || sum[b] < 1) break; printf " %s:%.0f%%", b, sum[b]; delete sum[b] } print "" }' "$T/p" >>"$T/lines"
done
