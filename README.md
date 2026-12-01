# IntelHybridCores 0.2.1 — Sequoia port (T14 Gen 4)

Fork of [rodgod-rr/IntelHybridCores](https://github.com/rodgod-rr/IntelHybridCores) 0.2.0 (MIT). Upstream README: `README-upstream.md`.

Change: also runs on macOS Sequoia. Kernel layout for Sequoia 15.8.3 (24H241, xnu-11417.140) was taken from that kernel's
disassembly and xnu-11417 sources; Tahoe behaviour is unchanged.

| Field | Tahoe (xnu-12377) | Sequoia (xnu-11417.140) |
|---|---|---|
| pset preferred / migration mask | 0x8a0 / 0x8a8 | 0x8a8 / 0x8b0 |
| thread.bound_processor | 0x4b0 | 0x4a8 |
| processor.runq | 0x268 | 0x1e0 |
| processor.processor_primary | 0x618 | 0x588 |

Every hook is still installed only if its instruction signature matches; otherwise that part stays off (`sysctl debug.hc_log`).
Built by GitHub Actions: `out/IntelHybridCores-0.2.1-Sequoia-Tahoe.zip`. Untested on hardware at the time of writing.
