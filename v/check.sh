#!/bin/bash
# the finished parts against the real Ventura 13.7.8 in $RUNNER_TEMP/v13
set -uo pipefail; cd $RUNNER_TEMP; W=$GITHUB_WORKSPACE/v; V=$PWD/v13; tar xf parts.tar; A="parts/T14 Ventura.app/Contents/Resources/xe"; bad=0; ok() { if [ $1 = 0 ]; then echo "ok    $2"; else echo "FAIL  $2"; bad=1; fi; }
export T_KB=$V/System/Library/KernelCollections/BootKernelExtensions.kc T_KS=$V/System/Library/KernelCollections/SystemKernelExtensions.kc T_KER=$V/System/Library/Kernels/kernel
case "${1:-}" in
efi)
  E=parts/out/EFI/OC; curl -fsSLo oc.zip https://github.com/acidanthera/OpenCorePkg/releases/download/1.0.8/OpenCore-1.0.8-RELEASE.zip; unzip -qo oc.zip -d ocr; chmod +x ocr/Utilities/ocvalidate/ocvalidate; ocr/Utilities/ocvalidate/ocvalidate $E/config.plist | tail -4; ocr/Utilities/ocvalidate/ocvalidate $E/config.plist | grep -q "No issues found"; ok $? "ocvalidate 1.0.8"
  for f in OpenCore.efi:OpenCore.efi Drivers/OpenRuntime.efi:Drivers/OpenRuntime.efi Drivers/OpenCanopy.efi:Drivers/OpenCanopy.efi; do cmp ocr/X64/EFI/OC/${f%%:*} $E/${f##*:}; ok $? "${f%%:*} is the official 1.0.8"; done
  git clone -q --depth 1 -b 1.0.8 https://github.com/acidanthera/OpenCorePkg.git oc 2>/dev/null; git clone -q --depth 1 https://github.com/acidanthera/audk.git oc/UDK; (cd oc/Utilities/TestKextInject; make -j4 >$RUNNER_TEMP/make.txt 2>&1) || grep -E "rror:" make.txt | head
  for os in "Ventura 22 $T_KB" "host $(uname -r | cut -d. -f1) /System/Library/KernelCollections/BootKernelExtensions.kc"; do set -- $os
    python3 - $E $2 >args.txt <<'P'
import plistlib,sys
E,d=sys.argv[1],int(sys.argv[2]); p=plistlib.load(open(E+'/config.plist','rb')); n=lambda s,o: int(s.split('.')[0]) if s else o
for k in p['Kernel']['Add']:
    if k['Enabled'] and n(k['MinKernel'],0)<=d<=n(k['MaxKernel'],99): b=f"{E}/Kexts/{k['BundlePath']}/"; print(b+k['ExecutablePath'] if k['ExecutablePath'] else 'none', b+k['PlistPath'])
P
    grep -v '^none' args.txt | tr '\n' ' ' >a.txt; echo "== OpenCore's injector on $1's kernel: $(grep -vc '^none' args.txt) kexts"; oc/Utilities/TestKextInject/KextInject $3 $(cat a.txt) >inj-$1.txt 2>&1; echo "exit $?"; grep -a -E "Got version|injected|not found|Failed|FAIL" inj-$1.txt | cut -c1-170 | tail -60
    [ $1 = host ] || { n=$(grep -a -c "injected - Success" inj-$1.txt); [ "$n" = "$(grep -vc '^none' args.txt)" ]; ok $? "$1: $n of $(grep -vc '^none' args.txt) kexts went in"; }; done;;
shaders)
  G=/Library/GPUBundles; sudo mkdir -p $G; sudo cp -R "$A/pkg/NVMTLDriverXe.bundle" "$A/pkg/nvmtl-xe" $G/; echo '!*' | sudo tee $G/nvmtl-xe-allow.txt >/dev/null; clang -arch x86_64 -fobjc-arc -O2 -framework Foundation $W/tes.m -o tes
  t() { SHOW=metallib CFFIXED_USER_HOME=$(mktemp -d) perl -e 'alarm shift; exec @ARGV' $1 ./tes $G/NVMTLDriverXe.bundle/Contents/MacOS/NVMTLDriverXe $G/nvmtl-xe/libnvmtl_translate.dylib $(find $V/System/Library/$2 -name "*.metallib") 2>&1 | grep -v "stage must be" | cut -c1-260; }
  for f in Frameworks/QuartzCore Frameworks/CoreDisplay PrivateFrameworks/SkyLight PrivateFrameworks/RenderBox Frameworks/SceneKit Frameworks/VideoToolbox PrivateFrameworks/HDRProcessing PrivateFrameworks/VectorKit Frameworks/SpriteKit Frameworks/MetalFX; do (t 1500 $f.framework >r-$(basename $f).txt) & [ $(jobs -r | wc -l) -lt 4 ] || wait -n 2>/dev/null || wait; done; wait
  for f in r-*.txt; do echo "== $f"; cat $f; done; for f in QuartzCore:128 SkyLight:54 CoreDisplay:4 VideoToolbox:9 RenderBox:47 SceneKit:341 SpriteKit:19; do grep -q "TOTAL ${f#*:} of ${f#*:}" r-${f%%:*}.txt; ok $? "${f%%:*}: all ${f#*:} shaders"; done;;
app)
  export T_ROOT=$PWD/r T_VER=22H730 T_BA="keepsyms=1 xegfxboot=1 amfi_get_out_of_my_way=0x1"; s() { sudo -E /bin/bash "$A/pasang.sh" "$@"; }; L=$T_ROOT/Library; KC=$L/KernelCollections/AuxiliaryKernelExtensions.kc; mkdir -p $L/Extensions $L/LaunchDaemons; sudo chown -R root:wheel $T_ROOT
  h() { (cd $L; sudo find . -path ./XeGfx-G15 -prune -o \( -type f -o -type d \) -print0 | sort -z | sudo xargs -0 stat -f '%N %Su:%Sg %Lp'; sudo find . -path ./XeGfx-G15 -prune -o -type f -print0 | sort -z | sudo xargs -0 shasum); }
  [ "$(s state)" = kosong ]; ok $? "state before: $(s state)"; T_VER=25G429 s pasang; ok $([ $? != 0 ]; echo $?) "another macOS is refused"; T_BA=x s pasang; ok $([ $? != 0 ]; echo $?) "another EFI is refused"
  h >h0; s pasang; ok $? "install on a fresh system"; [ "$(s state)" = terpasang ]; ok $? "state after: $(s state)"; kmutil inspect -a x86_64 -A $KC 2>/dev/null | grep -E "XeGfx|LatSOF" | cut -c1-120; ls -la $L/Extensions $L/GPUBundles $L/LaunchDaemons $L/XeGfx-G15 $L/XeGfx-G15/hdmi $L/GPUBundles/nvmtl-xe
  for k in $L/Extensions/*.kext $L/GPUBundles/NVMTLDriverXe.bundle $L/GPUBundles/nvmtl-xe/*.dylib; do codesign --verify --strict $k || bad=1; done; s pasang; ok $([ $? != 0 ]; echo $?) "installing twice is refused"; h >h1
  s report $PWD/rep.txt >/dev/null; ok $? "report"; s lepas; ok $? "remove"; h | grep -vE "GPUBundles|KernelCollections" >h2; grep -vE "GPUBundles|KernelCollections" h0 | diff - h2; ok $? "nothing of ours is left"; [ ! -e $KC ]; ok $? "the collection is out"; s pasang; ok $? "install again"; h | diff h1 - | grep -v "KernelCollections" | head; sudo bash $L/XeGfx-G15/t14/lepas.sh; ok $? "lepas.sh by hand, as in Recovery"
  cp -R "$A" b; echo x >>b/pkg/kexts/XeGfxAGDC.kext/Contents/MacOS/XeGfxAGDC; sudo -E bash b/pasang.sh pasang; ok $([ $? != 0 ]; echo $?) "a damaged file is refused"; rm -rf b; cp -R "$A" b; sed -i '' 's/|| build "\$EXT" "\$KC.t14-new" || ok=/|| ok=/' b/pasang.sh; (cd b; find . -type f ! -name SHA256SUMS | sort | tr '\n' '\0' | xargs -0 shasum -a 256 >SHA256SUMS); grep -c '|| ok=$' b/pasang.sh; h >h3; sudo -E bash b/pasang.sh pasang; ok $([ $? != 0 ]; echo $?) "a failure at the end"; h | diff h3 -; ok $? "everything is as it was"
  # the first start, the second, and one that hangs
  s pasang >/dev/null; B=$L/XeGfx-G15; mkdir sb; cat >sb/nvram <<X
#!/bin/bash
f=$PWD/nv; touch \$f; [ "\$1" != -s ] || exit 0
case "\$1" in *=*) k=\${1%%=*}; { grep -v "^\$k=" \$f; echo "\$1"; } >\$f.n; mv \$f.n \$f;; *) grep "^\$1=" \$f | tr = '\t';; esac
X
  printf '#!/bin/bash\n[ ! -e %s/hang ] && echo 77\n' $PWD >sb/pgrep; printf '#!/bin/bash\ncase "$*" in *iop_ok*) echo 99;; *accelfb*) echo 1;; *loose*) echo 0;; *) echo 0;; esac\n' >sb/sysctl; chmod 755 sb/*; bt() { sudo T_ROOT=$T_ROOT T_BIN=$PWD/sb T_STEP=0.02 /bin/bash $B/hdmi/boot.sh; }
  bt; [ -e $B/hdmi/first.done ] && grep -q "xegfx-hdmi-auto=1" nv; ok $? "first start: no HDMI, then on for the next"; bt; sudo tail -2 $B/hdmi/boot.log; sudo grep -q "yes, with HDMI" $B/hdmi/boot.log; ok $? "second start: with HDMI"
  touch hang; bt & sleep 2; sudo pkill -9 -f hdmi/boot.sh; wait; rm hang; bt; [ -e $B/hdmi/failed ]; ok $? "after a start that hung, HDMI stays off"; sudo tail -3 $B/hdmi/boot.log;;
libs)
  brew install -q blacktop/tap/ipsw 2>&1 | tail -1; Z=$(ls -S ia/ota.zip); ipsw ota extract $Z --dyld --dyld-arch x86_64h --output dy 2>&1 | tail -5; find dy | head; C=$(find dy -name dyld_shared_cache_x86_64h | head -1); [ -n "$C" ] || { echo "no cache"; exit 0; }
  ipsw dyld image $C 2>/dev/null | grep -iE "GPUCompiler|GLDPlugin|AppleMetalOpenGL|IOAccelerator|/Metal$|GLEngine" | head -20
  for s in _oglCodeGenServiceInitialize _oglCodeGenServiceGenerateIRWithPluginDataAndPluginReturnData _LLVMWriteBitcodeToMemoryBuffer _CASetDebugOption _CAGetDebugOptionEnvVariableName _VTRegisterVideoDecoderWithInfo _VTRegisterVideoEncoderWithInfo ___ulock_wait ___ulock_wake; do echo "$s: $(ipsw dyld symaddr $C $s 2>/dev/null | head -2 | tr '\n' ' ' | cut -c1-220)"; done
  for c in MTLIOAccelDevice MTLIOAccelResourcePool MTLIOAccelPooledResource; do echo "== $c"; ipsw dyld objc class $C $c 2>/dev/null | head -5; ipsw class-dump $C Metal --class $c 2>/dev/null | grep -E "^[-+]" | grep -E "initWithAcceleratorPort|newSharedTexture|initWith|dealloc" | head; done; ls v13/System/Library/Extensions/AppleMetalOpenGLRenderer.bundle -R | head -20;;
esac
[ $bad = 0 ] && echo "ALL OK $*" || { echo "SOMETHING FAILED"; exit 1; }
