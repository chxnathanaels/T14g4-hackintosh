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
echo; echo "== pesan ControlCenter, SystemUIServer, dan XeGfx pada 3 menit pertama"
/usr/bin/log show --start "$(T $B)" --end "$(T $((B+180)))" --style compact --predicate '(process == "ControlCenter" OR process == "SystemUIServer" OR process == "WindowServer") AND (eventMessage CONTAINS "NullMoth" OR eventMessage CONTAINS[c] "status item" OR eventMessage CONTAINS[c] "timed out" OR eventMessage CONTAINS[c] "timeout" OR eventMessage CONTAINS[c] "hang" OR eventMessage CONTAINS[c] "launch")' 2>/dev/null | cut -c1-230 | awk '{k=$0; sub(/^[^ ]+ [^ ]+ /,"",k); if(n[k]++<2) print}' | head -120
} > "$O" 2>&1
chown "$U" "$O"; echo "Selesai. Kirim file ini: $O"
