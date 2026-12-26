# ThinkPad T14 Gen 4 (Intel) Hackintosh: macOS Tahoe 26.7.4

OpenCore EFI for the **Lenovo ThinkPad T14 Gen 4 (Intel, 13th gen)** running **macOS Tahoe 26.7.4 (25G429)** with
**Metal acceleration on the Intel Iris Xe** (Raptor Lake-U, `8086:A7A1`) through
[XeGfx](https://github.com/rodgod-rr/XeGfx-intel-drivers), and working Modern Standby sleep.

> [!WARNING]
> Experimental. Keep a backup EFI on a USB stick. Tested on build **25G429** only.
>
> The graphics driver, the microphone driver and two Wi-Fi kexts are **not** part of the EFI folder. Read
> [Installation](#installation) before you boot it.

![Desktop](docs/screenshots/desktop.png)

<img src="docs/screenshots/about-this-mac.png" alt="About This Mac" width="300">

---

## Hardware

| Component | Model |
|---|---|
| Laptop | Lenovo ThinkPad T14 Gen 4 (Intel) |
| RAM | 32 GB DDR5-5200 |
| CPU | Intel Core i5-1345U (Raptor Lake-U, 2P + 8E, 12 threads) |
| iGPU | Intel Iris Xe, 80 EU, `8086:A7A1` (given the ID `FFFF` for XeGfx) |
| Display | 14" 1920×1200 60 Hz eDP, Innolux N140JCA-EEL |
| Audio | Realtek ALC287 (layout-id 11), 2 digital microphones on the Intel DSP |
| Wi-Fi / BT | Intel AX211 (CNVi `51F1`) / Intel BT `8087:0033` |
| Touchpad | Synaptics I2C-HID (`TPD0`), GPIO interrupt mode |
| TrackPoint / keyboard | PS/2 |
| Storage | WD PC SN740 NVMe |
| SMBIOS | `MacBookPro16,2` |
| OpenCore | 1.0.8 |

## Status

### Working
- [x] **Metal 4 acceleration** with XeGfx: Liquid Glass, Safari, CapCut, Blender 4.5 (needs [a fix](#blender-45))
- [x] Internal display at native 1920×1200, brightness control
- [x] **Sleep (S0 Deep Idle)**: the lid sleeps and wakes it, and the chipset reaches S0i2.0. In a 5-minute test it spent
  307 of 311 seconds in SLP_S0
- [x] Audio: speakers and headphone jack (AppleALC + AppleHDA)
- [x] Internal microphones (LatSOFAudio)
- [x] Wi-Fi with the native menu (AirportItlwm), Bluetooth
- [x] Touchpad with gestures (VoodooI2C, interrupt mode), TrackPoint, keyboard, brightness keys
- [x] USB-A ports (USB 2 + USB 3)
- [x] Webcam, battery status, NVMe, all 12 CPU threads

### Limitations
- **Idle power**: the panel has no Panel Self Refresh, so the display controller can't sleep between frames. The CPU package
  idles at about 2.4 W with the screen on.
- **CPU scheduling**: macOS treats P- and E-cores the same. `IntelHybridCores` is included but disabled.
- **Fingerprint / Touch ID**: not supported
- **Not tested on this setup**: HDMI, USB-C data, Thunderbolt 4, AirDrop and Continuity
- **Ethernet**: `IntelMausi` is enabled, but the port is turned off in this laptop's BIOS, so it's untested

## Boot arguments

```
keepsyms=1 alcid=11 -alcbeta -v acpi=0xC ctrsmt=off hcpower=4,2 vismooth=4 -s0ixd3 -s0ixhdapm s0ixhdapg=0 -s0ixacnortc -s0ixlans0ix -s0ixlanulp -s0ixwifipm -s0ixecfilter s0ixecignore=3C -xegfxteste xegfxboot=1 amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 s0ixd3skip=a76d,51fc -xefbsleep xegfxboost=1500
```

| Argument | Purpose |
|---|---|
| `-xegfxteste xegfxboot=1` | Turns XeGfx on |
| `xegfxboost=1500` | Raises the GPU clock while animation frames are late, for up to 1.5 s at a time |
| `-xefbsleep` | Lets the XeGfx display driver allow system sleep |
| `amfi_get_out_of_my_way=0x1 amfi=0x80` | AMFI off: needed for the ad hoc signed XeGfx and the OCLP root patches |
| `ipc_control_port_options=0` | Keeps some apps from crashing with AMFI off |
| `acpi=0xC` | Lets macOS use the S0 low-power idle path |
| `-s0ixd3 s0ixd3skip=a76d,51fc` | Puts PCI devices without a driver in D3 for sleep, except these two |
| `-s0ixhdapm s0ixhdapg=0` | Audio controller power management in sleep |
| `-s0ixwifipm` | Wi-Fi in D3 for sleep |
| `-s0ixecfilter s0ixecignore=3C` | Ignores embedded controller events that would wake the laptop by themselves |
| `-s0ixacnortc` | No maintenance wakes by the clock while charging |
| `-s0ixlans0ix -s0ixlanulp` | Ethernet power saving in sleep |
| `alcid=11 -alcbeta` | AppleALC layout for the ALC287 on Tahoe |
| `ctrsmt=off hcpower=4,2` | Used by CpuTopologyRebuild and IntelHybridCores, both disabled here |
| `vismooth=4` | Touchpad smoothing, in the patched VoodooInput |
| `-v keepsyms=1` | Verbose boot and readable panic logs. Remove `-v` once everything works |

`csr-active-config` is `430A0000` (`0xA43`).

## Kexts

### Enabled

| Kext | Version | Purpose |
|---|---|---|
| Lilu | 1.7.3 | Patching framework |
| **S0ixStandby** | 0.10.22 | **Deep Idle (S0ix) sleep** |
| CPUFriend + CPUFriendDataProvider | 1.3.0 / 1.0.1 | CPU power profile (EPP `0x40`) |
| VirtualSMC + SMCBatteryManager + SMCProcessor | 1.3.9 | SMC emulation, battery |
| ECEnabler | 1.0.6 | ThinkPad EC battery fields |
| YogaSMC | 1.5.3 | ThinkPad Fn keys, lid and sensors |
| RestrictEvents | 1.1.7 | CPU name, misc patches |
| NVMeFix | 1.1.4 | NVMe power management |
| AppleALC | 1.9.8 | Audio codec |
| BrightnessKeys | 1.0.4 | Brightness Fn keys |
| VoodooPS2Controller | 2.3.8 | Keyboard, TrackPoint |
| VoodooI2C + VoodooI2CHID | 2.9.1 | Touchpad, with a patched VoodooGPIO (interrupt mode on Raptor Lake) and VoodooInput |
| **USBMap** | (generated) | USB port map for this laptop |
| XHCI-unsupported | 0.9.2 | PCH XHCI `8086:51ED` |
| AirportItlwm (Tahoe, kgp-macPro) | 2.0.0 | Intel Wi-Fi with the native menu |
| IOSkywalkFamily + IO80211FamilyLegacy | 1.2.0 / 1.0.0 | Needed by AirportItlwm. **Not included**, see [Wi-Fi kexts](#2-add-the-wi-fi-kexts) |
| IntelBluetoothFirmware + IntelBTPatcher + BlueToolFixup | 2.5.1 / 2.7.3 | Bluetooth |
| IntelMausi | 1.0.8 | Ethernet |

### Included, but disabled

| Kext | Why |
|---|---|
| WhateverXe, AMFIAnchor + Injector, AMFIPass, CASyncFix, SharedCacheWire | Only for the WhateverXe setup in `config-wex.plist`. Never enable WhateverXe together with XeGfx |
| IntelHybridCores 0.2.2 | P/E-core scheduling. Not tested on this laptop yet |
| CpuTopologyRebuild | **Panics with XeGfx on this laptop** |
| SimpleHDA | Not needed with AppleHDA from the root patch |
| itlwm | Alternative to AirportItlwm with HeliPort. Never enable both |

### In `/Library/Extensions`, not in the EFI

| Kext | Version | Purpose |
|---|---|---|
| **XeGfx** + XeGfxIntelFB (T14 build) | 0.3.0 / 0.15.3 | **Iris Xe acceleration and display** |
| [LatSOFAudio](https://github.com/chxnathanaels/T14g4-hackintosh/tree/latsof-tahoe) (T14 build) | 1.0.3 | Internal microphones |

## ACPI

Everything is in one table, `SSDT-T14G4` (macOS only). It has the CPU objects, `XOSI`, USBX, RTC, EC access, SBUS, PNLF, the USB
hub reset, Deep Idle, lid wake, the Modern Standby `_DSM` wrapper and the `DPOF` stand-in. The source is in `EFI/OC/ACPI/src`.

It needs these three patches, which are already in the config:

| Patch | Purpose |
|---|---|
| `_OSI` → `XOSI` | Windows emulation, which turns on the I2C touchpad paths |
| `PEPD _DSM` → `XDSM` | Lets the table wrap Lenovo's Modern Standby calls |
| `DPOF` → `XDPO` | Lets the package go past PC2/PC3 in sleep |

## USB map

Mapped with [USBMap](https://github.com/corpnewt/USBMap):

| Port | Type | Device |
|---|---|---|
| HS01 / SS01 | 3 | USB-A port A (USB 2 / USB 3) |
| HS07 / SS02 | 3 | USB-A port B (USB 2 / USB 3) |
| HS03 | 255 | Fingerprint reader (Goodix) |
| HS04 | 255 | Webcam |
| HS10 | 255 | Bluetooth |
| HS02, HS05, HS06, HS08, HS09, HS11, HS12 | 9 | USB-C candidates (USB 2), not identified yet |

The Thunderbolt controller (`TXHC`) is left out of the map.

## Installation

### 1. BIOS and SMBIOS
- Secure Boot: **off**. Everything else default (UEFI only).
- **Generate your own SMBIOS** (`MacBookPro16,2`) with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) and replace
  `SystemSerialNumber`, `MLB`, `SystemUUID` and `ROM` in `PlatformInfo > Generic`. The values in this repo are filled in: don't
  use them on your Mac.

### 2. Add the Wi-Fi kexts
`IOSkywalkFamily.kext` and `IO80211FamilyLegacy.kext` are Apple binaries, so they aren't redistributed here. The config expects
them and blocks macOS's own IOSkywalkFamily, so add them **before the first boot**. From OpenCore Legacy Patcher 3.0.0-rc.5:

- [IOSkywalkFamily-v1.2.0.zip](https://github.com/dortania/OpenCore-Legacy-Patcher/raw/3.0.0-rc.5/payloads/Kexts/Wifi/IOSkywalkFamily-v1.2.0.zip)
- [IO80211FamilyLegacy-v1.0.0.zip](https://github.com/dortania/OpenCore-Legacy-Patcher/raw/3.0.0-rc.5/payloads/Kexts/Wifi/IO80211FamilyLegacy-v1.0.0.zip)

Unzip both into `EFI/OC/Kexts`. No Wi-Fi yet? Set `Enabled` to `false` for both kexts, for AirportItlwm, and for the
`IOSkywalkFamily` entry in `Kernel > Block`.

### 3. Boot macOS
Until XeGfx is installed, the screen works without acceleration, so macOS is slow. That's normal.

### 4. Root patches (Wi-Fi and audio)
1. Install the [Kernel Debug Kit](https://github.com/dortania/KdkSupportPkg/releases) for your exact build (25G429 for 26.7.4).
2. Run an OpenCore Legacy Patcher version that supports Tahoe and apply **Modern Wireless** and **Modern Audio**, then restart.

Every macOS update removes these patches. Install the new KDK first, then patch again.

### 5. XeGfx
Read the [XeGfx install guide](https://github.com/rodgod-rr/XeGfx-intel-drivers/blob/v0.3.0/docs/INSTALL.md) first. The installer
stops if `/Library/Extensions` has no third-party kext yet, so do [step 6](#6-microphones) first on a clean system.

1. Download [XeGfx-0.3.0.zip](https://github.com/rodgod-rr/XeGfx-intel-drivers/releases/tag/v0.3.0) and the T14 display driver,
   [XeGfxIntelFB-0.15.3.zip](https://github.com/chxnathanaels/T14g4-hackintosh/raw/xegfx-a7a1-030/out/XeGfxIntelFB-0.15.3.zip),
   to Downloads.
2. Put the T14 driver in the package and install it:
   ```sh
   cd ~/Downloads && mkdir xegfx-t14 && cd xegfx-t14
   unzip -q ../XeGfx-0.3.0.zip && unzip -q ../XeGfxIntelFB-0.15.3.zip
   cd XeGfx-0.3.0
   mv kexts/XeGfxIntelFB.kext ../XeGfxIntelFB-original.kext && mv ../XeGfxIntelFB.kext kexts/
   grep -v '/XeGfxIntelFB\.kext/' SHA256SUMS > sums && find ./kexts/XeGfxIntelFB.kext -type f -exec shasum -a 256 {} + >> sums && mv sums SHA256SUMS
   sudo bash instalar.sh ensaio && sudo ADHOC=1 bash instalar.sh instalar
   ```
3. Wait for `Instalado. Reinicie`, then restart. The first start is slow while shaders are built.

If the desktop doesn't appear, hold the power button and start again. XeGfx turns itself off for one start after a failed one.

What the T14 build changes is in the [`xegfx-a7a1-030` branch](https://github.com/chxnathanaels/T14g4-hackintosh/tree/xegfx-a7a1-030).

### 6. Microphones
Download [LatSOFAudio-T14-Tahoe.zip](https://github.com/chxnathanaels/T14g4-hackintosh/raw/latsof-tahoe/out/LatSOFAudio-T14-Tahoe.zip),
unzip it, and copy the kext:

```sh
sudo cp -R LatSOFAudio-T14-Tahoe/LatSOFAudio.kext /Library/Extensions/
sudo xattr -cr /Library/Extensions/LatSOFAudio.kext
sudo chown -R root:wheel /Library/Extensions/LatSOFAudio.kext
sudo chmod -R 755 /Library/Extensions/LatSOFAudio.kext
sudo kmutil install --volume-root / --update-all
```

Restart. Use version 1.0.3 or newer: older ones keep the audio DSP on in sleep, and the chipset then never sleeps fully.

### 7. Sleep and battery
Turn off hibernation and maintenance wakes:

```sh
for k in hibernatemode standby autopoweroff powernap tcpkeepalive; do sudo pmset -a $k 0; done
```

The display and GPU power settings are off by default in XeGfx. [`tools/t14.sh`](tools/t14.sh) tries them one at a time and undoes
whatever you don't confirm. **Don't close the lid before you've done this.** Unplug the charger, then:

```sh
sudo bash tools/t14.sh test      # answer its questions, then close the lid for 5 minutes and open it
sudo bash tools/t14.sh report    # writes t14-report.txt to the Desktop
sudo bash tools/t14.sh keep      # uses the settings at every start. "off" stops it
```

`install` and `undo` in that script need a separate package and don't work from this repo.

## Notes

### Blender 4.5
With the stock XeGfx 0.3.0, Blender crashes when it draws the outline of a selected object. The fix is a rebuilt shader translator:
[`xegfx-blender-fix` branch](https://github.com/chxnathanaels/T14g4-hackintosh/tree/xegfx-blender-fix). The ready-made `xlate`
file is on the [build page](https://github.com/chxnathanaels/T14g4-hackintosh/actions/runs/51937353347) (needs a GitHub login, and
GitHub deletes it after a while). Unzip it, then in its folder:

```sh
sudo bash blender-fix.sh on      # "off" puts the original back
```

Installing or updating XeGfx puts the original file back.

### Don't run `spindump` or `stackshot`
With XeGfx loaded they can panic the Mac.

### WhateverXe instead of XeGfx
`EFI/OC/config-wex.plist` is the earlier setup with [WhateverXe](https://github.com/b00t0x/WhateverXe) 0.9.0 (T14 patched). It needs
the [WhateverXe Graphics package](https://github.com/b00t0x/WhateverXe-Graphics/releases), and XeGfx removed.

## Useful commands

```sh
system_profiler SPDisplaysDataType | grep -E "Metal|VRAM|Resolution"        # expect Metal 4
kmutil showloaded 2>/dev/null | grep -E "XeGfx|S0ix|LatSOF|Itlwm"           # loaded drivers and versions
ioreg -rlw0 -c S0ixStandby | grep -E "LPM substates|SLP_S0 blockers at halt" # how deep the last sleep was
pmset -g log | grep -E "Entering Sleep|Wake from|DarkWake" | tail           # sleeps and wake reasons
sudo sysctl debug.xefb_power debug.xegfx_pm                                 # XeGfx power settings in use
```

## Older versions

- [WhateverXe 0.8.3, macOS 26.7.1](https://github.com/chxnathanaels/T14g4-hackintosh/tree/017052d)
- [NootedGreen](https://github.com/chxnathanaels/T14g4-hackintosh/tree/nootedgreen-final)

## Credits

- [rodgod-rr/XeGfx-intel-drivers](https://github.com/rodgod-rr/XeGfx-intel-drivers): Iris Xe acceleration and display, and
  [IntelHybridCores](https://github.com/rodgod-rr/IntelHybridCores)
- [labrouss/S0ixStandby](https://github.com/labrouss/S0ixStandby): Deep Idle sleep
- [macintelk/LatSOFAudio](https://github.com/macintelk/LatSOFAudio) and [pokipoi/LatSOF-Audio](https://github.com/pokipoi/LatSOF-Audio): microphones
- [b00t0x/WhateverXe](https://github.com/b00t0x/WhateverXe): the earlier graphics setup, AMFIAnchor, CpuTopologyRebuild
- [OpenIntelWireless](https://github.com/OpenIntelWireless) and kgp-macPro: Intel Wi-Fi and Bluetooth
- [OpenCore Legacy Patcher](https://github.com/dortania/OpenCore-Legacy-Patcher): root patches, AMFIPass, Wi-Fi kexts
- [Acidanthera](https://github.com/acidanthera): OpenCore, Lilu, VirtualSMC, AppleALC, NVMeFix, RestrictEvents, VoodooPS2, CPUFriend, IntelMausi
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C), [zhen-zen/YogaSMC](https://github.com/zhen-zen/YogaSMC),
  [1Revenger1/ECEnabler](https://github.com/1Revenger1/ECEnabler), [corpnewt](https://github.com/corpnewt) (USBMap, ProperTree, GenSMBIOS)
- [Dortania OpenCore Install Guide](https://dortania.github.io/OpenCore-Install-Guide/)

## Disclaimer

For educational purposes. You're responsible for your own hardware and data. Apple's Wi-Fi and graphics binaries aren't
redistributed here.
