"""Versión ligera de cada coche: carrocería y rueda en una sola malla con el color en los vértices.
La usan los rivales lejanos, el tráfico y el modo para equipos flojos. Uso: python tools/gen_lite.py [id ...]
Alfa del color: 1 pintura, .8 cristal, .6 faro, .4 luz de freno, .2 resto."""
import ctypes as ct, glob, json, os, struct, sys
import numpy as np
from meshoptimizer import simplifier as mo
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRI = {5120: 'i1', 5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; NC = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)
BASE = {'Paint 1 Carmine': (1, 1, 1, 1), 'Paint 2 Carmine': (.022, .023, .025, .2), 'Glass': (.02, .024, .028, .8), 'Headlight': (.75, .77, .80, .6), 'Brakelight': (.16, .004, .004, .4),
        'Mechanical': (.10, .10, .105, .2), 'Material_2': (.014, .014, .015, .2), 'Well': (.005, .005, .005, .0), 'Hardware': (.42, .42, .43, .2), 'Mirror': (.45, .47, .50, .2), 'Tail Bezel': (.006, .006, .007, .2), 'Plate': (.80, .80, .78, .2),
        'Exhaust': (.34, .31, .29, .2), 'Signallight': (.35, .10, .01, .2), 'Rim1': (.03, .031, .034, .2), 'Rim2': (.62, .63, .65, .2), 'Tireside': (.018, .018, .019, .2), 'Tiretread': (.022, .022, .023, .2),
        'LensRed': (.30, .004, .004, .4), 'Interior 1': (.022, .022, .024, .2), 'Interior 2': (.02, .02, .022, .2), 'Interior 3 Carmine': (.17, .018, .012, .2), 'Wood': (.115, .036, .01, .2), 'Livery': (.75, .74, .70, .2), 'Brake': (.52, .10, .012, .2), 'Disc': (.30, .30, .30, .2)}

FIRST = ('solenne_pico', 'hoshiro_kanna', 'hoshiro_tenzan', 'norrland_fjell', 'brennard_wisp', 'kessin_k90_gt3')


def read(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); c = NC[a['type']]; t = np.dtype(TRI[a['componentType']]); st = v.get('byteStride', 0)
        if st and st != t.itemsize * c: q = np.lib.stride_tricks.as_strided(np.frombuffer(B, 'u1', offset=o), (a['count'], t.itemsize * c), (st, 1)).copy().view(t).reshape(-1, c)
        else: q = np.frombuffer(B, t, a['count'] * c, o).reshape(-1, c)
        return q.astype(float) / (np.iinfo(t).max if a.get('normalized') else 1)
    out = {}
    def walk(i, M):
        nd = j['nodes'][i]; L = np.eye(4)
        if 'matrix' in nd: L = np.array(nd['matrix']).reshape(4, 4).T
        else:
            if 'rotation' in nd:
                x, y, z, w = nd['rotation']; L[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
            if 'scale' in nd: L[:3, :3] = L[:3, :3] * nd['scale']
            if 'translation' in nd: L[:3, 3] = nd['translation']
        M = M @ L
        if 'mesh' in nd:
            for p in j['meshes'][nd['mesh']]['primitives']:
                at = p['attributes']; V = acc(at['POSITION']); N = acc(at['NORMAL']); K = acc(at['COLOR_0'])[:, 0] if 'COLOR_0' in at else np.ones(len(V)); T = acc(p['indices']).astype(np.int64).reshape(-1, 3)
                keep = nd['name'] in ('Tyre', 'Rim', 'Disc', 'Caliper'); X = np.eye(4) if keep else M
                out.setdefault(nd['name'], []).append((j['materials'][p['material']]['name'], V @ X[:3, :3].T + X[:3, 3], N @ np.linalg.inv(X[:3, :3]), K, T))
        for c in nd.get('children', []): walk(c, M)
    for r in j['scenes'][0]['nodes']: walk(r, np.eye(4))
    return out


def join(parts, tint):
    V, N, C, T, k = [], [], [], [], 0
    for m, v, n, a, t in parts:
        if m == 'Lens' or m not in tint: continue
        c = np.array(tint[m], float); c[:3] = np.where(c[:3] <= .04045, c[:3] / 12.92, ((c[:3] + .055) / 1.055) ** 2.4); col = np.concatenate([np.sqrt(np.clip(c[:3] * (.35 + .65 * a[:, None]), 0, 1)), np.full((len(v), 1), c[3])], 1)
        V.append(v); N.append(n); C.append(col); T.append(t + k); k += len(v)
    return [np.concatenate(q) for q in (V, N, C, T)]


def visible(V, N, C, T, flat=False):
    """Deja solo los triángulos que se ven desde fuera (rayos paralelos desde muchas direcciones)."""
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    sc = rs.EmbreeScene(); TriangleMesh(sc, V[T].astype(np.float32)); hit = np.zeros(len(T), np.int64); c = (V.min(0) + V.max(0)) / 2; R_ = np.linalg.norm(V.max(0) - V.min(0)) / 2; rng = np.random.default_rng(1); m = 200; step = 2 * R_ / m
    for el in ((0,) if flat else (3, 14, 32, 58, 88)):
        for az in ((90, 70, 110) if flat else np.arange(0, 360, 30 if el < 50 else 60) + el):
            e, a = np.radians(el), np.radians(az); d = np.array([np.cos(e) * np.sin(a), np.sin(e), np.cos(e) * np.cos(a)]); u = np.cross(d, [0, 1, 0] if el < 80 else [0, 0, 1]); u /= np.linalg.norm(u); v = np.cross(u, d)
            g = (np.arange(m) - m / 2) * step; x, y = np.meshgrid(g, g); o = c + d * R_ * 1.5 + (x.ravel()[:, None] + rng.random((m * m, 1)) * step) * u + (y.ravel()[:, None] + rng.random((m * m, 1)) * step) * v
            h = sc.run(o.astype(np.float32), np.broadcast_to(-d, o.shape).astype(np.float32).copy()); hit += np.bincount(h[h >= 0], minlength=len(T))
    return V, N, C, T[hit > 0]


def small(V, N, C, T, target):
    """Rejillas y piezas menudas: reducción libre, sin respetar la topología."""
    fn = mo.lib.meshopt_simplifySloppy; p, z = ct.c_void_p, ct.c_size_t; fn.argtypes = [p, p, z, p, z, z, z, ct.c_float, p]; fn.restype = z; P = np.ascontiguousarray(V, np.float32); I = np.ascontiguousarray(T, np.uint32); dst = np.zeros(I.size, np.uint32)
    n = fn(dst.ctypes.data, I.ctypes.data, I.size, P.ctypes.data, len(P), 12, target * 3, .3, None); return V, N, C, dst[:n].reshape(-1, 3).astype(np.int64)


def reduce(V, N, C, T, target, flat=False):
    M = visible(V, N, C, T, flat); lum = M[2][:, :3].max(1) ** 2; dark = ((lum < .01) & (M[2][:, 3] < .3))[M[3]].all(1); parts = []
    for sel, share, err in ((~dark, .68, .05), (dark, .32, .08)):
        if not sel.any(): continue
        q = simplify(*M[:3], M[3][sel], int(target * share), err, .004)
        if len(q[3]) > target * share * 1.35: q = small(*q, int(target * share * 1.2))
        parts.append(q)
    k = np.cumsum([0] + [len(q[0]) for q in parts]); V, N, C = [np.concatenate([q[i] for q in parts]) for i in range(3)]; T = np.concatenate([q[3] + o for q, o in zip(parts, k)]); u = np.unique(T); m = np.zeros(len(V), np.int64); m[u] = np.arange(len(u))
    return flat_class(V[u], N[u], C[u], m[T])


def flat_class(V, N, C, T):
    """Cada triángulo es de una sola clase (pintura, cristal, faro...): si sus vértices no coinciden manda la mayoría."""
    k = np.round(C[:, 3] * 5).astype(int); K = k[T]; same = (K[:, 0] == K[:, 1]) & (K[:, 1] == K[:, 2]); rank = np.array([9, 1, 4, 5, 3, 2]); pick = np.where(K[:, 0] == K[:, 1], 0, np.where(K[:, 1] == K[:, 2], 1, np.where(K[:, 0] == K[:, 2], 0, np.argmin(rank[K], 1))))
    B = np.where(~same)[0]; src = T[B, pick[B]]; nv = T[B].ravel(); V2 = np.concatenate([V, V[nv]]); N2 = np.concatenate([N, N[nv]]); C2 = np.concatenate([C, np.repeat(C[src], 3, 0)]); T = T.copy(); T[B] = len(V) + np.arange(len(nv)).reshape(-1, 3)
    u, i = np.unique(T, return_inverse=True); return V2[u], N2[u], C2[u], i.reshape(-1, 3)


def simplify(V, N, C, T, target, err, weld):
    """Suelda por posición y color, y reduce sin mover las fronteras entre colores más de lo que marca el error."""
    g = np.round(V / weld).astype(np.int64); _, i, inv = np.unique(g, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)      # cierra juntas de panel
    q = np.zeros((len(i), 3)); np.add.at(q, inv, V); V = (q / np.bincount(inv)[:, None])[inv]; f = inv[T]; T = T[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    f = np.sort(inv[T], 1); _, i = np.unique(f, axis=0, return_index=True); T = T[np.sort(i)]
    key = np.round(np.concatenate([V / 2e-4, C[:, :3] * 12, C[:, 3:] * 10, N * 1.0], 1)).astype(np.int64); _, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    V, N, C, T = V[i], N[i], C[i], inv.reshape(-1)[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
    fn = mo.lib.meshopt_simplifyWithAttributes; p, z = ct.c_void_p, ct.c_size_t; fn.argtypes = [p, p, z, p, z, z, p, z, p, z, p, z, ct.c_float, ct.c_uint, p]; fn.restype = z
    A = np.ascontiguousarray(np.concatenate([N, C], 1), np.float32); W = np.array([.012] * 3 + [.05] * 3 + [.12], np.float32); P = np.ascontiguousarray(V, np.float32); I = np.ascontiguousarray(T, np.uint32); dst = np.zeros(I.size, np.uint32)
    n = fn(dst.ctypes.data, I.ctypes.data, I.size, P.ctypes.data, len(P), 12, A.ctypes.data, 28, W.ctypes.data, 7, None, target * 3, err, 4 | 8 | 32, None)      # 4: error en metros, 8: descarta piezas sueltas diminutas
    t = dst[:n].reshape(-1, 3).astype(np.int64); u = np.unique(t); m = np.zeros(len(V), np.int64); m[u] = np.arange(len(u)); return V[u], N[u] / np.maximum(np.linalg.norm(N[u], axis=1, keepdims=True), 1e-9), C[u], m[t]


def write(path, meshes):
    buf = bytearray(); views, acc, ms, ns = [], [], [], []
    def put(a, comp, typ, target, mm=False, norm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=target)); buf.extend(a.tobytes()); d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=typ)
        if norm: d['normalized'] = True
        if mm: d['min'] = [float(v) for v in a.min(0)]; d['max'] = [float(v) for v in a.max(0)]
        acc.append(d); return len(acc) - 1
    for name, (V, N, C, T) in meshes.items():
        ms.append(dict(name=name, primitives=[dict(attributes=dict(POSITION=put(V.astype('<f4'), 5126, 'VEC3', 34962, True), NORMAL=put(N.astype('<f4'), 5126, 'VEC3', 34962), COLOR_0=put((np.clip(C, 0, 1) * 255 + .5).astype(np.uint8), 5121, 'VEC4', 34962, norm=True)), indices=put(T.astype('<u4').ravel(), 5125, 'SCALAR', 34963), material=0)])); ns.append(dict(name=name, mesh=len(ms) - 1))
    g = dict(asset=dict(version='2.0', generator='vertice'), scene=0, scenes=[dict(nodes=list(range(len(ns))))], nodes=ns, meshes=ms, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[dict(name='Lite')])
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); B = bytes(buf) + b'\0' * (-len(buf) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + B)


def mount(V, T, d):
    """Puntos de anclaje para alerones, faldones y labio delantero, medidos sobre la propia carrocería."""
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    sc = rs.EmbreeScene(); TriangleMesh(sc, V[T].astype(np.float32))
    def ray(o, q):
        o = np.atleast_2d(np.asarray(o, np.float32)); h = sc.run(o.copy(), np.broadcast_to(np.asarray(q, np.float32), o.shape).copy(), output=1); return np.where(h['primID'] >= 0, h['tfar'], np.nan)
    top = lambda x, z: 4 - ray(np.stack([np.full_like(z, x), np.full_like(z, 4.), z], 1), (0, -1, 0))
    z0, z1 = V[:, 2].min(), V[:, 2].max(); z = np.arange(z1 - .02, z1 - 1.9, -.02); y = np.nanmean([top(x, z) for x in (.05, .2)], 0); belt = d['visual']['belt']; i = 0
    while i < len(z) - 6 and not (np.isfinite(y[i]) and np.isfinite(y[i + 5]) and (y[i + 5] - y[i]) / .10 < .75 and y[i] > belt - .22): i += 1
    ze = float(z[i]); xs = [0, .2, .4, .55, .68]; deck = [[x, round(float(np.nanmax(np.r_[top(x, np.array([ze - .06, ze - .10, ze - .03])), -9])), 3)] for x in xs]; deck = [q for q in deck if q[1] > deck[0][1] - .16]
    fr, rr = [], []
    for x in np.linspace(0, V[:, 0].max() - .02, 15):
        a = 6 - 0 * x; ys = np.linspace(.17, .34, 6); f = ray(np.stack([np.full(6, x), ys, np.full(6, -6.)], 1), (0, 0, 1)) - 6; r = 6 - ray(np.stack([np.full(6, x), ys, np.full(6, 6.)], 1), (0, 0, -1))
        f = f[f < d['wheelbase_front_z'] - d['wheel_radius'] * .8]; r = r[r > d['wheelbase_rear_z'] + d['wheel_radius'] * .8]
        if len(f): fr.append([round(float(x), 3), round(float(np.nanmin(f)), 3)])
        if len(r): rr.append([round(float(x), 3), round(float(np.nanmax(r)), 3)])
    a, b = d['wheelbase_front_z'] + d['wheel_radius'] * 1.28, d['wheelbase_rear_z'] - d['wheel_radius'] * 1.28; side = []
    for q in np.linspace(a, b, 9): h = 3 - ray(np.stack([np.full(6, 3.), np.linspace(.16, .34, 6), np.full(6, q)], 1), (-1, 0, 0)); side.append([round(float(q), 3), round(float(np.nanmax(np.r_[h, d['track_half']])), 3)])
    low = np.abs(V[:, 0]) < .5; yb = [float(np.percentile(V[low & (V[:, 2] < z0 + .35), 1], 3)), float(np.percentile(V[low & (V[:, 2] > z1 - .35), 1], 3))]
    return dict(deck_z=round(ze, 3), deck=deck, front=fr, rear=rr, side=side, low=[round(q, 3) for q in yb], roof=bool(deck[0][1] > belt + .22))


def make(cid):
    d = json.load(open(f'{R}/data/vehicles/{cid}.json')); src = R + d['scene'].replace('res://', '/'); g = read(src); tint = dict(BASE); cl = d['visual'].get('colors', {})
    for k, m in (('rim', 'Rim1'), ('rim2', 'Rim2'), ('livery', 'Livery'), ('accent', 'Interior 3 Carmine'), ('caliper', 'Brake')):
        if k in cl: tint[m] = (*cl[k], .2)
    k = 1. if d['visual'].get('gen') else d['wheel_radius'] / .384
    body = [q for n, l in g.items() if n in ('Body',) or (not d['visual'].get('gen') and n not in ('Tyre', 'Rim', 'Disc', 'Caliper', 'SteeringWheel', 'PedalAccel', 'PedalBrake', 'Interior')) for q in l]
    if d['visual'].get('open'): body += [q for q in g['Interior']]; tint['Glass'] = None; tint = {a: b for a, b in tint.items() if b}
    B = reduce(*join(body, tint), 5200)
    V, N, C, T = join([q for n in ('Tyre', 'Rim', 'Disc') for q in g[n]], tint); W = reduce(V * k, N, C, T, 420, True)
    os.makedirs(f'{R}/assets/car/lite', exist_ok=True); write(f'{R}/assets/car/lite/{cid}.glb', dict(Body=B, Wheel=W)); sys.path.insert(0, R + '/tools/cars'); import catalog3; from catalog import C; mt = mount(B[0], B[3], d); mt['stock_wing'] = any('post' in w or 'plate' in w or cid in FIRST for w in C.get(cid, {}).get('wings', [])); json.dump(mt, open(f'{R}/assets/car/lite/{cid}.json', 'w')); print(cid, 'carrocería', len(B[3]), 'rueda', len(W[3]), os.path.getsize(f'{R}/assets/car/lite/{cid}.glb') // 1024, 'KB', flush=True)


if __name__ == '__main__':
    from multiprocessing import Pool
    ids = sys.argv[1:] or sorted(os.path.basename(f)[:-5] for f in glob.glob(f'{R}/data/vehicles/*.json'))
    with Pool(4) as p: p.map(make, ids)
