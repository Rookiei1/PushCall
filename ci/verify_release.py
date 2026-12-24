import argparse, pathlib, subprocess, tempfile, plistlib
p = argparse.ArgumentParser()
for name in ('archive','ipa','team-id','version','build-number'):
    p.add_argument('--'+name,required=True)
a=p.parse_args()
def verify(path):
    apps=list(path.glob('*.app'))
    assert len(apps)==1
    app=apps[0]
    subprocess.run(['codesign','--verify','--deep','--strict',str(app)],check=True)
    sig=subprocess.check_output(['codesign','-dvvv',str(app)],stderr=subprocess.STDOUT).decode()
    if 'TeamIdentifier='+a.team_id not in sig.splitlines():
        raise ValueError('Unexpected signing team')
    if not any(line.startswith('Authority=Apple Distribution:') for line in sig.splitlines()):
        raise ValueError('Apple Distribution identity required')
    info=plistlib.loads((app/'Info.plist').read_bytes())
    assert info['CFBundleIdentifier']=='com.rookiei1.pushcall'
    assert info['CFBundleVersion']==a.build_number and info['CFBundleShortVersionString']==a.version
    assert info['NSCameraUsageDescription'] and info['NSAlarmKitUsageDescription']
    assert (app/'Coach.caf').stat().st_size>0 and (app/'Assets.car').exists()
    raw=subprocess.check_output(['codesign','-d','--entitlements',':-',str(app)])
    # Some versions prepend a binary code-signing blob header.
    if b'<plist' in raw:
        start=raw.index(b'<plist')
        end=raw.index(b'</plist>',start)+len(b'</plist>')
        ent=plistlib.loads(raw[start:end],fmt=plistlib.FMT_XML)
    elif b'bplist00' in raw:
        ent=plistlib.loads(raw[raw.index(b'bplist00'):])
    else:
        raise ValueError('No signed entitlement plist found')
    assert ent['application-identifier']==a.team_id+'.com.rookiei1.pushcall'
    assert not ent.get('get-task-allow')
verify(pathlib.Path(a.archive)/'Products/Applications')
with tempfile.TemporaryDirectory() as d:
    subprocess.run(['ditto','-x','-k',a.ipa,d],check=True)
    verify(pathlib.Path(d)/'Payload')
