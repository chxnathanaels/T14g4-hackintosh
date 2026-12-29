#!/bin/bash
# XeGfx on the T14: take picture memory page by page, not in blocks that macOS must clear other programs' pages for.
#   sudo bash blok.sh          off now, and at every start
#   sudo bash blok.sh balik    as XeGfx has it
#   sudo bash blok.sh cek      what is set, and what is stuck
B=${T_BIN:-}; R=${T_ROOT:-}; D=$R/Library/XeGfx-G15/t14; J=$D/blok-start.sh; L=$R/Library/LaunchDaemons/local.t14.blok.plist; O=$D/blok.lama
PATH=${B:+$B:}/usr/bin:/bin:/usr/sbin:/sbin; K="chunk stretch kpages"
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo."; exit 1; }
get() { sysctl -n debug.xegfx_vm_$1 2>/dev/null; }
now() { echo "$(get chunk) $(get stretch) $(get kpages)"; }
put() { local k; for k in $K; do sysctl debug.xegfx_vm_$k=$1 >/dev/null 2>&1; shift; done; }
hot() { ps -axo pid=,%cpu=,time=,comm= | awk -v H=${T_HOT:-80} '{ n = split($3, t, ":"); m = t[n-1] + (n > 2 ? t[n-2] * 60 : 0) } $2 > H && m >= 1 && $4 ~ /(Spotlight|com\.apple\.WebKit\.GPU)$/ { print $1, $4 }'; }
show() { [ "$(now)" = "0 0 0" ] && echo "Blok memori XeGfx: MATI" || echo "Blok memori XeGfx: NYALA ($(now))"; [ -f "$L" ] && { grep -q WindowServer "$J" 2>/dev/null && echo "Setiap start: dimatikan sekitar semenit setelah desktop muncul" || echo "Setiap start: dimatikan (cara lama, jalankan blok.sh yang baru)"; } || echo "Setiap start: bawaan XeGfx"; }
[ -n "$(get chunk)" ] && [ -n "$(get stretch)" ] && [ -n "$(get kpages)" ] || { echo "XeGfx 0.3.1 tidak jalan. Tidak ada yang diubah."; exit 1; }
case ${1:-} in
cek) show; h=$(hot); [ -n "$h" ] && echo "Macet: $h" || echo "Tidak ada yang macet."; exit 0;;
balik)
  launchctl bootout system/local.t14.blok >/dev/null 2>&1; rm -f "$L" "$J" "$D/blok.log"
  v="16 1 256"; [ ! -s "$O" ] || v=$(cat "$O"); put $v; rm -f "$O"
  [ "$(now)" = "$v" ] || { echo "Belum kembali: $(now). Restart, nanti kembali sendiri."; exit 1; }
  show; exit 0;;
"") ;;
*) echo "Pilihannya: balik, cek, atau kosong."; exit 1;;
esac
[ -d "$D" ] || { echo "XeGfx T14 tidak terpasang. Tidak ada yang diubah."; exit 1; }
w=$(now); [ "$w" = "0 0 0" ] || [ -s "$O" ] || echo "$w" >"$O"
put 0 0 0
[ "$(now)" = "0 0 0" ] || { put $w; rm -f "$O"; echo "XeGfx menolak ($(now)). Tidak ada yang diubah."; exit 1; }
cat >"$J" <<X
#!/bin/bash
# Not during the start: only once the same WindowServer has been drawing for 40 seconds, as when blok.sh is run by hand
PATH=${B:+$B:}/usr/bin:/bin:/usr/sbin:/sbin; LOG=$D/blok.log
val() { sysctl -n debug.\$1 2>/dev/null; }
now() { echo "\$(val xegfx_vm_chunk) \$(val xegfx_vm_stretch) \$(val xegfx_vm_kpages)"; }
good=0; last=
for ((i = 0; i < 450; i++)); do
  sleep ${T_STEP:-2}
  w=\$(pgrep -x WindowServer | head -1); q=\$(val xeaccel_iop_ok)
  if [ -n "\$w" ] && [ "\$w" = "\$last" ] && [ "\$(val xeaccelfb)" = 1 ] && [ "\${q:-0}" -ge 30 ]; then good=\$((good + 1)); else good=0; fi
  last=\$w; [ \$good -ge 20 ] || continue
  was=\$(now); for k in $K; do sysctl debug.xegfx_vm_\$k=0 >/dev/null 2>&1; done
  echo "\$(date '+%F %T') \$was -> \$(now)" >>"\$LOG"; exit 0
done
echo "\$(date '+%F %T') no desktop: left alone" >>"\$LOG"; exit 0
X
cat >"$L.baru" <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.t14.blok</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$J</string></array>
  <key>RunAtLoad</key><true/>
</dict></plist>
X
chmod 755 "$J"; chmod 644 "$L.baru"; [ "$(uname)" != Darwin ] || { chown root:wheel "$J" "$L.baru"; plutil -lint -s "$L.baru" || { rm -f "$L.baru" "$J"; echo "Mati sekarang, tapi belum untuk start berikutnya."; exit 1; }; }
mv -f "$L.baru" "$L"; sync
h=$(hot); [ -z "$h" ] || { echo "$h" | awk '{ print $1 }' | xargs kill; echo "Ditutup karena macet: $h"; }
show
