# XeGfx 0.3.0 for the ThinkPad T14 Gen 4 (A7A1)

The upstream release (rodgod-rr/XeGfx-intel-drivers, v0.3.0) with one kext rebuilt: XeGfxIntelFB 0.15.3.
Everything else in the package is the release, byte for byte. `t14-a7a1-0.3.0.patch` is the whole change:

- the ADL-P/RPL-P display microcontroller (DMC) firmware for A7A0/A7A1: the main program and the one of pipe A.
  On display 13 pipe A has a power well of its own, and its registers are kept across DC5/DC6 by pipe A's DMC;
  Linux loads both. Without the second one the picture would be lost in DC6
- power wells D, C, B and 2 can be released (`xifb_d13.h`), after the AUX and DDI wells of the other ports
- memory points (QGV) open only with the display's own watermarks for a change of memory speed in place
- watermark levels and PSR only when they fit in the panel's vblank, as i915 checks
- the DMC programs are loaded again after DC9
- the GPU is named Intel Iris Xe Graphics

All of it is behind `xeintelfbpower=` / `debug.xefb_power`, off by default. `g15/teste_d13.cpp` runs the sequences
against a model of the registers. Not run on hardware by the builder.
