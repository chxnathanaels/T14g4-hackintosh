# NativeXe for the ThinkPad T14 (Xe-LP)

Work in progress: [kc0ver/NativeXe](https://github.com/kc0ver/NativeXe), a Metal driver that compiles
Apple's shaders straight to Intel GPU code, ported from Arc 130T (gfx 12.7) to Iris Xe on Raptor
Lake-U (8086:A7A1, gfx 12.0). It uses XeGfx's kernel driver, nothing here is loaded by the system.

Only the parts under NativeXe's BSD-2-Clause license are here (see LICENSE and licenses/).
`tests/xelp` holds what this port adds: a stress test of the command writers, a decoder check, a
driver build without a GPU, shaders and a coverage tool.
