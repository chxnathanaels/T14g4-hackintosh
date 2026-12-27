#!/bin/bash
# HDMI for XeGfx 0.3.0 on the ThinkPad T14 Gen 4: three of its kexts and the kernel collection they are in.
#   hdmi.sh on       puts them in         hdmi.sh off      puts the ones from before back
#   hdmi.sh state    on or off            hdmi.sh report   writes what the port says to a file
#   hdmi.sh auto     turns it on at every start      hdmi.sh manual   stops that
#   hdmi.sh start    turns the port on until the next restart
# Run as root by "XeGfx HDMI.app". It deletes nothing: old files are moved to a temporary folder, which macOS empties.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); R=${T_ROOT:-}; EXT=$R/Library/Extensions; B=$R/Library/XeGfx-G15; S=$B/hdmi
KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc
KB=/System/Library/KernelCollections/BootKernelExtensions.kc; KS=/System/Library/KernelCollections/SystemKernelExtensions.kc
KER=/System/Library/Kernels/kernel; KARG=(--allow-missing-kdk); [ ! -f "$KER" ] || KARG+=(--kernel "$KER")
KX="XeGfxIntelFB XeGfxAGDC XeGfxAccel"; LD=$R/Library/LaunchDaemons/local.t14.hdmi.plist
stop() { echo "$*"; exit 1; }
sum() { shasum -a 256 < "$1" 2>/dev/null; }
nv() { [ -n "$R" ] || nvram "$@" >/dev/null 2>&1; }
ours() { grep -q XeGfxIntelHDMIFramebuffer "$EXT/XeGfxIntelFB.kext/Contents/MacOS/XeGfxIntelFB" 2>/dev/null; }
current() { local k; for k in $KX; do cmp -s "$A/kexts/$k.kext/Contents/MacOS/$k" "$EXT/$k.kext/Contents/MacOS/$k" || return 1; done; }
same() { [ ! -f "$LD" ] || cmp -s "$A/boot.sh" "$S/boot.sh"; }                  # the start script is this version's
auto() {                                          # the job that turns it on at every start
  mkdir -p "$S" "$(dirname "$LD")" && cp -X "$A/boot.sh" "$S/boot.sh" && echo 0 >"$S/tries" || return 1
  cat >"$LD" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.t14.hdmi</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>/Library/XeGfx-G15/hdmi/boot.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Interactive</string>
</dict></plist>
P
  chown root:wheel "$LD" "$S/boot.sh"; chmod 644 "$LD"; chmod 755 "$S/boot.sh"; plutil -lint -s "$LD"
}
manual() { [ ! -f "$LD" ] || mv "$LD" "$T/"; }
list() { kmutil inspect -a x86_64 -A "$1" 2>/dev/null | awk -F'\t' '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ {print $1}' | sort -u; }
# kexts of the collection that live outside /Library/Extensions: kmutil only reads the folder it is given
outside() { kmutil inspect -a x86_64 -A "$KC" 2>/dev/null | awk -F'\t' -v e="$EXT/" '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ && $3 ~ /^\// && index($3, e) != 1 {print $3}' | sort -u; }
build() {                                         # folder with the kexts, new collection. The same kexts as now must be in it
  local more=() k
  while IFS= read -r k; do [ ! -d "$k" ] || more+=(--bundle-path "$k"); done < <(outside)
  kmutil create -n aux --volume-root / "${KARG[@]}" -B "$KB" -S "$KS" --repository "$1" ${more[@]+"${more[@]}"} -A "$2" -z >"$T/kmutil.txt" 2>&1 || { tail -4 "$T/kmutil.txt"; return 1; }
  list "$KC" >"$T/was"; list "$2" >"$T/now"
  [ -s "$T/was" ] && [ -z "$(comm -23 "$T/was" "$T/now")" ] || { echo "missing from the new collection: $(comm -23 "$T/was" "$T/now" | tr '\n' ' ')"; return 1; }
}
own() { xattr -cr "$@"; chown -R root:wheel "$@"; chmod -R go-w,a+rX "$@"; }
confirmed() {                                     # XeGfx counts a start as failed until the desktop was up for 3 minutes
  local i; [ -z "$R" ] || return 0
  for i in $(seq 1 66); do case "$(nvram xegfx-boot-starts 2>/dev/null | awk '{ print $2 }')" in ''|%00|%80) return 0;; esac; sleep 5; done
}
swap() {                                          # puts the three kexts from folder $1 in place, with a new collection. Undoes itself
  local k n
  for k in $KX; do [ -d "$1/$k.kext" ] || { echo "$k.kext is missing."; return 1; }; done
  mkdir -p "$T/ext" "$T/out"
  for k in "$EXT"/*.kext; do n=$(basename "$k" .kext); case " $KX " in *" $n "*) ;; *) ditto "$k" "$T/ext/$n.kext" || return 1;; esac; done
  for k in $KX; do ditto "$1/$k.kext" "$T/ext/$k.kext" || return 1; done
  own "$T/ext"; for k in $KX; do codesign --verify --strict "$T/ext/$k.kext" 2>/dev/null || { echo "$k.kext did not pass its check."; return 1; }; done
  build "$T/ext" "$T/try.kc" || return 1          # a trial in the temporary folder first
  back() { local j; for j in $KX; do [ ! -d "$T/out/$j.kext" ] || { [ ! -d "$EXT/$j.kext" ] || mv "$EXT/$j.kext" "$T/$j.failed.$RANDOM"; mv "$T/out/$j.kext" "$EXT/$j.kext"; }; done; }
  for k in $KX; do mv "$EXT/$k.kext" "$T/out/" && ditto "$T/ext/$k.kext" "$EXT/$k.kext" || { back; return 1; }; done
  for k in $KX; do own "$EXT/$k.kext"; done
  build "$EXT" "$KC.hdmi-new" || { back; mv "$KC.hdmi-new" "$T/" 2>/dev/null; return 1; }
  cp -p "$KC" "$T/before.kc" && mv -f "$KC.hdmi-new" "$KC" || { back; [ -s "$KC" ] || cp -p "$T/before.kc" "$KC"; return 1; }
  sync
}
case "${1:-}" in
  state) if ! ours; then echo off; elif ! current || ! same; then echo old; elif [ -f "$LD" ]; then echo auto; else echo on; fi; exit 0;;
  report)
    F=${2:?}; { date; sw_vers; sysctl -n kern.bootargs; echo "debug.xefb_hdmi: $(sysctl -n debug.xefb_hdmi 2>&1)"
      echo "== at start"; ls -la "$LD" 2>&1; sysctl kern.boottime; ps -o lstart=,etime=,user= -p "$(pgrep -x WindowServer | head -1)"; tail -40 "$S/boot.log" 2>&1; cat "$S/tries" 2>&1
      echo "== port"; ioreg -lw0 -r -c XeGfxIntelHDMIFramebuffer -d1 | grep -E '"(XeHDMI|IOFB|IOPower|NVRM|AAPL|IOAccel)|XeGfxIntelHDMI' | cut -c1-900
      echo "== panel"; ioreg -lw0 -r -c XeGfxIntelFramebuffer -d1 | grep -E '"XeFB' | cut -c1-400
      echo "== displays"; ioreg -lw0 -r -c IODisplayConnect | grep -E '\+-o|DisplayProductID|DisplayVendorID' | cut -c1-200; system_profiler SPDisplaysDataType 2>/dev/null
      echo "== service"; sysctl debug 2>/dev/null | grep -E 'xegfx_agdc|xeaccel(fb|_iop|_heads|_pipe|_igpu)|xefb_(power|sleep_info)' | cut -c1-600
      echo "== sound"; ioreg -lw0 -r -c IOHDACodecDevice -d1 | grep -E 'IOHDACodec(VendorID|Address)' ; ioreg -rc IOAudioEngine -d1 | grep -E 'IOAudioEngineDescription|\+-o' | cut -c1-160
      echo "== log"; dmesg 2>/dev/null | grep -iE 'XeGfxIntelFB|XeGfxAccel|NVAccel|agdc|IOG' | tail -250
      log show --last 20m --style compact --predicate 'process == "kernel" AND eventMessage CONTAINS "XeGfxIntelFB: hdmi"' 2>/dev/null | tail -120
    } >"$F" 2>&1; chmod 644 "$F"; echo "$F"; exit 0;;
esac
[ "$(id -u)" = 0 ] || stop "This needs your password."
if [ "${1:-}" = start ]; then
  ours || stop "It is not installed yet."
  s=$(sysctl -n debug.xefb_hdmi 2>/dev/null) || stop "The new driver is not running yet. Restart your Mac first."
  if [ "$s" = 0 ]; then
    [ "$(( $(date +%s) - $(sysctl -n kern.boottime | sed 's/.*{ sec = \([0-9]*\).*/\1/') ))" -ge 300 ] || stop "Wait until your Mac has been on for 5 minutes, then try again."
    sync; sysctl debug.xefb_hdmi=1 >/dev/null 2>&1 || stop "The port did not start. Make a report, then send it."
  fi
  for i in 1 2 3 4 5 6 7 8 9 10; do s=$(sysctl -n debug.xefb_hdmi); [ "$s" -lt 2 ] || break; sleep 1; done
  case "$s" in
    1) echo "Made, but macOS only opens it when its display system starts. Use: hdmi.sh auto, then restart.";;
    2) echo "HDMI is on. Plug in the cable now. The picture should come within a few seconds.";;
    3) echo "The display is connected, but its picture is not on yet. If it stays dark, make a report.";;
    4) echo "HDMI is on and the picture is running.";;
  esac
  exit 0
fi
T=$(mktemp -d /private/tmp/xh.XXXXXX) || stop "No temporary folder."; chmod 755 "$T"
case "${1:-}" in
  on)
    (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || stop "A file of this app is damaged. Download it again. Nothing was changed."
    [ "$(cat "$B/VERSAO" 2>/dev/null)" = v0.3.0 ] || stop "This is for XeGfx 0.3.0. Nothing was changed."
    if ours && current && ! same; then auto || stop "That did not work."; sync; echo "Updated. Restart your Mac now. After that, just plug in the cable."; exit 0; fi
    if ours && current; then stop "It is already installed."; fi
    if ours; then                                 # an earlier version of this: the drivers from before it stay the ones to go back to
      [ -d "$S/before/XeGfxIntelFB.kext" ] && [ -f "$S/before.kc" ] || stop "The drivers from before the first HDMI version are missing. Nothing was changed."
      swap "$A/kexts" || stop "Not updated, everything is as it was."
      auto || stop "Updated, but HDMI will not turn on by itself."
      sync; confirmed; echo "Updated. Restart your Mac now. After that, just plug in the cable."; exit 0
    fi
    [ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$EXT/XeGfxIntelFB.kext/Contents/Info.plist" 2>/dev/null)" = 0.15.3 ] || stop "The display driver installed now is not the T14 one (0.15.3). Nothing was changed."
    mkdir -p "$S" "$T/keep"; for k in $KX; do ditto "$EXT/$k.kext" "$T/keep/$k.kext" || stop "Could not save the current driver. Nothing was changed."; done
    swap "$A/kexts" || stop "Not installed, everything is as it was."
    [ ! -e "$S/before" ] || mv "$S/before" "$T/before.old"; mv "$T/keep" "$S/before"
    cp -p "$T/before.kc" "$S/before.kc"; nv -d xegfx-hdmi-try; nv -d xegfx-hdmi; sync; confirmed
    auto || stop "Installed, but HDMI will not turn on by itself."
    sync; echo "Installed. Restart your Mac now. After that, just plug in the cable.";;
  off)
    ours || stop "There is nothing to undo."
    [ -d "$S/before/XeGfxIntelFB.kext" ] || stop "The old files are not there any more. Nothing was changed."
    manual; swap "$S/before" || stop "The old files could not be put back, everything is as it was."
    mv "$S/before" "$T/before.used"; confirmed; echo "The version from before is back. Restart your Mac now.";;
  auto) current || stop "Install this version first."; auto || stop "That did not work."; sync; echo "HDMI turns on by itself from the next start on.";;
  manual) manual; sync; echo "HDMI stays off from the next start on.";;
  *) stop "on, off, auto, manual, start, state or report";;
esac
