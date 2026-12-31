#!/bin/bash
# ThinkPad T14 Gen 4: sleep yang lebih irit, start yang bersih, dan satu tes untuk semuanya.
#   sudo bash mulus.sh pasang   driver Wi-Fi yang baru dan boot-args yang dirapikan, di EFI. Restart sesudahnya
#   sudo bash mulus.sh tes      sesudah restart: Wi-Fi dan sleep. Sekitar 10 menit, tidak memasang apa pun
#   sudo bash mulus.sh balik    kembali seperti sebelum "pasang". Restart sesudahnya
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); LALU="4fba3bf7a39e8e2a de2d31709f921c3a 28b8d6994aa789b9" HIS=ab8688febf2ccc78      # AirportItlwm-Tahoe 2.0.0, as released
W=EFI/OC/Kexts/AirportItlwm.kext/Contents/MacOS; C=EFI/OC/config.plist; B=EFI/OC/config-sebelum-mulus.plist; MINE= M=
NV=7C436110-AB2A-4BBB-A880-FE41995C9F82; PB=/usr/libexec/PlistBuddy
stop() { echo "BERHENTI: $*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-16; }
lama() { case " $LALU " in *" $1 "*) return 0;; esac; return 1; }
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
  [ "$s" = "$new" ] || [ "$s" = $HIS ] || { lama "$s" && [ "$(sum "$M/$W/AirportItlwm.old")" = $HIS ]; } || stop "driver Wi-Fi di EFI-mu bukan yang kukenal ($s). Tidak ada yang diubah."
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
    lama "$s" || mv -f "$M/$W/AirportItlwm" "$M/$W/AirportItlwm.old"; mv -f "$M/$W/AirportItlwm.tmp" "$M/$W/AirportItlwm" && sync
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
  local U=${SUDO_USER:-} H IF G HC0 N=0 n1 n2
  [ -n "$U" ] && [ "$U" != root ] || stop "jalankan dari akunmu sendiri dengan sudo"
  [ -n "$(get debug.itlwm_bye_ms)" ] || stop "driver Wi-Fi yang baru belum jalan. Pasang dulu, lalu restart."
  sysctl -n kern.bootargs | grep -q -- -s0ixpmcdump && [ -n "$(num "$(reg)" "Sleep count")" ] || stop "pencatat sleep belum jalan (T14-Tidur)."
  pmset -g batt | grep -q "Battery Power" || stop "cabut charger dulu."
  IF=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/ { getline; print $2 }'); link() { ifconfig "$IF" 2>/dev/null | awk '/status:/ { s = $2 } END { print s ? s : "none" }'; }
  [ "$(link)" = active ] || stop "sambungkan Wi-Fi dulu."
  G=$(id -u "$U"); as() { launchctl asuser "$G" sudo -u "$U" "$@"; }
  H=$(dscl . -read "/Users/$U" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }'); O=${T_OUT:-${H:-/tmp}/Desktop/mulus.txt}
  X=${T_ROOT:-}/Library; L=$X/GPUBundles/nvmtl-xe/xe-live; LIVE=none; [ ! -f "$L" ] || LIVE=$(cat "$L"); HC0=$(get debug.hc_mode); CAF=
  live() { if [ "$1" = none ]; then rm -f "${L:?}"; else echo "$1" >"$L.new" && chmod 644 "$L.new" && mv -f "$L.new" "$L"; fi; }
  mode() { [ -z "$HC0" ] || sysctl debug.hc_mode="$1" >/dev/null 2>&1; }
  back() { trap clean EXIT; trap - INT TERM HUP; live "$LIVE"; mode "$HC0"; sysctl debug.itlwm_bye=31 >/dev/null 2>&1; sysctl debug.itlwm_bye_ms=300 >/dev/null 2>&1; [ -z "$CAF" ] || kill "$CAF" 2>/dev/null; CAF=; chown "$U" "$O" 2>/dev/null; }
  trap 'back; clean' EXIT; trap 'echo; echo "Dihentikan. Semua setelan sudah kembali."; exit 1' INT TERM HUP
  { date; echo "macOS $(sw_vers -productVersion) | xegfx $(cat "$X/XeGfx-G15/t14/build" 2>/dev/null) loose=$(get debug.xegfx_vm_loose) | wifi $(get debug.itlwm_bye) | hc $HC0 | xe-live $LIVE | $(pmset -g batt | tail -1)"; echo "args: $(get kern.bootargs)"; echo "paling sibuk:"; ps -Ao pcpu=,comm= -r 2>/dev/null | head -4; } >"$O"

  echo; echo "BAGIAN 1 dari 2: Wi-Fi dimatikan sebentar lalu dinyalakan lagi."; { echo; echo "== wifi mati dan nyala"; } >>"$O"
  networksetup -setairportpower "$IF" off >/dev/null 2>&1; sleep "${T_CALM:-6}"; get debug.itlwm_bye_log | tee -a "$O"; networksetup -setairportpower "$IF" on >/dev/null 2>&1

  echo; echo "BAGIAN 2 dari 2: sleep, sekitar 9 menit. Laptop tidur dan bangun sendiri 4 kali. Biarkan terbuka, tidak perlu login."
  echo "Kalau layar tetap gelap lebih dari 3 menit, tekan satu tombol keyboard."; { echo; echo "== sleep"; } >>"$O"
  waitlink() { local i; for i in $(seq 1 "${T_JOIN:-90}"); do [ "$(link)" != active ] || { sleep "${T_CALM:-30}"; return 0; }; sleep "${T_TICK:-1}"; done; echo "  Wi-Fi tidak tersambung lagi." | tee -a "$O"; }
  US=0
  tidur() {     # mode, ms on, seconds
    local r n0 n i s=${3:-75} w; waitlink; sysctl debug.itlwm_bye="$1" >/dev/null; sysctl debug.itlwm_bye_ms="$2" >/dev/null; r=$(reg); n0=$(num "$r" "Sleep count"); US=0
    echo "  Tidur $((++N))..."; pmset relative wake "$s" >/dev/null 2>&1 || { echo "  tidak bisa memasang alarm bangun, dilewati."; return; }; pmset sleepnow >/dev/null
    for i in $(seq 1 150); do sleep "${T_STEP:-2}"; n=$(num "$(reg)" "Sleep count"); [ "${n:-0}" -le "$n0" ] || break; done
    caffeinate -u -t 25 & sleep "${T_WAKE:-6}"; r=$(reg); n=$(num "$r" "Sleep count"); US=$(num "$r" "Last residency us"); US=${US:-0}; [ "${n:-0}" -gt "$n0" ] || US=0
    w=$(get debug.itlwm_bye_log | tr ';' '\n' | grep -oE '(leave|not-left)=' | tail -1); [ "$w" = leave= ] && w= || w=" (Wi-Fi belum tersambung waktu itu)"
    { echo "cara $1/$2$w: sleeps=$((n - n0)) dalam=$((US / 1000000)) dtk"; echo "  wifi: $(get debug.itlwm_bye_log)"; echo "$r" | grep -E '"(Last SLP_S0 blockers at halt|Last LPM substates|Last wake source|Wi-Fi PCI power state)"' | cut -c1-600; } >>"$O"
    if [ "${n:-0}" -le "$n0" ]; then echo "     laptopnya tidak jadi tidur"; elif [ "$US" -gt 1000000 ]; then echo "     cara $1/$2: DALAM, $((US / 1000000)) detik$w"; else echo "     cara $1/$2: belum dalam$w"; fi
  }
  tidur 31 300; if [ "$US" -gt 1000000 ]; then tidur 15 0; tidur 31 0; tidur 31 300; else tidur 31 2000; tidur 31 300; tidur 31 2000; fi
  sysctl debug.itlwm_bye=31 >/dev/null; sysctl debug.itlwm_bye_ms=300 >/dev/null; waitlink; echo "  Wi-Fi sesudah tidur: $(link)" | tee -a "$O"; echo "log: $(get debug.itlwm_bye_log)" >>"$O"; pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake" | tail -8 | cut -c1-180 >>"$O"
  back; echo; echo "SELESAI. Kirim mulus.txt dari Desktop."
}
case "${1:-}" in pasang) pasang;; tes) tes;; balik) balik;; *) stop "pilihannya: pasang, tes, atau balik";; esac
