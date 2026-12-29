#!/bin/bash
# blok.sh against a pretended XeGfx; on macOS also with a real launchd job and a real stuck program
cd "$(dirname "$0")"; W=$(mktemp -d /tmp/tb.XXXXXX); bad=0; mkdir -p $W/bin $W/r/Library/XeGfx-G15/t14 $W/r/Library/LaunchDaemons
cat >$W/bin/sysctl <<C
#!/bin/bash
S=$W/s
C
cat >>$W/bin/sysctl <<'C'
if [ "$1" = -n ]; then f=$S/${2#debug.xegfx_vm_}; [ -f $f ] || exit 1; cat $f; else k=${1%%=*}; f=$S/${k#debug.xegfx_vm_}; [ -f $f ] && [ ! -f $S/no ] || exit 1; echo ${1#*=} >$f; fi
C
printf '#!/bin/bash\ncat %s/ws 2>/dev/null\n' $W >$W/bin/pgrep
chmod +x $W/bin/*; export T_HOT=50 T_BIN=$W/bin T_ROOT=$W/r T_STEP=0.1; D=$W/r/Library/XeGfx-G15/t14; L=$W/r/Library/LaunchDaemons/local.t14.blok.plist
new() { rm -rf $W/s; mkdir $W/s; echo 16 >$W/s/chunk; echo 1 >$W/s/stretch; echo 256 >$W/s/kpages; echo 1 >$W/s/debug.xeaccelfb; echo 500 >$W/s/debug.xeaccel_iop_ok; echo 174 >$W/ws; rm -f $D/blok.log; }
v() { echo $(cat $W/s/chunk $W/s/stretch $W/s/kpages 2>/dev/null); }; run() { bash ./blok.sh "$@" >$W/o 2>&1; R=$?; }
ok() { if eval "$2"; then echo "ok   $1"; else echo "SALAH $1"; cat $W/o; bad=1; fi; }
new; run; ok "off, start job made" '[ $R = 0 ] && [ "$(v)" = "0 0 0" ] && [ -f $L ] && [ -x $D/blok-start.sh ] && [ "$(cat $D/blok.lama)" = "16 1 256" ] && [ ! -e $L.baru ]'
run; ok "twice: the old values stay known" '[ $R = 0 ] && [ "$(cat $D/blok.lama)" = "16 1 256" ]'
new; bash $D/blok-start.sh; ok "a start: off once the desktop has drawn for a while" '[ "$(v)" = "0 0 0" ] && grep -q "16 1 256 -> 0 0 0" $D/blok.log'
new; rm $W/ws; bash $D/blok-start.sh & q=$!; sleep 5; ok "a start: nothing is touched before the desktop" '[ "$(v)" = "16 1 256" ]'; echo 174 >$W/ws; sleep 1; ok "  nor right when it appears" '[ "$(v)" = "16 1 256" ]'
echo 200 >$W/ws; sleep 1.2; ok "  nor when WindowServer starts over" '[ "$(v)" = "16 1 256" ]'; wait $q; ok "  then off" '[ "$(v)" = "0 0 0" ]'
new; echo 0 >$W/s/debug.xeaccelfb; bash $D/blok-start.sh & q=$!; sleep 5; ok "a start without acceleration: untouched" '[ "$(v)" = "16 1 256" ]'; kill $q
new; run; run balik; ok "back: as it was, no job" '[ $R = 0 ] && [ "$(v)" = "16 1 256" ] && [ ! -e $L ] && [ ! -e $D/blok-start.sh ] && [ ! -e $D/blok.lama ]'
new; : >$W/s/no; run; ok "refused: nothing changed" '[ $R = 1 ] && [ "$(v)" = "16 1 256" ] && [ ! -e $L ]'
rm $W/s/*; run; ok "no XeGfx: nothing changed" '[ $R = 1 ] && [ ! -e $L ]'
new; run cek; ok "look only" '[ $R = 0 ] && [ "$(v)" = "16 1 256" ] && [ ! -e $L ]'
if [ "$(uname)" = Darwin ]; then
  printf 'int main(){volatile long x=0;for(;;)x++;}' >$W/m.c; mkdir $W/a; clang -o $W/a/Spotlight $W/m.c; cp $W/a/Spotlight $W/a/other; $W/a/Spotlight & p=$!; $W/a/other & q=$!; sleep 90; ps -axo pid=,%cpu=,time=,comm= | grep "$W/a"
  new; run; sleep 1; ok "stuck Spotlight closed, another busy program left alone" '! kill -0 $p 2>/dev/null && kill -0 $q 2>/dev/null'; cat $W/o; kill $q
  new; launchctl bootstrap system $L && sleep 60; ok "real launchd job turns them off" '[ "$(v)" = "0 0 0" ]'; launchctl print system/local.t14.blok | grep -E "state|last exit"
  run balik; ok "back: launchd job gone" '! launchctl print system/local.t14.blok >/dev/null 2>&1 && [ "$(v)" = "16 1 256" ]'
fi
rm -rf $W; [ $bad = 0 ] && echo ALL OK || echo FAILED; exit $bad
