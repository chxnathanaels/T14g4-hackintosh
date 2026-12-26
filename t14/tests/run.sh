#!/bin/bash
# tests of t14.sh against a pretend Mac: run.sh <config.plist of the T14 on XeGfx>
set -u; H=$(cd "$(dirname "$0")" && pwd); CFG=$1; W=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/t14t.XXXXXX")" && pwd -P); FAIL=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; FAIL=1; fi; }
new() { # a fresh Mac
  M=$W/m$RANDOM$RANDOM; export ST=$M/st T14_ROOT=$M/root OC=$M/oc T14_BIN=$H/bin; unset NO_PSR NO_QGV NO_PM STARVE PANEL_ERR
  mkdir -p "$ST" "$M/root/Library/Extensions" "$M/root/Library/LaunchDaemons" "$M/root/Library/XeGfx-G15" "$M/root/Library/GPUBundles/nvmtl-xe" "$OC/Kexts/S0ixStandby.kext" "$M/pack"
  echo old >"$OC/Kexts/S0ixStandby.kext/v"; mkdir "$M/root/Library/Extensions/LatSOFAudio.kext"; echo old >"$M/root/Library/Extensions/LatSOFAudio.kext/v"
  cp "$CFG" "$OC/config.plist"; cp "$CFG" "$M/config.orig"
  echo "-v -xegfxteste xegfxboot=1" >"$ST/kern.bootargs"; echo 0 >"$ST/debug.xefb_power"; echo 0 >"$ST/debug.xegfx_pm"; echo 90 >"$ST/debug.xeaccel_iop_ok"; : >"$ST/log"
  mkdir -p "$M/pack/XeGfx-0.3.0" "$M/pack/extras/LatSOFAudio.kext" "$M/pack/extras/S0ixStandby.kext"; echo new >"$M/pack/extras/LatSOFAudio.kext/v"; echo new >"$M/pack/extras/S0ixStandby.kext/v"
  cp "$H/../t14.sh" "$M/pack/"; printf '#!/bin/bash\necho "$1" >>"$ST/log"\n[ "$1" = "${INST_FAIL:-}" ] && { echo "falhou"; exit 1; }\n[ "$1" = instalar ] && echo "Instalado. Reinicie para usar a versao nova."\nexit 0\n' >"$M/pack/XeGfx-0.3.0/instalar.sh"
  (cd "$M/pack" && find . -type f ! -name SHA256SUMS | xargs shasum -a 256 >SHA256SUMS); }
t() { bash "$M/pack/t14.sh" "$@"; }
args() { python3 -c "import plistlib,sys; print(plistlib.load(open(sys.argv[1],'rb'))['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']['boot-args'])" "$1"; }
rest() { python3 -c "import plistlib,sys
a,b=[plistlib.load(open(f,'rb')) for f in sys.argv[1:3]]
for p in (a,b): p['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82'].pop('boot-args')
sys.exit(a!=b)" "$1" "$2"; }
L() { grep -c "$1" "$ST/log"; }
v() { cat "$1/v" 2>/dev/null; }

if [ -x /usr/libexec/PlistBuddy ]; then
  new; O=$(t install 2>&1); echo "$O" | sed 's/^/     | /'
  ok "install: finishes" 'echo "$O" | grep -q "^DONE. Restart now"'
  ok "  only the boot arguments changed in the config" 'rest "$M/config.orig" "$OC/config.plist"'
  ok "  right boot arguments" '[ "$(args "$OC/config.plist")" = "$(args "$M/config.orig" | sed "s/ -s0ixdbg//; s/ -s0ixpcidump//") s0ixd3skip=a76d,51fc -xefbsleep xegfxboost=1500" ]'
  ok "  sleep helper and mic driver are the new ones" '[ "$(v "$OC/Kexts/S0ixStandby.kext")$(v "$T14_ROOT/Library/Extensions/LatSOFAudio.kext")" = newnew ]'
  ok "  the old ones are saved" '[ "$(v "$T14_ROOT/Library/XeGfx-G15/t14/before/S0ixStandby.kext")$(v "$T14_ROOT/Library/XeGfx-G15/t14/before/LatSOFAudio.kext")" = oldold ] && cmp -s "$M/config.orig" "$T14_ROOT/Library/XeGfx-G15/t14/before/config.plist"'
  ok "  trial before the install, logger file, sleep settings" '[ "$(grep -n "ensaio\|instalar" "$ST/log" | cut -d: -f2 | tr "\n" ,)" = "ensaio,instalar," ] && [ -f "$T14_ROOT/Library/XeGfx-G15/sem-sonda" ] && [ $(L "pmset -a [a-z]* 0") = 5 ]'
  A1=$(args "$OC/config.plist"); O=$(t install 2>&1)
  ok "install twice: same arguments, the first copy is kept" '[ "$(args "$OC/config.plist")" = "$A1" ] && cmp -s "$M/config.orig" "$T14_ROOT/Library/XeGfx-G15/t14/before/config.plist"'
  O=$(t undo 2>&1); ok "undo: config and sleep helper as before" 'cmp -s "$M/config.orig" "$OC/config.plist" && [ "$(v "$OC/Kexts/S0ixStandby.kext")" = old ] && [ ! -f "$T14_ROOT/Library/XeGfx-G15/sem-sonda" ]'
  for w in ensaio instalar; do new; O=$(INST_FAIL=$w t install 2>&1); ok "XeGfx's $w fails: config, sleep helper and mic driver untouched" 'echo "$O" | grep -q STOPPED && cmp -s "$M/config.orig" "$OC/config.plist" && [ "$(v "$OC/Kexts/S0ixStandby.kext")$(v "$T14_ROOT/Library/Extensions/LatSOFAudio.kext")" = oldold ]'; done
  new; echo x >>"$M/pack/extras/S0ixStandby.kext/v"; O=$(t install 2>&1); ok "damaged download: stops before anything" 'echo "$O" | grep -q "damaged" && cmp -s "$M/config.orig" "$OC/config.plist" && [ $(L ensaio) = 0 ]'
  new; plutil -replace "NVRAM.Add.7C436110-AB2A-4BBB-A880-FE41995C9F82.boot-args" -string "keepsyms=1 -allow3d" "$OC/config.plist"; cp "$OC/config.plist" "$M/config.orig"; O=$(t install 2>&1); ok "a WEX config: stops, nothing changed" 'echo "$O" | grep -q "not set for XeGfx" && cmp -s "$M/config.orig" "$OC/config.plist" && [ $(L ensaio) = 0 ]'
  new; xattr -r -w com.apple.quarantine "0081;00000000;Safari;" "$M/pack"; hdiutil create -quiet -size 64m -fs "MS-DOS FAT32" -volname T14EFI "$M/efi.dmg"; mkdir "$M/efi"
  hdiutil attach -quiet -nobrowse -mountpoint "$M/efi" "$M/efi.dmg" && cp -R "$OC" "$M/efi/OC" && OC=$M/efi/OC
  cp -R "$M/pack/extras/S0ixStandby.kext" "$M/efi/plain"; ok "(the test disk is FAT and a plain copy leaves ._ files on it)" 'mount | grep -F "$M/efi" | grep -q msdos && [ -n "$(find "$M/efi/plain" -name "._*")" ]'
  O=$(t install 2>&1)
  ok "EFI on FAT, files with Safari's mark: installs" 'echo "$O" | grep -q "^DONE" && [ "$(v "$OC/Kexts/S0ixStandby.kext")" = new ]'
  ok "  no ._ files in the sleep helper" '[ -z "$(find "$OC/Kexts/S0ixStandby.kext" -name "._*")" ]'
  O=$(t undo 2>&1); ok "  and back" 'cmp -s "$M/config.orig" "$OC/config.plist" && [ "$(v "$OC/Kexts/S0ixStandby.kext")" = old ]'
  hdiutil detach -quiet -force "$M/efi"
  new; rm -r "$T14_ROOT/Library/Extensions/LatSOFAudio.kext"; O=$(t install 2>&1); ok "no mic driver installed: skipped" 'echo "$O" | grep -q "^DONE" && [ ! -e "$T14_ROOT/Library/Extensions/LatSOFAudio.kext" ]'
fi
enter() { local i; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do echo; done; }
B() { cat "$T14_ROOT/Library/XeGfx-G15/t14/bits" 2>/dev/null; }
new; O=$(enter | t test 2>&1); echo "$O" | sed 's/^/     | /'
ok "test, all fine: every setting" '[ "$(B)" = "249949 1" ] && [ "$(cat "$ST/debug.xefb_power")" = 249949 ] && [ "$(cat "$ST/debug.xegfx_pm")" = 1 ]'
ok "  steps in order" '[ "$(grep "xefb_power=" "$ST/log" | cut -d= -f2 | tr "\n" " ")" = "0 69 4165 20573 249949 " ]'
for i in 1 2 3 4 5 6 7 8 9 10; do [ -s "$T14_ROOT/Library/XeGfx-G15/t14/live.txt" ] && break; /bin/sleep 1; done
ok "  the log for the sleep test is there" '[ -s "$T14_ROOT/Library/XeGfx-G15/t14/live.txt" ] && grep -q "downs 1 ups 1" "$T14_ROOT/Library/XeGfx-G15/t14/live.txt"'
ok "  before and now at the end" 'echo "$O" | grep -q "before: processor 3.21 W, whole laptop 6.0 W" && echo "$O" | grep -q "now:    processor 3.21 W"'
ok "  watts of both kinds" 'echo "$O" | grep -q "processor 3.21 W, whole laptop 6.0 W, idle: C2: 9.50%"'
/bin/sleep 8; ok "  the safety timers did not fire" '[ $(L REBOOT) = 0 ]'
new; export NO_PSR=3; O=$(enter | t test 2>&1); ok "panel without self refresh: steps 2 and 3 left out, sleep settings kept" '[ "$(B)" = "229445 1" ] && echo "$O" | grep -q "skipped, it needs step 2" && echo "$O" | grep -q "err 3"'
new; export NO_QGV=1; O=$(enter | t test 2>&1); ok "memory speed part refused: the rest goes on" '[ "$(B)" = "249885 1" ]'
new; export STARVE=4096; O=$(enter | t test 2>&1); ok "the screen runs out of data with step 2: that step goes back" '[ "$(B)" = "229445 1" ] && echo "$O" | grep -q "ran out of data"'
new; export PANEL_ERR=5; O=$(enter | t test 2>&1); ok "screen back but with an error: no screen-off in sleep" '[ "$(B)" = "20573 1" ]'
new; export NO_PM=1; O=$(enter | t test 2>&1); ok "GPU part refused: the rest is kept" '[ "$(B)" = "249949 0" ]'
new; echo "1 1 1 0" >"$ST/starts"; O=$(enter | t test 2>&1); ok "start not confirmed yet: waits for it, then goes on" 'echo "$O" | grep -q "still checking this start" && [ "$(B)" = "249949 1" ] && [ "$(cat "$ST/starts")" = 0 ]'
new; O=$(enter | t test 2>&1); ok "start confirmed: no waiting" '! echo "$O" | grep -q "still checking"'
if [ -n "${SLOW:-}" ]; then
  new; O=$( (echo; echo; /bin/sleep 60) | t test 2>&1 & p=$!; /bin/sleep 48; cat "$ST/debug.xefb_power" >"$M/mid"; wait $p); ok "no answer: the step goes back" 'echo "$O" | grep -q "Went back to how it was"'
fi
new; mkdir -p "$T14_ROOT/Library/XeGfx-G15/t14"; O=$(t keep 2>&1); ok "keep before a test: refuses" 'echo "$O" | grep -q "run the test first" && [ ! -f "$T14_ROOT/Library/LaunchDaemons/local.t14.power.plist" ]'
if [ -x /usr/bin/plutil ]; then
  echo "249949 1" >"$T14_ROOT/Library/XeGfx-G15/t14/bits"; O=$(t keep 2>&1); D=$T14_ROOT/Library/XeGfx-G15/t14
  ok "keep: start file valid, on now" 'echo "$O" | grep -q "^DONE" && plutil -lint -s "$T14_ROOT/Library/LaunchDaemons/local.t14.power.plist" && [ "$(cat "$ST/debug.xefb_power")" = 249949 ]'
  sed "s#/Library/XeGfx-G15/t14#$D#; s#^export PATH=#export PATH=$H/bin:#" "$D/power.sh" >"$M/p.sh"; echo 0 >"$ST/debug.xefb_power"; echo 0 >"$ST/debug.xegfx_pm"
  bash "$M/p.sh"; ok "at start: settings on, nothing left pending" '[ "$(cat "$ST/debug.xefb_power")" = 249949 ] && [ "$(cat "$ST/debug.xegfx_pm")" = 1 ] && [ ! -f "$D/pending" ]'
  echo 0 >"$ST/debug.xefb_power"; touch "$D/pending"; bash "$M/p.sh"; ok "after a start that was cut off: left off once" '[ "$(cat "$ST/debug.xefb_power")" = 0 ] && [ ! -f "$D/pending" ]'
  bash "$M/p.sh"; ok "  and on again the time after" '[ "$(cat "$ST/debug.xefb_power")" = 249949 ]'
  echo 0 >"$ST/debug.xefb_power"; bash "$M/p.sh" & p=$!; /bin/sleep 3; kill -TERM $p; wait $p; ok "a normal shutdown in those two minutes does not count as cut off" '[ ! -f "$D/pending" ]'
  echo "-v" >"$ST/kern.bootargs"; echo 0 >"$ST/debug.xefb_power"; bash "$M/p.sh"; ok "on WEX: does nothing" '[ "$(cat "$ST/debug.xefb_power")" = 0 ]'
  O=$(t off 2>&1); ok "off: file gone, settings 0" '[ ! -f "$T14_ROOT/Library/LaunchDaemons/local.t14.power.plist" ] && [ "$(cat "$ST/debug.xefb_power")" = 0 ]'
fi
O=$(SUDO_USER=nobodyhere t report 2>&1); echo "$O" | sed 's/^/     | /'
ok "report: the summary reads the numbers" 'echo "$O" | grep -q "Last sleep: 5 min 12 s" && echo "$O" | grep -q "fully asleep: 98%" && echo "$O" | grep -q "S0i2.0 301.120s" && echo "$O" | grep -q "HDA_PGD0, CNVI" && echo "$O" | grep -q "17:05:12 LID"'
[ $FAIL = 0 ] && echo "all ok" || echo "FAILED"; exit $FAIL
