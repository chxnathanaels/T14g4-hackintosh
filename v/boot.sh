#!/bin/bash
# Started by launchd at every start, about a second before XeGfx's display driver, which waits up to 3 seconds for the word from
# here (xegfx-hdmi-go in NVRAM's copy in memory) before it makes the HDMI port next to the panel. It does not touch the port, the
# display driver or WindowServer.
# The disk decides: "pending" is written there first and goes away when the desktop has come up. Still there at the next start, the
# last one did not come through. Then, if it was the first with a new version ("trial"), the version from before goes back and the
# Mac restarts; else HDMI stays off until it is turned on again.
export LC_ALL=C PATH=${T_BIN:+$T_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
X=${T_ROOT:-}/Library/XeGfx-G15; D=$X/hdmi; V=$X/t14; L=$D/boot.log
say() { echo "$(date '+%F %T') $*" >>"$L"; }
no() { nvram xegfx-hdmi-go=no; nvram xegfx-hdmi-auto=0; }    # not nvram -s: that would also store XeGfx's own count of unfinished starts
val() { sysctl -n "$1" 2>/dev/null; }
nv() { nvram "$1" 2>/dev/null | awk '{ print $2 }'; }
# Picture memory without physically contiguous blocks. macOS has to search its memory for such a block and moves other pages out of
# its way; a kernel panic of this laptop (30 December) looks like the ones that others had only with those requests. Set when the
# desktop is up, so a start never depends on it. A file "no-loose" next to "build" leaves it as the driver has it.
loose() {
  [ ! -e "$V/no-loose" ] && [ "$(val debug.xegfx_vm_loose)" = 0 ] || return 0
  sysctl debug.xegfx_vm_loose=1 >/dev/null 2>&1; say "picture memory without contiguous blocks: $(val debug.xegfx_vm_loose)"
}
good=0
# the same WindowServer, drawing, for 40 seconds. up <looks at most, 0 = no limit>
up() {
  local ws ws0= q n=0
  while [ "$1" = 0 ] || [ $((n += 1)) -le "$1" ]; do
    sleep "${T_STEP:-2}"
    ws=$(pgrep -x WindowServer | head -1); q=$(val debug.xeaccel_iop_ok)
    if [ -n "$ws" ] && [ "$ws" = "$ws0" ] && [ "$(val debug.xeaccelfb)" = 1 ] && [ "${q:-0}" -ge 30 ]; then good=$((good + 1)); else good=0; fi
    ws0=$ws; [ "$good" -lt 20 ] || return 0
  done; return 1
}
trial=; [ ! -e "$V/trial" ] || trial=1
if [ -e "$D/pending" ] && [ -n "$trial" ]; then
  nvram xegfx-hdmi-go=no; say "the first start with the new version did not come through: the one from before goes back"; sync
  cp "$L" "$V/boot.log" 2>/dev/null                           # the folder of this log is one of the things that go back
  if /bin/bash "$V/back.sh" >>"$V/boot.log" 2>&1; then
    # the version from before has nothing to do with these unfinished starts
    sleep "${T_STEP:-6}"; nvram xegfx-boot-starts=%00; nvram xeintelfb-starts=%00; nvram -s; sync
    shutdown -r now; sleep "${T_STEP:-40}"; reboot -q
  fi
  exit 0
fi
hdmi=; [ -e "$D/failed" ] || [ "$(nv xegfx-hdmi-auto)" != 1 ] || hdmi=1
# the very first start on this system goes without the HDMI port, one new thing at a time. Once its desktop is up, HDMI is on from the next start
if [ -e "$D/first" ]; then
  nvram xegfx-hdmi-go=no; say "first start on this system, without HDMI"; sync
  if up 150; then nvram xegfx-hdmi-go=0; nvram xegfx-hdmi-auto=1; mv "$D/first" "$D/first.done"; say "the desktop is up; HDMI from the next start on"; loose; sync; fi; exit 0
fi
if [ -e "$D/pending" ]; then no; mv "$D/pending" "$D/failed"; say "the last start with HDMI did not come through: off from now on"; sync; up 150 && loose; exit 0; fi
[ -n "$hdmi$trial" ] || { no; up 150 && loose; exit 0; }
{ date '+%F %T' >"$D/pending"; } 2>/dev/null && sync && [ -s "$D/pending" ] || { no; exit 0; }
if [ -n "$hdmi" ]; then nvram "xegfx-hdmi-go=$(date +%s)" || { [ -n "$trial" ] || { mv "$D/pending" "$D/pending.unused"; exit 0; }; }; else no; fi
[ ! -f "$L" ] || [ "$(wc -c <"$L")" -lt 60000 ] || mv "$L" "$L.old"
say "yes${trial:+, first start with the new version}${hdmi:+, with HDMI}"
through() {
  nvram xegfx-hdmi-go=0; [ -z "$trial" ] || mv "$V/trial" "$V/trial.passed"; mv "$D/pending" "$D/pending.last"; say "$*"; sync; exit 0
}
# launchd says so before a normal restart; a start that hangs and is switched off never gets here
trap '[ "$good" -ge 1 ] && through "restarted or shut down normally, state $(val debug.xefb_hdmi)"; exit 0' TERM
up 0; trap - TERM; s=$(val debug.xefb_hdmi); loose
[ -z "$trial" ] || sleep "${T_STEP:-10}"                      # still on trial while the driver changes over
through "the desktop is up, state ${s:-none}"
