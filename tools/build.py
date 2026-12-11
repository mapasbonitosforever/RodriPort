"""Build the RodriPort release files into dist/.

    python tools/build.py

Makes:
  dist/RodriPort_<version>.rmskin            double-click installer for Rainmeter
  dist/RodriPort-Instalador-<version>.zip    full installer (Rainmeter + LibreHardwareMonitor + skin)

The version is read from AppVersion= in skin/RodriPort/RodriPort.ini.
Notes:
  - RodriPort.ini and Variables.inc must stay UTF-16 LE with BOM (Rainmeter needs it for symbols like the degree sign).
  - RodriPort.lua must stay plain ASCII.
"""
import os
import re
import struct
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIN = os.path.join(ROOT, 'skin', 'RodriPort')
INSTALLER = os.path.join(ROOT, 'installer')
DIST = os.path.join(ROOT, 'dist')


def version():
    raw = open(os.path.join(SKIN, 'RodriPort.ini'), 'rb').read()
    text = raw.decode('utf-16') if raw[:2] == b'\xff\xfe' else raw.decode('utf-8')
    m = re.search(r'^AppVersion=(\S+)', text, re.M)
    if not m:
        raise SystemExit('AppVersion= not found in RodriPort.ini')
    return m.group(1)


def add_tree(z, src, arc_prefix):
    for root, _, files in os.walk(src):
        for f in sorted(files):
            full = os.path.join(root, f)
            z.write(full, os.path.join(arc_prefix, os.path.relpath(full, src)).replace(os.sep, '/'))


def build_rmskin(v):
    out = os.path.join(DIST, f'RodriPort_{v}.rmskin')
    rmskin_ini = (
        '[rmskin]\r\nName=RodriPort\r\nAuthor=Rodrigo\r\n'
        f'Version={v}\r\nMinimumRainmeter=4.5.0\r\nMinimumWindows=10.0\r\n'
        'LoadType=Skin\r\nLoad=RodriPort\\RodriPort.ini\r\n'
    )
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('RMSKIN.ini', rmskin_ini)
        add_tree(z, SKIN, 'Skins/RodriPort')
    # Rainmeter's .rmskin footer: zip size (int64 LE) + "\0RMSKIN\0"
    size = os.path.getsize(out)
    with open(out, 'ab') as f:
        f.write(struct.pack('<q', size) + b'\x00RMSKIN\x00')
    return out


def build_installer(v):
    out = os.path.join(DIST, f'RodriPort-Instalador-{v}.zip')
    top = 'RodriPort-Instalador'
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in ('Instalar-RodriPort.cmd', 'install.ps1', 'LEEME.txt'):
            z.write(os.path.join(INSTALLER, f), f'{top}/{f}')
        add_tree(z, SKIN, f'{top}/skin/RodriPort')
    return out


if __name__ == '__main__':
    os.makedirs(DIST, exist_ok=True)
    v = version()
    for path in (build_rmskin(v), build_installer(v)):
        print('built', os.path.relpath(path, ROOT))
