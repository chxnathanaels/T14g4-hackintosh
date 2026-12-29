#!/bin/bash
# ThinkPad T14 Gen 4 on XeGfx 0.3.1: where does WindowServer's time go, and do the two saving switches that are off help?
#   sudo bash cek-xegfx.sh      about 5 minutes, on battery, no restart. Writes cek-xegfx.txt to the Desktop.
# It opens its own page in Safari, which scrolls by itself, so every round has the same work.
# The only thing it changes is XeGfx's live switch file (xe-live). It goes back at the end, on Ctrl+C, and when the Terminal is closed.
set -u
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
WIN=${T_WIN:-18} SET=${T_SET:-4} PWIN=${T_PWIN:-27} R0=${T_ROOT:-}
L=$R0/Library/GPUBundles/nvmtl-xe/xe-live
N1=1981833728 N2=65306625          # what 0.3.1 uses when there is no file (NVMTL_XE_LIVE_DEFAULT, NVMTL_XE_LIVE2_DEFAULT)
PROF=4194304                       # first number: the driver's own profiler
SAVE=$((268435456 | 536870912))    # second number: the two waits for the GPU that nobody needs
stop() { echo "BERHENTI: $*"; exit 1; }
get() { sysctl -n "$1" 2>/dev/null; }
num() { local v; v=$(get "$1"); case "$v" in ''|*[!0-9]*) echo 0;; *) echo "$v";; esac; }
onac() { pmset -g batt 2>/dev/null | head -1 | grep -q "AC Power"; }
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\""
u=${SUDO_USER:-}; [ -n "$u" ] && [ "$u" != root ] || stop "jalankan dari akunmu sendiri dengan sudo"
[ -n "$(get debug.xeaccel_iop_ok)" ] || stop "XeGfx tidak jalan"
V=$(cat "$R0/Library/XeGfx-G15/VERSAO" 2>/dev/null); case "$V" in v0.3.1|0.3.1) ;; *) stop "skrip ini hanya untuk XeGfx 0.3.1, yang terpasang: ${V:-tidak terbaca}";; esac
[ -d "$(dirname "$L")" ] || stop "folder XeGfx tidak ada"
! onac || stop "cabut chargernya dulu, lalu jalankan lagi"
WS=$(pgrep -x WindowServer | head -1); [ -n "$WS" ] || stop "WindowServer tidak ditemukan"
home=${T_HOME:-$(eval echo "~$u")}; D=$home/Desktop; [ -d "$D" ] || D=/tmp
F=$D/cek-xegfx.txt; T=$(mktemp -d /tmp/xegfx.XXXXXX) || stop "tidak bisa membuat folder sementara"; chmod 755 "$T"

LIVE=none; [ ! -f "$L" ] || LIVE=$(cat "$L")
case "$LIVE" in                    # left by this script when the Mac went off in the middle: that is not a setting of his
  "$N1 $N2"|"$N1 $((N2 | SAVE))"|"$((N1 | PROF)) $N2") rm -f "$L"; LIVE=none;;
  none) ;;
  *) N1=${LIVE%% *}; case "$LIVE" in *" "*) N2=${LIVE#* };; *) N2=0;; esac
     case "$N1$N2" in *[!0-9]*) stop "isi xe-live tidak kukenal: $LIVE";; esac;;
esac
setlive() { echo "$1" >"$L.new" && chmod 644 "$L.new" && mv -f "$L.new" "$L"; }
normal() {
  [ -f "$T/on" ] || return 0
  if [ "$LIVE" = none ]; then rm -f "$L" "$L.new"; else setlive "$LIVE"; fi
  rm -f "$T/on"
}
use() { : >"$T/on"; setlive "$1" || stop "tidak bisa menulis saklar XeGfx"; }
P= CAF=
finish() { normal; [ -z "$P" ] || kill "$P" 2>/dev/null; [ -z "$CAF" ] || kill "$CAF" 2>/dev/null; }
trap finish EXIT
trap 'echo; echo "Dihentikan. Semua setelan sudah kembali."; exit 1' INT TERM HUP
# a second way back, should this script be killed without a chance to tidy up
( trap '' INT TERM HUP; while kill -0 $$ 2>/dev/null; do sleep 1; done; normal ) </dev/null >/dev/null 2>&1 &
caffeinate -di -w $$ >/dev/null 2>&1 & CAF=$!

page() { # file, headline, line under it, scroll 0/1
  { cat <<H
<!doctype html><meta charset="utf-8"><title>$2</title>
<style>body{margin:0;font:17px/1.55 -apple-system,sans-serif;background:#fff;color:#222}
#n{position:fixed;left:50%;top:38%;transform:translate(-50%,-50%);background:#111;color:#fff;padding:26px 38px;border-radius:14px;text-align:center;z-index:2}
#n b{font-size:34px;display:block}main{max-width:860px;margin:auto;padding:30px}
article{border:1px solid #ddd;border-radius:12px;padding:18px 22px;margin:18px 0}h2{margin:.2em 0;color:#1a4fb4}i{display:block;height:120px;border-radius:8px;margin:10px 0}</style>
<div id="n"><b>$2</b>$3</div><main id="m"></main>
<script>
var s='';for(var k=1;k<=150;k++)s+='<article><h2>Bagian '+k+'</h2><p>'+'Teks contoh supaya halamannya mirip halaman biasa, dengan beberapa baris dan sebuah kotak warna. '.repeat(3)+'</p><i style="background:linear-gradient(90deg,hsl('+k*37%360+' 70% 60%),hsl('+(k*37+80)%360+' 70% 45%))"></i></article>';
document.getElementById('m').innerHTML=s;
if($4){var t0=0;requestAnimationFrame(function f(t){if(!t0)t0=t;var h=document.documentElement.scrollHeight-innerHeight,d=((t-t0)*0.9)%(2*h);scrollTo(0,d<h?d:2*h-d);requestAnimationFrame(f)})}
</script>
H
  } >"$T/$1"; chmod 644 "$T/$1"
}
page gerak.html "Jangan sentuh laptopnya" "Bagian 1 dari 2: halaman bergerak sendiri, sekitar 4 menit" 1
page usap.html "Sekarang usap touchpad terus" "Bagian 2 dari 2: gerakkan kursor pelan-pelan, sekitar 30 detik" 0
page selesai.html "Selesai" "Kirim file cek-xegfx.txt dari Desktop" 0
show() { sudo -u "$u" open -a Safari "$T/$1" || stop "Safari tidak bisa dibuka"; }

cpums() { ps -o time= -p "$WS" 2>/dev/null | awk '{ n = split($1, a, ":"); s = 0; for (i = 1; i <= n; i++) s = s * 60 + a[i]; printf "%.0f\n", s * 1000 }'; }
work() { top -l 1 -pid "$WS" -stats pid,cycles,instrs 2>/dev/null | awk -v p="$WS" '
  function v(x,  m) { m = x ~ /K/ ? 1e3 : x ~ /M/ ? 1e6 : x ~ /G|B/ ? 1e9 : x ~ /T/ ? 1e12 : 1; gsub(/[^0-9.]/, "", x); return x * m }
  $1 == p { c = v($2); i = v($3) } END { printf "%.0f %.0f\n", c, i }'; }
: >"$T/sum"; : >"$T/all"
round() { # name, seconds
  local n=$1 s=$2 f0 f1 c0 c1 t0 dt y0 i0 y1 i1 k0 k1
  sleep "$SET"
  read -r y0 i0 <<<"$(work)"; f0=$(num debug.xeaccel_iop_ok) k0=$(num debug.xeaccel_iop_fail) c0=$(cpums) t0=$(date +%s)
  powermetrics -n 1 -i $((s * 1000)) --samplers cpu_power,tasks >"$T/p" 2>/dev/null & P=$!
  wait "$P" 2>/dev/null; P=
  f1=$(num debug.xeaccel_iop_ok) k1=$(num debug.xeaccel_iop_fail) c1=$(cpums) dt=$(($(date +%s) - t0)); [ "$dt" -gt 0 ] || dt=1
  read -r y1 i1 <<<"$(work)"
  ! onac || stop "chargernya tercolok, angkanya jadi tidak berlaku"
  kill -0 "$WS" 2>/dev/null || stop "WindowServer mulai ulang"
  awk -v n="$n" -v f=$((f1 - f0)) -v dt="$dt" -v c=$((c1 - c0)) -v y=$((y1 - y0)) -v ins=$((i1 - i0)) -v bad=$((k1 - k0)) '
    function ms(l,  a, k, m, i) { m = split(l, a, " "); for (i = m; i > 0; i--) if (a[i] ~ /^[0-9]+$/ && a[i + 1] ~ /^[0-9]+\.[0-9]+$/ && a[i + 2] ~ /^[0-9]+\.[0-9]+$/) k = i; return k ? a[k + 1] + 0 : 0 }
    /^WindowServer / { ws += ms($0) } /^kernel_task / { kt += ms($0) } /^com.apple.WebKit/ { web += ms($0) } /^Safari / { web += ms($0) }
    /package power/ { p = $0; sub(/.*: */, "", p); sub(/W.*/, "", p) } /^GPU Active/ { g = $3 }
    /^System Average frequency/ { q = $0; sub(/.*\(/, "", q); sub(/ .*/, "", q) }
    END { d = f > 0 ? f : 1
      printf "%-14s paket %5.2f W | WindowServer %3.0f%% | per gambar %5.2f ms %6.2f Mcycles %6.2f Minstr | Safari %3.0f%% | kernel %3.0f%% | layar %4.1f/dtk gagal %d | GPU %s | CPU %4.0f MHz\n",
        n, p, ws / 10, c / d, y / d / 1e6, ins / d / 1e6, web / 10, kt / 10, f / dt, bad, g, q }' "$T/p" >>"$T/sum"
  { echo; echo "== $n"; echo "top: $y0 $i0 -> $y1 $i1"; awk '/^\*\*\* Running tasks/ { t = 1; next } t && NF && ++k <= 9' "$T/p" | cut -c1-110
    grep -E "^Package 0 C-state|package power|^GPU Active|^System Average" "$T/p"; } >>"$T/all"
}
prof() { log show --last "$1"s --style compact --predicate "processID == $WS AND eventMessage CONTAINS \"NVMTL: prof\"" 2>/dev/null | sed -n 's/^.*NVMTL: prof/prof/p'; }

echo "Sekitar 5 menit. Safari akan terbuka sendiri; ikuti tulisan di halamannya."
T0=$(date +%s)
show gerak.html
OFF="$N1 $((N2 & ~SAVE))" ON="$N1 $((N2 | SAVE))"
use "$OFF"; round "0 pemanasan" "$WIN"
k=0; for m in ${T_ORDER:-mati hemat hemat mati mati hemat hemat mati}; do
  k=$((k + 1)); if [ $m = hemat ]; then use "$ON"; else use "$OFF"; fi
  round "$k $m" "$WIN"
done
use "$((N1 | PROF)) $((N2 & ~SAVE))"; round "9 profil gerak" "$PWIN"; prof "$PWIN" >"$T/prof1"
show usap.html; round "10 profil usap" "$PWIN"; prof "$PWIN" >"$T/prof2"
normal
log show --last $(($(date +%s) - T0 + 5))s --style compact --predicate 'eventMessage CONTAINS "NVMTL: " AND NOT eventMessage CONTAINS "NVMTL: prof"' 2>/dev/null | grep "NVMTL: " | cut -c1-260 | tail -40 >"$T/say"
finish; CAF=
{ echo "== $(date) | $(sw_vers -productVersion 2>/dev/null) | XeGfx $V $(cat "$R0/Library/XeGfx-G15/t14/build" 2>/dev/null) | xe-live: $LIVE | mode $(get debug.hc_mode)"
  echo "started: $(get kern.boottime) | $(pmset -g batt 2>/dev/null | tail -1)"
  echo "CASyncFix: $(kmutil showloaded 2>/dev/null | grep -ic casyncfix)"
  echo; cat "$T/sum"
  awk '$2 == "mati" || $2 == "hemat" { for (i = 1; i <= NF; i++) { if ($i == "paket") w[$2] += $(i + 1); if ($i == "gambar") { t[$2] += $(i + 1); y[$2] += $(i + 3); s[$2] += $(i + 5) } if ($i == "Safari") a[$2] += $(i + 1); if ($i == "layar") f[$2] += $(i + 1) } n[$2]++ }
    END { print ""; split("mati hemat", o, " "); for (j = 1; j <= 2; j++) { k = o[j]; if (n[k]) printf "RATA-RATA %-5s (%d): paket %.2f W | per gambar %.2f ms %.2f Mcycles %.2f Minstr | Safari %.0f%% | layar %.1f/dtk\n", k, n[k], w[k] / n[k], t[k] / n[k], y[k] / n[k], s[k] / n[k], a[k] / n[k], f[k] / n[k] } }' "$T/sum"
  echo; echo "== inside the driver, page scrolling"; cat "$T/prof1"; echo; echo "== inside the driver, touchpad"; cat "$T/prof2"
  echo; echo "== what the driver said"; cat "$T/say"; cat "$T/all"; } >"$F"
chown "$u" "$F" 2>/dev/null
now=none; [ ! -f "$L" ] || now=$(cat "$L"); [ "$now" = "$LIVE" ] || echo "PERHATIAN: xe-live sekarang '$now', sebelumnya '$LIVE'"
show selesai.html; sleep 2
echo; grep RATA "$F"; echo "SELESAI. Kirim file ini: $F"
