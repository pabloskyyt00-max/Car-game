"""Versión ligera de cada moto: cuerpo, rueda delantera, rueda trasera y piloto ya sentado. -> assets/car/lite/<id>.glb"""
import sys, os, json, struct, numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); import gen_lite as gl; import piloto as pl; from kit import A, _n
R = gl.R


def rider(meta, hang=0.0):
    """La misma postura que calcula vehicle/rider.gd"""
    seat, grip, peg = meta['seat'], A(*meta['grip']), A(*meta['peg']); P = A(0, seat[0] + .098, seat[1]); lean = meta['lean']
    hd = _n(A(-.10, -.30, -1)); w0 = grip - hd * .062
    for _ in range(60):
        W = P + pl.tilt(lean * .55) * pl.PEL; C = pl.tilt(lean * 1.15); S = W + C * pl.CHE + [pl.SHO, 0, 0]; d = np.linalg.norm(w0 - S)
        if d > .515: lean += 1
        elif d < .36: lean -= 1
        else: break
    B, Q = {}, {}; B.update(Pelvis=P, Chest=W, Head=W + C * .365); Q.update(Pelvis=pl.frame(pl.tilt(lean * .55), pl.BACK), Chest=pl.frame(C, pl.BACK), Head=pl.frame(pl.tilt(np.clip(lean * .35, -4, 26)), pl.BACK))
    for s, x in (('R', 1), ('L', -1)):
        m = A(x, 1, 1); a = S * m; w = w0 * m; h_ = hd * m; e, b = pl.ik(a, w, pl.UP, pl.LO, A(x * .75, -.45, .5)); B.update({'UpArm' + s: a, 'LoArm' + s: e, 'Hand' + s: w}); Q.update({'UpArm' + s: pl.frame(e - a, b), 'LoArm' + s: pl.frame(w - e, b), 'Hand' + s: pl.frame(h_, pl.UPV)})
        h = P + [x * .092, 0, 0]; k = (peg + [-.035, .075, .055]) * m; td = _n(A(x * .10, -.28, -1)); n, b = pl.ik(h, k, pl.TH, pl.SH, A(x * .22, .5, -1)); B.update({'Thigh' + s: h, 'Shin' + s: n, 'Foot' + s: k}); Q.update({'Thigh' + s: pl.frame(n - h, b), 'Shin' + s: pl.frame(k - n, b), 'Foot' + s: pl.frame(td, pl.UPV)})
    return B, Q


def skinned(g, B, Q):
    V, N, C, I, W, T = g; O, M = np.zeros_like(V), np.zeros_like(V)
    for i, n in enumerate(pl.NAMES):
        w = np.where(I == i, W, 0).sum(1)[:, None]; X = Q[n] @ pl.F[n].T; O += w * ((V - pl.J[n]) @ X.T + B[n]); M += w * (N @ X.T)
    return O, _n(M), C, T


def rider_glb():
    b = open(pl.OUT + '.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); D = b[28 + n:]; ty = {5121: 'u1', 5125: '<u4', 5126: '<f4'}; nc = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)
    def acc(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; c = nc[a['type']]; q = np.frombuffer(D, ty[a['componentType']], a['count'] * c, v.get('byteOffset', 0)).reshape(-1, c); return q.astype(float) / (255 if a.get('normalized') else 1)
    r = {}
    for m in j['meshes']: r[m['name']] = [[acc(p['attributes'][k]) if k in p['attributes'] else None for k in ('POSITION', 'NORMAL', 'COLOR_0', 'JOINTS_0', 'WEIGHTS_0')] + [acc(p['indices']).astype(int).reshape(-1, 3)] for p in m['primitives']]
    return r


def slim(V, N, C, T, target):
    """Reduce sin perder las fronteras entre colores: la oclusión se quita antes y se vuelve a poner después."""
    from scipy.spatial import cKDTree
    C1 = np.concatenate([np.round(C[:, :3]), np.ones((len(C), 1))], 1)
    for err in (.012, .03, .07, .15):
        q = gl.simplify(V, N, C1, T, target, err, .0008)
        if len(q[3]) < target * 1.25: break
    d, k = cKDTree(V).query(q[0], 6); q[2][:, 3] = C[k, 3].mean(1); return q


def make(i):
    if os.path.exists(f'{R}/data/vehicles/{i}.json'): raise SystemExit(f'{i}: ya hay un coche con ese nombre')
    m = json.load(open(f'{R}/assets/car/moto/{i}.json')); g = gl.read(f'{R}/assets/car/moto/{i}.glb'); tint = dict(gl.BASE); cl = m['colors']
    tint.update({'Dashboard': (.01, .012, .015, .2), 'Chrome': (.62, .62, .64, .2), 'Gold': (.50, .34, .09, .2), 'Frame': (.12, .12, .13, .2), 'Disc': (.40, .39, .38, .2), 'Livery': (.75, .74, .7, .2)})
    for k, t in (('rim', 'Rim1'), ('rim2', 'Rim2'), ('livery', 'Livery'), ('accent', 'Interior 3 Carmine'), ('caliper', 'Brake')):
        if k in cl: tint[t] = (*cl[k], .2)
    body = [q for n, l in g.items() if n in ('Body', 'Fork', 'ForkLow', 'Swing') for q in l]; miss = {q[0] for l in g.values() for q in l} - set(tint) - {'Lens'}
    if miss: print(i, 'materiales sin color:', miss)
    B = gl.reduce(*gl.join(body, tint), 4600); out = dict(Body=B); p = {'F': A(0, 0, 0), 'R': A(0, 0, 0)}
    for s in 'FR':
        V, N, C, T = gl.join([q for n in ('Tyre', 'Rim', 'Disc') for q in g[n + s]], tint); c = (V.min(0) + V.max(0)) / 2 * [0, 1, 1]; W = gl.reduce(V - c, N, C, T, 460, True); out['Wheel' if s == 'F' else 'WheelR'] = W
    r = rider_glb(); V, N, C, T = skinned(r['Cuerpo'][0], *rider(m)); parts = [slim(V, N, C, T, 2300)]; BB, Q = rider(m)
    for pr in r['Casco_' + helmet(i)]: q = slim(*pr[:3], pr[5], 380); parts.append((q[0] @ Q['Head'].T + BB['Head'], q[1] @ Q['Head'].T, q[2], q[3]))
    k = np.cumsum([0] + [len(q[0]) for q in parts]); out['Rider'] = [np.concatenate([q[a] for q in parts]) for a in range(3)] + [np.concatenate([q[3] + o for q, o in zip(parts, k)])]
    gl.write(f'{R}/assets/car/lite/{i}.glb', out); print(i, {n: len(v[3]) for n, v in out.items()}, os.path.getsize(f'{R}/assets/car/lite/{i}.glb') // 1024, 'KB', flush=True)


def helmet(i): return 'cross' if i in ('norrland_vild', 'kessin_pfad', 'arrizu_chispa') else 'jet' if i in ('solenne_mouette', 'brennard_vanguard', 'dunmore_ranchero', 'dunmore_nomad', 'haneul_jebi') else 'integral'


if __name__ == '__main__':
    from multiprocessing import Pool
    from datos import W
    with Pool(4) as p: p.map(make, sys.argv[1:] or list(W), 1)
