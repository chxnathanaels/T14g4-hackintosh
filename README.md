# LatSOFAudio for ThinkPad T14 Gen 4 (Raptor Lake-P, 8086:51CA)

Experimental port of [macintelk/LatSOFAudio](https://github.com/macintelk/LatSOFAudio)
(fork of [pokipoi/LatSOF-Audio](https://github.com/pokipoi/LatSOF-Audio)) for the T14 Gen 4 built-in
digital microphones.

Changes from upstream:
- matches the Raptor Lake-P/U/H cAVS controller 8086:51CA (Linux drives it with the TGL ops)
- embeds `sof-rpl.ri` (SOF 2.2.0, IPC3) from this laptop's Linux install instead of `sof-tgl.ri`
- built with a macOS 13 minimum so it can load on Ventura

Branch `latsof-tahoe` (version 1.0.4):
- rebased on macintelk/LatSOFAudio 5d63408 (Tahoe-tested on TGL, patch-69 sleep fix)
- built on the macOS 26 runner against the macOS 26 SDK
- shows up as "MacBook Pro Microphone" (maker Apple Inc.) instead of the Dell Latitude 3410 names
- latsof-default-input also matches the new name
- 1.0.4: a background (dark) wake leaves the DSP off. macOS does not announce the sleep that follows one, so the DSP stayed on
  for the rest of the night (`dark_wake.h`)
- 1.0.3: the DSP cores are powered down when macOS announces a sleep, as Linux does (hda_suspend). Before, they kept
  running through Deep Idle (S0ix), all HDA power domains stayed on and the chipset never reached SLP_S0

Linux on this laptop: 2 DMICs in NHLT (48 kHz, 2 ch), IPC3 firmware `intel/sof/sof-rpl.ri`,
topology `sof-hda-generic-2ch.tplg`.

MIT (see LICENSE); SOF firmware BSD-3-Clause/GPL-2.0 (see LICENSE.sof).
