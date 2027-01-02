#!/usr/bin/env python3
"""efi.py <repo checkout of main> <out folder> : the whole EFI for Ventura 13.7.8 on the T14 Gen 4, which also still starts his Tahoe.
Needs in the current folder: VoodooI2C (touchpad-rx-out), AirportItlwm-Ventura.kext, AirportItlwm-Tahoe.kext, IOSkywalkFamily.kext, IO80211FamilyLegacy.kext, XeGfxWebKit.kext"""
import copy, os, plistlib, shutil, sys
src, out = sys.argv[1] + '/EFI', sys.argv[2] + '/EFI'; shutil.copytree(src, out); K = out + '/OC/Kexts/'
os.remove(out + '/OC/config-wex.plist')
p = plistlib.load(open(out + '/OC/config.plist', 'rb')); add = p['Kernel']['Add']
drop = ['CASyncFix', 'IntelHybridCores', 'AMFIAnchor', 'AMFIAnchorInjector', 'AMFIPass', 'itlwm', 'WhateverXe', 'CpuTopologyRebuild', 'SimpleHDA', 'SharedCacheWire']
for d in drop: shutil.rmtree(K + d + '.kext')
add[:] = [k for k in add if k['BundlePath'][:-5] not in drop and not k['BundlePath'].endswith('VoodooPS2Controller.kext/Contents/PlugIns/VoodooInput.kext')]
shutil.rmtree(K + 'VoodooPS2Controller.kext/Contents/PlugIns/VoodooInput.kext')
at = lambda n: next(i for i, k in enumerate(add) if k['BundlePath'] == n + '.kext')
def entry(name, comment, lo='', hi='', exe=None):
    return {'Arch': 'x86_64', 'BundlePath': name + '.kext', 'Comment': comment, 'Enabled': True, 'ExecutablePath': f'Contents/MacOS/{exe or name}', 'MaxKernel': hi, 'MinKernel': lo, 'PlistPath': 'Contents/Info.plist'}
# the controller driver of his touchpad: one interrupt per burst, as Linux does it
shutil.copy('VoodooI2C', K + 'VoodooI2C.kext/Contents/MacOS/VoodooI2C')
# Wi-Fi: Ventura has the system half itself; Tahoe keeps its three
shutil.rmtree(K + 'AirportItlwm.kext')
for n in ('AirportItlwm-Ventura', 'AirportItlwm-Tahoe', 'IOSkywalkFamily', 'IO80211FamilyLegacy', 'XeGfxWebKit'): shutil.copytree(n + '.kext', K + n + '.kext')
i = at('AirportItlwm'); add[i:i + 1] = [entry('AirportItlwm-Ventura', 'Wi-Fi, Ventura: no root patch needed', '22.0.0', '22.99.99', 'AirportItlwm'), entry('AirportItlwm-Tahoe', 'Wi-Fi, Tahoe (with the OCLP root patch)', '25.0.0', '', 'AirportItlwm')]
for n in ('IOSkywalkFamily', 'IO80211FamilyLegacy'): add[at(n)]['MinKernel'] = '25.0.0'
for b in p['Kernel']['Block']: b['MinKernel'] = '25.0.0'
add.insert(at('Lilu') + 1, entry('XeGfxWebKit', "Safari's GPU process may load the XeGfx driver"))
# headphones after sleep: what jack.sh sets (ALC257, layout 11)
a = plistlib.load(open(K + 'AppleALC.kext/Contents/Info.plist', 'rb')); n = 0
for c in a['IOKitPersonalities']['as.vit9696.AppleALC']['HDAConfigDefault']:
    if c.get('CodecID') == 0x10EC0257 and c.get('LayoutID') == 11:
        assert c['WakeConfigData'].hex() == '01470c02'; c['WakeConfigData'] = bytes.fromhex('01470c0202170c0201970725'); n += 1
assert n == 1; plistlib.dump(a, open(K + 'AppleALC.kext/Contents/Info.plist', 'wb'), sort_keys=False)
nv = p['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']; gone = {'-v', 'ctrsmt=off', 'hcpower=4,2'}
nv['boot-args'] = ' '.join(x for x in nv['boot-args'].split() if x not in gone)
plistlib.dump(p, open(out + '/OC/config.plist', 'wb'), sort_keys=False)
# every entry is there, nothing is there without an entry
have = {k['BundlePath'] for k in add}
for k in add:
    assert os.path.isfile(K + k['BundlePath'] + '/' + k['PlistPath']), k
    assert not k['ExecutablePath'] or os.path.isfile(K + k['BundlePath'] + '/' + k['ExecutablePath']), k
for r, ds, _ in os.walk(K):
    for d in ds:
        if d.endswith('.kext') and d != 'AirPortBrcmNIC.kext': assert os.path.relpath(os.path.join(r, d), K) in have, d   # that one is part of Apple's IO80211FamilyLegacy and for other cards
print(len(add), 'kexts;', nv['boot-args'])
