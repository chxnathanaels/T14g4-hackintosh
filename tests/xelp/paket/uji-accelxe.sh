#!/bin/bash
# AccelXE, tes di laptop: memuat driver baru ke SATU program tes saja.
# Tidak memasang apa pun, tidak menyentuh startup, desktop tetap memakai XeGfx.
#   bash uji-accelxe.sh          tes cepat
#   bash uji-accelxe.sh full     ukuran besar, untuk membandingkan kecepatan
#   bash uji-accelxe.sh wake     tes cepat, tunggu sleep, lalu tes lagi sesudah bangun
D=$(cd "$(dirname "$0")" && pwd); M=${1:-quick}; L="$HOME/Downloads/accelxe-$M.txt"
case "$M" in quick|full|wake) ;; *) echo "pilihan: quick, full, atau wake"; exit 2;; esac
[ "$(id -u)" != 0 ] || { echo "BERHENTI: jalankan tanpa sudo."; exit 1; }
for f in NXMTLDriver uji suite.metallib SHA256SUMS; do [ -f "$D/$f" ] || { echo "BERHENTI: $f tidak ada di sebelah skrip ini."; exit 1; }; done
(cd "$D" && shasum -a 256 -c SHA256SUMS >/dev/null 2>&1) || { echo "BERHENTI: isi paket tidak utuh, unduh ulang zip-nya."; exit 1; }
if [ -z "$NX_TEST_SERVICE" ]; then
  ioreg -rc NMXAccel -d 1 2>/dev/null | grep -q NMXAccel || { echo "BERHENTI: XeGfx tidak sedang jalan."; exit 1; }
fi
xattr -cr "$D" 2>/dev/null; chmod +x "$D/uji"; mkdir -p "$HOME/Downloads"; : > "$L"
{ sw_vers -productVersion; sysctl -n machdep.cpu.brand_string; sysctl -n kern.boottime; pmset -g batt | head -1; } >> "$L" 2>&1
NX_TEST_PLUGIN="$D/NXMTLDriver" NX_NO_SHADER_CACHE=1 "$D/uji" "$D/suite.metallib" "$L" "$M"; R=$?
if [ $R -ge 128 ]; then echo "Program tes berhenti sendiri (sinyal $((R-128)))." | tee -a "$L"; fi
{ echo "--- log driver"; /usr/bin/log show --last 10m --style compact --predicate 'process == "uji" AND eventMessage CONTAINS "NativeXe"' 2>/dev/null | tail -60 | cut -c1-300; } >> "$L"
echo; echo "Selesai. Kirim file ini: $L"
exit 0
