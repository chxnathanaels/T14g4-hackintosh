#!/bin/bash
# saklar-app.sh: dua saklar bawaan XeGfx 0.3.1 untuk APLIKASI (bukan desktop). Tidak memasang apa pun.
#   sudo bash saklar-app.sh on     nyalakan
#   sudo bash saklar-app.sh off    kembali seperti sebelumnya
#   sudo bash saklar-app.sh cek    lihat keadaannya
#  536870912  aplikasi tidak menunggu GPU untuk gambar yang belum masuk ke jendela
#       1024  clock GPU ikut naik untuk beban pendek
D=${XG_DIR:-/Library/GPUBundles/nvmtl-xe}; F=$D/xe-live; O=$D/xe-live.sebelum
A0=1981833728; B0=65306625; BIT=$((536870912|1024))          # A0 dan B0: isi bawaan 0.3.1 kalau file tidak ada
[ "$(id -u)" = 0 ] || { echo "Jalankan dengan sudo."; exit 1; }
[ -d "$D" ] || { echo "BERHENTI: XeGfx tidak terpasang."; exit 1; }
baca() { if [ -f "$1" ]; then read -r a b _ < "$1" || true; a=${a:-0}; b=${b:-0}; else a=$A0; b=$B0; fi; case "$a$b" in *[!0-9]*) echo "BERHENTI: isi $1 tidak dikenal: $(head -c 80 "$1")"; exit 1;; esac; }
lihat() { baca "$F"; [ -f "$F" ] && echo "isi sekarang: $a $b" || echo "isi sekarang: bawaan XeGfx"; [ $((b & BIT)) = $BIT ] && echo "saklar aplikasi: NYALA" || echo "saklar aplikasi: MATI"; }
case "$1" in
on)  baca "$F"; if [ $((b & BIT)) != $BIT ]; then
       [ -f "$O" ] || { if [ -f "$F" ]; then cp -p "$F" "$O"; else echo bawaan > "$O"; fi; }
       echo "$a $((b | BIT))" > "$F.baru" && chmod 644 "$F.baru" && mv -f "$F.baru" "$F" || { echo "GAGAL menulis."; exit 1; }
     fi; lihat; echo "Tutup browser atau aplikasinya sampai benar-benar keluar (Cmd+Q), lalu buka lagi.";;
off) if [ ! -f "$O" ]; then echo "Belum pernah dinyalakan lewat skrip ini."; elif [ "$(cat "$O")" = bawaan ]; then rm -f "$F" "$O"; else mv -f "$O" "$F"; fi; lihat; echo "Tutup aplikasinya dengan Cmd+Q, lalu buka lagi.";;
cek) lihat;;
*)   echo "pilihan: on, off, atau cek"; exit 2;;
esac
