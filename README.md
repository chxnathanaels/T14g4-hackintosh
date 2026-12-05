# S0ixStandby 0.6.19 + `-s0ixdisppw` (T14 Gen 4 experiment)

Upstream labrouss/S0ixStandby 0.6.19 plus `s0ix-disppw.patch`: at the Deep Idle sleep action, once macOS has set DC9,
release the display power-well requests (PWR_WELL_CTL2) that the WhateverXe display path leaves at 0xfc0f, as Linux i915
does; request them again at the wake action before any driver wakes. Off unless `-s0ixdisppw` (level 2) or
`s0ixdisppw=1|2|3` is set. Report: ioreg property "Display power wells for halt". BSD-3-Clause like upstream.
