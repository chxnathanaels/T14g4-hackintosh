#!/bin/bash
# cek-canva.sh: mencatat apa yang gagal di driver waktu foto di Canva jadi putih. Hanya membaca, tidak mengubah apa pun.
#   bash cek-canva.sh
O="$HOME/Downloads/canva.txt"; Z="$HOME/Downloads/canva-shader.zip"; [ "$(id -u)" != 0 ] || { echo "Jalankan tanpa sudo."; exit 1; }
T0=$(date +%s); S=$(date '+%Y-%m-%d %H:%M:%S'); C=$(getconf DARWIN_USER_CACHE_DIR); W=$(mktemp -d /tmp/canva.XXXXXX); touch "$W/mulai"
gp() { ps -axo pid=,lstart=,command= | grep -E "WebKit.GPU|type=gpu-process" | grep -v grep | cut -c1-150; }
gp > "$W/a"
echo "1. Di SAFARI: buka Canva, edit foto sampai jadi putih."; read -r -p "   Kalau sudah, tekan Enter di sini. " _; gp > "$W/b"; S2=$(date '+%Y-%m-%d %H:%M:%S')
echo "2. Di CHROME: lakukan yang sama, sampai halamannya refresh sendiri."; read -r -p "   Kalau sudah, tekan Enter di sini. " _; gp > "$W/c"; sleep 8
echo "Mengumpulkan, sekitar 1 menit..."
{
echo "mulai $S, Chrome mulai $S2, selesai $(date '+%H:%M:%S'), macOS $(sw_vers -productVersion)"; cat /Library/GPUBundles/nvmtl-xe/xe-live 2>/dev/null
for x in a b c; do echo "== proses GPU ($x: awal, sesudah Safari, sesudah Chrome)"; cat "$W/$x"; done
/usr/bin/log show --start "$S" --style compact --predicate 'eventMessage CONTAINS "NullMoth" OR ((process BEGINSWITH "com.apple.WebKit" OR process BEGINSWITH "Google Chrome") AND (messageType == error OR messageType == fault OR eventMessage CONTAINS[c] "webgl" OR eventMessage CONTAINS[c] "webgpu" OR eventMessage CONTAINS[c] "context lost"))' 2>/dev/null | grep -E '^20[0-9]{2}-' > "$W/log"
ring() { awk '{k=$0; sub(/^[^ ]+ [^ ]+ /,"",k); sub(/\[[0-9a-f:]+\]/,"",k); gsub(/0x[0-9a-f]+|[0-9]+/,"#",k); if(!(k in n)){o[++m]=k; f[k]=$0} n[k]++} END{for(i=1;i<=m;i++) printf "%5dx %s\n",n[o[i]],substr(f[o[i]],12,420)}'; }
echo; echo "== driver XeGfx"; grep NullMoth "$W/log" | ring | head -90
echo; echo "== browser"; grep -v NullMoth "$W/log" | ring | sort -rn | head -70
echo; echo "== crash sejak mulai"
find "$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports -name "*.ips" -newer "$W/mulai" 2>/dev/null | while read -r f; do echo "--- $(basename "$f")"
  osascript -l JavaScript - "$f" 2>&1 <<'J'
function run(a){const t=ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(a[0],4,null)),i=t.indexOf("\n");let r;try{r=JSON.parse(t.slice(i+1))}catch(e){return t.slice(0,1500)}
const im=r.usedImages||[],n=r.faultingThread||0,th=(r.threads||[])[n]||{};return [r.procName,JSON.stringify(r.exception||{}),JSON.stringify(r.termination||{}),JSON.stringify(r.asi||{}).slice(0,1200)].concat((th.frames||[]).slice(0,30).map(f=>"  "+((im[f.imageIndex]||{}).name||"?")+" "+(f.symbol||"+"+f.imageOffset)+(f.symbolLocation?" +"+f.symbolLocation:""))).join("\n")}
J
done
echo; echo "== crash browser dalam 2 hari terakhir"; find "$HOME/Library/Logs/DiagnosticReports" -name "*.ips" -mtime -2 2>/dev/null | grep -E "WebKit|Chrome" | sed 's/.*\///' | sort | tail -15
echo; echo "== shader yang ditolak driver (. = sejak mulai)"
find /Library/GPUBundles/nvmtl-xe/failed-air "$C" -path "*failed-air*" -type f 2>/dev/null | sort -u > "$W/air"; while read -r f; do [ "$f" -nt "$W/mulai" ] && m=. || m=" "; echo "$m $(stat -f '%Sm %z' -t '%d/%m %H:%M' "$f") $f"; done < "$W/air" | tail -60
echo; sysctl -a 2>/dev/null | grep -iE "^debug\.x.*(hang|reset|lost|wedge|err)" | head -20
} > "$O" 2>&1
rm -f "$Z"; [ ! -s "$W/air" ] || { mkdir "$W/shader"; n=0; while read -r f; do n=$((n+1)); cp "$f" "$W/shader/$n-$(basename "$f")"; done < "$W/air"; ditto -c -k "$W/shader" "$Z"; }
echo "Selesai. Kirim file ini: $O"; [ ! -f "$Z" ] || echo "dan ini: $Z"
