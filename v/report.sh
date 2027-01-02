#!/bin/bash
# What the graphics driver says about itself, for "Make a report" in "T14 Ventura.app". It only reads. report.sh <file>
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
R=${T_ROOT:-}; B=$R/Library/XeGfx-G15; S=$B/hdmi; V=$B/t14; LD=$R/Library/LaunchDaemons/local.t14.hdmi.plist; F=${1:?}
{ date; sw_vers; echo "== version"; cat "$B/VERSAO"; ls -la "$V" "$V/before" 2>&1; cat "$V/before/list" 2>/dev/null; tail -30 "$V/boot.log" 2>/dev/null; cat "$B/../GPUBundles/nvmtl-xe/xe-live" 2>&1;  sysctl -n kern.bootargs; echo "debug.xefb_hdmi: $(sysctl -n debug.xefb_hdmi 2>&1)"
  echo "== at start"; ioreg -rc XeGfxIntelFramebuffer -d1 -w0 | grep XeHDMIAtStart; sysctl kern.boottime; ps -o lstart=,etime=,user= -p "$(pgrep -x WindowServer | head -1)"; ioreg -rc XeGfxBoot -d1 -w0 | grep Times
  nvram -p | grep -E 'xegfx|xeintelfb'; ls -la "$LD" "$S" 2>&1; tail -40 "$S/boot.log" 2>&1
  echo "== port"; ioreg -lw0 -r -c XeGfxIntelHDMIFramebuffer -d1 | grep -E '"(XeHDMI|IOFB|IOPower|NVRM|AAPL|IOAccel)|XeGfxIntelHDMI' | cut -c1-900
  echo "== interrupts"; powermetrics --samplers interrupts,cpu_power -n 1 -i 3000 2>/dev/null | grep -E 'GFX0|package power|Package 0 C-state'
  for r in 802816 802820 802824 802828 802864 279668 279672 279676 279040; do sysctl debug.xefb_reg=$r >/dev/null 2>&1; echo "$r $(sysctl -n debug.xefb_reg 2>/dev/null)"; done
  echo "== panel"; ioreg -lw0 -r -c XeGfxIntelFramebuffer -d1 | grep -E '"XeFB' | cut -c1-400
  echo "== displays"; ioreg -lw0 -r -c IODisplayConnect | grep -E '\+-o|DisplayProductID|DisplayVendorID' | cut -c1-200; system_profiler SPDisplaysDataType 2>/dev/null
  echo "== service"; sysctl debug 2>/dev/null | grep -E 'xegfx_agdc|xeaccel(fb|_iop|_heads|_pipe|_igpu)|xefb_(power|sleep_info)' | cut -c1-600
  echo "== sound"; ioreg -lw0 -r -c IOHDACodecDevice -d1 | grep -E 'IOHDACodec(VendorID|Address)' ; ioreg -rc IOAudioEngine -d1 | grep -E 'IOAudioEngineDescription|\+-o' | cut -c1-160
  echo "== frames"; sysctl debug 2>/dev/null | grep -E 'xegfx_(pm_info|spin|busy|freq|pages|vm_loose|vm_trace|revive)|xeaccel_boost' | cut -c1-900; pmset -g log 2>/dev/null | grep -E ' (Sleep|Wake|DarkWake) ' | tail -12 | cut -c1-180
  echo "== log"; dmesg 2>/dev/null | grep -iE 'XeGfxIntelFB|XeGfxAccel|NVAccel|agdc|IOG' | tail -250
  log show --last 20m --style compact --predicate 'process == "kernel" AND eventMessage CONTAINS "XeGfxIntelFB: hdmi"' 2>/dev/null | tail -120
  # the starts before this one, as XeGfx's own log script kept them: the last one that hung is here
  for d in $(ls -dt "$B"/logs/*/ | sed -n 2,3p); do echo "== start $d"; tail -4 "$d/guarda.log"; cat "$d/boot-nativo.txt" | grep Times; grep -iE 'hdmi|XeGfx: boot|registerFramebuffer|published|GATES|found_framebuffer|AGDC: (UP|slot)|power:' "$d/dmesg.txt" | tail -120; done
} >"$F" 2>&1; chmod 644 "$F"; echo "$F"
