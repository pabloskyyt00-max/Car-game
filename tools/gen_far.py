"""Coche visto de lejos: una sola malla de unos mil triángulos con las cuatro ruedas ya puestas, añadida como «Far» al modelo ligero.
Un coche a lo lejos pasa de cinco dibujos y siete mil triángulos a uno y mil. Uso: python tools/gen_far.py [id ...]  (después de gen_lite.py)"""
import ctypes as ct, glob, json, os, struct, sys
import numpy as np
from meshoptimizer import simplifier as mo
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = {5120: 'i1', 5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; NC = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)


def load(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[28 + n:28 + n + struct.unpack('<I', b[20 + n:24 + n])[0]])


def prim(j, B, name):
    p = next(m for m in j['meshes'] if m['name'] == name)['primitives'][0]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; c = NC[a['type']]; t = np.dtype(T[a['componentType']])
        q = np.frombuffer(bytes(B), t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
        return q.astype(float) / (np.iinfo(t).max if a.get('normalized') else 1)
    at = p['attributes']; return acc(at['POSITION']), acc(at['NORMAL']), acc(at['COLOR_0']), acc(p['indices']).reshape(-1, 3).astype(np.int64)


def weld(V, N, C, F, d):
    """Suelda por posición y clase de color; la normal y el color se promedian."""
    k = np.round(C[:, 3] * 5).astype(np.int64)[:, None]; g = np.concatenate([np.round(V / d).astype(np.int64), k], 1)
    _, inv = np.unique(g, axis=0, return_inverse=True); inv = inv.reshape(-1); n = np.bincount(inv)[:, None]
    def mean(a):
        q = np.zeros((len(n), a.shape[1])); np.add.at(q, inv, a); return q / n
    F = inv[F]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; _, i = np.unique(np.sort(F, 1), axis=0, return_index=True)
    return mean(V), mean(N), mean(C), F[np.sort(i)]


def reduce(V, N, C, F, goal):
    P, z = ct.c_void_p, ct.c_size_t; I = F.astype(np.uint32).ravel(); X = np.ascontiguousarray(V, np.float32); dst = np.zeros(I.size, np.uint32)
    A = np.ascontiguousarray(np.concatenate([N, C], 1), np.float32); W = np.array([.02] * 3 + [.08] * 3 + [.2], np.float32)
    f = mo.lib.meshopt_simplifyWithAttributes; f.argtypes = [P, P, z, P, z, z, P, z, P, z, P, z, ct.c_float, ct.c_uint, P]; f.restype = z
    n = f(dst.ctypes.data, I.ctypes.data, I.size, X.ctypes.data, len(X), 12, A.ctypes.data, 28, W.ctypes.data, 7, None, goal * 3, .12, 4 | 8 | 32, None)
    if n > goal * 3.9:      # demasiadas piezas sueltas: reducción libre
        I = dst[:n].copy(); f = mo.lib.meshopt_simplifySloppy; f.argtypes = [P, P, z, P, z, z, z, ct.c_float, P]; f.restype = z
        n = f(dst.ctypes.data, I.ctypes.data, I.size, X.ctypes.data, len(X), 12, goal * 3, .1, None)
    F = dst[:n].reshape(-1, 3).astype(np.int64); u, i = np.unique(F, return_inverse=True); N = N[u]
    return V[u], N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6), C[u], i.reshape(-1, 3)


def wheel(W, r, side):
    """Rueda de doce lados: banda de rodadura, flanco y llanta con el color medio de la buena."""
    V, N, C, F = W; out = V[:, 0].max(); w = V[:, 0].max() - V[:, 0].min(); rr = np.hypot(V[:, 1], V[:, 2]); rim = C[(rr < r * .68) & (V[:, 0] > out - .06)]
    c = np.append(np.sqrt((rim[:, :3] ** 2).mean(0)) if len(rim) else [.4] * 3, .2); ty = np.array([.13, .13, .13, .2]); n = 12; a = np.arange(n) * 2 * np.pi / n; cs = np.stack([0 * a, np.sin(a), np.cos(a)], 1)
    v, m, k, f = [], [], [], []
    def ring(x, q, nr, col): v.append(cs * q + [x, 0, 0]); m.append(nr); k.append(np.tile(col, (n, 1))); return len(v) * n - n
    e = np.array([[1., 0, 0]] * n); i = np.arange(n); h = (i + 1) % n
    def band(p, q): f.append(np.stack([p + i, p + h, q + h], 1)); f.append(np.stack([p + i, q + h, q + i], 1))
    band(ring(out - w, r, cs, ty), ring(out - .01, r, cs, ty)); band(ring(out - .01, r, e, ty), ring(out - .005, r * .70, e, ty)); p = ring(out - .02, r * .68, e, c)
    f.append(np.stack([np.full(n - 2, p), p + i[1:-1], p + i[2:]], 1)); v, m, k, f = np.concatenate(v), np.concatenate(m), np.concatenate(k), np.concatenate(f)
    if side < 0: v = v * [-1, 1, 1]; m = m * [-1, 1, 1]; f = f[:, ::-1]
    return v, m, k, f


def make(cid):
    d = json.load(open(f'{R}/data/vehicles/{cid}.json')); path = f'{R}/assets/car/lite/{cid}.glb'; j, B = load(path)
    if any(m['name'] == 'Far' for m in j['meshes']):      # se rehace: la anterior era lo último del archivo
        i = next(i for i, m in enumerate(j['meshes']) if m['name'] == 'Far'); p = j['meshes'][i]['primitives'][0]; first = j['accessors'][p['attributes']['POSITION']]['bufferView']
        del B[j['bufferViews'][first]['byteOffset']:]; del j['bufferViews'][first:]; del j['accessors'][p['attributes']['POSITION']:]; del j['meshes'][i]
        k = next(k for k, q in enumerate(j['nodes']) if q['name'] == 'Far'); del j['nodes'][k]; j['scenes'][0]['nodes'].remove(k)
    body = reduce(*weld(*prim(j, B, 'Body'), .012), 900); W = prim(j, B, 'Wheel'); r = d['wheel_radius']; parts = [body]
    for z in (d['wheelbase_front_z'], d['wheelbase_rear_z']):
        for s in (-1, 1): v, n, c, f = wheel(W, r, s); parts.append((v + [s * d['track_half'], d['wheel_y'], z], n, c, f))
    k = np.cumsum([0] + [len(p[0]) for p in parts]); V, N, C = [np.concatenate([p[i] for p in parts]) for i in range(3)]; F = np.concatenate([p[3] + o for p, o in zip(parts, k)])
    def put(a, comp, typ, target, norm=False):
        while len(B) % 4: B.append(0)
        j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, target=target)); B.extend(a.tobytes()); q = dict(bufferView=len(j['bufferViews']) - 1, componentType=comp, count=a.size if typ == 'SCALAR' else len(a), type=typ)
        if norm: q['normalized'] = True
        if typ == 'VEC3' and comp == 5126 and not norm: q['min'] = [float(x) for x in a.min(0)]; q['max'] = [float(x) for x in a.max(0)]
        j['accessors'].append(q); return len(j['accessors']) - 1
    at = dict(POSITION=put(V.astype('<f4'), 5126, 'VEC3', 34962), NORMAL=put(N.astype('<f4'), 5126, 'VEC3', 34962), COLOR_0=put(np.round(np.clip(C, 0, 1) * 255).astype('u1'), 5121, 'VEC4', 34962, True))
    j['meshes'].append(dict(name='Far', primitives=[dict(attributes=at, indices=put(F.ravel().astype('<u2'), 5123, 'SCALAR', 34963))])); j['nodes'].append(dict(name='Far', mesh=len(j['meshes']) - 1)); j['scenes'][0]['nodes'].append(len(j['nodes']) - 1)
    while len(B) % 4: B.append(0)
    j['buffers'] = [dict(byteLength=len(B))]; J = json.dumps(j).encode(); J += b' ' * (-len(J) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(B)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(B), 0x004E4942) + bytes(B))
    return cid, len(body[3]), len(F)


if __name__ == '__main__':
    from multiprocessing import Pool
    ids = sys.argv[1:] or sorted(os.path.basename(f)[:-5] for f in glob.glob(f'{R}/data/vehicles/*.json'))
    with Pool(4) as p: q = p.map(make, ids)
    n = np.array([x[2] for x in q]); print(len(q), 'coches · triángulos', n.min(), int(n.mean()), n.max())
