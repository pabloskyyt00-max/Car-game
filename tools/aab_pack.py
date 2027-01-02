#!/usr/bin/env python3
"""Hace el paquete de Google Play (.aab) a partir del APK ya compilado: aab_pack.py juego.apk salida.aab bundletool.jar
El código va en el módulo base, que en Google Play no puede pasar de 200 MB, y los recursos del juego en un paquete que se instala a la vez.
La salida va sin firmar: la firma native_build.sh con la clave de subida."""
import json, os, subprocess, sys, tempfile, zipfile

apk, out, jar = map(os.path.abspath, sys.argv[1:])
PACK = 'assetPackInstallTime'


def own(b, hit):
    """Recorre un mensaje «proto» y da a androidx.startup su propia autoridad: Godot pone la misma a los dos proveedores."""
    def num(i):
        v = s = 0
        while True:
            c = b[i]; i += 1; v |= (c & 127) << s; s += 7
            if c < 128: return v, i
    def put(v):
        o = bytearray()
        while v > 127: o.append(v & 127 | 128); v >>= 7
        return bytes(o + bytes([v]))
    hit = hit or (b.startswith(b'\x1a\x08provider') or b'\x1a\x08provider' in b[:12]) and b'InitializationProvider' in b
    o, i, n = bytearray(), 0, 0
    while i < len(b):
        k, j = num(i); w = k & 7
        if w == 2:
            l, j = num(j); x = b[j:j + l]; i = j + l
            if b'.fileprovider' in x:
                if x.endswith(b'.fileprovider') and x.isascii() and x.replace(b'.', b'').isalnum():
                    if hit: x = x[:-13] + b'.androidx-startup'; n += 1
                else: x, m = own(x, hit); n += m
            o += put(k) + put(len(x)) + x
        else:
            e = num(j)[1] if w == 0 else j + (8 if w == 1 else 4); o += b[i:e]; i = e
    return bytes(o), n


run = lambda *a: subprocess.run(a, check=True, stdout=subprocess.DEVNULL)
with tempfile.TemporaryDirectory(dir=os.path.dirname(out)) as w, zipfile.ZipFile(apk) as a:
    names = [i for i in a.infolist() if not i.filename.startswith('META-INF/') and not i.is_dir()]
    lean = w + '/lean.apk'      # solo el manifiesto y los recursos de Android, que hay que pasar a formato «proto»
    with zipfile.ZipFile(lean, 'w') as b:
        for i in names:
            if i.filename == 'AndroidManifest.xml' or i.filename.startswith('res'): b.writestr(zipfile.ZipInfo(i.filename), a.read(i), i.compress_type)
        t = 'res/mipmap-anydpi-v26/themed_icon.xml'      # Godot lo quita si no hay icono de un color, pero la tabla lo sigue nombrando
        if t not in a.namelist(): b.writestr(t, a.read('res/mipmap-anydpi-v26/icon.xml'))
    run('aapt2', 'convert', '--output-format', 'proto', '-o', w + '/proto.apk', lean)
    with zipfile.ZipFile(w + '/base.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=1) as b, zipfile.ZipFile(w + '/proto.apk') as p:
        for i in p.infolist():
            if i.filename != 'AndroidManifest.xml': b.writestr(i.filename, p.read(i)); continue
            m, n = own(p.read(i), False); assert n, 'no encuentro el proveedor repetido'; b.writestr('manifest/AndroidManifest.xml', m)
        for i in names:
            f = i.filename
            if f.startswith('lib/'): b.writestr(f, a.read(i))
            elif f.endswith('.dex') and '/' not in f: b.writestr('dex/' + f, a.read(i))
            elif not f.startswith(('assets/', 'res')) and f != 'AndroidManifest.xml' and not f.startswith('stamp-cert'): b.writestr('root/' + f, a.read(i))
    dump = subprocess.run(['aapt2', 'dump', 'packagename', apk], check=True, capture_output=True, text=True).stdout.strip()
    with open(w + '/m.xml', 'w') as f:
        f.write(f'''<manifest xmlns:android="http://schemas.android.com/apk/res/android" xmlns:dist="http://schemas.android.com/apk/distribution" package="{dump}" split="{PACK}">
<dist:module dist:type="asset-pack"><dist:delivery><dist:install-time/></dist:delivery><dist:fusing dist:include="true"/></dist:module></manifest>''')
    run('aapt2', 'link', '--proto-format', '--manifest', w + '/m.xml', '-o', w + '/m.apk')
    loose = set()
    with zipfile.ZipFile(w + f'/{PACK}.zip', 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as b, zipfile.ZipFile(w + '/m.apk') as p:
        b.writestr('manifest/AndroidManifest.xml', p.read('AndroidManifest.xml'))
        for i in names:
            if not i.filename.startswith('assets/'): continue
            b.writestr(i.filename, a.read(i))
            if i.compress_type == zipfile.ZIP_STORED: loose.add('assets/**.' + i.filename.rsplit('.', 1)[-1] if '.' in i.filename.rsplit('/', 1)[-1] else i.filename)
    with open(w + '/c.json', 'w') as f:      # lo que el juego lee a saltos se instala sin comprimir, como en el APK
        json.dump({'optimizations': {'splitsConfig': {'splitDimension': [{'value': 'LANGUAGE', 'negate': True}]}, 'uncompressNativeLibraries': {'enabled': True, 'alignment': 'PAGE_ALIGNMENT_16K'}}, 'compression': {'uncompressedGlob': sorted(loose)}}, f)
    if os.path.exists(out): os.remove(out)
    run('java', '-jar', jar, 'build-bundle', f'--modules={w}/base.zip,{w}/{PACK}.zip', f'--config={w}/c.json', f'--output={out}')
    print('sin comprimir:', *sorted(loose))
