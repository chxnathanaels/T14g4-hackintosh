#!/bin/bash
# ThinkPad T14 Gen 4, XeGfx 0.3.0: apps open faster and new shaders take less time.
#   sudo bash speed.sh on      new shader translator + XeGfx's own quick app start. Restart after it.
#   sudo bash speed.sh more    also XeGfx's switches for smoother window animations. Restart after it.
#   sudo bash speed.sh less    leaves out what "more" added. Restart after it.
#   sudo bash speed.sh off     everything as it was before. Restart after it.
#   sudo bash speed.sh check   what is on now, and how long a small Metal app takes to start
# It deletes nothing: what is no longer needed is moved to a temporary folder, which macOS empties by itself.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); R=${T_ROOT:-}; N=libnvmtl_translate.dylib
D=$R/Library/GPUBundles/nvmtl-xe; B=$R/Library/XeGfx-G15; S=$B/speed; L=$D/xe-live
FIRST=1981833728 QUICK=129 MORE=64387      # XeGfx 0.3.0's default first number; 1 + 128; the set its author uses
stop() { echo "STOPPED: $*"; exit 1; }
[ "$(id -u)" = 0 ] || stop "run it with sudo"
[ -f "$D/$N" ] || stop "XeGfx is not installed here."
T=$(mktemp -d "${TMPDIR:-/tmp}/sp.XXXXXX") || stop "no temporary folder"; chmod 755 "$T"
away() { [ ! -e "$1" ] || mv -f "$1" "$T/$(basename "$1").$RANDOM"; }
tool() { cp -X "$A/$1" "$T/$1" && xattr -c "$T/$1"; chmod 755 "$T/$1"; }
uuid() { "$T/check" uuid "$1" 2>/dev/null; }
same() { "$T/check" same "$1" "$2" >/dev/null 2>&1; }          # the same build, whatever its signature
mine() { same "$1" "$A/after-blender-fix.dylib"; }
# milliseconds a small Metal program needs from start to its first finished GPU work, the middle one of five
start_ms() {
  local i u=${SUDO_USER:-root}
  for i in 0 1 2 3 4 5; do sudo -u "$u" perl -e 'alarm 20; exec @ARGV' "$T/first" 2>/dev/null; done | sed 1d | sort -n | awk '{ a[NR] = $1 } END { if (NR > 2) printf "%.0f", a[int((NR + 1) / 2)] }'
}
second() { awk 'NR == 1 { print $2 + 0 }' "$L" 2>/dev/null; }
livenow() { # the file's two numbers in a and b, XeGfx's defaults without a file
  a=$FIRST b=1; if [ -f "$L" ]; then read -r a b _ <"$L"; b=${b:-0}; fi
  case "$a$b" in *[!0-9]*|'') stop "$L holds something unexpected: $(head -c 80 "$L"). Nothing was changed.";; esac
}
live() { # sets these bits of the second number and leaves the rest of the file alone; a second argument: takes those out first
  local a b; livenow
  echo "$a $(((b & ~${2:-0}) | $1))" >"$L.new" && chown root:wheel "$L.new" && chmod 644 "$L.new" && mv -f "$L.new" "$L"
}
put() { # a finished file next to it first, then one rename: programs that use the old one keep it until they close
  cp -X "$1" "$D/$N.new" && xattr -c "$D/$N.new"; chown root:wheel "$D/$N.new" && chmod 755 "$D/$N.new" && { codesign -v "$D/$N.new" 2>/dev/null || codesign -f -s - "$D/$N.new" 2>/dev/null; } &&
    "$T/check" "$D/$N.new" "$A/test.ll" >"$T/out" 2>&1 && mv -f "$D/$N.new" "$D/$N" && sync || { cat "$T/out" 2>/dev/null; away "$D/$N.new"; return 1; }
}
tool check; tool first
case "${1:-}" in
  on)
    (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet) || stop "a file in this folder is damaged. Unzip the download again. Nothing was changed."
    [ "$(cat "$B/VERSAO" 2>/dev/null)" = v0.3.0 ] || stop "this is for XeGfx 0.3.0, installed is '$(cat "$B/VERSAO" 2>/dev/null)'. Nothing was changed."
    sysctl -n machdep.cpu.leaf7_features 2>/dev/null | grep -q AVX2 || stop "this is built for processors with AVX2. Nothing was changed."
    livenow
    echo "Measuring how it is now..."; was=$(start_ms); mkdir -p "$S" || stop "could not make $S. Nothing was changed."
    if mine "$D/$N"; then echo "The new translator is already in."
    else
      keep="Your saved shaders stay, because it gives the same results as the one you had."
      case "$(uuid "$D/$N")" in
        "$(uuid "$A/after-blender-fix.dylib")") new=after-blender-fix;;
        "$(uuid "$A/after-original.dylib")") new=after-original; keep="$keep It also has the Blender fix.";;
        *) stop "the translator installed now is not one I know ($(uuid "$D/$N")). Nothing was changed. Send me this line.";;
      esac
      cp -p "$D/$N" "$S/translate-before.new" && cmp -s "$D/$N" "$S/translate-before.new" && mv -f "$S/translate-before.new" "$S/translate-before.dylib" || stop "could not save the current translator. Nothing was changed."
      put "$A/$new.dylib" || stop "the new translator did not pass its check here. Nothing was changed. Send me the lines above."
      echo "New translator in. $keep"
    fi
    if [ ! -f "$S/live-before" ]; then { if [ -f "$L" ]; then cat "$L"; else echo none; fi; } >"$S/live-before"; fi
    live $QUICK; echo "Quick app start is on ($(cat "$L"))."
    echo "Measuring again..."; now=$(start_ms); if [ -n "$was" ] && [ -n "$now" ]; then echo "A small Metal app starts in $now ms, before it was $was ms."; fi
    echo "DONE. Restart now.";;
  more|less)
    [ -f "$S/live-before" ] || stop "run \"sudo bash speed.sh on\" first."
    if [ "$1" = more ]; then live $MORE; else live $QUICK $MORE; fi
    echo "DONE ($(cat "$L")). Restart now.";;
  off)
    [ -f "$S/live-before" ] || stop "speed.sh is not on. Nothing to undo."
    if [ -f "$S/translate-before.dylib" ]; then
      if mine "$D/$N"; then cp -p "$S/translate-before.dylib" "$D/$N.new" && cmp -s "$S/translate-before.dylib" "$D/$N.new" && mv -f "$D/$N.new" "$D/$N" || stop "could not put the translator back."
      else echo "The translator was replaced since then, so I left it alone."; fi
    fi
    if [ "$(cat "$S/live-before")" = none ]; then away "$L"; else cat "$S/live-before" >"$L"; fi
    away "$S/translate-before.dylib"; away "$S/live-before"; sync; echo "DONE. Everything is as before. Restart now.";;
  check)
    if mine "$D/$N"; then echo "translator: new"; else echo "translator: not the new one ($(uuid "$D/$N"))"; fi
    b=$(second); b=${b:-1}
    if [ $((b & 128)) != 0 ]; then echo "quick app start: on"; else echo "quick app start: off"; fi
    if [ $((b & MORE)) = $MORE ]; then echo "animation switches: on"; else echo "animation switches: off"; fi
    echo "a small Metal app starts in: $(start_ms) ms";;
  *) sed -n 3,7p "$0"; exit 1;;
esac
