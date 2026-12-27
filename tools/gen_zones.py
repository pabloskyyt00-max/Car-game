"""Mapa de chapa de cada coche para el taller: data/zones.json.
Cinco vistas (izquierda, derecha, arriba, delante, detrás) en un atlas de 256x352: en cada punto, qué panel es y a qué profundidad está.
La función zona() es la misma que lleva shaders/wreck.gdshaderinc. Uso: python tools/gen_zones.py [id ...]"""
import base64, json, os, sys, zlib
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools']
import numpy as np
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
from gen_lite import read
PAINT = ('Paint 1 Carmine', 'Livery')
W0, H0 = 256, 352


def inside(poly, u, v):
    p = np.array(poly, float).reshape(-1, 2); r = np.zeros(len(u), bool); q = np.roll(p, 1, 0)
    for (ax, ay), (bx, by) in zip(p, q):
        with np.errstate(divide='ignore', invalid='ignore'): r ^= ((ay > v) != (by > v)) & (u < (bx - ax) * (v - ay) / (by - ay) + ax)
    return r


def zona(p, n, d):
    """1/2 parachoques, 3 capó, 4 maletero o portón, 5/6 aletas, 7/8 puertas delanteras, 9/10 traseras, 11/12 costados, 13 techo, 14 bajos. Impar = izquierda."""
    x, y, z = p.T; ax = np.abs(x); W = d['W']; der = (x > 0).astype(int); doors = d['d']; bz = d['bz']
    t = np.clip((z - bz[0]) / (bz[1] - bz[0]) * 8, 0, 7.999); i = t.astype(int); b = np.array(d['belt']); belt = b[i] + (b[i + 1] - b[i]) * (t - i)
    z0 = min(doors[0][::2]) if doors else d['ws'][0]; z1 = max(doors[-1][::2]) if doors else max(z0 + .9, d['ws'][1] - .1); y0 = min(min(q[1::2]) for q in doors) if doors else .25
    out = np.where(z < z0, 5 + der, np.where(z > z1, 11 + der, 14)); out = np.where((y > belt + .03) & (z > d['ws'][0] - .05), 13, out)
    out = np.where((z >= z0) & (z <= z1) & (y <= belt + .03), 14, out)
    if d['mir']: out = np.where((np.hypot(z - d['mir'][0], y - d['mir'][1]) < .20) & (ax > W * .84), 7 + der, out)
    for k, q in enumerate(doors[:2]): out = np.where(inside(q, z, y) & (ax > W * .5), 7 + 2 * k + der, out)
    if d.get('h'): out = np.where(inside(d['h'], ax, z) & (y > d['hy']) & (n[:, 1] > .1), 3, out)
    if d.get('t'): out = np.where(inside(d['t'], ax, y) & (z > d['tz']) & (y < d['ty']), 4, out)
    elif d.get('b'): out = np.where((ax < d['b']['x']) & (z > d['b']['z']) & (y > d['b']['y']) & (y < belt + .12), 4, out)
    out = np.where((z < d['fb'][0]) & (y < d['fb'][1]), 1, out); return np.where((z > d['rb'][0]) & (y < d['rb'][1]), 2, out)


def frame(d, top): return [d['bz'][0] - .12, d['bz'][1] + .12, round(top + .08, 3), round(d['W'] + .22, 3)]


def texels(a):
    """(casilla, ancho, alto, función de textura a punto) de cada vista"""
    z0, z1, yt, xm = a; f = lambda w, h: np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)
    u, v = f(256, 80); Z = z0 + u * (z1 - z0); Y = v * yt; yield 0, 0, 256, 80, np.stack([-9 + 0 * Z, Y, Z], -1), (1, 0, 0), 0
    yield 0, 80, 256, 80, np.stack([9 + 0 * Z, Y, Z], -1), (-1, 0, 0), 0
    u, v = f(256, 112); yield 0, 160, 256, 112, np.stack([(v * 2 - 1) * xm, 9 + 0 * u, z0 + u * (z1 - z0)], -1), (0, -1, 0), 1
    u, v = f(128, 80); yield 0, 272, 128, 80, np.stack([(u * 2 - 1) * xm, v * yt, -9 + 0 * u], -1), (0, 0, 1), 2
    yield 128, 272, 128, 80, np.stack([(u * 2 - 1) * xm, v * yt, 9 + 0 * u], -1), (0, 0, -1), 2


def bake(cid, d):
    V, N, T, M, o = [], [], [], [], 0
    for nm, l in read(R + '/' + json.load(open(R + '/data/vehicles/%s.json' % cid))['scene'].replace('res://', '')).items():
        if nm in ('Tyre', 'Rim', 'Disc', 'Caliper', 'Interior', 'SteeringWheel', 'PedalAccel', 'PedalBrake'): continue
        for m, v, n, _, t in l: V.append(v); N.append(n); T.append(t + o); M.append(np.full(len(t), m in PAINT)); o += len(v)
    V, N, T, M = (np.concatenate(q) for q in (V, N, T, M)); sc = rs.EmbreeScene(); TriangleMesh(sc, V[T].astype(np.float32)); a = frame(d, V[T[M]][:, :, 1].max()); Z = np.zeros((H0, W0), np.uint8); D = np.zeros((H0, W0), np.uint8); xm = a[3]
    for x0, y0, w, h, O, dr, ax in texels(a):
        O = O.reshape(-1, 3); q = sc.run(O.astype(np.float32), np.tile(np.array(dr, np.float32), (len(O), 1)), output=1); k = q['primID']; ok = k >= 0; tr = T[k[ok]]; b = np.stack([1 - q['u'][ok] - q['v'][ok], q['u'][ok], q['v'][ok]], 1)
        n = (N[tr] * b[..., None]).sum(1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); n *= -np.sign(n @ np.array(dr, float))[:, None]; P = (V[tr] * b[..., None]).sum(1); an = np.abs(n)
        fam = np.where(an[:, 1] > np.maximum(an[:, 0], an[:, 2]), 1, np.where(an[:, 0] >= an[:, 2], 0, 2)); z = np.where(M[k[ok]] & (fam == ax), zona(P, n, d), 0)
        dep = np.clip(np.abs(P[:, 0]) / xm if ax == 0 else P[:, 1] / a[2] if ax == 1 else (P[:, 2] - a[0]) / (a[1] - a[0]), 0, 1); F = np.zeros(len(O), np.uint8); G = F.copy(); F[ok] = z; G[ok] = np.round(dep * 255); Z[y0:y0 + h, x0:x0 + w] = F.reshape(h, w); D[y0:y0 + h, x0:x0 + w] = G.reshape(h, w)
    D[Z == 0] = 0; return Z, D, a


if __name__ == '__main__':
    P = json.load(open(R + '/data/panels.json')); path = R + '/data/zones.json'; J = json.load(open(path)) if os.path.exists(path) else {}
    from concurrent.futures import ProcessPoolExecutor
    ids = sys.argv[1:] or list(P)
    with ProcessPoolExecutor(4) as ex:
        for i, (Z, D, a) in zip(ids, ex.map(bake, ids, [P[i] for i in ids])):
            cnt = np.bincount(Z.ravel(), minlength=15); J[i] = dict(a=[round(float(v), 3) for v in a], n=[int(v) for v in cnt[:15]], m=base64.b64encode(zlib.compress(Z.tobytes() + D.tobytes(), 9)).decode())
            if '-v' in os.environ.get('V', ''): np.save(os.environ['SP'] + '/zona_%s.npy' % i, Z)
            print(i, len(J[i]['m']), list(map(int, cnt[1:])), flush=True)
    json.dump(J, open(path, 'w'), separators=(',', ':'))
