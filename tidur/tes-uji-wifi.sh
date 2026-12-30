#!/bin/bash
# uji-wifi.sh with a made-up laptop
set -u; P=$1; W=$(mktemp -d /tmp/tw.XXXXXX); mkdir $W/bin; bad=0; ok() { if eval "$2"; then echo "ok    $1"; else echo "SALAH $1"; bad=1; cat $W/o $W/out.txt; fi; }
m() { cat >$W/bin/$1; chmod 755 $W/bin/$1; }; chmod 777 $W
m ioreg <<X
#!/bin/bash
printf '      "Sleep count" = %s\n      "Last residency us" = %s\n      "PMC page after halt" = <00>\n' "\$(cat $W/n)" "\$(cat $W/us)"
X
# the chip of the idea: deep only if it was not connected when it was stopped
m pmset <<X
#!/bin/bash
case "\$*" in "-g batt") echo "Now drawing from '\$(cat $W/src) Power'";; sleepnow) echo \$((\$(cat $W/n)+1)) >$W/n; [ "\$(cat $W/link)" = active ] && echo bad >$W/chip; echo "\$(cat $W/wifi)/\$(cat $W/link)/\$(cat $W/chip)" >>$W/slept; if [ "\$(cat $W/chip)" = clean ]; then echo 70123456; else echo 0; fi >$W/us;; esac
X
m networksetup <<X
#!/bin/bash
case "\$1" in -listallhardwareports) printf 'Hardware Port: Wi-Fi\nDevice: en7\n';; -getairportpower) echo "Wi-Fi Power (en7): \$(sed 's/on/On/;s/off/Off/' $W/wifi)";;
-setairportpower) echo \$3 >$W/wifi; if [ \$3 = off ]; then [ "\$(cat $W/link)" = active ] && echo bad >$W/chip; echo inactive >$W/link; else echo clean >$W/chip; echo 3 >$W/join; fi;; esac
X
m ifconfig <<X
#!/bin/bash
[ "\$(cat $W/wifi)" = on ] && [ "\$(cat $W/link)" = inactive ] && [ ! -e $W/nojoin ] && [ -s $W/join ] && { j=\$(cat $W/join); if [ \$j -le 0 ]; then echo active >$W/link; : >$W/join; else echo \$((j-1)) >$W/join; fi; }
echo "en7: flags"; echo "	status: \$(cat $W/link)"
X
m osascript <<X
#!/bin/bash
[ -e $W/noleave ] || { echo inactive >$W/link; echo clean >$W/chip; : >$W/join; }
X
printf '#!/bin/bash\necho "x -s0ixpmcdump"\n' | m sysctl; printf '#!/bin/bash\nexit 0\n' | m caffeinate; printf '#!/bin/bash\n[ "$1" = -u ] && shift 2\nexec "$@"\n' | m sudo
run() { /usr/bin/sudo env SUDO_USER=$USER T_BIN=$W/bin T_SEC=1 T_SET=0 T_SET2=0 T_FRESH=0 T_WAKE=0 T_STEP=0.1 T_TICK=0.05 T_JOIN=10 T_OUT=$W/out.txt bash $P >$W/o 2>&1; }
go() { echo on >$W/wifi; echo active >$W/link; echo bad >$W/chip; : >$W/join; echo Battery >$W/src; echo 1 >$W/n; echo 0 >$W/us; rm -f $W/slept; chmod 666 $W/wifi $W/link $W/chip $W/join; run; }
go; cat $W/o; ok "the four sleeps" '[ "$(tr "\n" " " <$W/slept)" = "on/active/bad off/inactive/clean on/inactive/clean on/active/bad " ]'; ok "says which were deep" '[ "$(grep -c DALAM $W/o)" = 2 ] && grep -q "== left-then-off" $W/out.txt'; ok "Wi-Fi is on at the end" '[ $(cat $W/wifi) = on ]'
touch $W/noleave; go; ok "a connection that cannot be dropped is told apart" 'grep -q "== not-left-then-off" $W/out.txt && [ $(wc -l <$W/slept) -eq 4 ]'; rm $W/noleave
touch $W/nojoin; go; ok "a network that does not come back" 'grep -q "tidak tersambung lagi" $W/o && [ $(cat $W/wifi) = on ]'; rm $W/nojoin
echo inactive >$W/link; rm $W/slept; run; ok "not connected at the start: refused" 'grep -q "sambungkan Wi-Fi dulu" $W/o && [ ! -e $W/slept ]'
[ $bad = 0 ] && echo "ALL OK"
echo "-- the real CoreWLAN call here:"; osascript -l JavaScript -e "ObjC.import('CoreWLAN'); \$.CWWiFiClient.sharedWiFiClient.interface.disassociate; 1"; echo "exit $?"; osascript -l JavaScript -e "ObjC.import('CoreWLAN'); [\$.CWWiFiClient.instancesRespondToSelector('interface'), \$.CWInterface.instancesRespondToSelector('disassociate')].join()"
exit $bad
