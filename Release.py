"""Build a verified Windows package using the modified source tree.
Keep game data and per-player files out of all archives.
"""
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from io import BytesIO
import argparse
import subprocess
from xml.etree import ElementTree as ET

ROOT=BASE=Path(__file__).resolve().parent
PRODUCT='Marathon Achievements'
VERSION='2.0'
NAME=f'{PRODUCT} {VERSION}'
BUNDLE=ROOT/'dist'/(NAME+' Windows.zip')
PLUGIN=BASE/'Plugins'/(PRODUCT+'.zip')
EXE=BASE/'Engine'/'Marathon Goals.exe'
LAUNCHER=BASE/(PRODUCT+'.exe')
SOURCE=EXE.with_name('Engine-source.zip')
NOTICES=EXE.with_name('Dependency-licenses.zip')
PIN='fc4c274359088614b58c91af5daa541504cb50cf'
INSTRUMENTS=(b'BA_FOLD_TRACE',b'BA_PROBE',b'BA_SIGHT_PROBE',b'BA_FRAMETIME',b'BA_DISPLAYLOG',b'BA_CLICK_PROBE',b'BA_MENU_PROBE',b'BA_MENU_LOG',b'BA_AUDIO_PROBE',b'probe_frame',b'soundcheck.log',b'BA_GOAL_TRACE',b'goal-probe.txt')
def digest(data):
    return sha256(data).hexdigest()

def archive(path, files):
    path.parent.mkdir(parents=True,exist_ok=True)
    stage=path.with_suffix('.part')
    with ZipFile(stage,'w') as z:
        for name,data in sorted(files.items()):
            if name.startswith(('/','\\')) or '..' in Path(name).parts or ':' in name or '\\' in name:
                raise ValueError(name)
            info=ZipInfo(name,(2026,12,30,0,0,0))
            info.external_attr=0o100644<<16
            info.create_system=3
            z.writestr(info,data,compress_type=ZIP_DEFLATED,compresslevel=9)
    with ZipFile(stage) as z:
        assert not z.testzip() and sorted(z.namelist())==sorted(files)
        for name,expected in files.items():
            assert z.read(name)==expected,name
    stage.replace(path)
    print(path.name,len(files),'entries',path.stat().st_size,'bytes',digest(path.read_bytes()))

def clean(data,name):
    for marker in INSTRUMENTS:
        if marker in data: raise ValueError(f'Test instrumentation in {name}')
    return data

def native(engine,deps):
    exe_path,source_path,notices_path=(EXE,SOURCE,NOTICES)
    engine=engine.resolve()
    git=lambda *a:subprocess.check_output(['git','-C',str(engine),*a])
    assert git('rev-parse','HEAD').decode().strip()==PIN
    exe=clean(exe_path.read_bytes(),exe_path.name)
    assert exe.startswith(b'MZ')
    assert all(k not in exe for k in (b"BA_Enable",b"BA_Labels",b"BA_Buttons",b"BA_Panel"))
    assert all(k in exe for k in (b"MA_PLUGIN_PATH",b"campaign_event",b"Marathon Achievements 2.0",
                                 b"ACH_VIDMASTER",b"ACH_BIGGER_GUN",b"ACH_CITADEL",b"MA_STEAM_GAME"))
    assert exe==(engine/'VisualStudio/x64/Release/Aleph One.exe').read_bytes()
    tracked=git('ls-files','-z','--','Source_Files','VisualStudio','Resources/Windows',
                'Resources/Library Licenses','COPYING','AUTHORS','THANKS','README.md','vcpkg.json',
                'vcpkg-configuration.json','Steam/LICENSE.txt','Steam/README.txt','Steam/steamshim_parent.cpp')
    inputs=[s.decode() for s in tracked.split(b'\x00') if s]
    inputs.append('Source_Files/ba_campaign.hpp')
    inputs.extend(['Source_Files/standalone.hpp','Source_Files/catalog.hpp'])
    sources={}
    for rel in inputs:
        # The Release x64 target compiles only alephone.rc and its editor icons.
        if rel.startswith(('Resources/Windows/marathon','Resources/Windows/steam-launcher')): continue
        path=engine/rel
        if path.suffix.lower() in {'.dll','.exe','.pdb','.obj','.lib','.wav','.mid','.shps','.scen','.appl','.phys'}:
            raise ValueError('Unexpected engine build input '+rel)
        sources[rel]=clean(path.read_bytes(),rel)
    assert len(sources)>450
    assert b'BA_OFFICIAL_LAUNCH' in exe and b'ba_campaign' in exe
    assert b'ba::campaign.earned_now' in sources['Source_Files/Misc/achievements.cpp']
    assert b'Game._ba_tracked' in sources['Source_Files/Misc/m1_achievements.lua']
    assert sources['COPYING'].splitlines()==(ROOT/'LICENSE').read_bytes().splitlines()
    for fname in ['ba_campaign.hpp','catalog.hpp','standalone.hpp']:
        assert sources['Source_Files/'+fname]==(ROOT/fname).read_bytes()
    assert b'ba::genuine_map' in sources['Source_Files/Lua/lua_script.cpp']
    assert b'ba::local_event' in sources['Source_Files/Misc/preferences.cpp']
    assert b'ba::' not in sources['Source_Files/GameWorld/physics.cpp']
    assert 'Source_Files/ba_aim.hpp' not in sources
    archive(source_path,sources)
    platform=deps/'vcpkg_installed'/'x64-windows-static'
    notices={p.parent.name+'/copyright':p.read_bytes() for p in platform.glob('share/*/copyright')}
    assert len(notices)>75 and 'sdl2/copyright' in notices and 'openal-soft/copyright' in notices
    notices['vcpkg/manifest.json']=(deps/'vcpkg.json').read_bytes()
    notices['vcpkg/x64-windows-static.cmake']=(deps/'trip/x64-windows-static.cmake').read_bytes()
    notices['vcpkg/status.txt']=(platform.parent/'vcpkg/status').read_bytes()
    archive(notices_path,notices)
    for p in (exe_path,source_path,notices_path):
        print(digest(p.read_bytes()),p.name)

def verify_paths(name, data):
    """Reject private Windows build paths, also inside nested archives."""
    if name.lower().endswith('.zip'):
        with ZipFile(BytesIO(data)) as z:
            for member in z.namelist():
                verify_paths(member,z.read(member))
        return
    view=data.lower().replace(b'\x00',b'').replace(b'\\',b'/')
    if any(b':/'+part+b'/' in view for part in (b'users',b'repos')):
        raise ValueError(f'{name} contains personal build paths')

def plugin():
    manifest=(BASE/'Plugin/Plugin.xml').read_bytes()
    root=ET.fromstring(manifest)
    assert root.attrib['name']==PRODUCT and root.attrib['version']==VERSION
    assert root.attrib['campaign_goals']=='trilogy-2'
    assert not {'solo_lua','stats_lua','hud_lua','theme'}.intersection(root.attrib)
    assert len(root)==5 and all(goal.tag=='challenge' for goal in root)
    assert len({entry.attrib['id'] for entry in root})==5
    assert {entry.attrib['event'] for entry in root}=={'air','kills','complete','terminal','clean'}
    archive(PLUGIN,{PRODUCT+'/Plugin.xml':manifest})


def bundle():
    plugin()
    files={}
    def add(name,target=None):
        dest=target or name
        assert dest not in files
        files[dest]=(BASE/name).read_bytes()
    for path in (EXE,LAUNCHER,PLUGIN,SOURCE,NOTICES):
        add(path.relative_to(BASE).as_posix())
    for name in ['README.txt','Creator guide.md','Example/Plugin.xml','Verification.md','LICENSE','AUTHORS']:
        add(name)
    for name in ['Build.ps1','BuildLauncher.ps1','Goals.targets','Launch.cs','Launch.manifest',
                 'Medal.ico','MarathonSession.cs','scenario.lua','Plugin/Plugin.xml','history.lua',
                 'observe.lua','menus.inc','campaign.inc','standalone.hpp','catalog.hpp','ba_campaign.hpp',
                 'bridge.py','apply.py']:
        add(name,'Source/'+name)
    for path in sorted((BASE/'tests').iterdir()):
        if path.suffix in ('.lua','.ps1','.cpp','.cs','.py'):
            add('tests/'+path.name,'Source/tests/'+path.name)
    for name in ('Creator guide.md','Verification.md'):
        for path in ['Plugin/Plugin.xml','scenario.lua','Release.py','Build.ps1','apply.py','tests/','history.lua','catalog.hpp']:
            files[name]=files[name].replace((']('+path).encode(),('](Source/'+path).encode())
    with ZipFile(SOURCE) as src:
        assert not src.testzip()
        for name in ['standalone.hpp','ba_campaign.hpp','catalog.hpp']:
            assert src.read('Source_Files/'+name)==(BASE/name).read_bytes()
        assert (BASE/'scenario.lua').read_bytes() in src.read('Source_Files/Misc/achievements.cpp')
        assert 'Source_Files/ba_aim.hpp' not in src.namelist()
    exe=clean(EXE.read_bytes(),'engine')
    assert all(x in exe for x in [b'MA_PLUGIN_PATH',b'campaign_event',b'campaign_tracking',b'ba_campaign',b'MA_STEAM_GAME'])
    assert all(x not in exe for x in [b'BA_Enable',b'BA_Buttons',b'BA_Panel',b'BA_Hop',b'BA_DamageArt'])
    assert LAUNCHER.read_bytes().startswith(b'MZ') and b'SteamSession' in LAUNCHER.read_bytes()
    assert b'TestLauncher' not in LAUNCHER.read_bytes()
    assert not any(k.lower().endswith(('.dll','.scen','.scea','.shps','.shpa','.sgaa','.sndz','.snda',
                                        '.phys','.phya','.ogg','.lnk','.pdb')) for k in files)
    for rel,data in files.items():
        verify_paths(rel,data)
    files['SHA256SUMS.txt']=''.join(digest(data)+'  '+name+'\n'
                                  for name,data in sorted(files.items())).encode()
    archive(BUNDLE,{NAME+'/'+rel:data for rel,data in files.items()})


if __name__=='__main__':
    if not __debug__: raise SystemExit('Validation requires Python without -O')
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--engine',type=Path)
    p.add_argument('--deps',type=Path)
    p.add_argument('--plugin',action='store_true')
    p.add_argument('--sources-only',action='store_true')
    args=p.parse_args()
    if bool(args.engine)!=bool(args.deps): p.error('--engine and --deps are a pair')
    if args.engine: native(args.engine,args.deps)
    if args.plugin: plugin()
    elif not args.sources_only: bundle()
