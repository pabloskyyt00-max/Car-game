#!/usr/bin/env python3
"""Aligera los modelos de coches y motos ya importados: slim_models.py <carpeta .godot/imported>
Godot guarda cada vértice con 16 bits por eje. En un coche son centésimas de milímetro: los dos últimos bits, y los cuatro últimos de la
orientación, no se ven y son ruido que no hay forma de comprimir. Se redondean (0,15 mm como mucho en cinco metros) y el paquete baja un 7 %.
Solo para compilar las aplicaciones: los modelos del proyecto no se tocan."""
import glob, os, re, struct, sys
import numpy as np

POS, AXIS, ANGLE = 2, 4, 4


def number(b, at, kinds):
    """El valor que sigue a una clave del diccionario: tipo y número, tras el relleno de la cadena"""
    for off in range(8):
        t = struct.unpack_from('<I', b, at + off)[0]
        if t in kinds: return t, at + off + 4
    return 0, 0


def slim(path):
    o = bytearray(open(path, 'rb').read())
    if o[:4] != b'RSRC': sys.exit(f'{path}: viene comprimido; compila con native_build.sh')
    cut = lambda v, n: ((np.minimum(v.astype(np.uint32) + (1 << n >> 1), 65535) >> n) << n).astype(np.uint16)
    done = 0
    for m in re.finditer(rb'vertex_data', bytes(o)):
        t, p = number(o, m.end(), (31,))      # 31: PackedByteArray
        n = struct.unpack_from('<I', o, p)[0] if t else 0
        if not n or n % 12 or p + 4 + n > len(o): continue
        p += 4; k = n // 12
        a = np.frombuffer(bytes(o[p:p + k * 8]), np.uint16).reshape(-1, 4); q = np.frombuffer(bytes(o[p + k * 8:p + n]), np.uint16)
        o[p:p + n] = np.column_stack([cut(a[:, 0], POS), cut(a[:, 1], POS), cut(a[:, 2], POS), cut(a[:, 3], ANGLE)]).tobytes() + cut(q, AXIS).tobytes(); done += 1
    if done: open(path, 'wb').write(o)
    return done


if __name__ == '__main__':
    d, files, parts = sys.argv[1], 0, 0
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'car')
    for kind in ('gen', 'moto', 'lite'):
        for g in glob.glob(os.path.join(here, kind, '*.glb.import')):
            f = re.search(r'path="res://\.godot/imported/([^"]+\.scn)"', open(g, encoding='utf-8').read())
            if f and os.path.exists(os.path.join(d, f.group(1))): parts += slim(os.path.join(d, f.group(1))); files += 1
    print(f'modelos aligerados: {files}, {parts} piezas')
