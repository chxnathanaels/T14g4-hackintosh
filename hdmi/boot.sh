#!/bin/bash
# Started by launchd at every start: makes the HDMI port a second screen before anybody logs in. A start that crashes within
# two minutes of it is counted on the disk first; after two in a row it stays off until "XeGfx HDMI" turns it on again.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
D=/Library/XeGfx-G15/hdmi; L=$D/boot.log
say() { echo "$(date '+%F %T') $*" >>"$L"; }
st() { sysctl -n debug.xefb_hdmi 2>/dev/null; }
[ ! -f "$L" ] || [ "$(stat -f %z "$L")" -lt 60000 ] || mv "$L" "$L.old"
[ -n "$(st)" ] || { say "the HDMI driver is not running this time"; exit 0; }
n=$(cat "$D/tries" 2>/dev/null); case "$n" in 0|1|2) ;; *) n=0;; esac
[ "$n" -lt 2 ] || { say "off: the last two starts with it did not last two minutes"; exit 0; }
echo $((n + 1)) >"$D/tries"; sync; sleep 0.3
sysctl debug.xefb_hdmi=1 >/dev/null 2>&1; say "made, state $(st), try $((n + 1))"
# WindowServer opens the screens there are when it starts. If it was faster, it starts once more, but only while the login
# window is all there is
up=0
for i in $(seq 1 120); do
  s=$(st); [ "$s" -lt 2 ] || break
  if pgrep -x WindowServer >/dev/null; then up=$((up + 1)); fi
  if [ "$up" = 16 ]; then
    u=$(stat -f %Su /dev/console)
    if [ "$u" = root ]; then say "WindowServer was faster: once more, at the login window"; killall -9 WindowServer; else say "WindowServer was faster and $u is logged in: HDMI has to wait for the next start"; break; fi
  fi
  sleep 0.5
done
say "state $(st)"; sleep 120; echo 0 >"$D/tries"; sync; say "still up after two minutes, state $(st)"
