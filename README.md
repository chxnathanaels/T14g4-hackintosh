# IntelMausi for Raptor Lake I219 (T14 Gen 4)

Stock acidanthera/IntelMausi 1.0.9 (commit 3797f58) plus `intelmausi-rpl-i219.patch`, which adds the Raptor Lake I219 device IDs
0x0DC5 (I219-LM, the T14 Gen 4's GLAN), 0x0DC6, 0x0DC7, 0x0DC8. They are handled exactly like the Alder/Meteor Lake I219s already
in the driver (`board_pch_cnp`). No other code changes. The built kext is in `out/`.
