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
    ent=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements','-',str(app)]))
    assert ent['application-identifier']==a.team_id+'.com.rookiei1.pushcall'
    assert not ent.get('get-task-allow')
verify(pathlib.Path(a.archive)/'Products/Applications')
with tempfile.TemporaryDirectory() as d:
    subprocess.run(['ditto','-x','-k',a.ipa,d],check=True)
    verify(pathlib.Path(d)/'Payload')
