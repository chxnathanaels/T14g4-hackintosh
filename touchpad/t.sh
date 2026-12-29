#!/bin/bash
# Touchpad for the ThinkPad T14 Gen 4: the bus driver inside VoodooI2C.kext, in the EFI. One file is replaced, the old one stays beside it.
#   state | install | undo | measure <file>
set -u; export LC_ALL=C COPYFILE_DISABLE=1 PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
HERE=$(cd "$(dirname "$0")" && pwd); NEW=$HERE/VoodooI2C
OLDSUM=dbb7865eec4eeb0e   # the file his EFI has (built from commit 5c0c99c)
REL=EFI/OC/Kexts/VoodooI2C.kext/Contents/MacOS; MINE=
stop() { echo "$*"; exit 1; }
sum() { shasum -a 256 "$1" 2>/dev/null | cut -c1-16; }
get() { sysctl -n "$1" 2>/dev/null; }
parts() { [ -z "${T_PARTS:-}" ] || { echo "$T_PARTS"; return; }; diskutil list | awk '$2 == "EFI" { print $NF }'; }
info() { diskutil info "$1" 2>/dev/null | sed -n "s/^ *$2: *//p" | head -1; }
finish() { [ -z "$MINE" ] || diskutil unmount "$MINE" >/dev/null 2>&1; }
trap finish EXIT
find_efi() {   # sets M: where the EFI that started this Mac is mounted
  local p m boot uuid mine n=0 found= fmine=; M=
  boot=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | tr 'a-f' 'A-F')
  for p in $(parts); do
    m=$(info "$p" "Mount Point"); mine=
    [ -n "$m" ] || { diskutil mount "$p" >/dev/null 2>&1 || continue; mine=$p; m=$(info "$p" "Mount Point"); }
    if [ -f "$m/$REL/VoodooI2C" ]; then
      uuid=$(info "$p" "Disk / Partition UUID" | tr 'a-f' 'A-F')
      if [ -n "$boot" ] && [ -n "$uuid" ] && case "$boot" in *"$uuid"*) true;; *) false;; esac; then
        [ -z "$fmine" ] || diskutil unmount "$fmine" >/dev/null 2>&1; M=$m MINE=$mine; return 0; fi
      n=$((n + 1)); [ -z "$fmine" ] || { diskutil unmount "$fmine" >/dev/null 2>&1; }; found=$m fmine=$mine
    else [ -z "$mine" ] || diskutil unmount "$mine" >/dev/null 2>&1; fi
  done
  MINE=$fmine
  [ "$n" = 0 ] && stop "VoodooI2C was not found in any EFI. Nothing was changed."
  [ "$n" = 1 ] || stop "More than one EFI has VoodooI2C. Take out USB sticks and try again. Nothing was changed."
  M=$found
}
put() {        # from, to: the whole file first, then its name
  cat "$1" >"$2.tmp" && sync && [ "$(sum "$1")" = "$(sum "$2.tmp")" ] || { rm -f "$2.tmp"; return 1; }
  mv -f "$2.tmp" "$2" && sync && [ "$(sum "$1")" = "$(sum "$2")" ]
}
case "${1:-}" in
state) # what runs now; the EFI is only looked at as root
  r=no; [ -z "$(get debug.vi_rx)" ] || r=$(get debug.vi_rx)
  echo "$r";;
install)
  [ "$(id -u)" = 0 ] || stop "needs the password"; [ "$(sum "$NEW")" = "$(cat "$HERE/sum")" ] || stop "The download is damaged. Nothing was changed."
  find_efi; D=$M/$REL
  [ ! -e "$M/EFI/OC/vault.plist" ] || stop "This EFI is locked with a vault. Nothing was changed."
  s=$(sum "$D/VoodooI2C")
  if [ "$s" = "$(sum "$NEW")" ]; then echo "It is already in the EFI. Restart to use it."; exit 0; fi
  [ "$s" = $OLDSUM ] || stop "The VoodooI2C in your EFI is another one ($s). Nothing was changed."
  free=$(df -k "$M" | awk 'END { print $4 }'); [ "${free:-0}" -gt 1024 ] || stop "The EFI is full. Nothing was changed."
  [ "$(sum "$D/VoodooI2C.old")" = $OLDSUM ] || put "$D/VoodooI2C" "$D/VoodooI2C.old" || stop "The old file could not be kept. Nothing was changed."
  put "$NEW" "$D/VoodooI2C" || { put "$D/VoodooI2C.old" "$D/VoodooI2C"; stop "It could not be written. The old one is back."; }
  rm -f "$D"/._* 2>/dev/null; echo "Done. Restart to use it.";;
undo)
  [ "$(id -u)" = 0 ] || stop "needs the password"; find_efi; D=$M/$REL
  if [ "$(sum "$D/VoodooI2C")" = $OLDSUM ]; then echo "The old one is already in the EFI."; exit 0; fi
  [ "$(sum "$D/VoodooI2C.old")" = $OLDSUM ] || stop "The old file is not in the EFI. Nothing was changed."
  put "$D/VoodooI2C.old" "$D/VoodooI2C" || stop "It could not be written."
  echo "Done. The old one is back. Restart to use it.";;
measure)
  [ "$(id -u)" = 0 ] || stop "needs the password"; W=${T_WIN:-12}; OUT=${2:-/tmp/touchpad.txt}; WAS=$(get debug.vi_rx); [ -n "$WAS" ] || stop "The new touchpad driver is not running. Install it and restart first."
  back() { sysctl debug.vi_rx="$WAS" >/dev/null 2>&1; }; trap 'back; finish' EXIT; trap 'exit 1' INT TERM HUP
  t=$(mktemp -d /tmp/tp.XXXXXX); field() { get debug.vi_rx_info | awk -v k="$1" '{ for (i = 1; i < NF; i++) if ($i == k) print $(i + 1) }'; }
  { echo "== $(date) | $(sw_vers -productVersion) | $(pmset -g batt 2>/dev/null | head -1)"; echo "started: $(get kern.boottime)"; get debug.vi_rx_info; echo; } >"$t/o"
  for m in ${T_ORDER:-0 1 1 0 0 1}; do
    sysctl debug.vi_rx=$m >/dev/null; sleep 1; a=$(field interrupts) b=$(field transfers) c=$(field spin_us) e=$(field timeouts) s=$(date +%s)
    powermetrics -n 1 -i $((W * 1000)) --samplers cpu_power,tasks,interrupts >"$t/p" 2>/dev/null
    d=$(($(date +%s) - s)); [ $d -gt 0 ] || d=1
    awk -v m=$m -v i=$(($(field interrupts) - a)) -v x=$(($(field transfers) - b)) -v u=$(($(field spin_us) - c)) -v to=$(($(field timeouts) - e)) -v d=$d '
      function ms(l,  a, k, n, i) { n = split(l, a, " "); for (i = n; i > 0; i--) if (a[i] ~ /^[0-9]+$/ && a[i + 1] ~ /^[0-9]+\.[0-9]+$/ && a[i + 2] ~ /^[0-9]+\.[0-9]+$/) k = i; return k ? a[k + 1] + 0 : 0 }
      /^WindowServer / { w += ms($0) } /^kernel_task / { k += ms($0) } /package power/ { p = $0; sub(/.*: */, "", p); sub(/W.*/, "", p) } /Vector.*\(I2C0\)/ { q += $(NF - 1) } /Vector.*\(GPI0\)/ { g += $(NF - 1) }
      END { printf "%s reads/s %5.0f | interrupts/s %6.0f (powermetrics I2C0 %6.0f GPI0 %5.0f) | waiting %6.0f us/s | timeouts %d | package %5.2f W | kernel %4.1f%% | WindowServer %3.0f%%\n", m ? "new" : "old", x / d, i / d, q, g, u / d, to, p, k / 10, w / 10 }' "$t/p" >>"$t/o"
  done
  back; { cat "$t/o"; awk '/^(old|new) / { k = $1; n[k]++; for (i = 1; i <= NF; i++) { if ($i == "interrupts/s") a[k] += $(i + 1); if ($i == "package") b[k] += $(i + 1); if ($i == "kernel") { v = $(i + 1); sub(/%/, "", v); c[k] += v } } }
    END { print ""; split("old new", o, " "); for (j = 1; j <= 2; j++) { k = o[j]; if (n[k]) printf "AVERAGE %s: %.0f interrupts/s | %.2f W | kernel %.1f%%\n", k, a[k] / n[k], b[k] / n[k], c[k] / n[k] } }' "$t/o"; get debug.vi_rx_info; } >"$OUT"
  [ -z "${SUDO_USER:-}" ] || chown "$SUDO_USER" "$OUT"; u=$(stat -f %Su /dev/console 2>/dev/null); [ -z "$u" ] || chown "$u" "$OUT" 2>/dev/null; grep AVERAGE "$OUT";;
*) stop "state | install | undo | measure <file>";;
esac
