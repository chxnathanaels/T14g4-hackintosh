#!/bin/bash
# cek-menubar.sh: apa yang terjadi antara boot dan menu bar kanan muncul. Hanya membaca.
#   sudo bash cek-menubar.sh
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo."; exit 1; }
U=${SUDO_USER:-$(stat -f %Su /dev/console)}; H=$(dscl . -read "/Users/$U" NFSHomeDirectory | awk '{print $2}'); O="$H/Downloads/menubar.txt"
B=$(sysctl -n kern.boottime | sed 's/.*{ sec = \([0-9]*\),.*/\1/'); T() { date -r "$1" '+%Y-%m-%d %H:%M:%S'; }
echo "Mengumpulkan, sekitar 1 menit..."
{
echo "boot: $(T $B), sekarang: $(date '+%H:%M:%S'), macOS $(sw_vers -productVersion)"
echo; echo "== kapan proses-proses ini mulai (detik sesudah boot)"
for p in WindowServer loginwindow Dock Finder ControlCenter SystemUIServer Spotlight WallpaperAgent NotificationCenter TextInputMenuAgent; do
  for i in $(pgrep -x $p); do s=$(LC_ALL=C ps -o lstart= -p $i | xargs -I{} date -j -f "%a %b %d %T %Y" "{}" +%s 2>/dev/null); [ -n "$s" ] && echo "$((s-B)) $p pid $i cpu $(ps -o time= -p $i | tr -d ' ')"; done
done | sort -n
echo; echo "== shader yang DITULIS ULANG sesudah boot ini (kosong = semua diambil dari simpanan)"
echo "menit-ke  jumlah  KB  folder"
touch -t "$(date -r $B +%Y%m%d%H%M.%S)" /tmp/.cek-boot
find /Library/GPUBundles/nvmtl-xe "$H/Library/Caches" /private/var/folders /Library/Caches -type f -newer /tmp/.cek-boot \( -path "*nvmtl*" -o -path "*mesa_shader_cache*" \) 2>/dev/null |
  tr '\n' '\0' | xargs -0 stat -f '%m %z %N' 2>/dev/null | awk -v b=$B '{m=int(($1-b)/60); s=$2; $1="";$2=""; n=$0; sub(/^ +/,"",n); sub(/\/[^\/]*$/,"",n); if (n ~ /mesa_shader_cache/) sub(/\/[0-9a-f][0-9a-f]$/,"",n); k=m" "n; c[k]++; z[k]+=s} END{for(k in c){split(k,a," "); f=k; sub(/^[0-9-]+ /,"",f); printf "%8d %7d %6d  %s\n",a[1],c[k],z[k]/1024,f}}' | sort -n | head -60
rm -f /tmp/.cek-boot
echo; echo "== isi simpanan sekarang"
for d in /Library/GPUBundles/nvmtl-xe/aircache /Library/GPUBundles/nvmtl-xe/spvcache $(find /private/var/folders -maxdepth 4 \( -name "nvmtl*" -o -name "mesa_shader_cache*" \) -type d 2>/dev/null); do [ -d "$d" ] && echo "$(find "$d" -type f | wc -l | tr -d ' ') file, $(du -sk "$d" | cut -f1) KB, $(stat -f '%Su %Sp' "$d") $d"; done
F=$(mktemp /tmp/cek-menubar.XXXXXX)
/usr/bin/log show --start "$(T $B)" --end "$(T $((B+180)))" --style compact --predicate 'process == "ControlCenter" OR process == "SystemUIServer" OR process == "WindowServer" OR (eventMessage CONTAINS "NullMoth")' 2>/dev/null > "$F"
echo; echo "== kesibukan per detik sesudah boot (baris log): CC=ControlCenter SU=SystemUIServer WS=WindowServer"
awk -v b="$(date -r $B +%H:%M:%S)" 'BEGIN{split(b,t,":"); b0=t[1]*3600+t[2]*60+t[3]} /^20[0-9][0-9]-/{split($2,t,":"); s=int(t[1]*3600+t[2]*60+t[3]-b0); if(s<0)s+=86400; split($4,p,"["); n[s" "p[1]]++; if(s>m)m=s} END{for(i=0;i<=m&&i<=180;i++){a=n[i" ControlCenter"]+0;c=n[i" SystemUIServer"]+0;w=n[i" WindowServer"]+0; if(a+c+w)printf "%3d CC %4d SU %4d WS %5d\n",i,a,c,w}}' "$F"
echo; echo "== kesalahan dan waktu habis (maks 2 kali per jenis)"
grep -E '^20[0-9]{2}-' "$F" | grep -E "NullMoth|timed out|[Tt]imeout|status item|NSStatusItem| F  | E  ControlCenter| E  SystemUIServer" | cut -c1-230 | awk '{k=$0; sub(/^[^ ]+ [^ ]+ /,"",k); sub(/\[[0-9a-f:]+\]/,"",k); gsub(/0x[0-9a-f]+|[0-9]+/,"#",k); if(n[k]++<2) print}' | head -90
rm -f "$F"
} > "$O" 2>&1
chown "$U" "$O"; echo "Selesai. Kirim file ini: $O"
