#!/bin/bash
# cek-hemat.sh against a pretended T14: every way it can go
cd "$(dirname "$0")"; Q=$PWD/cek-hemat.sh; W=$(mktemp -d /tmp/th.XXXXXX); mkdir -p $W/bin; bad=0
cat > $W/bin/sysctl <<C
#!/bin/bash
W=$W
C
cat >> $W/bin/sysctl <<'C'
p=$(cat $W/power); sc=$(cat $W/scen); off=0; [ -f $W/paneluntil ] && [ $(date +%s) -lt $(cat $W/paneluntil) ] && off=1
if [ "$1" = -n ]; then case $2 in
 debug.xefb_power) echo $p;;
 debug.xefb_power_info) [ $off = 0 ] || echo "READ WITH PANEL OFF" >>$W/viol; st=6; [ $sc = starve ] && [ $((p&16)) != 0 ] && st=e; echo "set x arb 00000000 status ${st}0000000 | rest";;
 debug.xefb_sleep_info) echo "sleep allowed (-xefbsleep) | state 2 downs $(cat $W/downs) ups 2 | last";;
 kern.bootsessionuuid) cat $W/boot;; kern.boottime) echo "{ sec = 1, usec = 2 } x";; *) exit 1;; esac; exit 0; fi
k=${1%%=*} v=${1#*=}
case $k in
 debug.xefb_power) [ $off = 0 ] || { echo busy >&2; exit 1; }
   [ $((v&16)) = 0 ] || [ $sc != hdmi ] || exit 1; [ $((v&8)) = 0 ] || [ $sc != nodmc ] || exit 1
   echo $v >$W/power; echo $v >>$W/log;;
 debug.xefb_panel_test) echo $(($(date +%s)+v)) >$W/paneluntil;; *) exit 1;; esac
C
cat > $W/bin/powermetrics <<C
#!/bin/bash
W=$W
C
cat >> $W/bin/powermetrics <<'C'
sleep 1; p=$(cat $W/power); sc=$(cat $W/scen); w=2.55 c=0.00
if [ $((p&16)) != 0 ]; then case $sc in good|nodmc|starve) w=1.60 c=55.00;; dmc) [ $((p&8)) = 0 ] || { w=1.70; c=48.00; };; both) w=1.70 c=50.00; [ $((p&8)) = 0 ] || w=1.65;; esac; fi
echo "Name  ID  CPU"; echo "WindowServer 1 2"; echo; echo "	Vector 0x71(XHCI): 0.50 interrupts/sec"
echo "Intel energy model derived package power (CPUs+GT+SA): ${w}W"
echo "Package 0 C-state residency: 76.79% (C2: 21.00% C3: 1.99% C6: 3.80% C7: 0.00% C8: $c% C9: 0.00% C10: 0.00% )"
C
printf '#!/bin/bash\n[ "$2" = batt ] && echo "Now drawing from $(cat %s/src)"\n' $W > $W/bin/pmset
printf '#!/bin/bash\nexec sleep 60\n' > $W/bin/caffeinate; printf '#!/bin/bash\nexit 0\n' > $W/bin/ioreg; cp $W/bin/ioreg $W/bin/kmutil
chmod +x $W/bin/*; S=$W/root/Library/XeGfx-G15/t14; mkdir -p $S; printf '#!/bin/bash\n' >$S/power.sh; chmod +x $S/power.sh
export T_BIN=$W/bin T_ROOT=$W/root T_SEC=1 T_SET=0 T_PRE=0; [ "$(uname)" != Darwin ] || export HOMEX=1
new() { echo 229445 >$W/power; echo $1 >$W/scen; echo 2 >$W/downs; echo AAA >$W/boot; echo "Battery Power" >$W/src; : >$W/log; : >$W/viol; rm -f $W/paneluntil $S/hemat $S/bits.lama; echo "229445 1" >$S/bits; }
ok() { if eval "$2"; then echo "ok   $1"; else echo "SALAH $1"; bad=1; tail -5 $W/o; fi; }
run() { bash "$Q" "$@" >$W/o 2>&1; R=$?; }
P() { cat $W/power; }; B() { cat $S/bits; }
new good; run; ok "helps: stays on, nothing saved yet" '[ $R = 0 ] && [ $(P) = 229461 ] && [ "$(B)" = "229445 1" ] && [ -s $S/hemat ] && grep -q simpan $W/o'
ok "  never reads the screen registers with the panel off" '[ ! -s $W/viol ]'
run simpan; ok "  saving before a sleep: refused" '[ $R = 1 ] && [ "$(B)" = "229445 1" ]'
echo 3 >$W/downs; run simpan; ok "  after a sleep: saved, old one kept" '[ $R = 0 ] && [ "$(B)" = "229461 1" ] && [ "$(cat $S/bits.lama)" = "229445 1" ]'
run simpan; ok "  twice: the backup stays the old one" '[ "$(cat $S/bits.lama)" = "229445 1" ]'
run balik; ok "  back" '[ $R = 0 ] && [ $(P) = 229445 ] && [ "$(B)" = "229445 1" ] && [ ! -e $S/hemat ]'
new good; run; echo 3 >$W/downs; echo BBB >$W/boot; run simpan; ok "restarted since: refused" '[ $R = 1 ] && [ "$(B)" = "229445 1" ]'
new none; run; ok "no gain: as before" '[ $R = 0 ] && [ $(P) = 229445 ] && [ ! -e $S/hemat ]'
new dmc; run; ok "only with the firmware: that one" '[ $(P) = 229469 ]'
new both; run; ok "both alike: without the firmware" '[ $(P) = 229461 ]'
new nodmc; run; ok "firmware refused: the first one" '[ $(P) = 229461 ] && grep -q "3 sama.*tidak bisa" $W/o'
new hdmi; run; ok "HDMI in: as before" '[ $R = 0 ] && [ $(P) = 229445 ]'
new starve; run; ok "picture ran dry: not chosen" '[ $(P) = 229445 ] && [ ! -e $S/hemat ]'
new good; echo "AC Power" >$W/src; run; ok "charger in: nothing touched" '[ $R = 1 ] && [ ! -s $W/log ]'
new good; T_SEC=1 T_SET=2 bash "$Q" >$W/o 2>&1 & k=$!; sleep 5; kill -TERM $k; wait $k; ok "stopped halfway: as before" '[ $(P) = 229445 ] && [ ! -e $S/hemat ]'
new good; echo 0 >$W/power; echo 0 >$W/downs; run; ok "from 0: 16" '[ $(P) = 16 ]'
rm -rf $W; [ $bad = 0 ] && echo ALL OK || echo FAILED; exit $bad
