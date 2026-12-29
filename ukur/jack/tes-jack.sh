#!/bin/bash
# the script on real FAT partitions of a Mac
set -u; cd "$(dirname "$0")"; J=$PWD/jack.sh; K=$1; bad=0; W=$(mktemp -d /tmp/tj.XXXXXX); D=EFI/OC/Kexts/AppleALC.kext/Contents
ok() { if eval "$2"; then echo "ok   $1"; else echo "SALAH $1"; bad=1; cat $W/o; fi; }
disk() { hdiutil create -quiet -size 60m -fs "MS-DOS FAT32" -layout GPTSPUD -volname "$1" "$W/$1.dmg"; hdiutil attach "$W/$1.dmg" | awk '/\/Volumes\// { print $1 }' | sed 's|/dev/||' | tail -1; }
mnt() { diskutil info "$1" | sed -n 's/^ *Mount Point: *//p'; }; s() { shasum -a 256 "$1" | cut -c1-16; }
A=$(disk EFIA); M=$(mnt $A); mkdir -p "$M/EFI/OC/Kexts"; cp -R "$K" "$M/EFI/OC/Kexts/"; find "$M" -name "._*" -delete; F="$M/$D/Info.plist"; OLD=$(s "$F"); P=$A
run() { sudo T_BIN="${TB:-}" T_PARTS="$P" bash "$J" "$@" >$W/o 2>&1; }; e() { /usr/bin/python3 - "$F" <<'Y'
import plistlib,sys
for x in plistlib.load(open(sys.argv[1],'rb'))['IOKitPersonalities']['as.vit9696.AppleALC']['HDAConfigDefault']:
    if x.get('CodecID')==0x10ec0257 and x.get('LayoutID')==11: print(x['WakeConfigData'].hex())
Y
}
all() { (cd "$M" && find EFI -type f ! -path "*/AppleALC.kext/Contents/Info.plist*" ! -name "._*" -print0 | sort -z | xargs -0 shasum); }; all >$W/a
run; ok "in" '[ "$(e)" = 01470c0202170c0201970725 ] && [ "$(s "$F.old")" = $OLD ] && [ ! -e "$F.tmp" ] && plutil -lint -s "$F"'; NEW=$(s "$F"); cat $W/o
run; ok "twice: nothing more" '[ "$(s "$F")" = $NEW ] && [ "$(s "$F.old")" = $OLD ] && grep -q "Sudah" $W/o'
run balik; ok "out, the same bytes" '[ "$(s "$F")" = $OLD ]'; run balik; ok "out twice" '[ "$(s "$F")" = $OLD ] && grep -q Sudah $W/o'
diskutil unmount $A >/dev/null; run; ok "an unmounted EFI is mounted and unmounted" '[ -z "$(mnt $A)" ]'; diskutil mount $A >/dev/null; ok "and has it" '[ "$(s "$F")" = $NEW ]'; run balik
sed -i '' 's/AUcMAg==/AUcMBA==/' "$F"; X=$(s "$F"); run; ok "another setting: refused" '[ "$(s "$F")" = $X ] && grep -q BERHENTI $W/o'; cp "$F.old" "$F"
B=$(disk EFIB); M2=$(mnt $B); mkdir -p "$M2/EFI/OC/Kexts"; cp -R "$K" "$M2/EFI/OC/Kexts/"; P="$A $B" run; ok "two EFIs: refused" '[ "$(s "$F")" = $OLD ]'
u=$(diskutil info $B | sed -n 's/^ *Disk \/ Partition UUID: *//p'); mkdir $W/bin; printf '#!/bin/sh\necho "4D1F:boot-path	HD(1,GPT,%s,0x28,0x64000)/x"\n' "$u" >$W/bin/nvram; chmod +x $W/bin/nvram; TB=$W/bin P="$A $B" run; ok "two EFIs: the one that started the Mac" '[ "$(s "$F")" = $OLD ] && [ "$(s "$M2/$D/Info.plist")" = $NEW ]'
touch "$M/EFI/OC/vault.plist"; run; ok "a locked EFI: refused" '[ "$(s "$F")" = $OLD ]'; rm "$M/EFI/OC/vault.plist"
dd if=/dev/zero of="$M/fill" bs=1m 2>/dev/null; run; ok "a full EFI: refused" '[ "$(s "$F")" = $OLD ]'; rm "$M/fill"
run; cp "$F.old" "$F"; ok "by hand, as in Recovery" '[ "$(s "$F")" = $OLD ]'; all >$W/b; ok "nothing else changed" 'cmp -s $W/a $W/b && [ -s $W/a ]'
hdiutil detach $A -force >/dev/null 2>&1; hdiutil detach $B -force >/dev/null 2>&1; [ $bad = 0 ] && echo "ALL OK"; exit $bad
