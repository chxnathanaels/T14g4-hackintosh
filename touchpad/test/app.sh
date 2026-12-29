#!/bin/bash
# the installer on real FAT partitions
set -u; TP=$1; K=$2; bad=0; W=$(mktemp -d /tmp/ta.XXXXXX); D=EFI/OC/Kexts/VoodooI2C.kext/Contents/MacOS
ok() { if eval "$2"; then echo "ok   $1"; else echo "BAD  $1"; bad=1; fi; }
disk() { hdiutil create -quiet -size 60m -fs "MS-DOS FAT32" -layout GPTSPUD -volname "$1" "$W/$1.dmg"; hdiutil attach "$W/$1.dmg" | awk '/\/Volumes\// { print $1 }' | sed 's|/dev/||' | tail -1; }
mnt() { diskutil info "$1" | sed -n 's/^ *Mount Point: *//p'; }; s() { shasum -a 256 "$1" | cut -c1-16; }
OLD=$(s "$K/VoodooI2C.kext/Contents/MacOS/VoodooI2C"); NEW=$(cat "$TP/sum"); A=$(disk EFIA); [ -n "$A" ] || { echo "no test disk"; exit 1; }; echo "disk $A at $(mnt $A)"; M=$(mnt $A); mkdir -p "$M/EFI/OC/Kexts"; cp -R "$K/VoodooI2C.kext" "$M/EFI/OC/Kexts/"; find "$M" -name "._*" -delete; F="$M/$D/VoodooI2C"; run() { sudo T_PARTS="${P:-$A}" bash "$TP/t.sh" "$@"; }
echo "partitions it would look at: $(bash -c 'diskutil list | awk '"'"'$2 == "EFI" { print $NF }'"'"'' | tr '\n' ' ')"
(cd "$M" && find EFI -type f ! -name VoodooI2C ! -name VoodooI2C.old ! -name "._*" -print0 | sort -z | xargs -0 shasum) >$W/before
ok "state without the driver" '[ "$(bash "$TP/t.sh" state)" = no ]'
run install; ok "install" '[ "$(s "$F")" = $NEW ] && [ "$(s "$F.old")" = $OLD ] && [ ! -e "$F.tmp" ]'
run install; ok "install again changes nothing" '[ "$(s "$F")" = $NEW ] && [ "$(s "$F.old")" = $OLD ]'
run undo; ok "undo" '[ "$(s "$F")" = $OLD ]'; run undo; ok "undo again" '[ "$(s "$F")" = $OLD ]'
diskutil unmount $A >/dev/null; run install; ok "an unmounted EFI is mounted and unmounted" '[ -z "$(mnt $A)" ]'; diskutil mount $A >/dev/null; ok "and has the new one" '[ "$(s "$F")" = $NEW ]'; run undo
echo x >>"$F"; run install; ok "another VoodooI2C is refused" '[ "$(s "$F")" != $NEW ]'; cp "$F.old" "$F"
cp -R "$TP" $W/tp; echo x >>$W/tp/VoodooI2C; sudo T_PARTS=$A bash $W/tp/t.sh install; ok "a damaged download is refused" '[ "$(s "$F")" = $OLD ]'
B=$(disk EFIB); M2=$(mnt $B); mkdir -p "$M2/EFI/OC/Kexts"; cp -R "$K/VoodooI2C.kext" "$M2/EFI/OC/Kexts/"; P="$A $B" run install; ok "two EFIs, no way to tell: refused" '[ "$(s "$F")" = $OLD ] && [ "$(s "$M2/$D/VoodooI2C")" = $OLD ]'
u=$(diskutil info $B | sed -n 's/^ *Disk \/ Partition UUID: *//p'); mkdir $W/bin; printf '#!/bin/sh\necho "4D1F:boot-path	PciRoot(0x0)/Pci(0x1D,0x0)/HD(1,GPT,%s,0x28,0x64000)/\\EFI\\OC\\OpenCore.efi"\n' "$u" >$W/bin/nvram; chmod +x $W/bin/nvram
sudo T_BIN=$W/bin T_PARTS="$A $B" bash "$TP/t.sh" install; ok "two EFIs: the one that started the Mac" '[ "$(s "$F")" = $OLD ] && [ "$(s "$M2/$D/VoodooI2C")" = $NEW ]'
touch "$M/EFI/OC/vault.plist"; run install; ok "a vault is refused" '[ "$(s "$F")" = $OLD ]'; rm "$M/EFI/OC/vault.plist"
dd if=/dev/zero of="$M/fill" bs=1m 2>/dev/null; run install; ok "a full EFI is refused, the old one stays" '[ "$(s "$F")" = $OLD ]'; rm "$M/fill"
(cd "$M" && find EFI -type f ! -name VoodooI2C ! -name VoodooI2C.old ! -name "._*" -print0 | sort -z | xargs -0 shasum) >$W/after; diff $W/before $W/after; ok "nothing else in the EFI changed" 'cmp -s $W/before $W/after && [ -s $W/before ]'
# Recovery's way back, as written in the notes
run install; cp "$F.old" "$F"; ok "the way back by hand" '[ "$(s "$F")" = $OLD ]'
# the comparison, with a pretended driver
cat >$W/bin/sysctl <<X
#!/bin/bash
case "\$*" in "-n debug.vi_rx") cat $W/rx;; "-n debug.vi_rx_info") n=\$(cat $W/n); [ "\$(cat $W/rx)" = 1 ] && n=\$((n + 4000)) || n=\$((n + 90000)); echo \$n >$W/n; echo "on \$(cat $W/rx) fifo 64 transfers \$((n / 9)) bytes 1 interrupts \$n timeouts 0 spin_us 5";; debug.vi_rx=*) echo "\${1#*=}" >$W/rx;; *) /usr/sbin/sysctl "\$@";; esac
X
chmod +x $W/bin/sysctl; echo 1 >$W/rx; echo 0 >$W/n; sudo T_BIN=$W/bin T_WIN=2 bash "$TP/t.sh" measure $W/m.txt; cat $W/m.txt; ok "comparison leaves the switch as it was" '[ "$(cat $W/rx)" = 1 ] && [ "$(grep -c "^old\|^new" $W/m.txt)" = 6 ]'
hdiutil detach $A -force >/dev/null 2>&1; hdiutil detach $B -force >/dev/null 2>&1; [ $bad = 0 ] && echo "ALL OK"
