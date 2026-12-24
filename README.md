# XeGfx 0.2.2-beta.1 for the ThinkPad T14 Gen 4 (A7A1)

The upstream release (rodgod-rr/XeGfx-intel-drivers, v0.2.2-beta.1) with one kext rebuilt: XeGfxIntelFB 0.15.2.
Everything else in the zip is the release, byte for byte. `t14-a7a1-0.2.2.patch` is the whole change:

- the ADL-P/RPL-P display microcontroller (DMC) firmware, so the screen power bits for DC5/DC6 can be used on A7A0/A7A1
- power wells of display 13 (PW_B, PW_C, PW_D, PW_2) can be released, and memory points (QGV) opened
- the DMC program is loaded again after DC9
- the GPU is named Intel Iris Xe Graphics

All of it is behind `xeintelfbpower=` / `debug.xefb_power`, off by default. Not run on hardware by the builder.
