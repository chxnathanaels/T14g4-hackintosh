#!/bin/bash
# ThinkPad T14 Gen 4 (i5-1345U, Iris Xe A7A1) on XeGfx: sleep, battery and smoother animations.
#   sudo bash t14.sh install   XeGfx 0.3.0, newer sleep helper, mic driver fix, boot arguments. Restart after it.
#   sudo bash t14.sh test      tries the power settings one by one. What you don't confirm goes back by itself.
#   sudo bash t14.sh report    writes t14-report.txt to your Desktop
#   sudo bash t14.sh keep      uses the tested settings at every start
#   sudo bash t14.sh off       stops using them (needs no restart)
#   sudo bash t14.sh undo      puts the boot arguments and the old sleep helper back
set -u
export LC_ALL=C PATH=${T14_BIN:+$T14_BIN:}/usr/bin:/bin:/usr/sbin:/sbin
A=$(cd "$(dirname "$0")" && pwd)
R=${T14_ROOT:-}                                   # only for the tests on the build machine
B=$R/Library/XeGfx-G15; S=$B/t14; BK=$S/before; EXT=$R/Library/Extensions
OC=${OC:-/Volumes/EFI/EFI/OC}; C="$OC/config.plist"
PB=/usr/libexec/PlistBuddy; NV="NVRAM.Add.7C436110-AB2A-4BBB-A880-FE41995C9F82.boot-args"
NB=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"
LD=$R/Library/LaunchDaemons/local.t14.power.plist
P="$A/XeGfx-0.3.0"; X="$A/extras"

# debug.xefb_power, see the driver's source
WM=1 DCPR=4 DMC=8 WELLS=16 QGV=64 PSR=4096 DC6=16384 PANEL=32768 REFCLK=65536 DC9=131072

root() { [ "$(id -u)" = 0 ] || { echo "Run it with sudo: sudo bash \"$0\" ${1:-}"; exit 1; }; }
stop() { echo; echo "STOPPED: $*"; exit 1; }
get() { sysctl -n "$1" 2>/dev/null; }
bits() { get debug.xefb_power; }
# sets a value and checks that it is really there
put() { sysctl "$1=$2" >/dev/null 2>&1; [ "$(get "$1")" = "$2" ]; }

# ---------------------------------------------------------------- install
efi() {
  [ -f "$C" ] || diskutil mount disk0s1 >/dev/null 2>&1
  [ -f "$C" ] || stop "no OpenCore config at $C. Mount your EFI first, then run this again. Nothing was changed."
  $PB -c "Print $NB" "$C" 2>/dev/null | grep -q -- "-xegfxteste" || stop "the config on this EFI is not set for XeGfx. Nothing was changed."
}
newargs() {                                       # the boot arguments on stdin, the new ones on stdout
  local a new=
  for a in $(cat); do
    case "$a" in -s0ixdbg|-s0ixpcidump|s0ixd3skip=*|-xefbsleep|xegfxboost=*|xeintelfbpower=*) ;; *) new="$new $a";; esac
  done
  echo "${new# } s0ixd3skip=a76d,51fc -xefbsleep xegfxboost=1500"
}
swapkext() {                                      # new, old: a copy next to it first, then the change
  local n=$1 o=$2                                 # on the EFI (FAT) macOS keeps extended attributes in ._ files: not wanted there
  rm -rf "$o.new" && cp -RX "$n" "$o.new" && find "$o.new" -name '._*' -type f -exec rm -f {} + &&
    diff -r -x '._*' "$n" "$o.new" >/dev/null || { rm -rf "$o.new"; return 1; }
  rm -rf "$o" && mv "$o.new" "$o"
}
# XeGfx counts a start as failed until the desktop has been up for 3 minutes. A restart before that makes it sit out the
# next one, so wait for it.
settled() {
  local i
  for i in $(seq 1 66); do
    case "$(nvram xegfx-boot-starts 2>/dev/null | awk '{ print $2 }')" in ''|%00|%80) return 0;; esac
    [ "$i" != 1 ] || echo "  XeGfx is still checking this start. Waiting for it, up to 5 minutes..."
    sleep 5
  done
  echo "  XeGfx did not confirm this start. If the next one comes up slow and plain, restart once more."
}
install() {
  root install
  echo "[1/5] Checking the files"
  (cd "$A" && shasum -a 256 -c SHA256SUMS --quiet) || stop "a file in this folder is damaged. Unzip the download again. Nothing was changed."
  case " $(get kern.bootargs) " in *" -xegfxteste "*) ;; *) stop "this Mac is not running on XeGfx right now. Nothing was changed.";; esac
  efi
  local T; T=$(mktemp -d "${TMPDIR:-/tmp}/t14.XXXXXX") || stop "no temporary folder"
  cp "$C" "$T/config.plist" || stop "could not copy the config. Nothing was changed."
  local old new; old=$($PB -c "Print $NB" "$C"); new=$(echo "$old" | newargs)
  plutil -replace "$NV" -string "$new" "$T/config.plist" && plutil -lint -s "$T/config.plist" || stop "could not prepare the new config. Nothing was changed."
  [ "$($PB -c "Print $NB" "$T/config.plist")" = "$new" ] || stop "the new boot arguments did not read back. Nothing was changed."
  [ -d "$OC/Kexts/S0ixStandby.kext" ] || stop "S0ixStandby.kext is not in this EFI. Nothing was changed."

  mkdir -p "$BK" || stop "could not make $BK"
  if [ ! -f "$BK/config.plist" ]; then
    cp "$C" "$BK/config.plist" && cp -R "$OC/Kexts/S0ixStandby.kext" "$BK/" || stop "could not save the current config. Nothing was changed."
  fi
  echo "[2/5] Microphone driver"
  local mic=
  if [ -d "$EXT/LatSOFAudio.kext" ]; then
    [ -d "$BK/LatSOFAudio.kext" ] || cp -R "$EXT/LatSOFAudio.kext" "$BK/" || stop "could not save the current microphone driver. Nothing was changed."
    swapkext "$X/LatSOFAudio.kext" "$EXT/LatSOFAudio.kext" || stop "could not copy the microphone driver. Restore it with: sudo cp -R $BK/LatSOFAudio.kext $EXT/"
    xattr -cr "$EXT/LatSOFAudio.kext" 2>/dev/null; chown -R root:wheel "$EXT/LatSOFAudio.kext" 2>/dev/null; chmod -R go-w,a+rX "$EXT/LatSOFAudio.kext"
    mic=1; echo "  replaced with 1.0.3"
  else echo "  not installed here, skipped"; fi
  micback() { [ -z "$mic" ] || { swapkext "$BK/LatSOFAudio.kext" "$EXT/LatSOFAudio.kext" && echo "  (microphone driver put back)"; }; }

  echo "[3/5] Trying the XeGfx 0.3.0 install in a temporary folder (about half a minute)"
  bash "$P/instalar.sh" ensaio >"$T/dry.txt" 2>&1 || { tail -5 "$T/dry.txt"; micback; stop "the trial did not work, so nothing was installed. Send me the lines above."; }
  echo "[4/5] Installing XeGfx 0.3.0"
  if [ -f "$R/Library/GPUBundles/nvmtl-xe/xe-live" ]; then mv "$R/Library/GPUBundles/nvmtl-xe/xe-live" "$BK/xe-live"; fi
  ADHOC=1 bash "$P/instalar.sh" instalar >"$T/install.txt" 2>&1 || { tail -12 "$T/install.txt"; micback
    stop "the install failed and XeGfx took itself out. DON'T RESTART YET. Send me the lines above."; }
  grep -q "Reinicie" "$T/install.txt" || { tail -12 "$T/install.txt"; stop "the installer did not finish. DON'T RESTART YET. Send me the lines above."; }

  echo "[5/5] Boot arguments, sleep helper and sleep settings"
  swapkext "$X/S0ixStandby.kext" "$OC/Kexts/S0ixStandby.kext" || stop "could not write the sleep helper to the EFI. The config was not changed. DON'T RESTART YET, send me this."
  cp "$T/config.plist" "$C" && cmp -s "$T/config.plist" "$C" || { cp "$BK/config.plist" "$C"; stop "could not write the config, the old one is back. DON'T RESTART YET, send me this."; }
  touch "$B/sem-sonda"                            # XeGfx's logger stops 3 minutes after the start instead of running for an hour
  local k; for k in hibernatemode standby autopoweroff powernap tcpkeepalive; do pmset -a $k 0 >/dev/null 2>&1; done
  rm -f "$LD" "$S/bits" "$S/pending"
  sync; rm -rf "$T"
  echo; echo "boot-args: $new"; echo; settled
  echo "DONE. Restart now. The first start is slow, because XeGfx builds its shaders again."
}

# ---------------------------------------------------------------- measuring
# milliamps and volts of the battery; negative = discharging. ioreg prints negative numbers as 64 bits without a sign
battery() {
  ioreg -rn AppleSmartBattery -d1 -w0 2>/dev/null | awk '
    function s(v) { return length(v) < 19 ? v + 0 : substr(v, length(v) - 9) - 3709551616 }
    $1 == "\"InstantAmperage\"" { a = s($3); ha = 1 } $1 == "\"Amperage\"" { b = s($3) } $1 == "\"Voltage\"" { v = $3 }
    END { if (!ha) a = b; if (v > 0) printf "%.2f\n", a * v / 1000000 }'
}
cursor() { { printf '\033[?25%s' "$1" >/dev/tty; } 2>/dev/null; }     # l: hidden, h: shown. A blinking one wakes the screen
measure() {                                       # one line: watts of the processor, of the whole laptop, idle states
  local i w f=$1; : >"$f.b"; cursor l
  powermetrics -n 1 -i 15000 --samplers cpu_power >"$f.p" 2>/dev/null & local p=$!
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do sleep 1; w=$(battery); [ -z "$w" ] || echo "$w" >>"$f.b"; done
  wait $p 2>/dev/null; cursor h
  local cpu cst bat
  cpu=$(sed -nE 's/.*package power[^:]*: *([0-9.]+) *W.*/\1/p' "$f.p" | head -1)
  cst=$(sed -nE 's/^Package 0 C-state residency: *([0-9.]+%) *\((.*)\).*/\2/p' "$f.p" | head -1)
  bat=$(tail -10 "$f.b" | awk '$1 < 0 { s -= $1; n++ } END { if (n > 5) printf "%.1f", s / n }')
  MEAS="processor ${cpu:-?} W, whole laptop ${bat:-?} W"; [ -n "$M0" ] || M0=$MEAS
  echo "  $MEAS${cst:+, idle: $cst}"
}
M0= MEAS=
hands() { echo "  Measuring: hands off for 15 seconds..."; }

# Keeps the drivers' last words on disk during the sleep test, for 40 minutes: after a wake with a black screen and a
# forced power-off this is all that is left. The report includes it.
blackbox() {
  ( trap '' HUP; for i in $(seq 1 240); do
      { date; get debug.xefb_power; get debug.xegfx_pm_info; get debug.xefb_sleep_info
        # this one reads the screen's registers: only while it is on
        case "$(get debug.xefb_sleep_info)" in *"| state 2 "*) get debug.xefb_power_info;; esac
        dmesg | tail -150; } >"$S/live.new" 2>&1
      mv -f "$S/live.new" "$S/live.txt"; sync; sleep 10
    done ) </dev/null >/dev/null 2>&1 &
}

# ---------------------------------------------------------------- the test
yes20() { local x; printf '  %s\n  Press Enter within 20 seconds if all is fine (no answer = %s): ' "$1" "${2:-it goes back}"; if read -r -t 20 x; then return 0; else echo; return 1; fi; }
starved() { get debug.xefb_power_info | sed -nE 's/.* arb [0-9a-f]+ status ([0-9a-f])[0-9a-f]+ .*/\1/p' | grep -q '[89a-f]'; }   # the picture ran out of data
# Nobody answered and the screen may be dead: restart, nothing is kept. The flag file decides when the time is up, so
# taking the guard away can never set it off.
guard() { G="$T/armed.$RANDOM$RANDOM"; : >"$G"; ( trap '' HUP INT TERM; sleep "$1"; [ ! -f "$G" ] || { sync; reboot; } ) >/dev/null 2>&1 & }
unguard() { [ -z "${G:-}" ] || rm -f "$G"; G=; }
leave() { rm -f "$T"/armed.* 2>/dev/null; cursor h; put debug.xefb_power "$OK"; echo; echo "Stopped. The step you were in went back, the ones before it stay on until you restart."; exit 1; }
OK=0
try() {                                           # title, bits to add, question, seconds until a restart (0: none)
  local want=$((OK | $2))
  echo; echo "$1"
  [ "$4" = 0 ] || guard "$4"
  starved && local dry=1 || local dry=
  if ! put debug.xefb_power "$want"; then
    put debug.xefb_power "$OK"; unguard; echo "  Not possible on this screen, left as it was."
    get debug.xefb_power_info | sed -nE 's/.*(load -?[0-9]+).*(psr ctl [^|]*).*/  (\1, \2)/p'; return 1
  fi
  sleep 2
  if ! yes20 "$3"; then put debug.xefb_power "$OK"; unguard; echo "  Went back to how it was."; return 1; fi
  if [ -z "$dry" ] && starved; then put debug.xefb_power "$OK"; unguard; echo "  The screen ran out of data for a moment, so this one stays off."; return 1; fi
  unguard; OK=$want; hands; measure "$T/m"; return 0
}
test_() {
  root test
  [ -n "$(bits)" ] || stop "XeGfx's display driver is not running."
  case "$(kmutil showloaded 2>/dev/null | grep XeGfxIntelFB)" in *0.15.3*) ;; *) stop "the new display driver is not loaded yet. Restart first, then run this again.";; esac
  T=$(mktemp -d "${TMPDIR:-/tmp}/t14.XXXXXX") || stop "no temporary folder"; mkdir -p "$S"
  exec > >(tee "$S/test.txt") 2>&1
  trap leave INT TERM HUP
  caffeinate -dis -w $$ >/dev/null 2>&1 &
  settled
  echo "Save your work first. The screen may blink or go black: just wait, it comes back by itself."
  echo "For real battery numbers, unplug the charger."
  printf 'Press Enter to start: '; read -r _
  put debug.xefb_power 0; put debug.xegfx_pm 0
  echo; echo "[0/5] As it is now"; hands; measure "$T/m"

  try "[1/5] Memory can sleep while the screen is on" $((WM | DCPR | QGV)) "Move a window around. No flicker?" 0 ||
    try "[1/5] The same without the memory speed part" $((WM | DCPR)) "Move a window around. No flicker?" 0
  local self=
  try "[2/5] The screen refreshes itself when nothing moves" $PSR "Move the mouse, then leave it still for 5 seconds. No flicker or blinking?" 60 && self=1
  if [ -n "$self" ]; then
    try "[3/5] The display controller sleeps between frames" $((DMC | WELLS | DC6)) "Move a window, leave it still for 5 seconds, move it again. Picture and sound fine?" 60
  else echo; echo "[3/5] The display controller sleeps between frames: skipped, it needs step 2"; fi

  echo; echo "[4/5] Screen fully off and on again, like in sleep: about 6 seconds of black"
  echo "  If it stays black, do nothing: the Mac restarts by itself within a minute and all of this is undone."
  sleep 3; guard 90
  local panel=
  if sysctl debug.xefb_panel_test=4 >/dev/null 2>&1; then
    sleep 9; local i; i=$(get debug.xefb_power_info | sed -nE 's/.*\| (panel [^|]*err -?[0-9]+ [^|]*cr [0-9]+ eq [0-9]+).*/\1/p'); echo "  $i"
    if yes20 "Is the screen back and normal?" "I ask once more" || yes20 "Once more: is the screen back and normal?" "restart"; then
      case "$i" in *"panel on"*"err 0 "*) panel=1;; *) echo "  The driver reports an error, so the screen stays on during sleep.";; esac
    else echo "  No answer twice: restarting."; sync; reboot; sleep 60; exit 1; fi
  else echo "  Not possible on this screen."; fi
  unguard

  echo; echo "[5/5] GPU off and on again, like in sleep: the picture stops for a moment"
  sleep 2; guard 90
  local gpu=
  if put debug.xegfx_pm 1 && sysctl debug.xegfx_pm_test=1 >/dev/null 2>&1; then
    sleep 2; local g; g=$(get debug.xegfx_pm_info); echo "  $g"
    if yes20 "Move a window. Is everything still drawing?" "I ask once more" || yes20 "Once more: is everything still drawing?" "restart"; then
      case "$g" in up*" lost 0 wedged 0 last 0 "*) gpu=1;; esac
    else echo "  No answer twice: restarting."; sync; reboot; sleep 60; exit 1; fi
  fi
  unguard
  [ -n "$gpu" ] || { put debug.xegfx_pm 0; echo "  This one stays off."; }

  [ -z "$panel" ] || { put debug.xefb_power $((OK | PANEL | REFCLK | DC9)) && OK=$((OK | PANEL | REFCLK | DC9)); }
  echo "$OK ${gpu:-0}" >"$S/bits"; rm -rf "$T"; sync; blackbox
  echo; echo "RESULT: power settings $OK, GPU off in sleep: ${gpu:-0}. They are on now, until you restart."
  echo "  before: $M0"
  echo "  now:    $MEAS"
  echo
  echo "Now the real sleep: unplug the charger, close the lid for at least 5 minutes, open it."
  echo "If the screen stays black: wait 30 seconds, then hold the power button. The next start is normal, nothing is kept yet."
  echo "Then run: sudo bash \"$A/t14.sh\" report"
  sleep 1
}

# ---------------------------------------------------------------- keep / off
keep() {
  root keep
  [ -s "$S/bits" ] || stop "run the test first: sudo bash \"$A/t14.sh\" test"
  cat >"$S/power.sh" <<'EOF'
#!/bin/bash
# Screen and GPU power settings of the T14, after the desktop is up. If a start was cut off within two minutes of this,
# the next one leaves them off once, so a bad setting can never lock you out.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
S=/Library/XeGfx-G15/t14; read -r b g <"$S/bits" || exit 0
say() { echo "$(date '+%F %T') $*" >>"$S/power.log"; }
case " $(sysctl -n kern.bootargs) " in *" -xegfxteste "*) ;; *) exit 0;; esac
[ -f "$S/pending" ] && { rm -f "$S/pending"; sync; say "the last start was cut off, left off this time"; exit 0; }
for i in $(seq 1 150); do q=$(sysctl -n debug.xeaccel_iop_ok 2>/dev/null); [ "${q:-0}" -ge 60 ] && break; sleep 2; done
[ "${q:-0}" -ge 60 ] || { say "no desktop on XeGfx, nothing set"; exit 0; }
sleep 8
trap 'rm -f "$S/pending"; exit 0' TERM INT
touch "$S/pending"; sync
sysctl debug.xefb_power="$b" >/dev/null 2>&1; [ "$g" = 1 ] && sysctl debug.xegfx_pm=1 >/dev/null 2>&1
say "asked $b, set $(sysctl -n debug.xefb_power), gpu $(sysctl -n debug.xegfx_pm)"
sleep 120 & wait $!
rm -f "$S/pending"; sync
EOF
  cat >"$LD" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>local.t14.power</string>
<key>ProgramArguments</key><array><string>/bin/bash</string><string>/Library/XeGfx-G15/t14/power.sh</string></array>
<key>RunAtLoad</key><true/>
</dict></plist>
EOF
  chown root:wheel "$LD" "$S/power.sh" 2>/dev/null; chmod 644 "$LD"; chmod 755 "$S/power.sh"
  plutil -lint -s "$LD" || stop "the start file is not valid"
  local b g; read -r b g <"$S/bits"; put debug.xefb_power "$b"; [ "$g" != 1 ] || put debug.xegfx_pm 1
  echo "DONE. The settings ($b) are on now and at every start, about half a minute after the desktop appears."
}
off() {
  root off; rm -f "$LD" "$S/pending"; put debug.xefb_power 0; put debug.xegfx_pm 0
  echo "DONE. The power settings are off and stay off."
}
undo() {
  root undo; efi; [ -f "$BK/config.plist" ] || stop "nothing saved to go back to."
  swapkext "$BK/S0ixStandby.kext" "$OC/Kexts/S0ixStandby.kext" && cp "$BK/config.plist" "$C" && cmp -s "$BK/config.plist" "$C" || stop "could not write to the EFI."
  rm -f "$LD" "$S/pending" "$B/sem-sonda"; sync
  echo "DONE. The boot arguments and the sleep helper are as before. XeGfx 0.3.0 and the new microphone driver stay. Restart."
}

# ---------------------------------------------------------------- report
report() {
  root report; echo "Collecting, about 10 seconds..."
  local u; u=${SUDO_USER:-$(stat -f %Su /dev/console 2>/dev/null)}; local d; d=$(eval echo "~$u")/Desktop; [ -d "$d" ] || d=/tmp
  local f="$d/t14-report.txt" s0; s0=$(ioreg -rc S0ixStandby -d1 -w0 2>/dev/null)
  {
    echo "== $(date) | $(sw_vers -productVersion) $(sw_vers -buildVersion) | $(cat "$B/VERSAO" 2>/dev/null)"
    echo "boot-args: $(get kern.bootargs)"
    kmutil showloaded 2>/dev/null | grep -E "watchthelight|S0ix|LatSOF|Hybrid|Airport" | awk '{print $6, $7}'
    echo "== power"; get debug.xefb_power; get debug.xefb_power_info
    echo "== sleep"; get debug.xefb_sleep_info
    echo "== gpu"; get debug.xegfx_pm; get debug.xegfx_pm_info; get debug.xegfx_freq
    sysctl debug.xeaccel_boost debug.xeaccel_boosts debug.xeaccel_boost_late debug.xeaccel_boost_steady 2>/dev/null
    echo "== display notes"; ioreg -rc XeGfxIntelFramebuffer -d1 -w0 2>/dev/null | grep '"XeFB[A-Za-z]*" = "'
    echo "== mic"; ioreg -rc LatSOFAudioDevice -d1 -w0 2>/dev/null | grep -E '"(Status|Sleep-Park|Wake-Retry|Wake-Retry-Done|Wake-Capture-Rearm)"'
    echo "== sleep helper"; echo "$s0"
    echo "== settings"; pmset -g; pmset -g assertions | sed -n 1,14p
    echo "== last sleeps"; pmset -g log | grep -E " (Sleep|Wake|DarkWake|Failure|WakeDetails|WakeTime) " | tail -60
    echo "== what keeps the processor busy"
    powermetrics -n 1 -i 8000 --samplers cpu_power,interrupts,tasks --show-process-energy 2>/dev/null |
      awk '/^\*\*\* Running tasks/ { t = 1 } /^\*\*\*\*/ { t = 0 } NF && (!t || ++n <= 40)'
    echo "== test"; cat "$S/test.txt" 2>/dev/null; echo "== at start"; tail -20 "$S/power.log" 2>/dev/null
    echo "== log of the sleep test"; cat "$S/live.txt" 2>/dev/null
    echo "== driver log"; dmesg 2>/dev/null | grep -E "XeGfxIntelFB|xegfx: sleep|XeGfx: sleep|LatSOF: (sleep|DSP|wake)|S0ix" | tail -150
  } >"$f" 2>&1
  chown "$u" "$f" 2>/dev/null
  line() { echo "$s0" | grep -F "\"$1\" = " | head -1 | sed 's/^[^=]*= *//'; }
  local ms; ms=$(get debug.xefb_sleep_info | sed -nE 's/.*slept ([0-9]+) ms.*/\1/p' | head -1); ms=${ms:-0}
  echo "Last sleep: $((ms / 60000)) min $((ms / 1000 % 60)) s"
  echo "  processor fully asleep: $(line 'Last halt C-state percent' | sed -nE 's/.*"PC10"=([0-9]+).*/\1%/p')"
  echo "  whole chipset asleep:   $(line 'Last LPM substates' | tr -d '"')"
  echo "  parts still on:         $(line 'Last SLP_S0 blockers at halt' | tr -d '()"' | sed 's/,/, /g')"
  echo "  wakes in the last sleeps: $(pmset -g log | grep -E ' (Wake|DarkWake) ' | tail -5 | sed -nE 's/^[^ ]+ ([0-9:]+) [^ ]+ *(Wake|DarkWake).*due to ([^ ]+).*/\1 \3;/p' | tr '\n' ' ')"
  echo; echo "Saved: $f"
}

case "${1:-}" in
  install) install;; test) test_;; report) report;; keep) keep;; off) off;; undo) undo;;
  newargs) newargs;;                              # used by the tests
  *) sed -n 2,8p "$0"; exit 1;;
esac
