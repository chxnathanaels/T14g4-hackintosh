# ThinkPerf

Selects the ThinkPad firmware power mode (DYTC, PSC function) from macOS, so the firmware raises the CPU power limit the
way it does for an OS without Intel DTT. Written for the ThinkPad T14 Gen 4 (i5-1345U). Untested at the time of writing.

- Default: performance (MMC 2) on AC, balanced (15) on battery. Boot-arg `tpmode=AC,BAT`, sysctl `debug.tp_mode`, `-tpoff` disables.
- Status: `sysctl debug.tp_stat debug.tp_log`.
