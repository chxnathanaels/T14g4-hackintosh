#!/bin/bash
# cek-menubar.sh: apa yang ditunggu Control Center (menu bar kanan) sesudah boot. Hanya membaca log, tanpa restart.
#   sudo bash cek-menubar.sh
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo."; exit 1; }
U=${SUDO_USER:-$(stat -f %Su /dev/console)}; H=$(dscl . -read "/Users/$U" NFSHomeDirectory | awk '{print $2}'); O="$H/Downloads/menubar.txt"
B=$(sysctl -n kern.boottime | sed 's/.*{ sec = \([0-9]*\),.*/\1/'); T() { date -r "$1" '+%Y-%m-%d %H:%M:%S'; }
S() { LC_ALL=C ps -o lstart= -p "$1" | xargs -I{} date -j -f "%a %b %d %T %Y" "{}" +%s 2>/dev/null; }
echo "Mengumpulkan, sekitar 1 menit..."
F=$(mktemp /tmp/cek-menubar.XXXXXX); P=$(pgrep -x ControlCenter | head -1); A=$(S "$P"); A=${A:-$B}
{
echo "boot $(T "$B"), Control Center pid $P mulai detik $((A-B)), sekarang $(date '+%H:%M:%S'), macOS $(sw_vers -productVersion)"
/usr/bin/log show --info --start "$(T $((A-3)))" --end "$(T $((A+75)))" --style compact --predicate "processID == $P" 2>/dev/null | grep -E '^20[0-9]{2}-' > "$F"
echo "baris log Control Center: $(wc -l < "$F" | tr -d ' ')"
M=$(sed -n 's/^[^ ]* [^ ]* *[A-Za-z]* *ControlCenter\[[0-9]*:\([0-9a-f]*\)\].*/\1/p' "$F" | head -1)
for t in "$M" semua; do
  echo; echo "== jeda 0,4 detik atau lebih, $( [ "$t" = semua ] && echo 'semua thread' || echo "thread utama ($t)")"
  awk -v t="$t" -v b="$(date -r "$B" +%H:%M:%S)" 'BEGIN{split(b,q,":"); b0=q[1]*3600+q[2]*60+q[3]} t=="semua" || index($0,":" t "]"){split($2,q,":"); s=q[1]*3600+q[2]*60+q[3]-b0; if(s<0)s+=86400; if(p!="" && s-ps>=0.4) printf "%6.1f sampai %6.1f (%.1f detik)\n   sebelum: %s\n   sesudah: %s\n",ps,s,s-ps,substr(p,25,230),substr($0,25,230); ps=s; p=$0}' "$F" | head -90
done
echo; echo "== proses lain yang ramai di jendela waktu yang sama (baris log per 5 detik)"
/usr/bin/log show --start "$(T "$A")" --end "$(T $((A+30)))" --style compact 2>/dev/null | awk -v b="$(date -r "$B" +%H:%M:%S)" 'BEGIN{split(b,q,":"); b0=q[1]*3600+q[2]*60+q[3]} /^20[0-9][0-9]-/{split($2,q,":"); s=int((q[1]*3600+q[2]*60+q[3]-b0)/5)*5; x=$0; sub(/^[^ ]+ [^ ]+ +[A-Za-z]+ +/,"",x); sub(/\[.*/,"",x); n[s"\t"x]++} END{for(k in n) if(n[k]>250){split(k,a,"\t"); printf "%4d %6d %s\n",a[1],n[k],a[2]}}' | sort -k1,1n -k2,2nr | awk '{if($1!=l){l=$1;c=0} if(c++<9)print}'
} > "$O" 2>&1
rm -f "$F"; chown "$U" "$O"; echo "Selesai. Kirim file ini: $O"
