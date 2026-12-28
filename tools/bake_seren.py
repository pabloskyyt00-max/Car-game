#!/usr/bin/env python3
"""Pasa el desplazamiento de las puertas y el capó del Seren GT a sus vértices. Los vinilos, el dorsal y la publicidad se calculan
con la posición del vértice en el coche: con piezas que tienen centro propio salían descolocados. Repetirlo no cambia nada."""
import json, os, struct
import numpy as np
F = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/car/seren_gt.glb')
b = bytearray(open(F, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 20 + n + 8; done = set()
for q in j['nodes']:
    if q.get('name') not in ('DoorL', 'DoorR', 'Hood') or 'translation' not in q: continue
    assert 'rotation' not in q and 'scale' not in q and 'children' not in q
    t = np.array(q.pop('translation'), np.float32)
    for p in j['meshes'][q['mesh']]['primitives']:
        i = p['attributes']['POSITION']
        if i in done: continue
        done.add(i); a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; assert v.get('byteStride', 12) == 12
        o = base + v.get('byteOffset', 0) + a.get('byteOffset', 0); m = np.frombuffer(b, np.float32, a['count'] * 3, o).reshape(-1, 3) + t
        b[o:o + m.nbytes] = m.astype(np.float32).tobytes(); a['min'] = m.min(0).tolist(); a['max'] = m.max(0).tolist()
s = json.dumps(j, separators=(',', ':')).encode(); s += b' ' * (-len(s) % 4); r = b[20 + n:]
open(F, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(s) + len(r)) + struct.pack('<I4s', len(s), b'JSON') + s + r); print(len(done), 'mallas movidas')
