#!/bin/bash
# tes-tidur.sh <package folder> <1.0.3 kext> <folder with other kexts> <config.plist> <ocvalidate>: on a Mac, with a made-up root and a real FAT EFI
set -u; P=$1 OLD=$2 X=$3 C=$4 OV=$5; bad=0; W=$(mktemp -d /tmp/tt.XXXXXX); export T_ROOT=$W/r; E=$T_ROOT/Library/Extensions; KC=$T_ROOT/Library/KernelCollections/AuxiliaryKernelExtensions.kc
V=$T_ROOT/Library/XeGfx-G15/t14/tidur; sudo mkdir -p "$E" "$(dirname "$KC")"; for k in "$X"/*.kext "$OLD"; do sudo ditto "$k" "$E/$(basename "$k")"; done; sudo xattr -cr "$E"; sudo chown -R root:wheel "$T_ROOT/Library"
S=/System/Library/KernelCollections; KE=; [ ! -f /System/Library/Kernels/kernel ] || KE="--kernel /System/Library/Kernels/kernel"
sudo kmutil create -n aux --volume-root / --allow-missing-kdk $KE -B $S/BootKernelExtensions.kc -S $S/SystemKernelExtensions.kc --repository "$E" -A "$KC" -z || exit 1
ok() { if eval "$2"; then echo "ok    $1"; else echo "SALAH $1"; bad=1; cat $W/o; fi; }
s() { shasum -a 256 "$1" 2>/dev/null | cut -c1-16; }; v() { /usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$E/LatSOFAudio.kext/Contents/Info.plist"; }
inkc() { sudo kmutil inspect -a x86_64 -A "$KC" | grep -i latsof | tr '\t' ' '; }
hdiutil create -quiet -size 60m -fs "MS-DOS FAT32" -layout GPTSPUD -volname EFIA $W/a.dmg; D=$(hdiutil attach $W/a.dmg | awk '/\/Volumes\// { print $1 }' | sed 's|/dev/||' | tail -1)
M=$(diskutil info $D | sed -n 's/^ *Mount Point: *//p'); mkdir -p "$M/EFI/OC"; cat "$C" >"$M/EFI/OC/config.plist"; F="$M/EFI/OC/config.plist"; C0=$(s "$F"); K0=$(s "$KC")
run() { sudo T_ROOT="$T_ROOT" T_PARTS="$D" T_BIN="${TB:-}" bash "${PK:-$P}/tidur.sh" "$@" >$W/o 2>&1; }
tree() { (cd "$E" && sudo find . -print0 | sort -z | sudo xargs -0 stat -f '%N %Su:%Sg %Lp %z'; sudo find . -type f -print0 | sort -z | sudo xargs -0 shasum -a 256); }; tree >$W/t0
args() { /usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args" "$F"; }; A0=$(args)
same() { tree >$W/t1; cmp -s $W/t0 $W/t1; }
run; cat $W/o; ok "in: driver" '[ "$(v)" = 1.0.4 ] && inkc | grep -q 1.0.4 && ! inkc | grep -q 1.0.3 && codesign --verify --strict "$E/LatSOFAudio.kext"'
ok "in: boot-arg, the rest untouched" '[ "$(args)" = "$A0 -s0ixpmcdump" ] && [ "$(s "$F.t14-old")" = $C0 ] && [ "$(diff "$C" "$F" | grep -c "^>")" = 1 ] && [ "$(ls "$M/EFI/OC" | wc -l)" -eq 2 ]'
"$OV" "$C" >$W/v0 2>&1; "$OV" "$F" >$W/v1 2>&1; ok "ocvalidate: nothing it did not say before" 'diff <(grep -v -i "completed\|^$" $W/v0) <(grep -v -i "completed\|^$" $W/v1)'; tail -3 $W/v1
ok "the same drivers in the collection" '[ "$(sudo kmutil inspect -a x86_64 -A "$KC" | grep -c "Library/Extensions")" -ge 5 ] || [ "$(sudo kmutil inspect -a x86_64 -A "$KC" | grep -ci "xegfx\|latsof")" -ge 5 ]'
N1=$(s "$KC"); run; ok "twice: nothing more" '[ "$(s "$KC")" = $N1 ] && grep -q "sudah 1.0.4" $W/o && grep -q "sudah ada" $W/o && [ "$(args)" = "$A0 -s0ixpmcdump" ]'
run balik; ok "out: all as before" 'same && [ "$(s "$F")" = $C0 ] && inkc | grep -q 1.0.3'; run balik; ok "out twice" 'same && [ "$(s "$F")" = $C0 ]'
run; sudo env -i /bin/bash "$V/kembali.sh" >$W/o; ok "Recovery: driver and collection back, byte for byte" 'same && inkc | grep -q 1.0.3'; run balik; ok "and the boot-arg after it" '[ "$(s "$F")" = $C0 ] && same'
# failures
PK=$W/rusak; cp -R "$P" $PK; echo x >>$PK/LatSOFAudio.kext/Contents/MacOS/LatSOFAudio; run; ok "a damaged download: refused" 'same && [ "$(s "$F")" = $C0 ] && grep -q rusak $W/o'; unset PK
K1=$(s "$KC"); mkdir $W/bin; printf '#!/bin/bash\n[ "$1" != create ] || { n=$(cat %s/n); echo $((n+1)) >%s/n; [ $n -lt ${LIM:-1} ] || { echo no; exit 1; }; }\nexec /usr/bin/kmutil "$@"\n' $W $W >$W/bin/kmutil; chmod +x $W/bin/kmutil
echo 1 >$W/n; TB=$W/bin run; ok "the drivers do not go together: nothing changed" 'same && [ "$(s "$KC")" = $K1 ] && [ "$(s "$F")" = $C0 ]'
echo 0 >$W/n; TB=$W/bin run; ok "fails after the driver was moved: put back" 'same && [ "$(s "$KC")" = $K1 ] && [ "$(s "$F")" = $C0 ] && grep -q "seperti semula" $W/o'
touch "$M/EFI/OC/vault.plist"; run; ok "a locked EFI: refused" 'same && [ "$(s "$F")" = $C0 ]'; rm "$M/EFI/OC/vault.plist"
sed -i '' 's/-s0ixd3 /-lain /' "$F"; Z=$(s "$F"); run; ok "other boot-args: refused" 'same && [ "$(s "$F")" = $Z ]'; cat "$C" >"$F"
sudo /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 1.0.2" "$E/LatSOFAudio.kext/Contents/Info.plist"; run; ok "another driver version: refused" '[ "$(v)" = 1.0.2 ] && [ "$(s "$F")" = $C0 ]'
# the report, with a made-up S0ixStandby
printf '#!/bin/bash\ncase "$*" in *S0ixStandby*) cat %s/s0;; esac\n' $W >$W/bin/ioreg; printf '#!/bin/bash\necho "x -s0ixpmcdump"\n' >$W/bin/sysctl; chmod +x $W/bin/*
c() { printf '"Sleep count" = %s\n"Last residency us" = %s\n"PMC page after halt" = <00>\n' $1 $2 >$W/s0; T_OUT=$W/lap.txt TB=$W/bin; sudo T_OUT=$W/lap.txt T_BIN=$W/bin bash $P/tidur.sh cek >$W/o 2>&1; cat $W/o; }
c 0 0; ok "report: no sleep yet" 'grep -q "Belum ada sleep" $W/o'; c 2 0; ok "report: not deep" 'grep -q "belum sampai" $W/o && grep -q "after halt" $W/lap.txt'; c 2 307123456; ok "report: deep" 'grep -q "307 detik" $W/o'
hdiutil detach $D -force >/dev/null 2>&1; [ $bad = 0 ] && echo "ALL OK"; exit $bad
