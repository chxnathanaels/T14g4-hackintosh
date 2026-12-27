#!/bin/bash
# XeGfx 0.3.0, Metal layer: a copy larger than its texture is cut to what fits, as on a Mac (Affinity's canvas).
#   fix.sh on     puts it in      fix.sh off    puts the one from before back      fix.sh state   on or off
# Run as root by "XeGfx Fixes.app". It deletes nothing: old files are moved to a temporary folder, which macOS empties.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); R=${T_ROOT:-}; G=$R/Library/GPUBundles; B=$R/Library/XeGfx-G15; S=$B/fixes; N=NVMTLDriverXe
P=$G/$N.bundle; X=Contents/MacOS/$N
stop() { echo "$*"; exit 1; }
[ -f "$P/$X" ] || stop "XeGfx is not installed here."
T=$(mktemp -d "${TMPDIR:-/tmp}/fx.XXXXXX") || stop "No temporary folder."; chmod 755 "$T"
cp -X "$A/check" "$T/check" && xattr -c "$T/check"; chmod 755 "$T/check"
same() { "$T/check" same "$1" "$2" >/dev/null 2>&1; }
if [ "${1:-}" = state ]; then if same "$P/$X" "$A/$N"; then echo on; else echo off; fi; exit 0; fi
[ "$(id -u)" = 0 ] || stop "This needs your password."
case "${1:-}" in
  on)
    (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || stop "A file of this app is damaged. Download it again. Nothing was changed."
    [ "$(cat "$B/VERSAO" 2>/dev/null)" = v0.3.0 ] || stop "This is for XeGfx 0.3.0. Nothing was changed."
    if same "$P/$X" "$A/$N"; then stop "It is already installed."; fi
    [ "$("$T/check" uuid "$P/$X")" = "$("$T/check" uuid "$A/$N")" ] || stop "The Metal layer installed now is not the one of XeGfx 0.3.0. Nothing was changed."
    new=$G/.$N.new.$$; mkdir -p "$S" && ditto "$P" "$new" && cp -X "$A/$N" "$new/$X" || { mv "$new" "$T/" 2>/dev/null; stop "Could not prepare the new files. Nothing was changed."; }
    xattr -cr "$new"; chown -R root:wheel "$new"; chmod -R go-w,a+rX "$new"; chmod 755 "$new/$X"
    codesign -f -s - "$new" 2>/dev/null && codesign --verify --strict "$new" 2>/dev/null && "$T/check" loads "$new/$X" >/dev/null 2>&1 || { mv "$new" "$T/"; stop "The new files did not pass their check. Nothing was changed."; }
    [ ! -e "$S/before.bundle" ] || mv "$S/before.bundle" "$T/before.old"
    mv "$P" "$S/before.bundle" && mv "$new" "$P" || { [ -e "$P" ] || mv "$S/before.bundle" "$P"; stop "Could not put the new files in place. The old ones are back."; }
    sync; echo "Installed. Restart your Mac now.";;
  off)
    [ -f "$S/before.bundle/$X" ] || stop "There is nothing to undo."
    if same "$P/$X" "$A/$N"; then mv "$P" "$T/fixed.bundle" && mv "$S/before.bundle" "$P" || stop "Could not put the old files back."; sync; echo "The old version is back. Restart your Mac now."
    else stop "XeGfx was updated since then, so there is nothing to undo."; fi;;
  *) stop "on, off or state";;
esac
