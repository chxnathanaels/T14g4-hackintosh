#!/bin/bash
# ThinkPad T14 Gen 4: sleep yang lebih irit, start yang bersih, dan satu tes untuk semuanya.
#   sudo bash mulus.sh pasang   driver Wi-Fi yang baru dan boot-args yang dirapikan, di EFI. Restart sesudahnya
#   sudo bash mulus.sh tes      sesudah restart: animasi, sleep, layar diam. Sekitar 15 menit, tidak memasang apa pun
#   sudo bash mulus.sh balik    kembali seperti sebelum "pasang". Restart sesudahnya
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); HIS=ab8688febf2ccc78      # AirportItlwm-Tahoe 2.0.0, as released
W=EFI/OC/Kexts/AirportItlwm.kext/Contents/MacOS; C=EFI/OC/config.plist; B=EFI/OC/config-sebelum-mulus.plist; MINE= M=
NV=7C436110-AB2A-4BBB-A880-FE41995C9F82; PB=/usr/libexec/PlistBuddy
stop() { echo "BERHENTI: $*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-16; }
get() { sysctl -n "$1" 2>/dev/null; }
[ "$(id -u)" = 0 ] || stop "jalankan dengan sudo: sudo bash \"$0\" ${1:-pasang}"
(cd "$A" && shasum -a 256 -c SUMS --quiet >/dev/null 2>&1) || stop "ada file yang rusak. Unduh ulang T14-Mulus.zip."
xattr -cr "$A" 2>/dev/null; chmod 755 "$A"/gerak "$A"/ocvalidate 2>/dev/null
parts() { [ -z "${T_PARTS:-}" ] || { echo "$T_PARTS"; return; }; diskutil list | awk '$2 == "EFI" { print $NF }'; }
info() { diskutil info "$1" 2>/dev/null | sed -n "s|^ *$2: *||p" | head -1; }
T=$(mktemp -d /tmp/mulus.XXXXXX) || stop "tidak bisa membuat folder sementara"; chmod 755 "$T"
clean() { [ -z "$MINE" ] || diskutil unmount "$MINE" >/dev/null 2>&1; case "$T" in /tmp/mulus.??????) rm -rf "${T:?}";; esac; }
trap clean EXIT
efi() {        # M: where the EFI that started this Mac is mounted
  local p m boot uuid mine n=0 found= fmine=
  boot=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | tr 'a-f' 'A-F')
  for p in $(parts); do
    m=$(info "$p" "Mount Point"); mine=
    [ -n "$m" ] || { diskutil mount "$p" >/dev/null 2>&1 || continue; mine=$p; m=$(info "$p" "Mount Point"); }
    if [ -n "$m" ] && [ -f "$m/$W/AirportItlwm" ] && [ -f "$m/$C" ]; then
      uuid=$(info "$p" "Disk / Partition UUID" | tr 'a-f' 'A-F')
      if [ -n "$boot" ] && [ -n "$uuid" ] && case "$boot" in *"$uuid"*) true;; *) false;; esac; then [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; M=$m MINE=$mine; return 0; fi
      n=$((n + 1)); [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; found=$m fmine=$mine
    else [ -z "$mine" ] || diskutil unmount "$mine" >/dev/null 2>&1; fi
  done
  MINE=$fmine; [ "$n" = 1 ] || stop "$([ "$n" = 0 ] && echo "EFI-nya tidak ditemukan" || echo "ada lebih dari satu EFI, cabut USB dulu"). Tidak ada yang diubah."; M=$found
}
put() { cat "$1" >"$2.tmp" && sync && [ "$(sum "$1")" = "$(sum "$2.tmp")" ] || { rm -f "${2:?}.tmp"; return 1; }; mv -f "$2.tmp" "$2" && sync && [ "$(sum "$1")" = "$(sum "$2")" ]; }
check() { "$A/ocvalidate" "$1" 2>&1 | sed -E 's/^Completed validating .* in [0-9]+ ms\./Selesai:/' | grep -v '^$'; }
args() { $PB -c "Print :NVRAM:Add:$NV:boot-args" "$1" 2>/dev/null; }
ctroff() { local i=0 b; while b=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$1" 2>/dev/null); do [ "$b" != CpuTopologyRebuild.kext ] || [ "$($PB -c "Print :Kernel:Add:$i:Enabled" "$1")" = false ] || return 1; i=$((i + 1)); done; [ $i -gt 0 ]; }

pasang() {
  local s new old a out= ctr=; efi; [ ! -e "$M/EFI/OC/vault.plist" ] || stop "EFI ini dikunci dengan vault. Tidak ada yang diubah."
  new=$(sum "$A/AirportItlwm") s=$(sum "$M/$W/AirportItlwm")
  [ "$s" = "$new" ] || [ "$s" = $HIS ] || stop "driver Wi-Fi di EFI-mu bukan yang kukenal ($s). Tidak ada yang diubah."
  # the config, on a copy
  cp "$M/$C" "$T/new.plist" && old=$(args "$T/new.plist") && [ -n "$old" ] || stop "boot-args tidak terbaca. Tidak ada yang diubah."
  ! ctroff "$T/new.plist" || ctr=1
  for a in $old; do case "$a" in -v) continue;; ctrsmt=off) [ -z "$ctr" ] || continue;; esac; out="$out${out:+ }$a"; done
  if [ "$out" != "$old" ]; then
    plutil -replace "NVRAM.Add.$NV.boot-args" -string "$out" "$T/new.plist" && plutil -lint -s "$T/new.plist" && [ "$(args "$T/new.plist")" = "$out" ] || stop "config-nya tidak bisa disiapkan. Tidak ada yang diubah."
    plutil -convert xml1 -o "$T/a" "$M/$C"; plutil -convert xml1 -o "$T/b" "$T/new.plist"; [ "$(diff "$T/a" "$T/b" | grep -c '^[<>]')" = 2 ] || stop "ada yang ikut berubah di config. Tidak ada yang diubah."
    check "$M/$C" >"$T/v1"; check "$T/new.plist" >"$T/v2"; [ -s "$T/v1" ] && cmp -s "$T/v1" "$T/v2" || stop "ocvalidate menemukan masalah baru. Tidak ada yang diubah."
  fi
  if [ "$s" != "$new" ]; then
    [ "$(df -k "$M" | awk 'END { print $4 }')" -gt 20000 ] || stop "EFI-nya penuh. Tidak ada yang diubah."
    cat "$A/AirportItlwm" >"$M/$W/AirportItlwm.tmp" && sync && [ "$(sum "$M/$W/AirportItlwm.tmp")" = "$new" ] || { rm -f "${M:?}/${W:?}/AirportItlwm.tmp"; stop "driver-nya tidak bisa ditulis. Tidak ada yang diubah."; }
    mv -f "$M/$W/AirportItlwm" "$M/$W/AirportItlwm.old" && mv -f "$M/$W/AirportItlwm.tmp" "$M/$W/AirportItlwm" && sync
    [ "$(sum "$M/$W/AirportItlwm")" = "$new" ] && [ "$(sum "$M/$W/AirportItlwm.old")" = $HIS ] || { mv -f "$M/$W/AirportItlwm.old" "$M/$W/AirportItlwm"; sync; stop "gagal, driver lama sudah kembali."; }
  fi
  if [ "$out" != "$old" ]; then
    [ -f "$M/$B" ] || put "$M/$C" "$M/$B" || stop "cadangan config tidak bisa dibuat. Driver Wi-Fi sudah diganti, config belum."
    put "$T/new.plist" "$M/$C" || { put "$M/$B" "$M/$C"; stop "config tidak bisa ditulis, yang lama sudah kembali."; }
  fi
  sync; echo "SELESAI. Restart sekarang. Sesudah itu jalankan: sudo bash \"$0\" tes"
}
balik() {
  efi; local did=
  if [ "$(sum "$M/$W/AirportItlwm.old")" = $HIS ]; then mv -f "$M/$W/AirportItlwm.old" "$M/$W/AirportItlwm" && sync && did=1 || stop "driver Wi-Fi tidak bisa dikembalikan."; fi
  if [ -f "$M/$B" ]; then plutil -lint -s "$M/$B" && put "$M/$B" "$M/$C" && rm -f "${M:?}/${B:?}" && did=1 || stop "config tidak bisa dikembalikan."; fi
  [ -n "$did" ] && echo "SELESAI. Semuanya kembali seperti semula. Restart sekarang." || echo "Tidak ada yang perlu dikembalikan."
}

# ------------------------------------------------------------------ tes
reg() { ioreg -rd1 -c S0ixStandby -w0; }
num() { echo "$1" | sed -n "s/.*\"$2\" = \([0-9]*\).*/\1/p" | head -1; }
tes() {
  local U=${SUDO_USER:-} H IF G HC0 N=0 us1 busy y n1 n2
  [ -n "$U" ] && [ "$U" != root ] || stop "jalankan dari akunmu sendiri dengan sudo"
  [ -n "$(get debug.itlwm_bye)" ] || stop "driver Wi-Fi yang baru belum jalan. Pasang dulu, lalu restart."
  sysctl -n kern.bootargs | grep -q -- -s0ixpmcdump && [ -n "$(num "$(reg)" "Sleep count")" ] || stop "pencatat sleep belum jalan (T14-Tidur)."
  pmset -g batt | grep -q "Battery Power" || stop "cabut charger dulu."
  IF=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/ { getline; print $2 }'); link() { ifconfig "$IF" 2>/dev/null | awk '/status:/ { s = $2 } END { print s ? s : "none" }'; }
  [ "$(link)" = active ] || stop "sambungkan Wi-Fi dulu."
  G=$(id -u "$U"); as() { launchctl asuser "$G" sudo -u "$U" "$@"; }
  H=$(dscl . -read "/Users/$U" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }'); O=${T_OUT:-${H:-/tmp}/Desktop/mulus.txt}
  X=${T_ROOT:-}/Library; L=$X/GPUBundles/nvmtl-xe/xe-live; LIVE=none; [ ! -f "$L" ] || LIVE=$(cat "$L"); HC0=$(get debug.hc_mode); CAF=
  live() { if [ "$1" = none ]; then rm -f "${L:?}"; else echo "$1" >"$L.new" && chmod 644 "$L.new" && mv -f "$L.new" "$L"; fi; }
  mode() { [ -z "$HC0" ] || sysctl debug.hc_mode="$1" >/dev/null 2>&1; }
  back() { trap clean EXIT; trap - INT TERM HUP; live "$LIVE"; mode "$HC0"; sysctl debug.itlwm_bye=7 >/dev/null 2>&1; [ -z "$CAF" ] || kill "$CAF" 2>/dev/null; CAF=; chown "$U" "$O" 2>/dev/null; }
  trap 'back; clean' EXIT; trap 'echo; echo "Dihentikan. Semua setelan sudah kembali."; exit 1' INT TERM HUP
  { date; echo "macOS $(sw_vers -productVersion) | xegfx $(cat "$X/XeGfx-G15/t14/build" 2>/dev/null) loose=$(get debug.xegfx_vm_loose) | wifi $(get debug.itlwm_bye) | hc $HC0 | xe-live $LIVE | $(pmset -g batt | tail -1)"; echo "args: $(get kern.bootargs)"; echo "paling sibuk:"; ps -Ao pcpu=,comm= -r 2>/dev/null | head -4; } >"$O"

  echo; echo "BAGIAN 1 dari 3: animasi, sekitar 2 menit. Jangan sentuh laptopnya."
  if [ "$(as "$A/gerak" motion 2>/dev/null)" = on ]; then
    n1=1981833728 n2=65306625; [ "$LIVE" = none ] || { n1=${LIVE%% *}; n2=${LIVE#* }; }; case "$n1$n2" in *[!0-9]*) stop "saklar XeGfx tidak kukenal: $LIVE";; esac
    caffeinate -dis -t 400 & CAF=$!; { echo; echo "== animasi"; } >>"$O"
    anim() { live "$2"; mode "$3"; sleep "${T_SET:-3}"; powermetrics -n 1 -i 24000 --samplers cpu_power,tasks >"$T/p" 2>/dev/null & local q=$!; as "$A/gerak" "$1" >>"$O" 2>&1; wait $q
      awk -v n="$1" '/^WindowServer / { w = $0 } /package power/ { p = $0; sub(/.*: */, "", p) } /^System Average frequency/ { f = $0 } END { print "daya " n ": " p " | " f " | " w }' "$T/p" >>"$O"; }
    anim sekarang "$n1 $((n2 & ~268435456))" "$HC0"; anim tanpa-tunggu "$n1 $((n2 | 268435456))" "$HC0"; [ -z "$HC0" ] || anim mode-2 "$n1 $((n2 & ~268435456))" 2; anim ulang "$n1 $((n2 & ~268435456))" "$HC0"
    live "$LIVE"; mode "$HC0"; kill "$CAF" 2>/dev/null; wait "$CAF" 2>/dev/null; CAF=
    awk '/ gambar / { k = $1; for (i = 1; i <= NF; i++) { if ($i == ">25") a[k] += $(i + 2); if ($i == ">50") b[k] += $(i + 2); if ($i == "terpanjang" && $(i + 1) > c[k]) c[k] = $(i + 1) } if (!(k in s)) o[++n] = k; s[k] = 1 } END { for (i = 1; i <= n; i++) printf "  %-14s jeda >25 ms: %d kali, >50 ms: %d kali, terpanjang %d ms\n", o[i], a[o[i]], b[o[i]], c[o[i]] }' "$O" >"$T/a"; cat "$T/a"; cat "$T/a" >>"$O"
  else echo "  dilewati: Reduce Motion masih nyala."; echo "animasi: reduce motion nyala" >>"$O"; fi

  echo; echo "BAGIAN 2 dari 3: sleep, sekitar 9 menit. Laptop tidur dan bangun sendiri 4 kali. Biarkan terbuka, tidak perlu login."
  echo "Kalau layar tetap gelap lebih dari 3 menit, tekan satu tombol keyboard."; { echo; echo "== sleep"; } >>"$O"
  waitlink() { local i; for i in $(seq 1 "${T_JOIN:-90}"); do [ "$(link)" != active ] || { sleep "${T_CALM:-15}"; return 0; }; sleep "${T_TICK:-1}"; done; echo "  Wi-Fi tidak tersambung lagi." | tee -a "$O"; }
  US=0
  tidur() {     # mode, seconds
    local r n0 n i s=${2:-75}; waitlink; sysctl debug.itlwm_bye="$1" >/dev/null; r=$(reg); n0=$(num "$r" "Sleep count"); US=0
    echo "  Tidur $((++N))..."; pmset relative wake "$s" >/dev/null 2>&1 || { echo "  tidak bisa memasang alarm bangun, dilewati."; return; }; pmset sleepnow >/dev/null
    for i in $(seq 1 150); do sleep "${T_STEP:-2}"; n=$(num "$(reg)" "Sleep count"); [ "${n:-0}" -le "$n0" ] || break; done
    caffeinate -u -t 25 & sleep "${T_WAKE:-6}"; r=$(reg); n=$(num "$r" "Sleep count"); US=$(num "$r" "Last residency us"); US=${US:-0}; [ "${n:-0}" -gt "$n0" ] || US=0
    { echo "cara $1: sleeps=$((n - n0)) dalam=$((US / 1000000)) dtk"; echo "  wifi: $(get debug.itlwm_bye_log)"; echo "$r" | grep -E '"(Last SLP_S0 blockers at halt|Last LPM substates|Last wake source|Wi-Fi PCI power state)"' | cut -c1-600; } >>"$O"
    if [ "${n:-0}" -le "$n0" ]; then echo "     laptopnya tidak jadi tidur"; elif [ "$US" -gt 1000000 ]; then echo "     cara $1: DALAM, $((US / 1000000)) detik"; else echo "     cara $1: belum dalam"; fi
  }
  tidur 7; us1=$US; if [ "$us1" -gt 1000000 ]; then tidur 0; tidur 7; tidur 1; else tidur 3; tidur 1; tidur 0; fi
  sysctl debug.itlwm_bye=7 >/dev/null; waitlink; echo "  Wi-Fi sesudah tidur: $(link)" | tee -a "$O"; pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake" | tail -14 | cut -c1-180 >>"$O"

  echo; echo "BAGIAN 3 dari 3: layar diam, sekitar 3 menit. Jangan disentuh. Layarnya sempat HITAM sekitar 1 menit, itu bagian dari tes."
  { echo; echo "== layar diam"; } >>"$O"; sleep "${T_CALM:-15}"
  busy=$(top -l 2 -n 3 -o cpu -stats cpu,command 2>/dev/null | tail -3 | awk '$1 > 70 { print; exit }')
  if [ -n "$busy" ]; then echo "  dilewati: ada proses yang sibuk ($busy)." | tee -a "$O"
  else
    bash "$A/cek-hemat.sh" >"$T/h" 2>&1; cat "$H/Desktop/cek-hemat.txt" >>"$O" 2>/dev/null; tail -4 "$T/h" >>"$O"; grep -E "^[1-7] " "$T/h" | sed 's/^/  /'
    if [ -s "$X/XeGfx-G15/t14/hemat" ]; then
      echo "  Ada setelan yang lebih irit. Laptop tidur sekali lagi, 30 detik, untuk memastikan layarnya aman."
      tidur 7 30; sleep "${T_SET:-3}"; y=; read -r -p "  Layarnya normal sesudah bangun? Ketik y lalu Enter, atau n kalau tidak: " y <"${T_TTY:-/dev/tty}" || y=
      case "$y" in y|Y) bash "$A/cek-hemat.sh" simpan 2>&1 | head -1 | tee -a "$O";; *) bash "$A/cek-hemat.sh" balik >>"$O" 2>&1; echo "  Setelan lama dipakai lagi.";; esac
    else echo "  Tidak ada yang jelas lebih irit, setelannya tetap." | tee -a "$O"; fi
  fi
  back; echo; echo "SELESAI. Kirim mulus.txt dari Desktop."
}
case "${1:-}" in pasang) pasang;; tes) tes;; balik) balik;; *) stop "pilihannya: pasang, tes, atau balik";; esac
