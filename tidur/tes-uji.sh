#!/bin/bash
# uji.sh with a made-up laptop: tes-uji.sh <uji.sh>
set -u; P=$1; W=$(mktemp -d /tmp/tu.XXXXXX); mkdir $W/bin; bad=0; ok() { if eval "$2"; then echo "ok    $1"; else echo "SALAH $1"; bad=1; cat $W/o $W/out.txt; fi; }
m() { cat >$W/bin/$1; chmod 755 $W/bin/$1; }; chmod 777 $W
m ioreg <<X
#!/bin/bash
case "\$*" in *S0ixStandby*) printf '      "Sleep count" = %s\n      "Last residency us" = %s\n      "Last SLP_S0 blockers at halt" = ("CNVI")\n      "PMC page after halt" = <%s>\n' "\$(cat $W/n)" "\$(cat $W/us)" "\$(cat $W/hex)";; esac
X
/usr/bin/python3 -c "
b=bytearray(4096)
for i,v in enumerate((0xb57c0074,0xac7de3ef,0x1fef,0x1100,0x3d1ffaad,0xaaaaa)): b[0xc3c+4*i:0xc40+4*i]=v.to_bytes(4,'little')
print(b.hex(),end='')" >$W/hex
m pmset <<X
#!/bin/bash
case "\$*" in "-g batt") echo "Now drawing from '\$(cat $W/src) Power'";; "relative wake"*) echo "\$3" >>$W/alarm;; sleepnow) [ -e $W/nosleep ] && exit; echo \$((\$(cat $W/n)+1)) >$W/n; echo "\$(cat $W/wifi)/\$(cat $W/bt)" >>$W/slept; if [ "\$(cat $W/\$(cat $W/who))" = off ]; then echo 70123456; else echo 0; fi >$W/us;; esac
X
m networksetup <<X
#!/bin/bash
case "\$1" in -listallhardwareports) printf 'Hardware Port: Wi-Fi\nDevice: en7\n';; -getairportpower) echo "Wi-Fi Power (en7): \$(sed 's/on/On/;s/off/Off/' $W/wifi)";; -setairportpower) echo \$3 >$W/wifi;; esac
X
m osascript <<X
#!/bin/bash
case "\$*" in *"Set"*"State(1); 0"*) [ -e $W/btbad ] || echo on >$W/bt;; *"State(0); 0"*) [ -e $W/btbad ] || echo off >$W/bt;; *) [ -e $W/btnone ] || { grep -q on $W/bt && echo 1 || echo 0; };; esac
X
printf '#!/bin/bash\necho "x -s0ixpmcdump"\n' | m sysctl; printf '#!/bin/bash\nexit 0\n' | m caffeinate; printf '#!/bin/bash\necho BT\n' | m system_profiler
# sudo inside the script drops PATH: hand it the made-up osascript
printf '#!/bin/bash\n[ "$1" = -u ] && shift 2\nexec "$@"\n' | m sudo
go() { echo $1 >$W/wifi; echo $2 >$W/bt; echo $3 >$W/who; echo Battery >$W/src; echo 1 >$W/n; echo 0 >$W/us; rm -f $W/slept $W/alarm; touch $W/bt $W/wifi; chmod 666 $W/wifi $W/bt; run; }
run() { /usr/bin/sudo env SUDO_USER=$USER T_BIN=$W/bin T_SEC=1 T_SET=0 T_WAKE=0 T_OUT=$W/out.txt bash $P >$W/o 2>&1; }
go on off wifi; cat $W/o; cat $W/out.txt | head -20; ok "all four, in order" '[ "$(tr "\n" " " <$W/slept)" = "on/off off/off off/on on/on " ]'
ok "back as they were" '[ "$(cat $W/wifi)/$(cat $W/bt)" = on/off ]'; ok "deep only without Wi-Fi" '[ "$(grep -c DALAM $W/o)" = 2 ] && [ "$(grep -c "belum dalam" $W/o)" = 2 ]'
ok "the words are read right" 'grep -q "latched: b57c0074 ac7de3ef 00001fef 00001100 3d1ffaad 000aaaaa" $W/out.txt'
go off on bt; ok "from the other side" '[ "$(cat $W/wifi)/$(cat $W/bt)" = off/on ] && [ $(wc -l <$W/slept) -eq 4 ]'
touch $W/btbad; go on on wifi; ok "Bluetooth that cannot be changed: two sleeps, and it says so" '[ $(wc -l <$W/slept) -eq 2 ] && grep -q "dilewati" $W/o && [ "$(cat $W/wifi)" = on ]'; rm $W/btbad
touch $W/btnone; go on on wifi; ok "Bluetooth that cannot be read: two sleeps" '[ $(wc -l <$W/slept) -eq 2 ] && [ "$(cat $W/wifi)/$(cat $W/bt)" = on/on ]'; rm $W/btnone
echo AC >$W/src; rm -f $W/slept; run; ok "on the charger: refused" 'grep -q "cabut charger" $W/o && [ ! -e $W/slept ]'
[ $bad = 0 ] && echo "ALL OK"
echo "-- the real Bluetooth call on this Mac:"; osascript -l JavaScript -e "ObjC.import('IOBluetooth'); ObjC.bindFunction('IOBluetoothPreferenceGetControllerPowerState', ['int', []]); ObjC.bindFunction('IOBluetoothPreferenceSetControllerPowerState', ['int', ['int']]); \$.IOBluetoothPreferenceGetControllerPowerState()"; echo "exit $?"
echo "-- the real pmset and networksetup:"; /usr/bin/sudo pmset relative wake 3600; echo "exit $?"; pmset -g sched; /usr/bin/sudo pmset schedule cancelall; networksetup -listallhardwareports | head -8
exit $bad
