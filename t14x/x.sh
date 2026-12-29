#!/bin/bash
# XeGfx 0.3.1 for the ThinkPad T14 Gen 4: its display 13 driver with HDMI, the Blender and Affinity fixes, all in one.
#   x.sh update     puts it in place of XeGfx 0.3.0, which is kept      x.sh undo   puts that one back
#   x.sh hdmi-on    HDMI at every start            x.sh hdmi-off   not any more
#   x.sh state      old, none, new, new-off, new-failed, stale or other      x.sh report <file>
# The first start is on trial: if it does not come through, the next one puts XeGfx 0.3.0 back by itself (boot.sh, back.sh).
# Run as root by "XeGfx T14.app". It deletes nothing of yours: what goes out is kept, or moved to a temporary folder.
set -u
export LC_ALL=C PATH=/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd); P=$A/pkg; R=${T_ROOT:-}; EXT=$R/Library/Extensions; GB=$R/Library/GPUBundles; B=$R/Library/XeGfx-G15; S=$B/hdmi; V=$B/t14
KC=$R/Library/KernelCollections/AuxiliaryKernelExtensions.kc
KB=/System/Library/KernelCollections/BootKernelExtensions.kc; KS=/System/Library/KernelCollections/SystemKernelExtensions.kc
KER=/System/Library/Kernels/kernel; KARG=(--allow-missing-kdk); [ ! -f "$KER" ] || KARG+=(--kernel "$KER")
KX="XeGfx XeGfxAccel XeGfxIntelFB XeGfxAGDC"; TOOLS="guarda.sh instalar.sh xgprobe mtlprobe mtlbench xegfx-mux VERSAO"
LD=Library/LaunchDaemons/local.t14.hdmi.plist; NEW=v0.3.1
stop() { echo "$*"; exit 1; }
nvget() { if [ -n "$R" ]; then sed -n "s/^$1=//p" "$R/nvram" 2>/dev/null; else nvram "$1" 2>/dev/null | awk '{ print $2 }'; fi; }
nvset() { if [ -n "$R" ]; then { grep -v "^$1=" "$R/nvram" 2>/dev/null; echo "$1=$2"; } >"$R/nvram.n"; mv "$R/nvram.n" "$R/nvram"; else nvram "$1=$2" && nvram -s; fi; [ "$(nvget "$1")" = "$2" ]; }
flag() { nvset xegfx-hdmi-go 0 && nvset xegfx-hdmi-auto "$1"; }   # "nvram -s" is safe: XeGfx has confirmed this start
version() { cat "$B/VERSAO" 2>/dev/null; }
build_id() { shasum -a 256 <"$A/SHA256SUMS" | cut -c1-16; }
installed() { [ "$(version)" = $NEW ] && [ -f "$V/build" ]; }      # a T14 build of the new version
state() {
  if installed; then
    if [ "$(cat "$V/build")" != "$(build_id)" ]; then echo stale
    elif [ -e "$S/failed" ]; then echo new-failed
    elif [ "$(nvget xegfx-hdmi-auto)" = 1 ]; then echo new; else echo new-off; fi
  elif [ "$(version)" = v0.3.0 ] && [ -d "$EXT/XeGfx.kext" ]; then echo old
  elif [ -d "$EXT/XeGfx.kext" ]; then echo other; else echo none; fi
}
list() { kmutil inspect -a x86_64 -A "$1" 2>/dev/null | awk -F'\t' '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ {print $1}' | sort -u; }
# kexts of the collection that live outside /Library/Extensions: kmutil only reads the folder it is given
outside() { kmutil inspect -a x86_64 -A "$KC" 2>/dev/null | awk -F'\t' -v e="$EXT/" '$1 ~ /^[A-Za-z]+\.[A-Za-z0-9.-]+$/ && $3 ~ /^\// && index($3, e) != 1 {print $3}' | sort -u; }
build() {                                         # folder with the kexts, new collection. The same kexts as now must be in it
  local more=() k
  while IFS= read -r k; do [ ! -d "$k" ] || more+=(--bundle-path "$k"); done < <(outside)
  kmutil create -n aux --volume-root / "${KARG[@]}" -B "$KB" -S "$KS" --repository "$1" ${more[@]+"${more[@]}"} -A "$2" -z >"$T/kmutil.txt" 2>&1 || { tail -4 "$T/kmutil.txt"; return 1; }
  list "$KC" >"$T/was"; list "$2" >"$T/now"
  [ -s "$T/was" ] && [ -z "$(comm -23 "$T/was" "$T/now")" ] || { echo "missing from the new collection: $(comm -23 "$T/was" "$T/now" | tr '\n' ' ')"; return 1; }
}
own() { xattr -cr "$@"; chown -R root:wheel "$@"; chmod -R go-w,a+rX "$@"; }
confirmed() {                                     # XeGfx counts a start as failed until the desktop was up for a while. 1: still so
  local i; for i in $(seq 1 ${T_WAIT:-66}); do case "$(nvget xegfx-boot-starts)" in ''|%00|%80) return 0;; esac; sleep 5; done; return 1
}
# what an update replaces, under the root. The start-up job and its folder come last: see back.sh
items() {
  local k; for k in $KX; do echo "Library/Extensions/$k.kext"; done
  printf 'Library/GPUBundles/%s\n' NVMTLDriverXe.bundle nvmtl-xe nvmtl-xe-allow.txt
  for k in $TOOLS fixes speed; do echo "Library/XeGfx-G15/$k"; done; echo Library/XeGfx-G15/hdmi; echo $LD
}
job() { cat <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.t14.hdmi</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>/Library/XeGfx-G15/hdmi/boot.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Interactive</string>
</dict></plist>
X
}
stage() {                                         # everything of the new version, ready under $N, on the same disk
  local k f
  mkdir -p "$N/Library/Extensions" "$N/Library/GPUBundles" "$N/Library/XeGfx-G15/hdmi" "$N/Library/LaunchDaemons" || return 1
  for k in $KX; do ditto "$P/kexts/$k.kext" "$N/Library/Extensions/$k.kext" || return 1; done
  ditto "$P/NVMTLDriverXe.bundle" "$N/Library/GPUBundles/NVMTLDriverXe.bundle" && ditto "$P/nvmtl-xe" "$N/Library/GPUBundles/nvmtl-xe" || return 1
  echo '!*' >"$N/Library/GPUBundles/nvmtl-xe-allow.txt"
  for f in xe-live video-direct ml-on-intel; do [ ! -f "$GB/nvmtl-xe/$f" ] || cp "$GB/nvmtl-xe/$f" "$N/Library/GPUBundles/nvmtl-xe/$f" || return 1; done   # switches stay as they are
  mkdir -p "$N/Library/GPUBundles/nvmtl-xe/aircache" "$N/Library/GPUBundles/nvmtl-xe/spvcache"
  for k in $TOOLS; do cp -X "$P/$k" "$N/Library/XeGfx-G15/$k" || return 1; done
  cp -X "$A/boot.sh" "$N/Library/XeGfx-G15/hdmi/boot.sh" || return 1
  [ ! -f "$S/boot.log" ] || cp "$S/boot.log" "$N/Library/XeGfx-G15/hdmi/"
  job >"$N/$LD" && plutil -lint -s "$N/$LD" || return 1
  own "$N"; chmod 644 "$N/$LD"; for k in $TOOLS; do chmod 755 "$N/Library/XeGfx-G15/$k"; done; chmod 644 "$N/Library/XeGfx-G15/VERSAO"
  chown _windowserver:wheel "$N/Library/GPUBundles/nvmtl-xe/aircache" "$N/Library/GPUBundles/nvmtl-xe/spvcache"
  for k in "$N"/Library/Extensions/*.kext "$N/Library/GPUBundles/NVMTLDriverXe.bundle" "$N"/Library/GPUBundles/nvmtl-xe/*.dylib; do
    codesign --verify --strict "$k" 2>/dev/null || { echo "$(basename "$k") did not pass its check."; return 1; }; done
}
update() {
  local st i n p ok out k
  (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet >/dev/null 2>&1) || stop "A file of this app is damaged. Download it again. Nothing was changed."
  st=$(state); case "$st" in old|stale) ;; new*) stop "This version is already installed.";; *) stop "This is for XeGfx 0.3.0, installed is '$(version)'. Nothing was changed.";; esac
  case "$(sw_vers -productVersion)" in 26.*) ;; *) stop "This is for macOS 26. Nothing was changed.";; esac
  [ "$(df -k "$B" | awk 'NR == 2 { print $4 }')" -gt 1500000 ] || stop "There is too little free space: 1.5 GB is needed. Nothing was changed."
  for k in $KX; do [ -d "$EXT/$k.kext" ] || stop "$k.kext is not installed. Nothing was changed."; done
  confirmed || stop "XeGfx has not confirmed this start yet. Try again in a few minutes. Nothing was changed."
  mkdir -p "$V" || stop "No room to work in. Nothing was changed."
  for p in "$V"/taken-out "$V"/before.used.* "$V"/trial.passed; do [ ! -e "$p" ] || mv "$p" "$T/"; done
  N=$V/new; [ ! -e "$N" ] || mv "$N" "$T/new.stale"
  stage || { mv "$N" "$T/"; stop "The new files could not be prepared. Nothing was changed."; }
  # a trial of the collection in the temporary folder first
  mkdir -p "$T/ext"; for k in "$EXT"/*.kext; do n=$(basename "$k" .kext); case " $KX " in *" $n "*) ;; *) ditto "$k" "$T/ext/$n.kext" || stop "Could not copy $n. Nothing was changed.";; esac; done
  for k in $KX; do ditto "$N/Library/Extensions/$k.kext" "$T/ext/$k.kext" || stop "Could not copy $k. Nothing was changed."; done; own "$T/ext"
  build "$T/ext" "$T/try.kc" || { mv "$N" "$T/"; stop "The new drivers do not go together here. Nothing was changed."; }
  # where the present files go: kept as the version to go back to, unless that one is kept already
  # (back.sh can put it back from the first moved file on, also after a power cut in the middle of this)
  if [ "$st" = old ]; then O=$V/before; [ ! -e "$O" ] || mv "$O" "$T/before.stale"; else O=$T/replaced; cp "$V/build" "$T/build.was"; fi
  mkdir -p "$O" && cp -p "$KC" "$O/aux.kc" && cmp -s "$KC" "$O/aux.kc" && cp -X "$A/back.sh" "$V/back.sh" && chown root:wheel "$V/back.sh" && chmod 755 "$V/back.sh" || stop "Could not save the present version. Nothing was changed."
  nvget xegfx-hdmi-auto >"$O/auto"
  items | while read -r p; do if [ -e "$R/$p" ]; then echo "+ $p"; else echo "- $p"; fi; done >"$O/list"; [ "$(wc -l <"$O/list")" -eq "$(items | wc -l)" ] || stop "Could not save the present version. Nothing was changed."; sync
  ok=1; n=0
  while read -r i p; do
    n=$((n + 1)); if [ "$i" = + ]; then mv "$R/$p" "$O/$n" || { ok=; break; }; fi
    [ ! -e "$N/$p" ] || { mkdir -p "$(dirname "$R/$p")"; mv "$N/$p" "$R/$p"; } || { ok=; break; }
  done <"$O/list"
  [ -z "$ok" ] || build "$EXT" "$KC.t14-new" || ok=
  [ -z "$ok" ] || { build_id >"$V/build" && date >"$V/trial" && sync && mv -f "$KC.t14-new" "$KC"; } || ok=
  if [ -z "$ok" ]; then                           # all of it back, by the same list
    n=0; while read -r i p; do n=$((n + 1)); [ -e "$O/$n" ] || [ "$i" = - ] || continue; [ ! -e "$R/$p" ] || mv "$R/$p" "$T/un.$n"; [ "$i" = - ] || mv "$O/$n" "$R/$p"; done <"$O/list"
    cmp -s "$O/aux.kc" "$KC" || cp -p "$O/aux.kc" "$KC"; [ ! -e "$KC.t14-new" ] || mv "$KC.t14-new" "$T/"; mv "$V/build" "$V/trial" "$T/" 2>/dev/null; [ ! -f "$T/build.was" ] || cp "$T/build.was" "$V/build"
    mv "$O" "$T/un.made"; mv "$N" "$T/"; sync; stop "Not installed. Everything is as it was."
  fi
  mv "$N" "$T/new.empty"
  sync; echo "Installed. Restart your Mac now."
}
undo() {
  local n i p ok=1 auto
  installed || stop "The new version is not installed, so there is nothing to undo."
  [ -s "$V/before/aux.kc" ] && [ -f "$V/before/list" ] || stop "The version from before is not there any more. Nothing was changed."
  confirmed || true
  # a trial in the temporary folder first: other kexts may have changed since
  mkdir -p "$T/ext"; for i in "$EXT"/*.kext; do n=$(basename "$i" .kext); case " $KX " in *" $n "*) ;; *) ditto "$i" "$T/ext/$n.kext" || stop "Could not copy $n. Nothing was changed.";; esac; done
  n=0; while read -r i p; do n=$((n + 1)); case "$p" in *.kext) ditto "$V/before/$n" "$T/ext/$(basename "$p")" || ok=;; esac; done <"$V/before/list"
  [ -n "$ok" ] && own "$T/ext" && build "$T/ext" "$T/back.kc" || stop "The drivers from before do not go together any more. Nothing was changed."
  auto=$(cat "$V/before/auto" 2>/dev/null)
  /bin/bash "$V/back.sh" || stop "Press Undo again."
  # back.sh put the collection of then; this one also has the kexts that came since, each from where it is now
  if build "$EXT" "$KC.t14-new"; then mv -f "$KC.t14-new" "$KC"; else [ ! -e "$KC.t14-new" ] || mv "$KC.t14-new" "$T/"; fi
  for p in "$V"/taken-out "$V"/before.used.*; do [ ! -e "$p" ] || mv "$p" "$T/"; done
  flag "${auto:-0}"; echo "XeGfx 0.3.0 is back, as it was. Restart your Mac now."
}
if [ "${1:-}" = state ]; then state; exit 0; fi
if [ "${1:-}" = report ]; then /bin/bash "$A/report.sh" "${2:?}"; exit 0; fi
[ "$(id -u)" = 0 ] || stop "This needs your password."
T=$(mktemp -d /private/tmp/xt.XXXXXX) || stop "No temporary folder."; chmod 755 "$T"; mkdir -p "$B"
case "${1:-}" in
  update) update;;
  undo) undo;;
  hdmi-on) installed || stop "Install this version first."; confirmed || stop "XeGfx has not confirmed this start yet. Try again in a few minutes."
    [ ! -e "$S/failed" ] || mv "$S/failed" "$T/"; flag 1 || stop "That did not work."; sync; echo "HDMI is ready from the next start on.";;
  hdmi-off) installed || stop "Install this version first."; confirmed || stop "XeGfx has not confirmed this start yet. Try again in a few minutes."; flag 0; sync; echo "HDMI is off from the next start on.";;
  *) stop "update, undo, hdmi-on, hdmi-off, state or report";;
esac
