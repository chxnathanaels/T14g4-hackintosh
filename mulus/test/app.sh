#!/bin/bash
# the package on a pretend EFI and a pretend laptop. app.sh <folder of the package> <repository's EFI folder>
set -u; P=$1 E=$2 R=$(mktemp -d /tmp/muluscek.XXXXXX); bad=0; W=EFI/OC/Kexts/AirportItlwm.kext/Contents/MacOS NV=7C436110-AB2A-4BBB-A880-FE41995C9F82
ok() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; bad=1; fi; }; h() { shasum -a 256 "$1" | cut -c1-16; }
args() { /usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$NV:boot-args" "$1"; }
fresh() { M=$R/efi$((++k)); mkdir -p "$M/$W" "$M/EFI/OC"; cp "$E/OC/config.plist" "$M/EFI/OC/"; cp "$E/OC/Kexts/AirportItlwm.kext/Contents/MacOS/AirportItlwm" "$M/$W/"; echo "$M" >$R/mnt; echo 90000 >$R/free; }; k=0
mkdir $R/bin; s() { printf '#!/bin/bash\n%s\n' "$2" >$R/bin/$1; chmod 755 $R/bin/$1; }
s diskutil "case \$1 in info) echo \"   Mount Point:   \$(cat $R/mnt)\"; echo '   Disk / Partition UUID:   AAAA-BB';; esac"; s nvram 'exit 1'; s df "echo x; echo a b c \$(cat $R/free)"
go() { sudo T_BIN=$R/bin T_PARTS=disk0s1 /bin/bash "$P/mulus.sh" "$@" 2>&1; }
fresh; c0=$(h "$M/EFI/OC/config.plist"); a0=$(args "$M/EFI/OC/config.plist"); o=$(go pasang); echo "$o" | grep -q SELESAI; ok $? "pasang: $o"
[ "$(h "$M/$W/AirportItlwm")" = "$(h "$P/AirportItlwm")" ] && [ "$(h "$M/$W/AirportItlwm.old")" = ab8688febf2ccc78 ]; ok $? "driver diganti, yang lama disimpan"
a1=$(args "$M/EFI/OC/config.plist"); [ "$(echo " $a0 " | sed 's/ -v / /; s/ ctrsmt=off / /; s/^ //; s/ $//')" = "$a1" ]; ok $? "cuma -v dan ctrsmt=off yang hilang"; echo "     $a1"
[ "$(h "$M/EFI/OC/config-sebelum-mulus.plist")" = "$c0" ]; ok $? "cadangan config sama persis"; "$P/ocvalidate" "$M/EFI/OC/config.plist" | tail -3
o=$(go pasang); echo "$o" | grep -q SELESAI && [ "$(h "$M/EFI/OC/config-sebelum-mulus.plist")" = "$c0" ]; ok $? "pasang dua kali: cadangannya tetap yang asli"
o=$(go balik); echo "$o" | grep -q SELESAI && [ "$(h "$M/EFI/OC/config.plist")" = "$c0" ] && [ "$(h "$M/$W/AirportItlwm")" = ab8688febf2ccc78 ] && [ "$(ls "$M/$W" "$M/EFI/OC" | grep -cE 'old|sebelum|tmp')" = 0 ]; ok $? "balik: semuanya seperti semula"
o=$(go balik); echo "$o" | grep -q "Tidak ada"; ok $? "balik lagi: $o"
no() { local b; b=$(find "$M" -type f -exec shasum {} + | sort | shasum); o=$(go pasang); echo "$o" | grep -q BERHENTI && [ "$(find "$M" -type f -exec shasum {} + | sort | shasum)" = "$b" ]; ok $? "$1: $o"; }
fresh; echo x >>"$M/$W/AirportItlwm"; no "driver lain"; fresh; echo 100 >$R/free; no "EFI penuh"; fresh; touch "$M/EFI/OC/vault.plist"; no vault; fresh; mv "$M/EFI/OC/config.plist" "$M/x"; no "tanpa config"
fresh; i=0; while b=$(/usr/libexec/PlistBuddy -c "Print :Kernel:Add:$i:BundlePath" "$M/EFI/OC/config.plist" 2>/dev/null); do [ "$b" != CpuTopologyRebuild.kext ] || plutil -replace Kernel.Add.$i.Enabled -bool true "$M/EFI/OC/config.plist"; i=$((i + 1)); done; o=$(go pasang); args "$M/EFI/OC/config.plist" | grep -q "ctrsmt=off"; ok $? "ctrsmt=off tetap kalau kext-nya nyala"
Q=$R/rusak; cp -R "$P" $Q; echo x >>$Q/gerak; o=$(sudo /bin/bash $Q/mulus.sh pasang 2>&1); echo "$o" | grep -q rusak; ok $? "paket rusak: $o"

# ---- the test, on a pretend laptop. $1 deep: which ways reach deep sleep. $2: animations on/off. $3 busy process
laptop() {
  D=$R/l$((++k)); mkdir -p $D/Library/GPUBundles/nvmtl-xe $D/Library/XeGfx-G15/t14; mkdir -p $D/home/Desktop; chmod -R 777 $D; K=$D/pkg; cp -R "$P" $K; echo 7 >$D/bye; echo 4 >$D/hc; echo 5 >$D/n; echo 0 >$D/us
  cat >$K/gerak <<G
#!/bin/bash
[ "\$1" != motion ] || { echo $2; exit; }
echo "\$1 xe=\$(cat $D/Library/GPUBundles/nvmtl-xe/xe-live) hc=\$(cat $D/hc)" >>$D/seen
echo "\$1     kecilkan         gambar  40 dalam  700 ms (57.0/dtk) | jeda >25 ms  3 | >50 ms  1 | terpanjang  66 ms"
G
  cat >$K/cek-hemat.sh <<G
#!/bin/bash
echo "\$1" >>$D/hemat; [ -n "\${1:-}" ] || { echo "1 seperti sekarang 2.5 W"; echo hasil >$D/home/Desktop/cek-hemat.txt; $4; }
[ "\${1:-}" != simpan ] || echo "SELESAI. disimpan"
G
  (cd $K; shasum -a 256 $(ls | grep -v SUMS) >SUMS); sudo chown -R $(id -un) $K
  B=$D/bin; mkdir $B; t() { printf '#!/bin/bash\n%s\n' "$2" >$B/$1; chmod 755 $B/$1; }
  t sysctl "a=\"\$*\"; case \"\$a\" in *kern.bootargs*) echo x -s0ixpmcdump;; *itlwm_bye=*) echo \${a##*=} >$D/bye;; *hc_mode=*) echo \${a##*=} >$D/hc;; *itlwm_bye_log) echo 'firmware=1 9ms';; *itlwm_bye) cat $D/bye;; *hc_mode) cat $D/hc;; *) echo 1;; esac"
  t ioreg "echo \"    \\\"Sleep count\\\" = \$(cat $D/n)\"; echo \"    \\\"Last residency us\\\" = \$(cat $D/us)\"; echo '    \"Last LPM substates\" = \"x\"'"
  t pmset "case \"\$1\" in -g) [ \"\$2\" != batt ] || echo \"Now drawing from 'Battery Power'\"; [ \"\$2\" != log ] || echo 'x Entering Sleep y';; relative) echo \$3 >>$D/sec;; sleepnow) echo \$((\$(cat $D/n) + 1)) >$D/n; b=\$(cat $D/bye); echo \$b >>$D/cara; case ' $1 ' in *\" \$b \"*) echo 70000000 >$D/us;; *) echo 0 >$D/us;; esac;; esac"
  t networksetup "echo 'Hardware Port: Wi-Fi'; echo 'Device: en0'"; t ifconfig "echo '	status: active'"; t launchctl 'shift 2; exec "$@"'; t dscl "echo NFSHomeDirectory: $D/home"; t powermetrics "echo 'Intel energy model derived package power (CPUs+GT+SA): 5.10W'; echo 'WindowServer 174 300.00 60.00 1 2'"
  t caffeinate 'sleep 1'; t top "echo '$3'"; t xattr true; echo ${5:-n} >$D/tty
  out=$(sudo T_BIN=$B T_ROOT=$D T_SET=0 T_CALM=0 T_STEP=0 T_WAKE=0 T_TICK=0 T_TTY=$D/tty /bin/bash $K/mulus.sh tes 2>&1); rc=$?; L=$D/Library/GPUBundles/nvmtl-xe/xe-live; }
restored() { [ ! -e "$L" ] && [ "$(cat $D/hc)" = 4 ] && [ "$(cat $D/bye)" = 7 ] && [ -s $D/home/Desktop/mulus.txt ]; }
laptop "7 1" on "3.0 Terminal" "touch $D/x" ; echo "$out" | sed 's/^/     /'; restored && [ "$(tr '\n' ' ' <$D/cara)" = "7 0 7 1 " ] && echo "$out" | grep -q SELESAI; ok $? "tes biasa: cara 7 0 7 1, semua setelan kembali"
[ "$(cut -d' ' -f2- $D/seen | tr '\n' ';')" = "xe=1981833728 65306625 hc=4;xe=1981833728 333742081 hc=4;xe=1981833728 65306625 hc=2;xe=1981833728 65306625 hc=4;" ]; ok $? "saklar animasi: $(cat $D/seen | tr '\n' ';')"
grep -q "sekarang.*jeda >25 ms: 3 kali, >50 ms: 1 kali, terpanjang 66" $D/home/Desktop/mulus.txt; ok $? "ringkasan animasi"
laptop "1" on "3.0 Terminal" true; restored && [ "$(tr '\n' ' ' <$D/cara)" = "7 3 1 0 " ]; ok $? "cara 7 gagal: dicoba 3 1 0"
laptop "7" off "3.0 Terminal" true; restored && [ ! -e $D/seen ] && echo "$out" | grep -q "Reduce Motion"; ok $? "Reduce Motion nyala: animasi dilewati"
laptop "7" on "99.0 Spotlight" true; restored && [ ! -e $D/hemat ] && echo "$out" | grep -q "proses yang sibuk"; ok $? "ada yang macet: layar diam dilewati"
laptop "7" on "3.0 x" "echo 1 >\$T_ROOT/Library/XeGfx-G15/t14/hemat" y; restored && [ "$(tr '\n' ' ' <$D/hemat)" = " simpan " ] && [ "$(tail -1 $D/sec)" = 30 ]; ok $? "lebih irit dan layarnya normal: disimpan"
laptop "7" on "3.0 x" "echo 1 >\$T_ROOT/Library/XeGfx-G15/t14/hemat" n; restored && [ "$(tr '\n' ' ' <$D/hemat)" = " balik " ]; ok $? "layarnya tidak normal: tidak disimpan"
[ $bad = 0 ] && echo "ALL OK" || echo "NOT OK"; exit $bad
