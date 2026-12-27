#!/bin/bash
# Started by launchd at every start: makes the HDMI port a second screen before anybody logs in. A start that crashes within
# two minutes of it is counted on the disk first; after two in a row it stays off until "XeGfx HDMI" turns it on again.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
D=/Library/XeGfx-G15/hdmi; L=$D/boot.log
say() { echo "$(date '+%F %T') $*" >>"$L"; }
st() { sysctl -n debug.xefb_hdmi 2>/dev/null; }
age() { ps -o etime= -p "$(pgrep -x WindowServer | head -1)" 2>/dev/null | awk '{n=split($1,a,/[-:]/); s=0; for(i=1;i<=n;i++) s=s*60+a[i]; print s}'; }   # seconds WindowServer has run
[ ! -f "$L" ] || [ "$(stat -f %z "$L")" -lt 60000 ] || mv "$L" "$L.old"
n=$(cat "$D/tries" 2>/dev/null); case "$n" in 0|1|2) ;; *) n=0;; esac
[ "$n" -lt 2 ] || { say "off: the last two starts with it did not last two minutes"; exit 0; }
# launchd starts this before the graphics drivers are there: wait for them, up to two minutes
w=0; while [ -z "$(st)" ]; do w=$((w + 1)); [ "$w" -lt 1200 ] || { say "the HDMI driver is not running this time"; exit 0; }; sleep 0.1; done
# and until the accelerator has seen the built-in screen, so that one stays the first
ready() { local h; h=$(sysctl -n debug.xeaccel_heads_published 2>/dev/null); [ $((${h:-0} & 16)) != 0 ] && ioreg -rc XeGfxIntelFramebuffer -d1 -w0 2>/dev/null | grep -q 'class XeGfxIntelFramebuffer.*, registered'; }
r=0; until ready; do r=$((r + 1)); [ "$r" -lt 600 ] || { say "the built-in screen never got ready: no HDMI this time"; exit 0; }; sleep 0.1; done
[ "$(st)" = 0 ] || { say "already made, state $(st)"; exit 0; }
trap 'echo 0 >"$D/tries"; sync; say "restarted or shut down normally, state $(st)"; exit 0' TERM   # launchd says so; a crash does not
echo $((n + 1)) >"$D/tries"; sync
lim=16; ! pgrep -x WindowServer >/dev/null || lim=8
sysctl debug.xefb_hdmi=1 >/dev/null 2>&1; say "made, state $(st), try $((n + 1)), waited $w+$r, WindowServer $([ $lim = 8 ] && echo "was up for $(age) s" || echo "not up yet")"
# WindowServer opens the screens there are when it starts. If it was faster, it starts once more, but only while nothing can
# be lost: at the login window, or within its first 20 seconds
up=0; done1=
for i in $(seq 1 240); do
  s=$(st); [ "${s:-0}" -lt 2 ] || break
  if pgrep -x WindowServer >/dev/null; then up=$((up + 1)); fi
  if [ -z "$done1" ] && [ "$up" -ge "$lim" ]; then
    done1=1                                       # never a second time
    u=$(stat -f %Su /dev/console); a=$(age)
    if [ "$u" = root ] || [ "${a:-99}" -lt 20 ]; then say "WindowServer was faster ($u, $a s): once more"; killall -9 WindowServer; else say "WindowServer was faster and $u is logged in: HDMI has to wait for the next start"; break; fi
  fi
  sleep 0.25
done
say "state $(st)"; sleep 120 & wait $!; echo 0 >"$D/tries"; sync; say "still up after two minutes, state $(st)"
