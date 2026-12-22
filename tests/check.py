"""Checks the source tree without building it: python3 tests/check.py [--packages]"""
import configparser
import json
import re
import sys
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
chroot = root / 'config/includes.chroot'
problems = []


def check(ok, text):
    if not ok:
        problems.append(text)


def ini(path):
    c = configparser.ConfigParser(interpolation=None, strict=True, delimiters=('=',))
    c.optionxform = str
    c.read_string(path.read_text('utf-8'))
    return c


files = [p for p in root.rglob('*') if p.is_file() and '.git' not in p.parts]
for p in files:
    name = p.relative_to(root).as_posix()
    data = p.read_bytes()
    check(p.suffix == '.png' or b'\r' not in data, f'{name}: Windows line endings')
    if data.startswith(b'#!') or p.suffix == '.chroot' and 'hooks' in p.parts:
        check(data.startswith(b'#!/bin/sh\n'), f'{name}: first line must be #!/bin/sh')
    try:
        if p.suffix == '.svg':
            ET.fromstring(data)
        elif p.suffix == '.json':
            json.loads(data)
        elif p.suffix in ('.colors', '.desktop', '.plymouth', '.ini', '.conf', '.user') or p.name.endswith('rc') or p.name in ('kdeglobals', 'defaults', 'mimeapps.list'):
            ini(p)
    except (ET.ParseError, ValueError, configparser.Error) as e:
        problems.append(f'{name}: {e}')

# Everything the desktop refers to must exist
for look in (chroot / 'usr/share/plasma/look-and-feel').iterdir():
    c = ini(look / 'contents/defaults')
    check(json.loads((look / 'metadata.json').read_text('utf-8'))['KPlugin']['Id'] == look.name, f'{look.name}: wrong Id')
    check((chroot / f"usr/share/color-schemes/{c['kdeglobals][General']['ColorScheme']}.colors").exists(), f'{look.name}: colour scheme missing')
    theme = c['kwinrc][org.kde.kdecoration2']['theme'].replace('__aurorae__svg__', '')
    folder = chroot / 'usr/share/aurorae/themes' / theme
    check((folder / f'{theme}rc').exists(), f'{look.name}: window theme missing')
    ids = {e.get('id') for e in ET.parse(folder / 'decoration.svg').iter()}
    for part in ('topleft', 'top', 'topright', 'left', 'center', 'right', 'bottomleft', 'bottom', 'bottomright'):
        check({f'decoration-{part}', f'decoration-inactive-{part}'} <= ids, f'{theme}: decoration-{part} missing')
    for button in ('close', 'minimize', 'maximize', 'restore'):
        ids = {e.get('id') for e in ET.parse(folder / f'{button}.svg').iter()}
        check({'active-center', 'hover-center', 'pressed-center', 'inactive-center'} <= ids, f'{theme}: states of {button} missing')
default = ini(chroot / 'etc/xdg/kdeglobals')['KDE']['LookAndFeelPackage']
check((chroot / 'usr/share/plasma/look-and-feel' / default).is_dir(), 'the default look is missing')

packages = [x for x in re.sub(r'#.*', '', (root / 'config/package-lists/mekos.list.chroot').read_text('utf-8')).split()]
check(len(packages) == len(set(packages)), 'a package is listed twice')
if '--packages' in sys.argv:
    q = urllib.parse.urlencode({'package': ' '.join(packages), 's': 'trixie', 'text': 'on'})
    with urllib.request.urlopen(f'https://qa.debian.org/madison.php?{q}', timeout=60) as r:
        found = {line.split('|')[0].strip() for line in r.read().decode().splitlines()}
    for x in sorted(set(packages) - found):
        problems.append(f'the package {x} is not in Debian 13')

print('\n'.join(problems) or f'{len(files)} files and {len(packages)} packages: no problems found')
sys.exit(bool(problems))
