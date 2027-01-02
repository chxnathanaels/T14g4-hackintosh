# finds the full installer of a macOS build in Apple's own catalogue and prints its URL
import plistlib,urllib.request,sys
U='https://swscan.apple.com/content/catalogs/others/index-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog'
c=plistlib.loads(urllib.request.urlopen(U,timeout=90).read()); hit=[]
for k,p in c['Products'].items():
    pk=[x for x in p.get('Packages',[]) if x['URL'].endswith('InstallAssistant.pkg')]
    if not pk: continue
    d=p.get('Distributions',{}); d=d.get('English') or d.get('en')
    t=urllib.request.urlopen(d,timeout=60).read().decode('utf8','replace')
    b=t.split('<key>BUILD</key>')[1].split('<string>')[1].split('<')[0] if '<key>BUILD</key>' in t else '?'
    v=t.split('<key>VERSION</key>')[1].split('<string>')[1].split('<')[0] if '<key>VERSION</key>' in t else '?'
    print(k,v,b,pk[0]['Size'],file=sys.stderr)
    if b==sys.argv[1]: hit.append(pk[0]['URL'])
if not hit: sys.exit('build not in the catalogue')
print(hit[0])
