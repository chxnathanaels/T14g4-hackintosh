#!/bin/bash
# Which code is Safari's graphics process stuck in?   sudo bash cek-macet.sh   about 20 seconds
# Only reads. Writes cek-macet.txt to the Desktop.
set -u; export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo: sudo bash \"$0\""; exit 1; }
A=$(cd "$(dirname "$0")" && pwd); u=${SUDO_USER:-root}; D=$(eval echo "~$u")/Desktop; [ -d "$D" ] || D=/tmp; F=$D/cek-macet.txt
xattr -c "$A/macet" 2>/dev/null; chmod +x "$A/macet"
N=${1:-com.apple.WebKit.GPU}
{ date; sysctl -n kern.boottime; cat /Library/XeGfx-G15/VERSAO 2>/dev/null; ls -l /Library/GPUBundles/nvmtl-xe 2>/dev/null
  echo "== processes"; ps -Ao pid,ppid,etime,time,%cpu,comm | sort -k5 -rn | head -12
  for p in $(pgrep -x "$N" || ps -Ao pid,comm | awk -v n="/$N\$" '$2 ~ n { print $1 }'); do echo; echo "######## $p"; "$A/macet" "$p" 60
    echo; echo "== its log"; log show --style compact --start "$(date -v-60M '+%Y-%m-%d %H:%M:%S')" --predicate "processID == $p AND eventMessage CONTAINS 'NVMTL'" 2>/dev/null | cut -c1-400 | awk 'NR <= 40 { print; next } { b[NR % 40] = $0 } END { for (i = NR + 1; i <= NR + 40; i++) if (b[i % 40] != "") print b[i % 40] }'; done
  echo; echo "== reports macOS made by itself"; ls -lt /Library/Logs/DiagnosticReports ~"$u"/Library/Logs/DiagnosticReports 2>/dev/null | grep -i -E "webkit|gpu|cpu_resource" | head
  for f in $(ls -t /Library/Logs/DiagnosticReports/*WebKit.GPU*cpu_resource* 2>/dev/null | head -2); do echo "-- $f"; head -c 60000 "$f"; done
} >"$F" 2>&1
chown "$u" "$F" 2>/dev/null; echo "SELESAI. Kirim cek-macet.txt dari Desktop. Setelah itu Safari boleh ditutup."
