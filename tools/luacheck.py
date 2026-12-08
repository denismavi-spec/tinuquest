"""Addon Lua dosyalarini LuaJIT (Lua 5.1 uyumlu, WoW gibi) ile derleyip sozdizimi hatasi arar.

Kullanim:  python luacheck.py [klasor ...]   (varsayilan: PalaRota, PalaHeal, PalaBuff, PalaAI, PalaBiS)
"""
import glob, os, sys
from lupa import luajit21

HERE = os.path.dirname(os.path.abspath(__file__))


def check(paths):
    lua = luajit21.LuaRuntime()
    compile_ = lua.eval('function(src, name) local f, err = loadstring(src, name) return err end')
    bad = 0
    for p in paths:
        src = open(p, encoding='utf-8').read()
        err = compile_(src, '@' + os.path.basename(p))
        if err:
            bad += 1
            print('HATA', err)
    return bad


def main():
    dirs = sys.argv[1:] or [os.path.join(HERE, '..', 'addon', n) for n in ('PalaRota', 'PalaHeal', 'PalaBuff', 'PalaAI', 'PalaBiS')]
    files = []
    for d in dirs:
        files += glob.glob(os.path.join(d, '**', '*.lua'), recursive=True)
    bad = check(files)
    print(f'{len(files)} dosya, {bad} hatali')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
