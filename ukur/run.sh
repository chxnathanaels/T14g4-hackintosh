#!/bin/bash
# the script on a real macOS: its top, ps, log, open and bash. Only what a VM does not have is replaced.
set -u; cd "$(dirname "$0")"; W=$(mktemp -d /tmp/pr.XXXXXX); X=$W/root/Library/GPUBundles/nvmtl-xe; mkdir -p "$W/bin" "$W/root/Library/XeGfx-G15/t14" "$X" "$W/home/Desktop"; echo v0.3.1 > "$W/root/Library/XeGfx-G15/VERSAO"
sw_vers; bash --version | head -1
cat > "$W/w.c" <<'C'
#include <syslog.h>
#include <stdio.h>
#include <time.h>
#include <unistd.h>
int main(int n, char **v) { unsigned a = 0, b = 0, k = 0; volatile double x = 1; for (;;) { FILE *f = fopen(v[1], "r"); a = b = 0; if (f) { fscanf(f, "%u %u", &a, &b); fclose(f); }
  if (a & 4194304u) syslog(LOG_NOTICE, "NVMTL: prof %.1f s: process CPU user 30.0%% | in the driver: draw 3.0%% (%u/s)", 5.0, k++);
  else if (k++ % 8 == 0) syslog(LOG_NOTICE, "NVMTL: CoreAnimation: %u waits in the middle of a frame", k);
  clock_t c = clock(); while (clock() - c < CLOCKS_PER_SEC / 5) x *= 1.0000001; usleep(300000); } }
C
clang -O1 -w -o "$W/WindowServer" "$W/w.c"; "$W/WindowServer" "$X/xe-live" & S=$!
printf '#!/bin/sh\necho %s\n' $S > "$W/bin/pgrep"
printf '#!/bin/sh\necho "Now drawing from Battery Power"\n' > "$W/bin/pmset"
cat > "$W/bin/sysctl" <<C
#!/bin/bash
[ "\$1" = -n ] || exec /usr/sbin/sysctl "\$@"
case \$2 in debug.xeaccel_iop_ok) echo \$((\$(date +%s) % 100000 * 60));; debug.xeaccel_iop_fail) echo 0;; debug.hc_mode) echo 4;; *) exec /usr/sbin/sysctl "\$@";; esac
C
chmod +x "$W"/bin/*
echo "== real WindowServer through ps and top"; R=$(/usr/bin/pgrep -x WindowServer | head -1); ps -o time= -p "$R"; sudo top -l 1 -pid "$R" -stats pid,cycles,instrs | tail -2; sudo top -l 1 -pid $S -stats pid,cycles,instrs | tail -2; sleep 3; sudo top -l 1 -pid $S -stats pid,cycles,instrs | tail -1
E1="T_BIN=$W/bin T_ROOT=$W/root T_HOME=$W/home"
echo "== run"; time sudo $E1 T_SET=1 T_WIN=5 T_PWIN=12 bash ./cek-xegfx.sh; echo "exit $?"
ls -la "$X" "$W/home/Desktop"; cut -c1-300 "$W/home/Desktop/cek-xegfx.txt"
echo "== safari"; /usr/bin/pgrep -x Safari >/dev/null && echo open
echo "== killed without a chance to tidy up"; sudo $E1 bash ./cek-xegfx.sh >"$W/o" 2>&1 & sleep 9; cat "$X/xe-live"; sudo kill -9 $(ps -axo pid,command | awk '/[b]ash .\/cek-xegfx.sh/ && !/sudo/ { print $1; exit }'); sleep 4; ls "$X"; echo "left: $(/usr/bin/pgrep -f cek-xegfx.sh | wc -l)"
kill $S
