#!/bin/bash
# pasang-xegfx.sh: coba XeGfx T14 yang baru di satu program dulu. Kalau semua benar, baru dipasang.
#   bash pasang-xegfx.sh         tes, lalu pasang (minta password)
#   bash pasang-xegfx.sh tes     tes saja, tidak memasang apa pun
O="$HOME/Downloads/xegfx-baca.txt"; [ "$(id -u)" != 0 ] || { echo "Jalankan tanpa sudo."; exit 1; }
Z=$(ls -t "$HOME"/Downloads/XeGfx-T14*.zip 2>/dev/null | head -1); [ -n "$Z" ] || { echo "BERHENTI: XeGfx-T14.zip tidak ada di Downloads."; exit 1; }
W=$(mktemp -d /tmp/xegfx-baru.XXXXXX); ditto -x -k "$Z" "$W" || { echo "BERHENTI: zip-nya rusak, unduh ulang."; exit 1; }; xattr -cr "$W"
A="$W/XeGfx T14.app/Contents/Resources/xe"
[ -x "$A/check" ] || { echo "BERHENTI: ini XeGfx-T14.zip yang lama. Unduh yang baru dulu."; exit 1; }
(cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || { echo "BERHENTI: isi zip tidak utuh, unduh ulang."; exit 1; }
{ date; sw_vers -productVersion; pmset -g batt | head -1; } > "$O"
echo "== driver sekarang" | tee -a "$O"; "$A/rows" - "$O"; R1=$?
echo | tee -a "$O"; echo "== driver baru" | tee -a "$O"; "$A/rows" "$A/pkg/NVMTLDriverXe.bundle/Contents/MacOS/NVMTLDriverXe" "$O"; R2=$?
echo "keluar: $R1 $R2" >> "$O"; echo
if [ $R2 = 0 ]; then echo "== shader seperti punya Canva" | tee -a "$O"; for f in "$A"/webgl_*.ll; do n=$(basename "$f" .ll); if "$A/check" "$A/pkg/nvmtl-xe/libnvmtl_translate.dylib" "$f" >> "$O" 2>&1; then echo "$n: driver baru bisa" | tee -a "$O"; else echo "$n: driver baru GAGAL" | tee -a "$O"; R2=3; fi; done; echo; fi
if [ $R2 != 0 ]; then echo "BERHENTI: driver baru tidak lolos tes, jadi tidak ada yang dipasang."; echo "Kirim file ini: $O"; exit 1; fi
echo "Driver baru lolos tes."; [ "$1" != tes ] || { echo "Kirim file ini: $O"; exit 0; }
G=/Library/GPUBundles/nvmtl-xe; [ ! -f $G/xe-live.sebelum ] || cp $G/xe-live.sebelum "$W/xe-live.sebelum"
echo "Memasang, bisa sampai 6 menit. Ketik password Mac-mu kalau diminta."; X=$(sudo /bin/bash "$A/x.sh" update 2>&1); echo "$X" | tee -a "$O"
case "$X" in *"Installed."*) [ ! -f "$W/xe-live.sebelum" ] || sudo cp "$W/xe-live.sebelum" $G/xe-live.sebelum; echo "Terpasang. Restart sekarang."; mkdir -p "$HOME/Applications"; ditto "$W/XeGfx T14.app" "$HOME/Applications/XeGfx T14.app"; echo "Aplikasi untuk mengembalikan ada di ~/Applications/XeGfx T14.app";; *) echo "Tidak terpasang. Kirim file ini: $O";; esac
