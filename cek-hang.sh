#!/bin/bash
# cek-hang.sh: mengumpulkan jejak hang yang baru terjadi. Hanya membaca.
#   sudo bash cek-hang.sh          60 menit terakhir
#   sudo bash cek-hang.sh 17:04    15 menit sebelum sampai 10 menit sesudah jam itu
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo: sudo bash \"$0\""; exit 1; }
U=${SUDO_USER:-root}; H=$(eval echo "~$U"); O="$H/Downloads/hang.txt"; D=$(date +%Y-%m-%d); E=$(date '+%Y-%m-%d %H:%M:%S')
if [ -n "$1" ]; then T=$(date -j -f '%Y-%m-%d %H:%M' "$D $1" +%s) || exit 1; S=$(date -r $((T-900)) '+%Y-%m-%d %H:%M:%S'); [ $((T+600)) -gt "$(date +%s)" ] || E=$(date -r $((T+600)) '+%Y-%m-%d %H:%M:%S'); else S=$(date -v-60M '+%Y-%m-%d %H:%M:%S'); fi
echo "Mengumpulkan, sekitar 1 sampai 2 menit..."
q() { /usr/bin/log show --start "$S" --end "$E" --style compact "$@" 2>/dev/null | grep -E '^20[0-9]{2}-'; }
ring() { awk '{k=$0; sub(/^[^ ]+ [^ ]+ /,"",k); sub(/\[[0-9a-f:]+\]/,"",k); gsub(/0x[0-9a-f]+|[0-9]+/,"#",k); if(!(k in n)){o[++m]=k; f[k]=$0} n[k]++; l[k]=substr($2,1,8)} END{for(i=1;i<=m;i++) printf "%5dx s/d %s | %s\n",n[o[i]],l[o[i]],substr(f[o[i]],12,380)}'; }
{
echo "log $S sampai $E, sekarang $(date '+%H:%M:%S')"; sysctl -n kern.boottime; last reboot shutdown | head -6; pmset -g batt | tail -1; sysctl vm.swapusage; memory_pressure -Q 2>/dev/null | tail -1
cat /Library/XeGfx-G15/VERSAO 2>/dev/null; ls -l /Library/GPUBundles/nvmtl-xe 2>/dev/null; cat /Library/GPUBundles/nvmtl-xe/xe-live 2>/dev/null
echo; echo "== umur proses"; ps -axo pid,lstart,stat,%cpu,command | grep -E "WindowServer|WebKit.GPU|Safari.app/Contents/MacOS|loginwindow.app|/Dock$" | grep -v grep | cut -c1-170
echo; echo "== laporan macOS sejak kemarin"; find "$H/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports -type f -mtime -1 2>/dev/null | while read -r f; do echo "$(stat -f '%Sm %z' -t '%d/%m %H:%M' "$f") $(basename "$f")"; done | sort | tail -40
for f in $(find /Library/Logs/DiagnosticReports "$H/Library/Logs/DiagnosticReports" -type f -mmin -240 \( -name "*.panic" -o -iname "*WindowServer*" -o -iname "*Safari*" -o -iname "*WebKit*" -o -name "*.hang" -o -name "*.spin" -o -name "*.shutdownStall" -o -name "*.gpuRestart" -o -name "*watchdog*" \) 2>/dev/null | grep -v " " | head -8); do echo; echo "---- $f"; head -c 14000 "$f"; echo; done
echo; echo "== driver XeGfx (program)"; q --predicate 'eventMessage CONTAINS "NullMoth"' | grep -v "log run noninteractively" | ring | head -80
echo; echo "== kernel"; q --predicate 'process == "kernel" AND (eventMessage CONTAINS[c] "xegfx" OR eventMessage CONTAINS[c] "xeaccel" OR eventMessage CONTAINS[c] "xefb" OR eventMessage CONTAINS[c] "gpu" OR eventMessage CONTAINS[c] "hang" OR eventMessage CONTAINS[c] "watchdog" OR eventMessage CONTAINS[c] "memorystatus")' | ring | tail -80
echo; echo "== WindowServer dan Safari"; q --predicate '(process == "WindowServer" OR process == "Safari" OR process BEGINSWITH "com.apple.WebKit.GPU") AND (messageType == fault OR eventMessage CONTAINS[c] "hang" OR eventMessage CONTAINS[c] "timed out" OR eventMessage CONTAINS[c] "timeout" OR eventMessage CONTAINS[c] "unresponsive" OR eventMessage CONTAINS[c] "stall" OR eventMessage CONTAINS[c] "gpu error" OR eventMessage CONTAINS[c] "fullscreen")' | ring | tail -100
echo; echo "== jeda log terpanjang (macet total terlihat sebagai jeda)"; q --predicate 'process == "WindowServer" OR process == "kernel" OR process == "Safari"' | awk '{split($2,a,":"); t=a[1]*3600+a[2]*60+a[3]; if(p&&t-p>3) printf "%6.1f s sebelum %s\n",t-p,substr($2,1,12); p=t}' | sort -rn | head -12
echo; sysctl -a 2>/dev/null | grep -iE "^debug\.x.*(hang|reset|lost|wedge|err|guard|stall|late|threads|pm_info)" | cut -c1-500 | head -50
echo; tail -c 3000 /Library/XeGfx-G15/logs/*.log 2>/dev/null | cut -c1-300 | tail -60
} > "$O" 2>&1
chown "$U" "$O"; echo "Selesai. Kirim file ini: $O"
