#!/bin/bash
# ThinkPad T14 Gen 4: IntelHybridCores 0.5.2 on the EFI.
#   sudo bash cpu.sh on      copies it and turns it on in the config. Restart after it.
#   sudo bash cpu.sh off     turns it off again. Restart after it.
#   sudo bash cpu.sh check   after the restart: is it working, and what does the processor use
set -u
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); OC=${OC:-/Volumes/EFI/EFI/OC}; C="$OC/config.plist"; PB=/usr/libexec/PlistBuddy; N=IntelHybridCores.kext
stop() { echo "STOPPED: $*"; exit 1; }
[ "$(id -u)" = 0 ] || stop "run it with sudo"
find_() { # index of a kext in Kernel > Add
  local i=0 b
  while b=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$C" 2>/dev/null); do [ "$b" != "$1" ] || { echo $i; return 0; }; i=$((i + 1)); done
  return 1
}
efi() {
  [ -f "$C" ] || diskutil mount disk0s1 >/dev/null 2>&1
  [ -f "$C" ] || stop "no OpenCore config at $C. Nothing was changed."
}
setto() { # true or false, through a checked copy
  local i t; i=$(find_ $N) || stop "$N is not in this config. Nothing was changed in it."
  t=$(mktemp "${TMPDIR:-/tmp}/cpu.XXXXXX") && cp "$C" "$t" && plutil -replace "Kernel.Add.$i.Enabled" -bool "$1" "$t" && plutil -lint -s "$t" &&
    [ "$($PB -c "Print :Kernel:Add:$i:Enabled" "$t")" = "$1" ] || stop "could not prepare the config. Nothing was changed in it."
  cp "$C" "$OC/config-before-cpu.plist" && cp "$t" "$C" && cmp -s "$t" "$C" || { cp "$OC/config-before-cpu.plist" "$C"; stop "could not write the config, the old one is back."; }
  rm -f "$t"; sync
}
case "${1:-}" in
  on) efi
    i=$(find_ CpuTopologyRebuild.kext) && [ "$($PB -c "Print :Kernel:Add:$i:Enabled" "$C")" = true ] && stop "CpuTopologyRebuild is on, the two don't go together. Nothing was changed."
    find_ $N >/dev/null || stop "$N is not in this config. Nothing was changed."
    n="$OC/Kexts/$N"
    rm -rf "$n.new"; cp -RX "$A/$N" "$n.new" && find "$n.new" -name '._*' -type f -exec rm -f {} + && diff -r -x '._*' "$A/$N" "$n.new" >/dev/null ||
      { rm -rf "$n.new"; stop "could not copy the kext. Nothing was changed."; }
    rm -rf "$n" && mv "$n.new" "$n" || stop "could not put the kext in place. The config was not changed."
    setto true; echo "DONE. IntelHybridCores $($PB -c 'Print :CFBundleVersion' "$n/Contents/Info.plist") is on. Restart now.";;
  off) efi; setto false; echo "DONE. IntelHybridCores is off. Restart now.";;
  check)
    sysctl debug.hc_selftest debug.hc_stat debug.hc_mode debug.hc_power hw.nperflevels hw.physicalcpu 2>&1
    echo "Hands off for 15 seconds..."; sleep 5
    powermetrics -n 1 -i 10000 --samplers cpu_power 2>/dev/null | grep -E "package power|Package 0";;
  *) sed -n 2,5p "$0"; exit 1;;
esac
