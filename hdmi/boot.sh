#!/bin/bash
# Started by launchd at every start, about a second before XeGfx's display driver, which waits up to 3 seconds for the word from
# here (xegfx-hdmi-go in NVRAM's copy in memory) before it makes the HDMI port next to the panel. This script does not touch the
# port, the display driver or WindowServer.
# The disk decides: "pending" is written there first and goes away when the desktop has come up. Still there at the next start, it
# means that a start with the port did not come through: then this and all later starts are without it, until it is turned on again.
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
D=${T_ROOT:-}/Library/XeGfx-G15/hdmi; L=$D/boot.log
say() { echo "$(date '+%F %T') $*" >>"$L"; }
no() { nvram xegfx-hdmi-go=no; nvram xegfx-hdmi-auto=0; }    # not nvram -s: that would also store XeGfx's own count of unfinished starts
val() { sysctl -n "$1" 2>/dev/null; }
[ -e "$D/failed" ] && { no; exit 0; }
if [ -e "$D/pending" ]; then no; mv "$D/pending" "$D/failed"; say "the last start with HDMI did not come through: off from now on"; sync; exit 0; fi
{ date '+%F %T' >"$D/pending"; } 2>/dev/null && sync && [ -s "$D/pending" ] || { no; exit 0; }
nvram "xegfx-hdmi-go=$(date +%s)" || { mv "$D/pending" "$D/pending.unused"; exit 0; }
[ ! -f "$L" ] || [ "$(wc -c <"$L")" -lt 60000 ] || mv "$L" "$L.old"
say "yes"
through() { nvram xegfx-hdmi-go=0; mv "$D/pending" "$D/pending.last"; say "$*"; sync; exit 0; }
good=0
# launchd says so before a normal restart; a start that hangs and is switched off never gets here
trap '[ "$good" -ge 1 ] && through "restarted or shut down normally, state $(val debug.xefb_hdmi)"; exit 0' TERM
ws0=
while :; do
  sleep "${T_STEP:-2}"
  ws=$(pgrep -x WindowServer | head -1); s=$(val debug.xefb_hdmi); q=$(val debug.xeaccel_iop_ok)
  if [ -n "$ws" ] && [ "$ws" = "$ws0" ] && [ "$(val debug.xeaccelfb)" = 1 ] && [ "${q:-0}" -ge 30 ]; then good=$((good + 1)); else good=0; fi
  ws0=$ws
  [ "$good" -lt 20 ] || through "the desktop is up, state ${s:-none}"     # the same WindowServer, drawing, for 40 seconds
done
