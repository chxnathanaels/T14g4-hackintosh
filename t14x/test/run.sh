#!/bin/bash
# Whole sequences of starts with the real boot.sh and the real rule of the driver. NVRAM has two copies, in memory and stored; a
# start that hangs loses what was not stored, or not: both are tried. run.sh <folder with xifb_go.h>
set -u
H=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d); mkdir -p "$W/bin" "$W/Library/XeGfx-G15/hdmi"; D=$W/Library/XeGfx-G15/hdmi; bad=0
c++ -std=c++17 -O1 -I"$1" "$H/test/drv.cpp" -o "$W/drv" || exit 1
cat >"$W/bin/nvram" <<X
#!/bin/bash
[ "\$1" != -s ] || { cp "$W/mem" "$W/disk"; exit; }
case "\$1" in *=*) ;; *) grep "^\$1=" "$W/mem" | sed 's/=/\t/'; exit;; esac
k=\${1%%=*}; { grep -v "^\$k=" "$W/mem"; echo "\$1"; } >"$W/mem.n.\$\$"; mv "$W/mem.n.\$\$" "$W/mem"
X
cat >"$W/bin/sysctl" <<X
#!/bin/bash
[ -e "$W/hung" ] && { [ "\$2" = debug.xeaccelfb ] && echo 0; exit 0; }
[ "\$1" != debug.xegfx_vm_loose=1 ] || { [ ! -f "$W/loose" ] || echo 1 >"$W/loose"; exit; }
[ "\$2" != debug.xegfx_vm_loose ] || { cat "$W/loose" 2>/dev/null; exit; }
case "\$2" in debug.xeaccelfb) echo 1;; debug.xefb_hdmi) echo 2;; debug.xeaccel_iop_ok) echo 500;; esac
X
printf '#!/bin/bash\necho 174\n' >"$W/bin/pgrep"; printf '#!/bin/bash\necho "$0 $*" >>"%s/off"\n' "$W" | tee "$W/bin/reboot" >"$W/bin/shutdown"; chmod +x "$W"/bin/*
printf 'xegfx-hdmi-auto=1\nxegfx-hdmi-go=0\n' >"$W/disk"
# want: yes, or not (no, or off: turned off in NVRAM too, or "no answer": the script never spoke)
# start <good|hang|quick|hangterm|hangsave> <want> [seconds the script comes after the driver] [none: no script]
start() {
  local kind=$1 want=$2 late=${3:-0} got p b; cp "$W/disk" "$W/mem"; rm -f "$W/hung"; case $kind in hang*) touch "$W/hung";; esac
  sleep 1.1; b=$(date +%s); sleep 1.1                                             # it begins after the one before has ended
  if [ "${4:-}" != none ]; then ( sleep "$late"; T_ROOT=$W T_BIN=$W/bin T_STEP=0.05 exec /bin/bash "$H/boot.sh" ) & p=$!; fi
  got=$("$W/drv" "$W/mem" "$b"); [ "$late" = 0 ] || sleep "$late"
  case $kind in
    good) [ -z "${p:-}" ] || wait $p; cp "$W/mem" "$W/disk";;                     # runs until the script is content
    quick) sleep 0.5; kill -TERM $p 2>/dev/null; wait $p 2>/dev/null; cp "$W/mem" "$W/disk";;
    hang) sleep 0.4; kill -9 $p 2>/dev/null; wait $p 2>/dev/null;;                # power button: what was in memory is gone
    hangsave) sleep 0.4; kill -9 $p 2>/dev/null; wait $p 2>/dev/null; cp "$W/mem" "$W/disk";;
    hangterm) sleep 0.4; kill -TERM $p 2>/dev/null; wait $p 2>/dev/null; cp "$W/mem" "$W/disk";;
  esac 2>/dev/null
  case "$want/$got" in not/no|not/off) want=$got;; esac
  if [ "$got" = "$want" ]; then echo "ok   $kind: $got"; else echo "FAIL $kind: $got, not $want"; bad=1; fi
}
again() { rm -f "$D/pending" "$D/failed"; printf 'xegfx-hdmi-auto=1\nxegfx-hdmi-go=0\n' >"$W/disk"; echo "-- $*"; }      # what hdmi.sh auto does
again "good starts";                    start good yes; start good yes; start quick yes; start good yes
again "a start hangs, NVRAM lost";      start good yes; start hang yes; start good not; start good not; start hang not; start good not
again "a start hangs, NVRAM stored";    start hangsave yes; start good not; start good not; start good not
again "a hang that is shut down";       start hangterm yes; start good not; start good not
again "hangs twice";                    start hang yes; start hang not; start good not
again "turned on again after a hang";   start good yes; start good yes
again "the script comes late";          start good yes 1.5; start good yes 0.3
again "the script comes far too late";  start good "no answer" 4; start good yes
again "no script";                      start good "no answer" 0 none
again "the disk cannot be written";     mv "$D" "$D.away"; start good no; mv "$D.away" "$D"

# the first start of an update: the real back.sh on a small copy of what it moves
V=$W/Library/XeGfx-G15/t14; ITEMS="Library/Extensions/A.kext Library/Extensions/B.kext Library/GPUBundles/plug Library/XeGfx-G15/VERSAO Library/XeGfx-G15/fixes Library/XeGfx-G15/hdmi Library/LaunchDaemons/j.plist"
tree() { (cd "$W" && for i in $ITEMS Library/KernelCollections/AuxiliaryKernelExtensions.kc; do echo "$i: $([ ! -d "$i" ] || ls "$i" | grep -v 'pending\|boot.log\|failed' | tr '\n' ' ')$([ ! -f "$i" ] || cat "$i")$(cat "$i/x" 2>/dev/null)"; done); }
updated() { # a version 1 with (or without) the start-up job, then version 2 over it, as x.sh does it
  local i n=0; rm -rf "$W/Library" "$W/off"; mkdir -p "$W"/Library/{Extensions,GPUBundles,LaunchDaemons,KernelCollections,XeGfx-G15}; mkdir -p "$V/before"
  for i in $ITEMS; do case "$i" in *plist) [ "$1" = job ] || continue; echo 1 >"$W/$i";; *VERSAO) echo 1 >"$W/$i";; *) mkdir -p "$W/$i"; echo 1 >"$W/$i/x";; esac; done
  echo kc1 >"$W/Library/KernelCollections/AuxiliaryKernelExtensions.kc"; ONE=$(tree); cp "$W/Library/KernelCollections/AuxiliaryKernelExtensions.kc" "$V/before/aux.kc"
  for i in $ITEMS; do n=$((n + 1)); if [ -e "$W/$i" ]; then echo "+ $i"; mv "$W/$i" "$V/before/$n"; else echo "- $i"; fi
    case "$i" in *fixes) ;; *plist|*VERSAO) echo 2 >"$W/$i";; *) mkdir -p "$W/$i"; echo 2 >"$W/$i/x";; esac; done >"$V/before/list"
  echo kc2 >"$W/Library/KernelCollections/AuxiliaryKernelExtensions.kc"; cp "$H/back.sh" "$V/"; echo x >"$V/build"; date >"$V/trial"; TWO=$(tree)
}
is() { local g; if [ "$1" = one ]; then g=$ONE; else g=$TWO; fi; if [ "$(tree)" = "$g" ]; then echo "ok   $2: version $1"; else echo "FAIL $2: not version $1"; tree; bad=1; fi; }
has() { if [ -e "$2" ] ; then [ "$1" = yes ]; else [ "$1" = no ]; fi && echo "ok   $3" || { echo "FAIL $3"; bad=1; }; }
again "update, good";                updated job; start good yes; is two "after it"; has no "$V/trial" "no longer on trial"; has yes "$V/before" "the old version is kept"; start hang yes; start good not; is two "HDMI failed later"
again "update, quick restart";       updated job; start quick yes; has no "$V/trial" "no longer on trial"; start good yes; is two "after it"
again "update, hangs, NVRAM lost";   updated job; start hang yes; is two "hung"; start good no; is one "the start after"; has yes "$W/off" "it restarts"; has no "$V/trial" "no trial left"; grep -q '^xegfx-hdmi-auto=1' "$W/disk" && echo "ok   HDMI stays on for the old version" || { echo "FAIL auto"; bad=1; }
grep -q '^xegfx-boot-starts=%00' "$W/disk" && echo "ok   the count of starts is cleared" || { echo "FAIL count"; bad=1; }
again "update, hangs, NVRAM stored"; updated none; start hangsave yes; start good no; is one "the start after"; has no "$W/Library/LaunchDaemons/j.plist" "no job left where there was none"
again "update, hung and shut down";  updated job; start hangterm yes; start good no; is one "the start after"
again "update, HDMI off";            updated job; printf 'xegfx-hdmi-auto=0\nxegfx-hdmi-go=0\n' >"$W/disk"; start hang off; start good off; is one "the start after"; updated job; start good off; is two "came through"; has no "$V/trial" "no longer on trial"
again "way back cut short, by hand"; updated job; mv "$W/Library/Extensions/A.kext" "$W/gone"; mv "$V/before/1" "$W/Library/Extensions/A.kext"; /bin/bash "$V/back.sh" >/dev/null; is one "after back.sh"; if /bin/bash "$V/back.sh" >/dev/null; then echo "FAIL twice"; bad=1; else echo "ok   a second time: nothing to do"; fi
lo() { local g; g=$(cat "$W/loose" 2>/dev/null); if [ "$g" = "$1" ]; then echo "ok   $2: loose ${1:-not there}"; else echo "FAIL $2: loose '$g', not '$1'"; bad=1; fi; echo 0 >"$W/loose"; }
again "memory without contiguous blocks"; mkdir -p "$V"; rm -f "$V/trial"; start good yes; lo "" "a driver that does not know it"
start good yes; lo 1 "with HDMI"; start hang yes; lo 0 "a start that hangs"; start good not; lo 1 "the start after it"; printf 'xegfx-hdmi-auto=0\nxegfx-hdmi-go=0\n' >"$W/disk"; start good off; lo 1 "HDMI off"
touch "$V/no-loose"; start good off; lo 0 "told not to"; rm "$V/no-loose"; updated job; echo 0 >"$W/loose"; start good off; lo 1 "the first start of an update"; has no "$V/trial" "no longer on trial"
[ $bad = 0 ] && echo "starts: all right" || echo "starts: FAILED"; rm -rf "$W"; exit $bad
