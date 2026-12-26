#!/bin/bash
# Newer shader translator for XeGfx 0.3.0: Blender 4.5 no longer crashes on its selection outline.
#   sudo bash blender-fix.sh on      checks the new library, saves the current one, puts the new one in. Restart after it.
#   sudo bash blender-fix.sh off     puts the saved one back. Restart after it.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); R=${T_ROOT:-}; N=libnvmtl_translate.dylib
D=$R/Library/GPUBundles/nvmtl-xe; B=$R/Library/XeGfx-G15; S=$B/translate-original.dylib
stop() { echo "STOPPED: $*"; exit 1; }
[ "$(id -u)" = 0 ] || stop "run it with sudo"
[ -f "$D/$N" ] || stop "XeGfx is not installed here."
put() { # a finished file next to it first, then one rename: programs that use the old one keep it until they close
  cp -X "$1" "$D/$N.new" && xattr -c "$D/$N.new"; chown root:wheel "$D/$N.new" && chmod 755 "$D/$N.new" && codesign -f -s - "$D/$N.new" 2>/dev/null &&
    "$T/check" "$D/$N.new" "$A/test.ll" >"$T/out" 2>&1 && mv -f "$D/$N.new" "$D/$N" && sync || { cat "$T/out" 2>/dev/null; rm -f "$D/$N.new"; return 1; }
}
T=$(mktemp -d "${TMPDIR:-/tmp}/bf.XXXXXX") || stop "no temporary folder"; trap 'rm -rf "$T"' EXIT
case "${1:-}" in
  on)
    (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet) || stop "a file in this folder is damaged. Unzip the download again. Nothing was changed."
    [ "$(cat "$B/VERSAO" 2>/dev/null)" = v0.3.0 ] || stop "this is for XeGfx 0.3.0, installed is '$(cat "$B/VERSAO" 2>/dev/null)'. Nothing was changed."
    cp -X "$A/check" "$T/check" && xattr -c "$T/check"; chmod 755 "$T/check"
    [ -f "$S" ] || { cp -p "$D/$N" "$S.new" && cmp -s "$D/$N" "$S.new" && mv "$S.new" "$S"; } || stop "could not save the current library. Nothing was changed."
    put "$A/$N" || stop "the new library did not pass its check here. Nothing was changed. Send me the lines above."
    echo "DONE. Restart now. The first login is slow again, because the shaders are rebuilt.";;
  off)
    [ -f "$S" ] || stop "nothing saved to go back to."
    cp -p "$S" "$D/$N.new" && cmp -s "$S" "$D/$N.new" && mv -f "$D/$N.new" "$D/$N" && sync || stop "could not put it back."
    echo "DONE. The original is back. Restart now.";;
  *) sed -n 3,4p "$0"; exit 1;;
esac
