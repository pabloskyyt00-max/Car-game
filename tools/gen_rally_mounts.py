"""Mide en la carrocería ligera de cada coche dónde se apoyan las piezas de rally: capó, techo, morro y hueco de la jaula.
python tools/gen_rally_mounts.py → data/rally/mounts.json"""
import json, struct, glob, os
import numpy as np
T = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; C = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def body(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bb = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); t = T[a['componentType']]; c = C[a['type']]; st = v.get('byteStride') or t().nbytes * c
        return np.stack([np.frombuffer(bb, t, c, o + k * st) for k in range(a['count'])]) if st != t().nbytes * c else np.frombuffer(bb, t, c * a['count'], o).reshape(-1, c)
    m = [m for m in j['meshes'] if m['name'] == 'Body'][0]; P = []
    for p in m['primitives']: P.append(acc(p['attributes']['POSITION'])[acc(p['indices']).ravel()].reshape(-1, 3, 3))
    return np.concatenate(P).astype(float)
def ray(T3, o, d):
    """Primer corte de un rayo con la malla"""
    e1 = T3[:, 1] - T3[:, 0]; e2 = T3[:, 2] - T3[:, 0]; p = np.cross(d, e2); det = (e1 * p).sum(1); ok = np.abs(det) > 1e-9; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
    t = o - T3[:, 0]; u = (t * p).sum(1) * inv; q = np.cross(t, e1); v = (q @ d) * inv; h = (e2 * q).sum(1) * inv
    h = h[ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (h > 0)]; return float(h.min()) if len(h) else None
out = {}
for f in sorted(f for f in glob.glob('assets/car/lite/*.glb') if os.path.exists(f'data/vehicles/{os.path.basename(f)[:-4]}.json')):
    i = os.path.basename(f)[:-4]; d = json.load(open(f'data/vehicles/{i}.json')); v = d['visual']; t = body(f); W, H, L = d['dimensions']
    down = lambda x, z: (lambda h: None if h is None else round(3 - h, 3))(ray(t, np.array([x, 3., z]), np.array([0, -1., 0])))
    fwd = lambda x, y: (lambda h: None if h is None else round(-5 + h, 3))(ray(t, np.array([x, y, -5.]), np.array([0, 0, 1.])))
    side = lambda y, z: (lambda h: None if h is None else round(3 - h, 3))(ray(t, np.array([3., y, z]), np.array([-1., 0, 0])))
    zf, gf, gr = v['z_front'], v['glass_front'], v['glass_rear']; cz = d['cameras']['cockpit'][2]
    e = {'hood': [[round(z, 3), down(.30, z)] for z in np.linspace(zf + .12, gf - .05, 7)], 'roof': [[round(z, 3), down(0., z)] for z in np.linspace(gf, gr, 13)],
         'nose': [[round(y, 3), fwd(.30, y), fwd(.62, y)] for y in np.arange(.20, 1.05, .05)], 'cab': [[round(z, 3)] + [side(y * H, z) for y in (.45, .62, .75, .85)] for z in (cz - 1.05, cz - .5, cz + .12, cz + .75)]}
    out[i] = e
json.dump(out, open('data/rally/mounts.json', 'w'), separators=(',', ':')); print(len(out), os.path.getsize('data/rally/mounts.json') // 1024, 'kB'); print(json.dumps(out['hoshiro_tenzan']))
