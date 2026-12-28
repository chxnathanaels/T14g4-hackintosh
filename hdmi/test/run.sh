#!/bin/bash
# Whole sequences of starts with the real boot.sh and the real rule of the driver. NVRAM has two copies, in memory and stored; a
# start that hangs loses what was not stored, or not: both are tried. run.sh <folder with xifb_go.h>
set -u
H=$(cd "$(dirname "$0")/.." && pwd); W=$(mktemp -d); mkdir -p "$W/bin" "$W/Library/XeGfx-G15/hdmi"; D=$W/Library/XeGfx-G15/hdmi; bad=0
c++ -std=c++17 -O1 -I"$1" "$H/test/drv.cpp" -o "$W/drv" || exit 1
cat >"$W/bin/nvram" <<X
#!/bin/bash
k=\${1%%=*}; { grep -v "^\$k=" "$W/mem"; echo "\$1"; } >"$W/mem.n.\$\$"; mv "$W/mem.n.\$\$" "$W/mem"
X
cat >"$W/bin/sysctl" <<X
#!/bin/bash
[ -e "$W/hung" ] && { [ "\$2" = debug.xeaccelfb ] && echo 0; exit 0; }
case "\$2" in debug.xeaccelfb) echo 1;; debug.xefb_hdmi) echo 2;; debug.xeaccel_iop_ok) echo 500;; esac
X
printf '#!/bin/bash\necho 174\n' >"$W/bin/pgrep"; chmod +x "$W"/bin/*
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
[ $bad = 0 ] && echo "starts: all right" || echo "starts: FAILED"; rm -rf "$W"; exit $bad
