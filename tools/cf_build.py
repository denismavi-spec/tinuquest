"""CurseForge zip: yalniz calisma zamani dosyalari (toc listesi + media + LICENSE/README).

python tools/cf_build.py  ->  dist/curseforge/TinuQuest-<version>.zip  (ust klasor PalaRota/)
"""
import os
import re
import sys
import zipfile

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(REPO, 'addon', 'PalaRota')
OUT = os.path.join(REPO, 'dist', 'curseforge')
EXTRA = ['PalaRota.toc', 'LICENSE', 'README.md']
SKIP = ('.bak', '.tmp', '.log', '.json', '.psd')


def main():
    toc = open(os.path.join(SRC, 'PalaRota.toc'), encoding='utf-8').read()
    ver = re.search(r'^## Version:\s*(\S+)', toc, re.M).group(1)
    listed = [l.strip().replace('\\', '/') for l in toc.splitlines()
              if l.strip() and not l.startswith('#')]
    files = set(listed) | set(EXTRA)
    for d, _, fs in os.walk(os.path.join(SRC, 'media')):
        for f in fs:
            if not f.endswith(SKIP):
                files.add(os.path.relpath(os.path.join(d, f), SRC).replace('\\', '/'))
    missing = [f for f in files if not os.path.isfile(os.path.join(SRC, f))]
    if missing:
        sys.exit('eksik: %s' % missing)
    os.makedirs(OUT, exist_ok=True)
    zp = os.path.join(OUT, 'TinuQuest-%s.zip' % ver)
    tmp = zp + '.tmp'
    with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in sorted(files):
            z.write(os.path.join(SRC, f), 'PalaRota/' + f)
    os.replace(tmp, zp)
    # dogrulama: toc'taki her dosya zipte
    names = set(zipfile.ZipFile(zp).namelist())
    bad = [f for f in listed if 'PalaRota/' + f not in names]
    if bad:
        sys.exit('zipte yok: %s' % bad)
    print('%s  %d dosya  %.2f MB  (toc: %d dosya, hepsi var)' % (
        zp, len(names), os.path.getsize(zp) / 1048576, len(listed)))


if __name__ == '__main__':
    main()
