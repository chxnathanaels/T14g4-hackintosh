#!/bin/bash
# Puts back what "XeGfx T14.app" replaced: by renaming only, so it takes a second and can be repeated if it is cut short.
# boot.sh runs it when the first start with the new version did not come through. In Recovery, Terminal, if the Mac does not start:
#   bash /Volumes/*Data/Library/XeGfx-G15/t14/back.sh        then: reboot
set -u
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
V=$(cd "$(dirname "$0")" && pwd -P); R=${V%/Library/XeGfx-G15/t14}; [ "$R" != "$V" ] || { echo "Not in its place."; exit 1; }
O=$V/before; KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc; OUT=$V/taken-out
[ -s "$O/aux.kc" ] && [ -f "$O/list" ] || { echo "There is nothing to put back."; exit 1; }
mkdir -p "$OUT" || exit 1
bad=0
# list: one path per line, under the root; "+" was there before, "-" was not
put() { # last: only the start-up job and its folder; first: all the others
  local n=0 had p live old
  while read -r had p; do
    n=$((n + 1)); live=$R/$p; old=$O/$n
    case "$p" in *XeGfx-G15/hdmi|*LaunchDaemons/*) [ "$1" = last ] || continue;; *) [ "$1" = first ] || continue;; esac
    if [ "$had" = + ]; then
      [ -e "$old" ] || continue                                     # already back, or never taken
      [ ! -e "$live" ] || mv "$live" "$OUT/$n.$RANDOM$RANDOM" || { bad=1; continue; }
      mv "$old" "$live" || bad=1
    else [ ! -e "$live" ] || mv "$live" "$OUT/$n.$RANDOM$RANDOM" || bad=1; fi
  done <"$O/list"
}
whole() { if command -v cmp >/dev/null 2>&1; then cmp -s "$1" "$2"; else [ "$(wc -c <"$1")" = "$(wc -c <"$2")" ]; fi; }   # Recovery has few tools
half() { echo "Not everything could be put back. Run this again."; sync; exit 1; }
put first; [ $bad = 0 ] || half
cp -p "$O/aux.kc" "$KC.t14" && whole "$O/aux.kc" "$KC.t14" && mv -f "$KC.t14" "$KC" || half
sync; put last; [ $bad = 0 ] || half                                # until here the next start would try again
mv "$O" "$V/before.used.$RANDOM$RANDOM"; for f in trial build; do [ ! -e "$V/$f" ] || mv "$V/$f" "$OUT/$f.$RANDOM$RANDOM"; done
sync; echo "The version from before is back."
