"""El piloto: cuerpo con mono de cuero (una malla con 15 huesos sueltos, en postura de conducir) y tres cascos.
piloto.py [ver] -> assets/car/moto/piloto.glb + piloto.json. Color del vértice: R mono, G detalle, B negro, A oclusión."""
import sys, os, json, struct
from kit import *; from kit import _n
import shape as sh
from shape import smin, smax, capsule, ellipsoid, rbox
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = ROOT + '/assets/car/moto/piloto'
UP, LO, TH, SH, PEL, CHE, SHO = .285, .262, .430, .415, .150, .300, .185
UPV, BACK = A(0, 1, 0), A(0, 0, 1)


def ik(a, c, l1, l2, pole):
    d = c - a; L = np.clip(np.linalg.norm(d), abs(l1 - l2) + .02, (l1 + l2) * .999); u = _n(d); b = _n(pole - u * (pole @ u)); x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); return a + u * x + b * np.sqrt(max(l1 * l1 - x * x, 0)), b
def frame(d, pole): y = _n(d); z = _n(pole - y * (pole @ y)); return np.stack([np.cross(y, z), y, z], 1)
def tilt(a): a = np.radians(a); return A(0, np.cos(a), -np.sin(a))


def pose():
    """Postura de reposo: la de una moto naked, a medio camino de todas."""
    J = {}; F = {}; P = A(0, 0, 0); W = P + tilt(14) * PEL; C = tilt(30); S = W + C * CHE; N = W + C * .365; J.update(Pelvis=P, Chest=W, Head=N); F.update(Pelvis=frame(tilt(14), BACK), Chest=frame(C, BACK), Head=frame(tilt(8), BACK))
    for s, x in (('R', 1), ('L', -1)):
        a = S + [x * SHO, 0, 0]; hd = _n(A(-x * .10, -.30, -1)); g = A(x * .345, .115, -.590); w = g - hd * .075; e, b = ik(a, w, UP, LO, A(x * .75, -.45, .5)); J.update({'UpArm' + s: a, 'LoArm' + s: e, 'Hand' + s: w}); F.update({'UpArm' + s: frame(e - a, b), 'LoArm' + s: frame(w - e, b), 'Hand' + s: frame(hd, UPV)})
        h = A(x * .092, 0, 0); k = A(x * .150, -.415, -.190); td = _n(A(x * .10, -.28, -1)); n, b = ik(h, k, TH, SH, A(x * .22, .5, -1)); J.update({'Thigh' + s: h, 'Shin' + s: n, 'Foot' + s: k}); F.update({'Thigh' + s: frame(n - h, b), 'Shin' + s: frame(k - n, b), 'Foot' + s: frame(td, UPV)})
    return J, F


J, F = pose(); NAMES = list(J)


def taper(P, a, b, ra, rb): d = b - a; t = np.clip((P - a) @ d / (d @ d), 0, 1); return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
def loc(P, n): return (P - J[n]) @ F[n]


def bones(P):
    """Distancia a la carne de cada hueso."""
    D = {}; q = loc(P, 'Pelvis'); a = np.abs(q[..., 0]); m = np.stack([a, q[..., 1], q[..., 2]], -1)
    D['Pelvis'] = smin(ellipsoid(m, A(0, .045, .005), A(.158, .125, .118)), ellipsoid(m, A(.070, -.018, .034), A(.090, .084, .090)), .05)
    q = loc(P, 'Chest'); m = np.stack([np.abs(q[..., 0]), q[..., 1], q[..., 2]], -1); D['Chest'] = smin(smin(smin(ellipsoid(m, A(0, .165, -.005), A(.178, .205, .122)), ellipsoid(m, A(0, .02, .0), A(.150, .13, .108)), .06), taper(m, A(.02, .285, .012), A(SHO - .01, .300, .008), .078, .074), .06), ellipsoid(m, A(0, .255, .095), A(.075, .115, .050)), .035)
    q = loc(P, 'Head'); D['Head'] = capsule(q, A(0, -.05, .0), A(0, .10, .0), .062)
    for s in 'RL':
        a, e, w = J['UpArm' + s], J['LoArm' + s], J['Hand' + s]; D['UpArm' + s] = taper(P, a, e, .069, .053); D['LoArm' + s] = smin(taper(P, e, w, .054, .040), taper(P, e + (w - e) * .15, e + (w - e) * .5, .056, .048), .02)
        q = loc(P, 'Hand' + s); f = rbox(q, A(0, .062, -.004), A(.044, .030, .026), .022); th = capsule(q, A(-.030 if s == 'R' else .030, .025, .0), A(-.046 if s == 'R' else .046, .068, -.030), .013); D['Hand' + s] = smin(smin(f, taper(q, A(0, -.035, 0), A(0, .045, .004), .041, .034), .02), th, .012)
        h, k, n = J['Thigh' + s], J['Shin' + s], J['Foot' + s]; D['Thigh' + s] = smin(taper(P, h, k, .094, .066), taper(P, h + (k - h) * .2, h + (k - h) * .55, .094, .080), .03); q = loc(P, 'Shin' + s); D['Shin' + s] = smin(smin(taper(P, k, n, .064, .050), taper(q, A(0, .08, -.018), A(0, .20, -.022), .056, .054), .03), smin(ellipsoid(q, A(0, .0, .030), A(.052, .072, .036)), taper(q, A(0, .19, -.004), A(0, .40, .0), .062, .056), .012), .02)
        q = loc(P, 'Foot' + s); D['Foot' + s] = smin(smin(capsule(q, A(0, -.01, .0), A(0, .0, -.035), .053), rbox(q, A(0, .055, -.062), A(.043, .128, .028), .026), .035), rbox(q, A(0, .050, -.090), A(.045, .132, .012), .010), .008)
    return D


def body(P): 
    D = bones(P); t = smin(D['Pelvis'], D['Chest'], .05); t = smin(t, D['Head'], .03)
    for s in 'RL':
        arm = smin(smin(D['UpArm' + s], D['LoArm' + s], .025), D['Hand' + s], .012); leg = smin(smin(D['Thigh' + s], D['Shin' + s], .03), D['Foot' + s], .02); t = smin(smin(t, arm, .035), leg, .035)
    return t


def along(P, a, b): d = J[b] - J[a]; return (P - J[a]) @ d / (d @ d)


def zones():
    Z = []
    for s, x in (('R', 1), ('L', -1)):
        near = lambda n, r, P: np.linalg.norm(P - J[n], axis=1) - r
        only_arm = lambda P, s=s: np.minimum(bones(P)['LoArm' + s], bones(P)['Hand' + s]) - .02; only_leg = lambda P, s=s: np.minimum(bones(P)['Shin' + s], bones(P)['Foot' + s]) - .02
        # Guantes y botas, con su remate
        Z += [(lambda P, s=s, o=only_arm: np.maximum(o(P), .045 - np.abs(loc(P, 'Hand' + s)[:, 1] + .075) * 9), None)] if False else []
        Z += [(lambda P, s=s, o=only_arm: np.maximum.reduce([o(P), .028 - loc(P, 'Hand' + s)[:, 1], .004 - loc(P, 'Hand' + s)[:, 2], np.abs(loc(P, 'Hand' + s)[:, 0]) - .036]), 'G'), (lambda P, s=s, o=only_arm: np.maximum(o(P), (.74 - along(P, 'LoArm' + s, 'Hand' + s)) * LO), 'B')]
        Z += [(lambda P, s=s, o=only_leg: np.maximum.reduce([o(P), loc(P, 'Shin' + s)[:, 1] - .345, .215 - loc(P, 'Shin' + s)[:, 1], .022 - loc(P, 'Shin' + s)[:, 2]]), 'G'), (lambda P, s=s, o=only_leg: np.maximum(o(P), (.44 - along(P, 'Shin' + s, 'Foot' + s)) * SH), 'B')]
        # Rodilla: deslizadera negra por fuera; codo; hombro del color del detalle
        Z += [(lambda P, s=s, x=x: np.maximum(np.linalg.norm(P - J['Shin' + s] - F['Shin' + s] @ A(x * .055, .015, .030), axis=1) - .048, -99), 'B'), (lambda P, s=s: np.maximum(near('LoArm' + s, .054, P), -loc(P, 'LoArm' + s)[:, 2] + .012), 'B')]
        Z += [(lambda P, s=s, x=x: np.maximum(np.linalg.norm(P - J['UpArm' + s] - F['Chest'] @ A(x * .052, .035, -.0), axis=1) - .071, -99), 'G')]
        # Franja por fuera del muslo y del brazo
        Z += [(lambda P, s=s, x=x: np.maximum.reduce([bones(P)['Thigh' + s] - .012, np.abs(along(P, 'Thigh' + s, 'Shin' + s) - .50) * TH - .135, .050 - x * (P - J['Thigh' + s] - along(P, 'Thigh' + s, 'Shin' + s)[:, None] * (J['Shin' + s] - J['Thigh' + s]))[:, 0]]), 'G')]
        # Fuelle negro en la corva y en el interior del codo
        Z += [(lambda P, s=s: np.maximum.reduce([near('Shin' + s, .088, P), loc(P, 'Shin' + s)[:, 2] + .012]), 'B'), (lambda P, s=s: np.maximum.reduce([near('LoArm' + s, .062, P), loc(P, 'LoArm' + s)[:, 2] + .012]), 'B')]
    ch = lambda P: loc(P, 'Chest'); tor = lambda P: np.minimum(bones(P)['Chest'], bones(P)['Pelvis']) - .012
    Z += [(lambda P: np.maximum.reduce([tor(P), np.abs(ch(P)[:, 1] - .118 - .35 * np.abs(ch(P)[:, 0])) - .017]), 'G'), (lambda P: np.maximum.reduce([tor(P), .116 + .02 * np.cos(ch(P)[:, 1] * 9) - np.abs(ch(P)[:, 0]), np.abs(ch(P)[:, 1] - .02) - .115]), 'B'), (lambda P: np.maximum(bones(P)['Head'] - .010, .345 - ch(P)[:, 1]), 'B'), (lambda P: np.maximum.reduce([bones(P)['Pelvis'] - .012, np.abs(ch(P)[:, 1] + .02) - .016]), 'B')]
    return Z


def weights(V):
    D = bones(V); M = np.stack([D[n] for n in NAMES], 1); k = np.maximum(0, 1 - (M - M.min(1, keepdims=True)) / .062) ** 2
    # Un hueso solo comparte piel con sus vecinos
    near = {'Pelvis': 'Chest ThighR ThighL', 'Chest': 'Pelvis Head UpArmR UpArmL', 'Head': 'Chest'}
    for s in 'RL': near.update({'UpArm' + s: 'Chest LoArm' + s, 'LoArm' + s: f'UpArm{s} Hand{s}', 'Hand' + s: 'LoArm' + s, 'Thigh' + s: 'Pelvis Shin' + s, 'Shin' + s: f'Thigh{s} Foot{s}', 'Foot' + s: 'Shin' + s})
    A_ = np.array([[a == b or b in near[a].split() for b in NAMES] for a in NAMES]); k *= A_[M.argmin(1)]; i = np.argsort(-k, 1)[:, :4]; w = np.take_along_axis(k, i, 1); return i, w / w.sum(1, keepdims=True)


def occl(V, N, T, n=72, dist=.35):
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    sc = rs.EmbreeScene(); TriangleMesh(sc, V[T].astype(np.float32)); rng = np.random.default_rng(3); a = np.zeros(len(V))
    for _ in range(n): d = _n(_n(rng.normal(size=V.shape)) + N * 1.02); r = sc.run((V + N * .004).astype(np.float32), d.astype(np.float32), dists=np.full(len(V), dist, np.float32), query='OCCLUDED'); a += r < 0
    return a / n


def helmet(kind):
    o = Out(); c = A(0, .160, -.012)
    if kind == 'integral': f = lambda P: smin(ellipsoid(P, c, A(.124, .140, .152)), rbox(np.stack([P[..., 0], P[..., 1], P[..., 2]], -1), A(0, .090, -.092), A(.070, .036, .062), .055, -6), .055)
    elif kind == 'cross': f = lambda P: smin(ellipsoid(P, c, A(.122, .138, .148)), rbox(P, A(0, .080, -.135), A(.045, .030, .068), .040, -10), .05)
    else: f = lambda P: ellipsoid(P, c + [0, .006, 0], A(.128, .136, .146))
    cut_ = lambda P: P[..., 1] - (.040 + .10 * np.maximum(P[..., 2], 0) - .05 * np.minimum(P[..., 2] + .05, 0) if kind != 'jet' else .062 + .55 * np.maximum(-P[..., 2] - .02, 0))
    g = lambda P: smax(smax(f(P), -cut_(P), .012), -ellipsoid(P, A(0, .045, .0), A(.082, .075, .090)), .010)
    m = sh.Mesh(g, [-.17, .0, -.25], [.17, .33, .18], .0062, 2); N = m.normals(); V, W, T = m.V, N, m.T; an = lambda P: np.degrees(np.arctan2(np.abs(P[:, 0]), -P[:, 2] - .0)); y0, y1 = (.112, .208) if kind != 'jet' else (.075, .215)
    vis = lambda P: np.maximum.reduce([np.abs(P[:, 1] - (y0 + y1) / 2 - .10 * np.maximum(P[:, 2] + .06, 0)) - (y1 - y0) / 2 + .012 * (an(P) / 78) ** 4, (an(P) - 78) * .0022]); band = lambda P: np.maximum(np.abs(P[:, 0]) - .020 - .05 * np.maximum(P[:, 2] + .05, 0), .22 - P[:, 1]); side = lambda P: np.maximum(np.abs(P[:, 1] - .105 - .28 * (P[:, 2] + .04)) - .012, -P[:, 2] - .035); low = lambda P: P[:, 1] - .052 - .10 * np.maximum(P[:, 2], 0)
    V, W, a, T = slice_(V, W, T, vis); o.add('h', 'V', V + W * (.0022 if kind == 'jet' else -.0015), W, a); rim = lambda P: vis(P) - .006
    for z, k in ((rim, 'B'), (low, 'B'), (band, 'G'), (side, 'G')): V, W, a, T = slice_(V, W, T, z); o.add('h', k, V, W, a)
    o.add('h', 'R', V, W, T)
    if kind == 'integral': block(o, (0, .268, -.085), (.030, .006, .024), .006, 'B', 28, 'h'); block(o, (0, .074, -.144), (.026, .012, .012), .008, 'B', 8, 'h'); sweep(o, [(0, .262, .098), (.040, .255, .100), (.072, .232, .096)], [.010, .010, .004], [.020, .018, .010], 'R', 'h', n=10, e=3); [turn(o, [(0, .019), (.005, .018), (.007, .010), (.007, 0)], (.1235, .168, -.045), (1, 0, 0), 'B', 'h', 18, True)]
    if kind == 'cross':
        P = [[(0, .262, -.075), (.055, .258, -.070), (.098, .236, -.045)], [(0, .285, -.170), (.050, .280, -.165), (.088, .258, -.140)], [(0, .278, -.245), (.036, .274, -.240), (.062, .260, -.225)]]; panel(o, P, 'R', 12, 14, .005, 'h', inner='B', out_dir=(0, 1, 0), ku=2, kv=2, mats=[(lambda P: np.abs(P[:, 0]) - .018, 'G')]); block(o, (0, .080, -.196), (.024, .013, .010), .006, 'B', -8, 'h')
    return o


CODE = dict(R=(255, 0, 0), G=(0, 255, 0), B=(0, 0, 255), V=(0, 0, 0))
def soup(o, node):      # junta las zonas con su color
    V, N, C, T, vis, k = [], [], [], [], [], 0
    for m in o.d[node]:
        v, n, _, t = o.get(node, m); (vis if m == 'V' else T).append(t + k); V.append(v); N.append(n); C.append(np.tile(CODE[m], (len(v), 1))); k += len(v)
    V, N, C = map(np.concatenate, (V, N, C)); return V, _n(N), C, np.concatenate(T), np.concatenate(vis) if vis else None


def thin(o): o.simplify(lambda k: .0006); return o
def main():
    m = sh.Mesh(body, [-.55, -.60, -.85], [.55, .80, .30], .0085, 2); q = Out(); paint_(q, 'c', m.V, m.normals(), m.T, 'R', zones(), False); q.simplify(lambda k: .0013); V, N, C, T, _ = soup(q, 'c'); print('cuerpo', len(T))
    hs = {k: soup(thin(helmet(k)), 'h') for k in ('integral', 'cross', 'jet')}
    for k, h in hs.items(): print(k, len(h[3]), len(h[4]))
    if 'ver' in sys.argv: return V, N, C, T, hs
    # Oclusión, con el casco puesto
    H = hs['integral']; HV, HT = H[0] @ F['Head'].T + J['Head'], np.concatenate([H[3], H[4]]); a = occl(np.concatenate([V, HV]), np.concatenate([N, H[1] @ F['Head'].T]), np.concatenate([T, HT + len(V)]))[:len(V)]; I, Wt = weights(V)
    buf = bytearray(); views, acc = [], []
    def put(x, comp, typ, mm=False, norm=False, target=34962):
        while len(buf) % 4: buf.append(0)
        views.append({k: v for k, v in dict(buffer=0, byteOffset=len(buf), byteLength=x.nbytes, target=target).items() if v or k in ('buffer', 'byteOffset')}); buf.extend(x.tobytes()); d = dict(bufferView=len(views) - 1, componentType=comp, count=len(x), type=typ)
        if norm: d['normalized'] = True
        if mm: d.update(min=[float(v) for v in x.min(0)], max=[float(v) for v in x.max(0)])
        acc.append(d); return len(acc) - 1
    def prim(V, N, C, ao, tris, mat, skin=None):
        at = dict(POSITION=put(V.astype('<f4'), 5126, 'VEC3', True), NORMAL=put(N.astype('<f4'), 5126, 'VEC3'), COLOR_0=put(np.concatenate([C, (ao * 255)[:, None]], 1).astype(np.uint8), 5121, 'VEC4', norm=True))
        if skin: at.update(TEXCOORD_0=put(np.stack([np.where(skin[0] < 3, skin[1], 0).sum(1), np.zeros(len(V))], 1).astype('<f4'), 5126, 'VEC2'), JOINTS_0=put(skin[0].astype(np.uint8), 5121, 'VEC4'), WEIGHTS_0=put(skin[1].astype('<f4'), 5126, 'VEC4'))
        return dict(attributes=at, indices=put(tris.astype('<u4').ravel(), 5125, 'SCALAR', target=34963), material=mat)
    meshes = [dict(name='Cuerpo', primitives=[prim(V, N, C, .15 + .85 * a, T, 0, (I, Wt))])]; nodes = []
    for k, h in hs.items(): ao = np.clip(.55 + .6 * occl(h[0], h[1], np.concatenate([h[3], h[4]]), dist=.12), 0, 1); u = [np.unique(t, return_inverse=True) for t in (h[3], h[4])]; meshes.append(dict(name='Casco_' + k, primitives=[prim(h[0][i], h[1][i], h[2][i], ao[i], inv.reshape(-1, 3), n) for n, (i, inv) in enumerate(u)]))
    def quat(M):
        w = np.sqrt(max(0, 1 + M[0, 0] + M[1, 1] + M[2, 2])) / 2; x, y, z = [np.sqrt(max(0, 1 + s @ np.diag(M))) / 2 for s in (A(1, -1, -1), A(-1, 1, -1), A(-1, -1, 1))]; return [float(np.copysign(x, M[2, 1] - M[1, 2])), float(np.copysign(y, M[0, 2] - M[2, 0])), float(np.copysign(z, M[1, 0] - M[0, 1])), float(w)]
    ib = []
    for n in NAMES: X = np.eye(4); X[:3, :3] = F[n]; X[:3, 3] = J[n]; ib.append(np.linalg.inv(X).T); nodes.append(dict(name=n, translation=[float(v) for v in J[n]], rotation=quat(F[n])))
    nb = len(NAMES); nodes.append(dict(name='Esqueleto', children=list(range(nb)))); nodes.append(dict(name='Cuerpo', mesh=0, skin=0)); nodes += [dict(name=m['name'], mesh=i + 1) for i, m in enumerate(meshes[1:])]; ibm = put(np.array(ib).astype('<f4').reshape(-1, 16), 5126, 'MAT4', target=None)
    g = dict(asset=dict(version='2.0', generator='vertice'), scene=0, scenes=[dict(nodes=list(range(nb, len(nodes))))], nodes=nodes, meshes=meshes, skins=[dict(joints=list(range(nb)), inverseBindMatrices=ibm)], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[dict(name='Mono'), dict(name='Visera')]); j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); B = bytes(buf) + b'\0' * (-len(buf) % 4)
    open(OUT + '.glb', 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + B); print('piloto.glb', os.path.getsize(OUT + '.glb') // 1024, 'KB')


if __name__ == '__main__':
    r = main()
    if 'ver' in sys.argv:
        import mira
        V, N, C, T, hs = r; o = Out(); H = hs['integral']
        class X: pivots = {}; wb = 1.8; 
        for k, c in CODE.items(): t = T[(C[T[:, 0]] == c).all(1)]; o.add('c', {'R': 'Paint 1 Carmine', 'G': 'Livery', 'B': 'Material_2', 'V': 'Glass'}[k], V, N, t) if len(t) else 0
        for (k, h), x in zip(hs.items(), (0, .5, -.5)):
            for t, m0 in ((h[3], None), (h[4], 'Glass')):
                for c, m in (((255, 0, 0), 'Paint 1 Carmine'), ((0, 255, 0), 'Livery'), ((0, 0, 255), 'Material_2'), ((0, 0, 0), 'Glass')):
                    q = t[(h[2][t[:, 0]] == c).all(1)]
                    if len(q): o.add('c', m, h[0] @ F['Head'].T + J['Head'] + [x, 0 if x == 0 else .1, 0], h[1] @ F['Head'].T, q)
        x = X(); x.o = o; x.pivots = {'c': A(0, .52, .1)}; mira.render(x, ('lado', 'delante', 'detras'), 700, 640).save(sys.argv[-1])
