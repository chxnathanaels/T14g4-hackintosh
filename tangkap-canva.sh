#!/bin/bash
# tangkap-canva.sh: membuka Chrome dengan pencatat shader menyala, lalu mengumpulkan shader yang dipakai Canva. Tidak mengubah setelan apa pun.
#   bash tangkap-canva.sh
[ "$(id -u)" != 0 ] || { echo "Jalankan tanpa sudo."; exit 1; }
A="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"; [ -x "$A" ] || { echo "Chrome tidak ditemukan di Applications."; exit 1; }
O="$HOME/Downloads/canva-chrome.zip"; W=$(mktemp -d /tmp/canva.XXXXXX); mkdir "$W/semua" "$W/gagal"
osascript -e 'quit app "Google Chrome"' >/dev/null 2>&1; n=0; while pgrep -qx "Google Chrome"; do n=$((n+1)); [ $n -lt 40 ] || { echo "Chrome belum tertutup. Tutup dengan Cmd+Q, lalu jalankan lagi."; exit 1; }; sleep 0.5; done
NVMTL_FC_DUMP_ALL="$W/semua" NVMTL_FC_FAIL_DUMP="$W/gagal" "$A" --disable-gpu-sandbox --enable-logging=stderr --restore-last-session > /dev/null 2> "$W/log" &
echo "Chrome dibuka. Buka Canva, masuk menu edit foto, geser brightness atau saturation, sampai putih atau halamannya refresh."
read -r -p "Kalau sudah, tekan Enter di sini. " _; sleep 3
g=$(pgrep -f "type=gpu-process.*[Cc]hrome|Chrome Helper.*type=gpu-process" | head -1)
{ echo "macOS $(sw_vers -productVersion), $("$A" --version 2>/dev/null)"; echo "proses GPU sekarang: $g, mulai $(ps -o lstart= -p "${g:-1}")"; echo "semua $(ls "$W/semua" | grep -c ll$), gagal $(ls "$W/gagal" | grep -c ll$)"
  grep -iE "gpu|webgl|angle|metal|gl_|context|exit|crash|vulkan|nvmtl|NullMoth" "$W/log" | sed -E 's#https?://[^ ")]*#(alamat)#g' | cut -c1-600 | tail -400; } > "$W/ringkasan.txt"
rm -f "$O" "$W/log"; ditto -c -k "$W" "$O"; head -3 "$W/ringkasan.txt"
osascript -e 'quit app "Google Chrome"' >/dev/null 2>&1
echo "Selesai, Chrome ditutup lagi dan bisa dibuka seperti biasa. Kirim file ini: $O"
