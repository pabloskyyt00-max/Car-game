#!/usr/bin/env python3
"""Comprime los modelos (.scn) dentro de un APK de Godot, que los guarda sueltos: apk_pack.py entrada.apk salida.apk
El juego los lee siempre hacia delante, así que Android los descomprime al vuelo sin releer nada. Después hay que firmar el APK otra vez."""
import sys, zipfile
import zip_tight

src, dst = sys.argv[1:]
zip_tight.install()
with zipfile.ZipFile(src) as a, zipfile.ZipFile(dst, 'w') as b:
    for i in a.infolist():
        if i.filename.startswith('META-INF/') and i.filename.rsplit('.', 1)[-1] in ('SF', 'RSA', 'MF'): continue      # la firma antigua
        data = a.read(i)
        n = zipfile.ZipInfo(i.filename, i.date_time)
        n.external_attr = i.external_attr
        n.compress_type = i.compress_type
        if i.filename.endswith('.scn'):
            assert data[:4] == b'RSRC', f'{i.filename}: ya viene comprimido; compila con native_build.sh'
            n.compress_type = zipfile.ZIP_DEFLATED
        if n.compress_type == zipfile.ZIP_STORED:      # lo que va suelto se alinea: 16 kB las librerías, 4 bytes el resto
            step = 16384 if n.filename.endswith('.so') else 4
            gap = -(b.fp.tell() + 30 + len(n.filename.encode())) % step
            if 0 < gap < 4: gap += step
            if gap: n.extra = (0xD935).to_bytes(2, 'little') + (gap - 4).to_bytes(2, 'little') + bytes(gap - 4)
        b.writestr(n, data, compresslevel=9)
