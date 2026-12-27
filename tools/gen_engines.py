"""Motores despiezables del taller: cada pieza es un nodo con su pivote. Uso: python tools/gen_engines.py [tipo ...]
Eje del cigüeñal en Z (frente en -Z), Y arriba, metros reales. Escribe assets/shop/motor_<tipo>.glb y data/engines.json
(tornillos, sentido de salida y qué pieza tapa a cuál)."""
import json, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from shape import *; import parts; from kit3 import block
AL, IR, ST, BK, RU, PA, CU, GA, HO, BR, WH = 'EngAlu', 'EngIron', 'EngSteel', 'EngBlack', 'EngRubber', 'EngPaint', 'EngCopper', 'EngGasket', 'EngHot', 'EngBrass', 'EngWhite'
I3 = np.eye(3)


class Eng:
    def __init__(s): s.out = Out(); s.bolts = {}; s.dir = {}; s.cover = {}; s.pivots = {}; s.order = []
    def put(s, node, fn, M=None):
        """Dibuja en un acumulador aparte y lo pasa por la transformación M = (matriz, traslado)"""
        t = Out(); fn(t); A, d = M if M is not None else (I3, np.zeros(3))
        for ms in t.d.values():
            for m, l in ms.items():
                for V, N, U, T in l: s.out.add(node, m, V @ A.T + d, N @ A.T, T, U)
        if node not in s.order: s.order.append(node)
    def sol(s, node, F, lo, hi, h, mat, M=None): s.put(node, lambda o: solid(o, 'n', F, lo, hi, h, mat), M)
    def lat(s, node, mat, prof, c=(0, 0, 0), axis='z', n=24, M=None): s.put(node, lambda o: lathe(o, 'n', mat, prof, c, axis, n), M)
    def blk(s, node, c, h, mat, ch=.004, M=None, taper=(0, 0)): s.put(node, lambda o: block(o, c, h, mat, 'n', ch, taper, mirror=False), M)
    def pip(s, node, pts, r, mat, M=None, smooth=0): s.put(node, lambda o: parts.pipe(o, parts.bez(pts, smooth) if smooth else pts, r, mat, 'n', mirror=False), M)
    def bolt(s, node, p, n, M=None):
        A, d = M if M is not None else (I3, np.zeros(3)); s.bolts.setdefault(node, []).append([round(float(v), 4) for v in np.r_[A @ np.asarray(p, float) + d, A @ np.asarray(n, float)]])
    def way(s, node, d, cover=(), M=None): d = np.asarray(d, float); d = (M[0] @ d) if M is not None else d; s.dir[node] = [round(float(v), 3) for v in d]; s.cover[node] = list(cover)


def cyl(P, c, r, a, b, ax):      # cilindro macizo a lo largo del eje ax entre a y b
    i = [k for k in range(3) if k != ax]; q = np.hypot(P[:, i[0]] - c[0], P[:, i[1]] - c[1]) - r; w = np.abs(P[:, ax] - (a + b) / 2) - (b - a) / 2
    return np.minimum(np.maximum(q, w), 0) + np.hypot(np.maximum(q, 0), np.maximum(w, 0))
def bx(P, lo, hi, r=.006): lo, hi = np.array(lo, float), np.array(hi, float); return rbox(P, (lo + hi) / 2, (hi - lo) / 2, r)
def gear(o, mat, c, r, w, n, th=.006, hub=.35):
    """Rueda dentada: contorno dentado extruido en z"""
    t = np.linspace(0, 2 * np.pi, n * 4, endpoint=False); q = np.tile([0, 0, 1, 1], n) * th; x, y = (r - th + q) * np.cos(t), (r - th + q) * np.sin(t); m = len(t); i = np.arange(m); j = (i + 1) % m; c = np.array(c, float)
    d = np.stack([np.roll(y, -1) - y, -(np.roll(x, -1) - x)], 1); d /= np.linalg.norm(d, axis=1, keepdims=True); A = np.stack([x, y, 0 * x - w / 2], 1) + c; B = A + [0, 0, w]
    V = np.stack([A, A[j], B[j], B], 1).reshape(-1, 3); N = np.repeat(np.c_[d, 0 * i], 4, 0); k = i * 4; o.add('n', mat, V, N, np.concatenate([np.stack([k, k + 1, k + 2], 1), np.stack([k, k + 2, k + 3], 1)]))
    for S, z in ((A, -1.), (B, 1.)):
        ri = r * hub; I = np.stack([ri * np.cos(t), ri * np.sin(t), 0 * x + z * w / 2], 1) + c; V = np.concatenate([S, I]); o.add('n', mat, V, np.tile([0, 0, z], (2 * m, 1)), np.concatenate([np.stack([i, j, i + m], 1), np.stack([j, j + m, i + m], 1)]))
    lathe(o, 'n', mat, [(-w * .8, 0), (-w * .8, r * hub + .002), (w * .8, r * hub + .002), (w * .8, 0)], c, 'z', 16)
def hull(cs, extra=0.):      # contorno de una correa alrededor de varias poleas [(x, y, r)]
    from shapely.geometry import Point; from shapely.ops import unary_union
    p = np.array(unary_union([Point(x, y).buffer(r + extra, 16) for x, y, r in cs]).convex_hull.exterior.coords); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; n = max(24, int(d[-1] / .022)); t = np.linspace(0, d[-1], n); return np.stack([np.interp(t, d, p[:, 0]), np.interp(t, d, p[:, 1])], 1)
def belt(o, mat, path, z, w, t):
    """Correa plana o cadena: sección rectangular que recorre el contorno"""
    p = path[:-1]; n = len(p); T_ = np.roll(p, -1, 0) - np.roll(p, 1, 0); T_ /= np.linalg.norm(T_, axis=1, keepdims=True); N_ = np.stack([T_[:, 1], -T_[:, 0]], 1); N_ *= np.sign(((p - p.mean(0)) * N_).sum(1).mean())
    a, b = p + N_ * t / 2, p - N_ * t / 2; i = np.arange(n); j = (i + 1) % n
    for q0, z0, q1, z1, nn in ((a, z - w / 2, a, z + w / 2, np.c_[N_, 0 * i]), (b, z - w / 2, b, z + w / 2, np.c_[-N_, 0 * i]), (a, z - w / 2, b, z - w / 2, np.tile([0, 0, -1.], (n, 1))), (a, z + w / 2, b, z + w / 2, np.tile([0, 0, 1.], (n, 1)))):
        V = np.concatenate([np.c_[q0, 0 * i + z0], np.c_[q1, 0 * i + z1]]); o.add('n', mat, V, np.concatenate([nn, nn]), np.concatenate([np.stack([i, j, i + n], 1), np.stack([j, j + n, i + n], 1)]))
def snail(o, mat, c, r0, a0, side=1, rt=.024, ax='z'):
    """Caracola de turbo: tubo en espiral que crece hasta la boca de salida"""
    n = 40; th = np.linspace(0, 2 * np.pi * .98, n) + a0; rr = np.linspace(.35, 1, n) * rt; p = np.stack([(r0 + rr) * np.cos(th), side * (r0 + rr) * np.sin(th), 0 * th], 1); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    e = p[-1] + t[-1] * np.array([[.03], [.07]]); p = np.concatenate([p, e]); rr = np.r_[rr, rt, rt]; t = np.concatenate([t, t[-1:], t[-1:]]); u = np.cross(t, [0, 0, 1.]); k = 12; a = np.linspace(0, 2 * np.pi, k + 1); N = np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * np.array([0, 0, 1.]); V = p[:, None] + rr[:, None, None] * N
    if ax == 'x': V = V[..., [2, 1, 0]]; N = N[..., [2, 1, 0]]
    m = len(p); i, j = np.meshgrid(np.arange(m - 1), np.arange(k), indexing='ij'); A = (i * (k + 1) + j).ravel(); o.add('n', mat, V.reshape(-1, 3) + c, N.reshape(-1, 3), np.concatenate([np.stack([A, A + 1, A + k + 1], 1), np.stack([A + 1, A + k + 2, A + k + 1], 1)]))


NAMES = {}
def piston_engine(kind):
    e = Eng(); K = dict(i2=(2, 0, 0), i3=(3, 0, 0), i4=(4, 0, 0), i5=(5, 0, 0), i6=(6, 0, 0), v4=(4, 45, 1), h4=(4, 90, 1), h6=(6, 90, 1), v6=(6, 30, 1), v8=(8, 45, 1), v10=(10, 36, 1), v12=(12, 30, 1))[kind]
    n, ang, two = K; nb = n // 2 if two else n; sp = .100 if not two else .108; rb = .0435; vd = .22 if ang != 90 else .19; L = nb * sp; z0, z1 = -L / 2 - .022, L / 2 + .022; phi = np.radians(ang); box = ang == 90; rc = .043; rod = vd - rc - .031
    Z = [(i - (nb - 1) / 2) * sp for i in range(nb)]; banks = [1, -1] if two else [1]
    TH = dict(i2=[0, 180], i3=[0, 120, 240], i4=[0, 180, 180, 0], i5=[0, 144, 288, 72, 216], i6=[0, 120, 240, 240, 120, 0], v4=[0, 180], v6=[0, 120, 240], v8=[0, 90, 270, 180], v10=[0, 144, 288, 72, 216], v12=[0, 120, 240, 240, 120, 0], h4=[0, 180], h6=[0, 120, 240])[kind]
    def M(s): return (np.array([[s * np.cos(phi), s * np.sin(phi), 0], [-np.sin(phi), np.cos(phi), 0], [0, 0, 1.]]), np.array([0, 0, s * .010 * two]))      # local: u hacia fuera (escape), v a lo largo del cilindro
    def loc(P, s): A, d = M(s); return (P - d) @ A
    # --- bloque ---
    hw = .135 if not box else .125; yb = -.075
    def F(P):
        g = bx(P, [-hw, yb, z0], [hw, .055 if not box else .10, z1], .02)
        for s in banks: q = loc(P, s); g = smin(g, bx(q, [-.074, .02, z0], [.074, vd, z1], .012), .02)
        rib = np.abs(((P[:, 2] / .032) % 1) - .5) * .032 - .004
        for s in banks: q = loc(P, s); g = smin(g, np.maximum(bx(q, [-.081, .06, z0 + .01], [.081, vd - .035, z1 - .01], .006), rib), .004)
        g = smin(g, bx(P, [-hw - .018, yb, z0], [hw + .018, yb + .016, z1], .004), .006)                                      # pestaña del cárter
        bell = np.maximum(np.hypot(P[:, 0], P[:, 1] - .02) - .178, np.abs(P[:, 2] - z1 - .004) - .012); g = smin(g, np.maximum(bell, yb - P[:, 1]), .012)
        for s in banks:
            q = loc(P, s)
            for z in Z: g = np.maximum(g, -cyl(q, (0, z), rb, .06, vd + .05, 1))
            for z in np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2]:
                for u in (-.060, .060): g = np.maximum(g, -cyl(q, (u, z), .0055, vd - .05, vd + .05, 1))
            for z in Z: g = np.maximum(g, -np.maximum(np.abs(np.hypot(q[:, 0], q[:, 2] - z) - rb - .009) - .0035, vd - .012 - q[:, 1]) if not box else -np.full(len(P), .1) * -1 * -1 + 0 * g - 9)
        g = np.maximum(g, -np.maximum(np.hypot(P[:, 0], P[:, 1]) - .088, np.abs(P[:, 2]) - L / 2 - .004)); g = np.maximum(g, -bx(P, [-.088, -.3, z0 + .018], [.088, 0, z1 - .018], .004)); g = np.maximum(g, -(np.hypot(P[:, 0], P[:, 1]) - .034))
        return g
    hi = vd * np.cos(phi) + .09 if two else vd; ex = max(.19, (vd * np.sin(phi) + .08 * np.cos(phi)) if two else 0) + .02
    def mt(c, N):
        r = np.full(len(c), IR if kind in ('i4', 'v8', 'i2') else AL, object)
        for s in banks: q = loc(c, s); A, _ = M(s); r[(q[:, 1] > vd - .004) & (np.abs(q[:, 0]) < .08)] = ST; r[(np.hypot(q[:, 0], ((q[:, 2] - Z[0] + sp / 2) % sp) - sp / 2) < rb + .001) & (q[:, 1] > .06) & (np.abs(q[:, 2]) < L / 2)] = ST
        return r
    e.sol('bloque', F, [-ex, yb - .03, z0 - .02], [ex, hi + .02, z1 + .03], .0068, mt)
    for s in banks:      # tapones de agua y chapas en el costado
        for z in Z: e.lat('bloque', ST, [(0, .0), (.0, .017), (.004, .017), (.004, .014), (.002, .012), (.002, 0)], (.075, .085, z), 'x', 18, M(s))
    e.way('bloque', (0, -1, 0))
    # --- cigüeñal ---
    pins = [(rc * np.sin(np.radians(t)), rc * np.cos(np.radians(t))) for t in TH]; pz = Z; w = .017
    e.lat('ciguenal', ST, [(z0 - .075, 0), (z0 - .075, .016), (z0 - .02, .016), (z0 - .02, .030), (z1 + .016, .030), (z1 + .016, .044), (z1 + .026, .044), (z1 + .026, 0)], n=28)
    for (x, y), z in zip(pins, pz):
        a = np.arctan2(x, y); A = np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1.]]); wd = .030 if two else .024
        e.lat('ciguenal', ST, [(-wd - .002, .0265), (wd + .002, .0265)], (x, y, z), 'z', 20)
        for sg in (-1, 1):
            zc = sg * (wd + w / 2)
            G = lambda P, zc=zc: np.maximum(np.minimum(smin(np.hypot(P[:, 0], P[:, 1] - rc) - .034, np.hypot(P[:, 0], P[:, 1]) - .038, .03), np.maximum(np.hypot(P[:, 0], P[:, 1]) - .080, P[:, 1] + .012 + .25 * np.abs(P[:, 0]))), np.abs(P[:, 2] - zc) - w / 2)
            e.sol('ciguenal', G, [-.09, -.09, zc - w], [.09, .09, zc + w], .0042, IR, (A, np.array([0, 0, z])))
    e.way('ciguenal', (0, -1, 0), ['piston_%d' % (i + 1) for i in range(n)] + ['volante', 'distribucion', 'bomba_aceite', 'cojinetes'])
    # --- bancadas y cojinetes ---
    for i, z in enumerate(np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2]):
        zz = np.clip(z, z0 + .012, z1 - .012); e.sol('cojinetes', lambda P: np.maximum(np.maximum(bx(P, [-.066, -.056, -.011], [.066, -.001, .011], .004), .0335 - np.hypot(P[:, 0], P[:, 1])), -1), [-.08, -.07, -.02], [.08, .01, .02], .004, IR, (I3, np.array([0, 0, zz])))
        e.put('cojinetes', lambda o: lathe(o, 'n', BR, [(-.009, .0312), (-.009, .0332), (.009, .0332), (.009, .0312), (-.009, .0312)], (0, 0, zz), 'z', 24))
        for x in (-.054, .054): e.bolt('cojinetes', (x, -.056, zz), (0, -1, 0))
    e.way('cojinetes', (0, -1, 0), ['carter', 'bomba_aceite'])
    # --- pistones y bielas ---
    k = 0
    for bi, s in enumerate(banks):
        A, d0 = M(s); d = A @ [0, 1., 0]
        for j, z in enumerate(Z):
            node = 'piston_%d' % (j + 1 + bi * nb); th = TH[j] + (180 if box and s < 0 else 0); pin = np.array([rc * np.sin(np.radians(th)), rc * np.cos(np.radians(th)), 0]); al = pin @ d; off = np.sqrt(max(0., (pin @ pin) - al * al)); p = al + np.sqrt(rod ** 2 - off ** 2); zz = z + d0[2]; c = d * p + [0, 0, zz]
            up = (c - pin - [0, 0, zz]) / rod; sd = np.cross(up, [0, 0, 1.]); B = np.stack([sd, up, [0, 0, 1.]], 1); P0 = np.array([A[:, 0], d, [0, 0, 1.]]).T
            e.lat(node, ST, [(-.030, .0), (-.030, .0385), (-.030, .0410), (.008, .0418), (.008, .0385), (.0105, .0385), (.0105, .0418), (.0145, .0418), (.0145, .0385), (.017, .0385), (.017, .0418), (.021, .0418), (.021, .0385), (.0235, .0385), (.0235, .0420), (.031, .0420), (.031, .030), (.0285, .024), (.0285, 0)], (0, 0, 0), 'y', 26, (P0, c))
            for q in (.0092, .0157, .0222): e.lat(node, IR, [(q - .001, .0395), (q - .001, .0432), (q + .001, .0432), (q + .001, .0395)], (0, 0, 0), 'y', 26, (P0, c))
            H = lambda P: np.maximum(np.minimum(np.minimum(np.maximum(np.maximum(smin(np.abs(P[:, 0]) - .0125 + .03 * (P[:, 1] - 0) * .3, 9 + 0 * P[:, 0], .01), np.abs(P[:, 1] - rod / 2) - rod / 2), -np.maximum(np.abs(P[:, 0]) - .007, .0045 - np.abs(P[:, 2]))), np.hypot(P[:, 0], P[:, 1]) - .0375), np.hypot(P[:, 0], P[:, 1] - rod) - .0185), np.maximum(np.abs(P[:, 2]) - .0105, np.maximum(.0275 - np.hypot(P[:, 0], P[:, 1]), .0105 - np.hypot(P[:, 0], P[:, 1] - rod))))
            zr = (.0115 * s if two and not box else 0); e.sol(node, H, [-.046, -.046, -.016], [.046, rod + .026, .016], .0034, IR, (B, pin + [0, 0, zz + zr - d0[2]]))
            e.lat(node, ST, [(-.030, 0), (-.030, .0098), (.030, .0098), (.030, 0)], c, 'z', 16)
            for x in (-.031, .031): e.bolt(node, (x, -.026, 0), (0, -1, 0), (B, pin + [0, 0, zz + zr - d0[2]]))
            bk = str(bi + 1); e.way(node, d, ['junta_' + bk, 'culata_' + bk, 'carter', 'bomba_aceite'])
    # --- culatas, juntas, válvulas, levas y tapas ---
    ohv = kind == 'v8o'; hh = .112
    for bi, s in enumerate(banks):
        b = str(bi + 1); m = M(s)
        def J(P):
            g = np.maximum(np.maximum(np.abs(P[:, 0]) - .076, np.abs(P[:, 2]) - L / 2 - .018), np.abs(P[:, 1] - vd - .001) - .0014)
            for z in Z: g = np.maximum(g, rb + .002 - np.hypot(P[:, 0], P[:, 2] - z))
            return g
        # junta: chapa con los orificios de los cilindros
        def jun(o):
            from shapely.geometry import box as sb, Point; from shapely.ops import triangulate; import shapely
            pl = sb(-.076, -L / 2 - .018, .076, L / 2 + .018)
            for z in Z: pl = pl.difference(Point(0, z).buffer(rb + .002, 14))
            for z in np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2]:
                for u in (-.060, .060): pl = pl.difference(Point(u, z).buffer(.006, 4))
            tr = shapely.get_parts(shapely.constrained_delaunay_triangles(pl)); q = np.array([np.array(t.exterior.coords)[:3] for t in tr]).reshape(-1, 2); T = np.arange(len(q)).reshape(-1, 3)
            for y, ny in ((vd - .0004, -1.), (vd + .0024, 1.)): o.add('n', GA, np.c_[q[:, 0], 0 * q[:, 0] + y, q[:, 1]], np.tile([0, ny, 0], (len(q), 1)), T)
            for z in Z: lathe(o, 'n', ST, [(vd - .0006, rb + .001), (vd - .0006, rb + .005), (vd + .0026, rb + .005), (vd + .0026, rb + .001)], (0, 0, z), 'y', 28)
        e.put('junta_' + b, jun, m); e.way('junta_' + b, (0, 1, 0), ['culata_' + b], m)
        v0, v1 = vd + .003, vd + hh
        def H(P):
            g = bx(P, [-.080, v0, z0 + .004], [.080, v1, z1 - .004], .008)
            for z in Z:
                g = smin(g, np.maximum(np.hypot(P[:, 1] - vd - .052, P[:, 2] - z) - .030, np.abs(P[:, 0]) - .090), .008)
                g = np.maximum(g, -np.maximum(np.hypot(P[:, 1] - vd - .052, P[:, 2] - z) - .0185, .035 - np.abs(P[:, 0])))
                g = np.maximum(g, -ellipsoid(P, (0, v0, z), (.040, .013, .040)))
                g = np.maximum(g, -cyl(P, (0, z), .011, v0, v1 + .02, 1))
            g = np.maximum(g, -bx(P, [-.066, v1 - .034, z0 + .016], [.066, v1 + .05, z1 - .016], .006))      # pila de las levas
            for z in np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2]:
                zz = np.clip(z, z0 + .014, z1 - .014)
                for u in (-.038, .038): g = np.minimum(g, np.maximum(bx(P, [u - .022, v1 - .045, zz - .008], [u + .022, v1 - .006, zz + .008], .003), .0135 - np.hypot(P[:, 0] - u, P[:, 1] - v1 + .006)))
            for z in Z: g = np.minimum(g, np.maximum(cyl(P, (0, z), .0165, v0 + .02, v1 + .004, 1), .0115 - np.hypot(P[:, 0], P[:, 2] - z)))
            return g
        e.sol('culata_' + b, H, [-.105, v0 - .01, z0 - .01], [.105, v1 + .02, z1 + .01], .0062, lambda c, N: np.where((N[:, 1] < -.9) & (c[:, 1] < v0 + .004) | (N[:, 1] > .9) & (c[:, 1] > v1 - .004), ST, AL), m)
        for z in np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2]:
            for u in (-.060, .060): e.bolt('culata_' + b, (u, v1 - .030, np.clip(z, z0 + .024, z1 - .024)), (0, 1, 0), m)
        for i, z in enumerate(Z):
            for u in (-1, 1):
                for dz in (-.019, .019):
                    a = np.radians(14) * u; A2 = np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1.]]); t0 = np.array([u * .021, v0 + .004, z + dz]); mm = (m[0] @ A2, m[0] @ t0 + m[1])
                    e.lat('valvulas_' + b, ST if u < 0 else HO, [(-.001, 0), (-.001, .0165), (.0015, .0165), (.008, .0055), (.018, .0032), (.092, .0032), (.092, 0)], (0, 0, 0), 'y', 14, mm)
                    pr = [(.046, .0075)]
                    for q in range(5): pr += [(.049 + q * .0074, .0125), (.0527 + q * .0074, .0095)]
                    e.lat('valvulas_' + b, ST, pr + [(.086, .0125), (.090, .0125), (.090, .003)], (0, 0, 0), 'y', 12, mm)
        e.way('valvulas_' + b, (0, 1, 0), ['arboles_' + b, 'culata_' + b], m)
        cy = v1 - .006
        for u in (-.038, .038):
            e.lat('arboles_' + b, ST, [(z0 - .028, 0), (z0 - .028, .013), (z1 - .012, .013), (z1 - .012, 0)], (u, cy, 0), 'z', 18, m)
            for i, z in enumerate(Z):
                for dz in (-.019, .019):
                    q = np.radians(TH[i] * .5 + (0 if u < 0 else 110) + 40); e.lat('arboles_' + b, ST, [(-.0065, 0), (-.0065, .0175), (.0065, .0175), (.0065, 0)], (u, cy, z + dz), 'z', 18, m); e.lat('arboles_' + b, ST, [(-.0065, 0), (-.0065, .0115), (.0065, .0115), (.0065, 0)], (u + .0125 * np.cos(q), cy + .0125 * np.sin(q), z + dz), 'z', 14, m)
        e.way('arboles_' + b, (0, 1, 0), ['tapa_' + b, 'distribucion'], m)
        for z in np.r_[np.array(Z) - sp / 2, Z[-1] + sp / 2][::max(1, nb // 3)]:
            for u in (-.038, .038): e.bolt('arboles_' + b, (u, cy + .016, np.clip(z, z0 + .014, z1 - .014)), (0, 1, 0), m)
        def T(P):
            a = np.minimum(capsule(P, (-.040, v1 + .012, z0 + .030), (-.040, v1 + .012, z1 - .030), .042), capsule(P, (.040, v1 + .012, z0 + .030), (.040, v1 + .012, z1 - .030), .042)); g = smax(smin(a, bx(P, [-.05, v1, z0 + .01], [.05, v1 + .030, z1 - .01], .01), .012), v1 + .001 - P[:, 1], .003)
            g = np.minimum(g, bx(P, [-.084, v1 + .001, z0 + .004], [.084, v1 + .011, z1 - .004], .003)); rib = np.abs(((P[:, 2] / .024) % 1) - .5) * .024 - .0035
            g = smin(g, np.maximum(np.maximum(a - .003, rib), np.abs(np.abs(P[:, 0]) - .042) - .020), .002)
            for z in Z: g = np.maximum(smin(g, cyl(P, (0, z), .017, v1, v1 + .036, 1), .004), -cyl(P, (0, z), .0125, v1, v1 + .09, 1))
            return g
        e.sol('tapa_' + b, T, [-.10, v1 - .01, z0 - .01], [.10, v1 + .07, z1 + .01], .0058, lambda c, N: np.where(c[:, 1] < v1 + .012, AL, PA), m)
        if bi == 0: e.lat('tapa_' + b, BK, [(0, 0), (0, .020), (.004, .024), (.016, .024), (.020, .020), (.020, 0)], (.040, v1 + .054, Z[0] + sp * .5 if nb > 1 else 0), 'y', 14, m)
        for z in (z0 + .016, 0, z1 - .016):
            for u in (-.076, .076): e.bolt('tapa_' + b, (u, v1 + .012, z), (0, 1, 0), m)
        e.way('tapa_' + b, (0, 1, 0), ['bujias'] + (['admision'] if two and not box else []), m)
        for z in Z:      # bujía con su bobina
            e.lat('bujias', WH, [(v0 + .040, .0045), (v0 + .085, .0055)], (0, 0, z), 'y', 10, m); e.lat('bujias', ST, [(v0 - .004, 0), (v0 - .004, .0062), (v0 + .020, .0062), (v0 + .020, .0100), (v0 + .034, .0100), (v0 + .034, .0062), (v0 + .044, .006)], (0, 0, z), 'y', 10, m)
            e.lat('bujias', RU, [(v0 + .080, .0085), (v1 + .034, .0095)], (0, 0, z), 'y', 10, m); e.blk('bujias', (0, v1 + .048, z), (.016, .013, .026), BK, .004, m); e.bolt('bujias', (0, v1 + .061, z + .016), (0, 1, 0), m)
            # escape
        k = 'escape_' + b; zc = L / 2 - sp * .2; out = .205 if not box else .16
        for i, z in enumerate(Z):
            e.lat(k, IR, [(.090, .018), (.090, .030), (.098, .030), (.098, .018)], (0, vd + .052, z), 'x', 16, m); y1 = vd - .10 if not box else vd - .06
            e.pip(k, [(.094, vd + .052, z), (.135, vd + .050, z), (out - .02, vd + .0, z * .75 + zc * .25), (out, y1, zc * .7 + z * .3), (out, y1 - .07, zc + (i - (nb - 1) / 2) * .012)], .0185, HO, m, 18)
            for q in (-.022, .022): e.bolt(k, (.098, vd + .052 + q, z + q), (1, 0, 0), m)
        e.lat(k, HO, [(y1 - .125, .030), (y1 - .085, .032), (y1 - .055, .046), (y1 - .045, .046)], (out, 0, zc), 'y', 20, m); e.lat(k, IR, [(y1 - .130, .028), (y1 - .130, .047), (y1 - .120, .047), (y1 - .120, .028)], (out, 0, zc), 'y', 20, m); e.way(k, (1, 0, 0), ['turbo_' + b], m)
        # turbo colgado del colector
        t = 'turbo_' + b; c = m[0] @ np.array([out + .012, y1 - .20, zc]) + m[1]; c = c if not box else np.array([s * .24, -.19, z1 - .02]); X = np.array([[1., 0, 0], [0, 1, 0], [0, 0, 1]])
        e.put(t, lambda o: (snail(o, HO, c + [0, 0, .045], .030, np.pi * .5, s, .024), snail(o, AL, c - [0, 0, .045], .034, -np.pi * .5, -s, .025), lathe(o, 'n', IR, [(-.036, .044), (-.028, .044), (-.024, .028), (.024, .028), (.028, .040), (.036, .040)], c, 'z', 22),
            lathe(o, 'n', AL, [(-.105, .030), (-.105, .034), (-.070, .034), (-.060, .052), (-.030, .052)], c, 'z', 24), lathe(o, 'n', ST, [(-.090, 0), (-.088, .006), (-.075, .008), (-.060, .014), (-.052, .030), (-.050, .030)], c, 'z', 16), lathe(o, 'n', HO, [(.030, .046), (.060, .046), (.068, .034), (.095, .034), (.095, .030), (.060, .030)], c, 'z', 24),
            [parts.box(o, (c[0] + .019 * np.cos(q), c[1] + .019 * np.sin(q), c[2] - .064), (.0012 + .010 * abs(np.cos(q)), .0012 + .010 * abs(np.sin(q)), .010), .0, ST, 0, 'n', False, .004) for q in np.linspace(0, 2 * np.pi, 8, endpoint=False)] and None))
        for q in range(4): e.bolt(t, c + [.042 * np.cos(q * 1.57 + .8), .042 * np.sin(q * 1.57 + .8), .040], (0, 0, 1))
        e.way(t, (s, -.2, 0), [])
        cv = e.cover.setdefault('culata_' + b, []); e.way('culata_' + b, (0, 1, 0), ['arboles_' + b, 'escape_' + b, 'admision', 'inyeccion', 'bujias'], m)
    # --- admisión: inyección o carburadores ---
    def port(s, z, u=-.090): A, d = M(s); return A @ np.array([u, vd + .052, z]) + d, A @ np.array([-1., 0, 0])
    top = max((M(s)[0] @ [0, vd + .19, 0])[1] for s in banks) if not box else .30; y = {'v4': .40, 'v6': .47, 'v8': .40, 'v10': .44, 'v12': .47, 'h4': .29, 'h6': .29}.get(kind, vd + .10); xp = 0 if two else -.27
    e.sol('admision', lambda P: smin(capsule(P, (xp, y, z0 + .05), (xp, y, z1 - .05), .052 if not two else .058), np.maximum(np.maximum(np.abs(((P[:, 2] / .03) % 1) - .5) * .03 - .004, np.hypot(P[:, 0] - xp, P[:, 1] - y) - (.056 if not two else .062)), np.abs(P[:, 2]) - L / 2 + .02), .003), [xp - .075, y - .075, z0 - .03], [xp + .075, y + .075, z1 + .03], .0062, AL)
    e.lat('admision', AL, [(z0 - .075, .028), (z0 - .075, .038), (z0 - .060, .038), (z0 - .055, .034), (z0 + .03, .036)], (xp, y, 0), 'z', 24); e.lat('admision', BR, [(z0 - .052, 0), (z0 - .052, .029), (z0 - .050, .029), (z0 - .050, 0)], (xp, y, 0), 'z', 20)
    for s in banks:
        for z in Z:
            p, d = port(s, z); q = np.array([xp + s * .035 * two + (0 if two else .03), y - .02, p[2]]); e.pip('admision', [p, p + d * .045, (p + d * .06) * .45 + q * .55, q] if not two or box else [p, p + d * .04 + [0, .03, 0], q + [s * .045, -.02, 0], q], .0195, AL, None, 16); e.lat('admision', AL, [(-.006, .019), (-.006, .031), (.002, .031), (.002, .019)], (0, 0, 0), 'x', 16, (np.stack([-d, np.cross([0, 0, 1.], -d), [0, 0, 1.]], 1), p)); e.bolt('admision', p + d * .008 + np.cross([0, 0, 1.], d) * .025, d)
    e.way('admision', (0, 1, 0) if two else (-1, .2, 0), [])
    for s in banks:      # rampa de inyección
        A, d0 = M(s); a = A @ np.array([-.118, vd + .098, Z[0] - .04]) + d0; b_ = A @ np.array([-.118, vd + .098, Z[-1] + .04]) + d0; e.pip('inyeccion', [a, b_], .0095, ST)
        for z in Z: p = A @ np.array([-.118, vd + .098, z]) + d0; q = A @ np.array([-.086, vd + .074, z]) + d0; e.pip('inyeccion', [p, q], .007, BK); e.lat('inyeccion', PA, [(-.004, 0), (-.004, .011), (.012, .011), (.012, 0)], (p + q) / 2, 'z', 10)
        for z in (Z[0] - .025, Z[-1] + .025): e.bolt('inyeccion', A @ np.array([-.118, vd + .108, z]) + d0, A @ np.array([0, 1., 0]))
    e.way('inyeccion', (0, 1, 0) if two else (-1, .6, 0), ['admision'])
    if two:      # carburador de cuatro cuerpos con el filtro de tarta
        e.sol('carburador', lambda P: np.minimum(smin(bx(P, [-.075, y - .05, -.10], [.075, y - .005, .10], .02), bx(P, [-.05, y - .02, -.06], [.05, y + .045, .06], .01), .02), np.minimum(cyl(P, (-.024, -.026), .022, y, y + .06, 1), np.minimum(cyl(P, (.024, -.026), .022, y, y + .06, 1), np.minimum(cyl(P, (-.024, .026), .022, y, y + .06, 1), cyl(P, (.024, .026), .022, y, y + .06, 1))))), [-.09, y - .07, -.12], [.09, y + .08, .12], .0055, AL)
        for s in banks:
            for z in Z: p, d = port(s, z); q = np.array([s * .055, y - .03, p[2] * .55]); e.pip('carburador', [p, p + d * .04 + [0, .015, 0], q], .0195, AL, None, 14)
        e.lat('carburador', ST, [(y + .060, 0), (y + .060, .150), (y + .066, .154), (y + .070, .150), (y + .070, .12)], (0, 0, 0), 'y', 40); e.lat('carburador', WH, [(y + .068, .146), (y + .112, .146)], (0, 0, 0), 'y', 40); e.lat('carburador', ST, [(y + .110, .15), (y + .112, .156), (y + .120, .150), (y + .122, .02), (y + .134, .012), (y + .134, 0)], (0, 0, 0), 'y', 40)
        for x in (-.05, .05):
            for z in (-.07, .07): e.bolt('carburador', (x, y - .004, z), (0, 1, 0))
        e.way('carburador', (0, 1, 0), [])
    else:      # carburadores horizontales con trompetas
        for grp in ([Z[i:i + 2] for i in range(0, nb, 2)] if nb > 3 else [[z] for z in Z]):
            z = float(np.mean(grp)); c = np.array([-.17, vd + .052, z]); [e.pip('carburador', [(-.086, vd + .052, q), (-.105, vd + .052, q), (-.135, vd + .052, z + (q - z) * .4)], .018, AL, None, 8) for q in grp]; e.blk('carburador', c, (.045, .036, .036), AL, .008);
            for q in (-.020, .020): e.lat('carburador', ST, [(-.118, .028), (-.112, .030), (-.100, .022), (-.04, .019), (-.04, .016), (-.100, .018)], c + [0, 0, q], 'x', 16)
            e.lat('carburador', BR, [(.030, .024), (.046, .024), (.052, .018), (.052, 0)], c, 'y', 14); e.pip('carburador', [c + [.0, .040, 0], c + [.0, .055, .04]], .005, CU)
            for q in (-.03, .03): e.bolt('carburador', c + [.047, .02, q], (-1, 0, 0))
        e.way('carburador', (-1, .2, 0), [])
    # --- distribución ---
    zt = z0 - .018; cams = [M(s)[0] @ np.array([u, vd + hh - .006, 0]) for s in banks for u in (-.038, .038)]
    for c in cams: e.put('distribucion', lambda o: gear(o, ST, (c[0], c[1], zt), .037, .009, 26, .004, .4))
    e.put('distribucion', lambda o: gear(o, ST, (0, 0, zt), .024, .010, 16, .004, .6))
    for i, s in enumerate(banks): cs = [(c[0], c[1], .037) for c in cams[i * 2:i * 2 + 2]] + [(0, 0, .022)]; h_ = hull(cs, .001); e.put('distribucion', lambda o: (belt(o, IR, h_, zt - .003 * (1 if s > 0 else -1), .0065, .0075), [lathe(o, 'n', ST, [(-.0055, 0), (-.0055, .0028), (.0055, .0028), (.0055, 0)], (h_[q][0], h_[q][1], zt), 'z', 6) for q in range(0, len(h_) - 1)] and None))
    for i, s in enumerate(banks): c = M(s)[0] @ np.array([.03 * 1, vd * .55, 0]); e.blk('distribucion', (0, 0, 0), (.007, .055, .006), BK, .003, (M(s)[0], M(s)[0] @ np.array([.046, vd * .62, zt]) ))
    for c in cams: e.bolt('distribucion', (c[0], c[1], zt - .008), (0, 0, -1))
    e.way('distribucion', (0, 0, -1), ['tapa_dist'] + ['tapa_%d' % (i + 1) for i in range(len(banks))])
    def D(P, g=0):
        q = P[:, :2]; f = np.hypot(q[:, 0], q[:, 1] + .01) - .085
        for s in banks: a = M(s)[0] @ np.array([0, vd + hh - .02, 0]); t = np.clip((q @ a[:2]) / (a[:2] @ a[:2]), 0, 1); f = smin(f, np.hypot(q[:, 0] - t * a[0], q[:, 1] - t * a[1]) - .082, .03)
        return f
    zf = z0 - .034; e.sol('tapa_dist', lambda P: np.maximum(np.minimum(np.maximum(np.maximum(D(P), -(D(P) + .007)), np.abs(P[:, 2] - z0 + .016) - .016), smax(np.maximum(D(P), np.abs(P[:, 2] - zf + .003) - .004), -(np.hypot(P[:, 0], P[:, 1]) - .026), .003)), yb + .002 - P[:, 1]), [-ex - .02, yb - .02, zf - .02], [ex + .02, (vd + hh) * np.cos(phi) + .13, z0 + .006], .0058, AL)
    for t in np.linspace(.12, .95, 4):
        for s in banks:
            for u in (-.074, .074): a = M(s)[0] @ np.array([u, (vd + hh) * t, 0]); e.bolt('tapa_dist', (a[0], a[1], zf - .006), (0, 0, -1)) if (u > 0 or not two or t > .7) and a[1] > yb + .02 else None
    e.way('tapa_dist', (0, 0, -1), ['polea', 'bomba_agua', 'alternador'])
    # --- accesorios ---
    zp = zf - .035; alt = np.array([.215 if not box else .15, .10 if not box else .20, zp + .055]); wp = np.array([-.085 if not two or box else 0, .115 if not two else .15, zf]); wp = wp if not box else np.array([-.10, .085, zf]); idl = (-.15, -.01)
    pul = lambda r, w=.022: [(-w / 2, .010), (-w / 2, r)] + [(-w / 2 + (i + .5) * w / 5, r - (.004 if i % 2 else 0)) for i in range(5)] + [(w / 2, r), (w / 2, .010)]
    e.lat('polea', IR, [(-.012, 0), (-.012, .030), (-.008, .034), (-.008, .062), (-.013, .066)] + [(-.013 + i * .005, .074 - (.004 if i % 2 else 0)) for i in range(6)] + [(.013, .066), (.010, 0)], (0, 0, zp), 'z', 36); e.bolt('polea', (0, 0, zp - .012), (0, 0, -1)); e.way('polea', (0, 0, -1), ['correa'])
    e.lat('alternador', AL, [(.024, .0), (.024, .050), (.034, .062), (.060, .064), (.062, .058), (.066, .058), (.068, .064), (.100, .064), (.112, .052), (.112, 0)], alt - [0, 0, .055], 'z', 28); e.lat('alternador', ST, pul(.030), alt - [0, 0, .055], 'z', 24); e.lat('alternador', CU, [(.0605, .052), (.0605, .060), (.0675, .060), (.0675, .052)], alt - [0, 0, .055], 'z', 24)
    for q in range(12): a = q * np.pi / 6; e.blk('alternador', (0, 0, 0), (.003, .009, .001), BK, .0005, (np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.]]), alt + [-.043 * np.sin(a), .043 * np.cos(a), -.0325]))
    e.pip('alternador', [alt + [-.05, -.03, .02], alt * [.55, .7, 1] + [0, 0, .02]], .010, AL); e.bolt('alternador', alt + [-.055, .045, -.01], (0, 0, -1)); e.bolt('alternador', alt + [-.03, -.058, -.01], (0, 0, -1)); e.way('alternador', (1, .2, 0), ['correa'])
    e.lat('bomba_agua', ST, pul(.046), (wp[0], wp[1], zp), 'z', 28); e.sol('bomba_agua', lambda P: smin(cyl(P, (wp[0], wp[1]), .046, zp + .014, zf - .001, 2), capsule(P, (wp[0], wp[1], zp + .026), (wp[0] - .075, wp[1] - .03, zp + .026), .020), .012), [wp[0] - .11, wp[1] - .07, zp], [wp[0] + .06, wp[1] + .06, zf + .01], .0045, AL)
    for q in range(5): a = q * 1.257; e.bolt('bomba_agua', (wp[0] + .040 * np.cos(a), wp[1] + .040 * np.sin(a), zp + .013), (0, 0, -1))
    e.way('bomba_agua', (0, 0, -1), ['correa'])
    cs = [(0, 0, .074), (alt[0], alt[1], .030), (wp[0], wp[1], .046), (idl[0], idl[1] - .02, .030)]; e.put('correa', lambda o: belt(o, RU, hull(cs, .0015), zp, .020, .005)); e.lat('correa', BK, pul(.030, .024), (idl[0], idl[1] - .02, zp), 'z', 20); e.bolt('correa', (idl[0], idl[1] - .02, zp - .013), (0, 0, -1)); e.way('correa', (0, 0, -1), [])
    sx = -.17 if not two or box else .165; sy = -.03 if not box else -.02; a0 = z1 - .16; e.lat('arranque', IR, [(a0, 0), (a0, .034), (a0 + .10, .034), (a0 + .10, .040), (a0 + .13, .036), (a0 + .16, .030), (a0 + .16, 0)], (sx, sy, 0), 'z', 24); e.lat('arranque', ST, [(a0 + .02, 0), (a0 + .02, .021), (a0 + .10, .021), (a0 + .10, 0)], (sx, sy + .052, 0), 'z', 18); e.lat('arranque', CU, [(a0 + .008, 0), (a0 + .008, .006), (a0 + .02, .006)], (sx, sy + .058, 0), 'z', 8); e.bolt('arranque', (sx, sy + .05, a0 + .125), (0, 0, -1)); e.bolt('arranque', (sx, sy - .045, a0 + .125), (0, 0, -1)); e.way('arranque', (np.sign(sx), 0, -.2), [])
    fx = .16 if not two or box else -.165; e.lat('filtro_aceite', PA, [(-.115, 0), (-.115, .030), (-.108, .037), (-.020, .037), (-.014, .034), (-.014, 0)], (fx, .02, -L * .2), 'y', 22); e.lat('filtro_aceite', AL, [(-.014, 0), (-.014, .040), (.0, .042), (.010, .030), (.010, 0)], (fx, .02, -L * .2), 'y', 22); e.blk('filtro_aceite', (fx - np.sign(fx) * .025, .018, -L * .2), (.03, .012, .022), AL); e.bolt('filtro_aceite', (fx, -.095, -L * .2), (0, -1, 0)); e.way('filtro_aceite', (np.sign(fx), -.5, 0), [])
    # --- cárter y bomba de aceite ---
    yo = yb - .002; dp = .105 if not box else .085
    def O(P):
        g = smin(bx(P, [-hw + .02, yo - .055, z0 + .012], [hw - .02, yo, z1 - .012], .018), bx(P, [-hw + .035, yo - dp, -L * .05], [hw - .035, yo - .01, z1 - .03], .02), .025); rib = np.abs(((P[:, 2] / .036) % 1) - .5) * .036 - .003
        g = smin(g, np.maximum(bx(P, [-hw + .014, yo - .055, z0 + .02], [hw - .014, yo - .006, z1 - .02], .006), rib), .004); g = np.maximum(g, -bx(P, [-hw + .030, yo - .045, z0 + .022], [hw - .030, yo + .05, z1 - .022], .014)); return np.minimum(g, np.maximum(bx(P, [-hw - .016, yo - .012, z0 + .002], [hw + .016, yo, z1 - .002], .003), -bx(P, [-hw + .030, yo - .05, z0 + .022], [hw - .030, yo + .05, z1 - .022], .014)))
    e.sol('carter', O, [-hw - .03, yo - dp - .02, z0 - .01], [hw + .03, yo + .01, z1 + .01], .0062, AL); e.lat('carter', ST, [(-.012, 0), (-.012, .011), (0, .011), (0, 0)], (.0, yo - dp, z1 - .08), 'y', 6)
    for z in np.linspace(z0 + .02, z1 - .02, 3 if nb < 4 else 4):
        for x in (-hw - .006, hw + .006): e.bolt('carter', (x, yo - .012, z), (0, -1, 0))
    e.way('carter', (0, -1, 0), [])
    e.sol('bomba_aceite', lambda P: smin(smin(bx(P, [.0, yb - .02, z0 + .03], [.062, -.045, z0 + .075], .010), capsule(P, (.03, yb - .02, z0 + .05), (.03, yo - .045, L * .15), .008), .006), cyl(P, (.03, L * .15), .026, yo - .058, yo - .044, 1), .006), [-.015, yo - .08, z0 + .01], [.08, -.03, L * .15 + .04], .0042, AL); e.put('bomba_aceite', lambda o: gear(o, ST, (.031, -.062, z0 + .026), .020, .007, 14, .003, .4))
    for q in ((.008, -.046), (.054, -.046)): e.bolt('bomba_aceite', (q[0], yb - .02, z0 + .05), (0, -1, 0))
    e.way('bomba_aceite', (0, -1, 0), ['carter'])
    # --- volante de inercia, embrague y caja ---
    zv = z1 + .034; e.put('volante', lambda o: gear(o, IR, (0, 0, zv), .143, .014, 72, .005, .9)); e.lat('volante', ST, [(-.008, .0), (-.008, .132), (.010, .132), (.010, .098), (.006, .095), (.006, 0)], (0, 0, zv), 'z', 48)
    for q in range(6): a = q * np.pi / 3; e.bolt('volante', (.026 * np.cos(a), .026 * np.sin(a), zv + .008), (0, 0, 1))
    e.way('volante', (0, 0, 1), ['embrague'])
    e.lat('embrague', HO, [(.012, .070), (.012, .108), (.020, .108), (.020, .070)], (0, 0, zv), 'z', 40); e.lat('embrague', IR, [(.021, .122), (.027, .128), (.032, .122), (.040, .100), (.050, .078), (.052, .062), (.046, .060), (.030, .085)], (0, 0, zv), 'z', 40)
    for q in range(16): a = q * np.pi / 8; e.blk('embrague', (0, .042, .050), (.006, .020, .0012), ST, .0006, (np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.]]), np.array([0, 0, zv])))
    for q in range(6): a = q * np.pi / 3; e.bolt('embrague', (.118 * np.cos(a), .118 * np.sin(a), zv + .030), (0, 0, 1))
    e.way('embrague', (0, 0, 1), ['caja'])
    g0 = z1 + .018
    def G(P):
        t = np.clip((P[:, 2] - g0) / .17, 0, 1); r = .182 - .082 * t ** .8; q = np.hypot(P[:, 0], P[:, 1] - .01 * (1 - t)); a = np.maximum(np.maximum(q - r, -(q - r + .010)), np.abs(P[:, 2] - g0 - .085) - .085)
        b = smin(rbox(P, (0, -.03, g0 + .285), (.078, .095, .125), .03), capsule(P, (0, 0, g0 + .38), (0, 0, g0 + .60), .040), .04); rib = np.minimum(np.abs(((P[:, 2] / .045) % 1) - .5) * .045 - .0035, np.abs(np.abs(P[:, 1] + .03) - .045) - .003)
        b = smin(b, np.maximum(rbox(P, (0, -.03, g0 + .285), (.085, .102, .118), .03), rib), .004); f = smin(a, b, .010); f = np.minimum(f, np.maximum(np.maximum(q - .196, .172 - q), np.abs(P[:, 2] - g0 - .006) - .006)); f = smin(f, bx(P, [-.035, .05, g0 + .33], [.035, .085, g0 + .42], .010), .01); return np.maximum(f, -cyl(P, (0, 0), .020, g0 + .10, g0 + .2, 2))
    e.sol('caja', G, [-.21, -.21, g0 - .012], [.21, .21, g0 + .66], .0078, AL); e.lat('caja', ST, [(g0 + .595, 0), (g0 + .595, .048), (g0 + .612, .048), (g0 + .612, .02), (g0 + .625, .02), (g0 + .625, 0)], (0, 0, 0), 'z', 28); e.lat('caja', ST, [(g0 - .03, 0), (g0 - .03, .012), (g0 + .14, .014)], (0, 0, 0), 'z', 12); e.pip('caja', [(0, .08, g0 + .375), (0, .135, g0 + .385)], .008, ST); e.lat('caja', RU, [(.08, .024), (.095, .018), (.105, .020), (.115, .012)], (0, 0, g0 + .378), 'y', 14)
    for q in range(8): a = q * np.pi / 4 + .39; e.bolt('caja', (.186 * np.cos(a), .186 * np.sin(a) + .008, g0 + .012), (0, 0, 1))
    e.way('caja', (0, -1, .4), [])
    return e


def rotary():
    """Birrotor: dos cárteres epitrocoides, tres tapas laterales, rotores triangulares y eje excéntrico"""
    e = Eng(); Rr, ec, w = .100, .0145, .076; th = np.linspace(0, 2 * np.pi, 145)[:-1]; tro = np.stack([ec * np.cos(3 * th) + (Rr + .003) * np.cos(th), ec * np.sin(3 * th) + (Rr + .003) * np.sin(th)], 1); tro = tro[:, ::-1]      # eje mayor vertical
    from shapely.geometry import Polygon, Point; import shapely
    def ext(o, mat, pl, z0, z1, matin=None):
        tr = shapely.get_parts(shapely.constrained_delaunay_triangles(pl)); q = np.array([np.array(t.exterior.coords)[:3] for t in tr]).reshape(-1, 2); T = np.arange(len(q)).reshape(-1, 3)
        for z, nz in ((z0, -1.), (z1, 1.)): o.add('n', mat, np.c_[q, 0 * q[:, 0] + z], np.tile([0, 0, nz], (len(q), 1)), T)
        for k, ring in enumerate([pl.exterior] + list(pl.interiors)):
            p = np.array(shapely.geometry.polygon.orient(Polygon(ring), 1.0).exterior.coords)[:-1]; i = np.arange(len(p)); j = (i + 1) % len(p); d = p[j] - p; N = np.stack([d[:, 1], -d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9) * (1 if k == 0 else -1); sm = N + np.roll(N, 1, 0); l = np.linalg.norm(sm, axis=1, keepdims=True); A = np.where(l > 1.7, sm / np.maximum(l, 1e-9), N); B = np.where(np.roll(l, -1, 0) > 1.7, np.roll(sm / np.maximum(l, 1e-9), -1, 0), N)
            V = np.stack([np.c_[p, 0 * i + z0], np.c_[p[j], 0 * i + z0], np.c_[p[j], 0 * i + z1], np.c_[p, 0 * i + z1]], 1).reshape(-1, 3); NN = np.stack([np.c_[A, 0 * i], np.c_[B, 0 * i], np.c_[B, 0 * i], np.c_[A, 0 * i]], 1).reshape(-1, 3); o.add('n', matin if k and matin else mat, V, NN, np.concatenate([np.stack([i * 4, i * 4 + 1, i * 4 + 2], 1), np.stack([i * 4, i * 4 + 2, i * 4 + 3], 1)]))
    body = Polygon(tro).buffer(.034, 12); hole = Polygon(tro); pas = [Point(x, y).buffer(.0075, 6) for a in np.linspace(0, 2 * np.pi, 18, endpoint=False) for x, y in [(0, 0)] for x, y in [np.array(Polygon(tro).buffer(.017).exterior.interpolate(a / 2 / np.pi, normalized=True).coords)[0]]]
    zs = [-.146, -.108, -.032, .032, .108, .146]      # laterales: 0-1, 2-3, 4-5; cárteres: 1-2, 3-4
    hs = body.difference(hole).difference(shapely.unary_union(pas))
    for k, (a, b) in enumerate(((zs[1], zs[2]), (zs[3], zs[4]))):
        n = 'carcasa_%d' % (k + 1); e.put(n, lambda o: ext(o, AL, hs, a + .0005, b - .0005, ST))
        for y in (-.035, .035): e.lat(n, WH, [(.126 - .09, 0), (.126 - .09, .006), (.165 - .09, .009)], (.055, y, (a + b) / 2), 'x', 10)
    pl = body.difference(Point(0, 0).buffer(.040, 16)).difference(shapely.unary_union(pas))
    for k, (a, b) in enumerate(((zs[0], zs[1]), (zs[2], zs[3]), (zs[4], zs[5]))): e.put('lateral_%d' % (k + 1), lambda o: ext(o, IR, pl, a + .0005, b - .0005))
    fl = []
    for q in range(3):
        a = np.linspace(-np.pi / 3, np.pi / 3, 14) + q * 2 * np.pi / 3; r = Rr - .001 - (Rr * .175) * (1 - (np.abs(a - q * 2 * np.pi / 3) / (np.pi / 3)) ** 2) * 0; fl += [((Rr * .985 - .0135 * np.cos((v - q * 2 * np.pi / 3) * 1.5)) * np.cos(v), (Rr * .985 - .0135 * np.cos((v - q * 2 * np.pi / 3) * 1.5)) * np.sin(v)) for v in a[:-1]]
    ro = Polygon(fl).difference(Point(0, 0).buffer(.0435, 20))
    for k, (z, a) in enumerate(((-.070, 90), (.070, 30))):
        n = 'rotor_%d' % (k + 1); sgn = 1 if k == 0 else -1; A = np.array([[np.cos(np.radians(a)), -np.sin(np.radians(a)), 0], [np.sin(np.radians(a)), np.cos(np.radians(a)), 0], [0, 0, 1.]]); d = np.array([0, sgn * ec, z]); e.put(n, lambda o: ext(o, IR, ro, -w / 2 + .001, w / 2 - .001, ST), (A, d))
        for q in range(3): v = np.pi / 3 + q * 2 * np.pi / 3; e.blk('sellos', (0, 0, 0), (.004, .0012, w / 2 - .001), ST, .0004, (A @ np.array([[np.cos(v), -np.sin(v), 0], [np.sin(v), np.cos(v), 0], [0, 0, 1.]]), d + A @ np.array([(Rr * .985) * np.cos(v), (Rr * .985) * np.sin(v), 0])))
        e.put(n, lambda o: gear(o, ST, (0, 0, -w / 2 - .001), .043, .004, 34, .003, .86), (A, d))
    e.lat('excentrica', ST, [(-.235, 0), (-.235, .015), (-.150, .017), (-.150, .028), (.150, .028), (.150, .040), (.172, .040), (.172, 0)], n=28)
    for z, sgn in ((-.070, 1), (.070, -1)): e.lat('excentrica', ST, [(-.036, 0), (-.036, .0415), (.036, .0415), (.036, 0)], (0, sgn * ec, z), 'z', 30)
    f = -.150; e.sol('tapa_dist', lambda P: np.maximum(smin(cyl(P, (0, 0), .075, f - .055, f, 2), bx(P, [-.10, -.13, f - .028], [.10, .10, f], .02), .02), .022 - np.hypot(P[:, 0], P[:, 1])), [-.12, -.15, f - .07], [.12, .12, f + .01], .005, AL)
    for x, y in ((-.085, .085), (.085, .085), (-.085, -.115), (.085, -.115)): e.bolt('tapa_dist', (x, y, f - .029), (0, 0, -1))
    zp = f - .075; pul = lambda r, w=.022: [(-w / 2, .010), (-w / 2, r)] + [(-w / 2 + (i + .5) * w / 5, r - (.004 if i % 2 else 0)) for i in range(5)] + [(w / 2, r), (w / 2, .010)]
    e.lat('polea', IR, pul(.066, .030), (0, 0, zp), 'z', 36); e.bolt('polea', (0, 0, zp - .016), (0, 0, -1)); alt = np.array([.19, .13, zp + .055]); wp = (0, .165)
    e.lat('alternador', AL, [(.024, .0), (.024, .050), (.034, .062), (.060, .064), (.062, .058), (.066, .058), (.068, .064), (.100, .064), (.112, .052), (.112, 0)], alt - [0, 0, .055], 'z', 28); e.lat('alternador', ST, pul(.030), alt - [0, 0, .055], 'z', 24); e.lat('alternador', CU, [(.0605, .052), (.0605, .060), (.0675, .060), (.0675, .052)], alt - [0, 0, .055], 'z', 24); e.bolt('alternador', alt + [-.055, .045, -.01], (0, 0, -1)); e.bolt('alternador', alt + [-.03, -.058, -.01], (0, 0, -1))
    e.lat('bomba_agua', ST, pul(.046), (wp[0], wp[1], zp), 'z', 28); e.sol('bomba_agua', lambda P: smin(cyl(P, wp, .046, zp + .014, f + .0, 2), capsule(P, (wp[0], wp[1], zp + .03), (-.09, .20, zp + .03), .020), .012), [-.13, .10, zp], [.06, .24, f + .01], .0045, AL)
    for q in range(5): a = q * 1.257; e.bolt('bomba_agua', (wp[0] + .040 * np.cos(a), wp[1] + .040 * np.sin(a), zp + .013), (0, 0, -1))
    e.put('correa', lambda o: belt(o, RU, hull([(0, 0, .066), (alt[0], alt[1], .030), (wp[0], wp[1], .046)], .0015), zp, .020, .005)); e.bolt('correa', (.10, .075, zp - .010), (0, 0, -1))
    yo = -.150; e.sol('carter', lambda P: np.maximum(smin(bx(P, [-.10, yo - .07, -.14], [.10, yo, .14], .02), bx(P, [-.12, yo - .012, -.15], [.12, yo, .15], .003), .006), -bx(P, [-.088, yo - .058, -.128], [.088, yo + .05, .128], .014)), [-.14, yo - .09, -.17], [.14, yo + .01, .17], .006, BK)
    for z in (-.13, 0, .13):
        for x in (-.111, .111): e.bolt('carter', (x, yo - .012, z), (0, -1, 0))
    e.put('bomba_aceite', lambda o: gear(o, ST, (0, 0, f - .058), .030, .008, 18, .003, .6)); e.sol('bomba_aceite', lambda P: smin(cyl(P, (.0, -.075), .032, f - .068, f - .030, 2), capsule(P, (0, -.075, f - .05), (0, -.12, f - .05), .012), .01), [-.05, -.15, f - .08], [.05, -.03, f - .02], .004, AL); e.bolt('bomba_aceite', (.018, -.075, f - .068), (0, 0, -1)); e.bolt('bomba_aceite', (-.018, -.075, f - .068), (0, 0, -1))
    # admisión por un lado, escape por el otro
    y = .20; e.sol('admision', lambda P: capsule(P, (-.24, y, -.10), (-.24, y, .10), .050), [-.32, y - .08, -.18], [-.16, y + .08, .18], .006, AL); e.lat('admision', AL, [(-.22, .028), (-.22, .038), (-.205, .038), (-.200, .034), (-.12, .036)], (-.24, y, 0), 'z', 24)
    for z in (-.10, -.04, .04, .10): e.pip('admision', [(-.118, -.02, z), (-.16, -.01, z), (-.24, .06, z), (-.245, y - .02, z)], .018, AL, None, 16); e.bolt('admision', (-.128, .008, z), (-1, 0, 0))
    for z in (-.07, .07): e.pip('inyeccion', [(-.150, .06, z), (-.128, .03, z)], .007, BK)
    e.pip('inyeccion', [(-.152, .063, -.12), (-.152, .063, .12)], .0095, ST); e.bolt('inyeccion', (-.152, .073, -.10), (0, 1, 0)); e.bolt('inyeccion', (-.152, .073, .10), (0, 1, 0))
    for z in (-.07, .07): e.pip('escape_1', [(.118, -.05, z), (.17, -.05, z), (.215, -.07, z * .6 + .04), (.225, -.13, .07 + z * .12)], .022, HO, None, 16); e.lat('escape_1', IR, [(.112, .020), (.112, .034), (.120, .034), (.120, .02)], (0, -.05, z), 'x', 16); e.bolt('escape_1', (.121, -.022, z), (1, 0, 0)); e.bolt('escape_1', (.121, -.078, z), (1, 0, 0))
    e.lat('escape_1', IR, [(-.150, .024), (-.150, .046), (-.140, .046), (-.12, .038)], (.225, 0, .07), 'y', 20)
    for k, z in ((1, .055), (2, .185)):
        t = 'turbo_%d' % k; c = np.array([.235, -.205, z]); e.put(t, lambda o: (snail(o, HO, c + [0, 0, .035], .026, np.pi * .5, 1, .020), snail(o, AL, c - [0, 0, .035], .030, -np.pi * .5, -1, .021), lathe(o, 'n', IR, [(-.030, .040), (-.024, .040), (-.020, .025), (.020, .025), (.024, .036), (.030, .036)], c, 'z', 22), lathe(o, 'n', AL, [(-.070, .026), (-.070, .030), (-.052, .032), (-.046, .044), (-.024, .044)], c, 'z', 24), lathe(o, 'n', HO, [(.024, .040), (.046, .040), (.060, .030), (.060, .026)], c, 'z', 24)))
        for q in range(3): e.bolt(t, c + [.036 * np.cos(q * 2.1), .036 * np.sin(q * 2.1), .032], (0, 0, 1))
        e.way(t, (1, -.2, 0), [])
    for z in (-.07, .07):
        for y_ in (-.035, .035): e.lat('bujias', ST, [(.10, 0), (.10, .008), (.128, .008), (.128, .011), (.138, .011), (.138, .006)], (.0, y_, z), 'x', 8); e.lat('bujias', RU, [(.136, .008), (.165, .009), (.17, .0)], (0, y_, z), 'x', 8); e.bolt('bujias', (.170, y_, z), (1, 0, 0))
    e.lat('arranque', IR, [(.0, 0), (.0, .034), (.10, .034), (.10, .040), (.13, .036), (.16, .030), (.16, 0)], (-.17, -.06, 0), 'z', 24); e.lat('arranque', ST, [(.02, 0), (.02, .021), (.10, .021), (.10, 0)], (-.17, -.008, 0), 'z', 18); e.bolt('arranque', (-.17, -.01, .125), (0, 0, -1)); e.bolt('arranque', (-.17, -.105, .125), (0, 0, -1))
    e.lat('filtro_aceite', PA, [(.0, 0), (.0, .040), (.014, .042), (.10, .037), (.108, .030), (.108, 0)], (-.05, .155, .02), 'y', 22); e.bolt('filtro_aceite', (-.05, .263, .02), (0, 1, 0))
    for a in np.linspace(0, 2 * np.pi, 8, endpoint=False): p = np.array(Polygon(tro).buffer(.017).exterior.interpolate(a / 2 / np.pi, normalized=True).coords)[0]; e.bolt('lateral_1', (p[0], p[1], zs[0] - .001), (0, 0, -1))
    z1 = .146
    s2 = piston_tail(e, z1)
    W = e.way; W('correa', (0, 0, -1)); W('alternador', (1, .2, 0), ['correa']); W('bomba_agua', (0, 0, -1), ['correa']); W('polea', (0, 0, -1), ['correa']); W('tapa_dist', (0, 0, -1), ['polea', 'bomba_agua', 'alternador', 'bomba_aceite']); W('bomba_aceite', (0, 0, -1), ['polea']); W('carter', (0, -1, 0)); W('admision', (-1, .2, 0)); W('inyeccion', (-1, .6, 0), ['admision']); W('escape_1', (1, 0, 0), ['turbo_1', 'turbo_2']); W('bujias', (1, 0, 0)); W('arranque', (-1, 0, -.2)); W('filtro_aceite', (0, 1, 0))
    al = ['tapa_dist', 'admision', 'inyeccion', 'escape_1', 'bujias', 'carter', 'filtro_aceite', 'arranque', 'volante']
    W('lateral_1', (0, 0, -1), al); W('carcasa_1', (0, 0, -1), ['lateral_1']); W('rotor_1', (0, 0, -1), ['carcasa_1', 'sellos']); W('lateral_2', (0, 0, -1), ['rotor_1']); W('carcasa_2', (0, 0, -1), ['lateral_2']); W('rotor_2', (0, 0, -1), ['carcasa_2']); W('excentrica', (0, 0, -1), ['rotor_2']); W('sellos', (0, 0, -1), ['carcasa_1']); W('lateral_3', (0, 0, 1), ['excentrica'])
    return e


def piston_tail(e, z1):
    """Volante, embrague y caja del rotativo, iguales en construcción a los de pistones"""
    p = piston_engine.tail if hasattr(piston_engine, 'tail') else None
    t = piston_engine('i3'); L = 3 * .100; dz = z1 - (L / 2 + .022)
    for n in ('volante', 'embrague', 'caja'):
        for m, l in t.out.d[n].items():
            for V, N, U, T in l: e.out.add(n, m, V + [0, 0, dz], N, T, U)
        e.bolts[n] = [[b[0], b[1], round(b[2] + dz, 4)] + b[3:] for b in t.bolts[n]]; e.dir[n] = t.dir[n]; e.cover[n] = t.cover[n]; e.order.append(n)


def electric():
    """Grupo eléctrico: motor de imanes, reductora e inversor, y la batería de tracción con sus módulos"""
    e = Eng(); a, b = -.16, .12
    fins = lambda P: np.maximum(np.maximum(np.hypot(P[:, 0], P[:, 1]) - .148, np.abs(((np.arctan2(P[:, 1], P[:, 0]) / (2 * np.pi) * 36) % 1) - .5) * .026 - .003), np.abs(P[:, 2] - (a + b) / 2) - .12)
    e.sol('carcasa', lambda P: np.maximum(np.minimum(smin(cyl(P, (0, 0), .138, a, b, 2), bx(P, [-.10, -.165, a + .03], [.10, -.10, b - .03], .012), .01), fins(P)), -cyl(P, (0, 0), .126, a - .1, b - .012, 2)), [-.165, -.185, a - .01], [.165, .165, b + .01], .0062, AL)
    e.lat('estator', ST, [(a + .03, .098), (a + .03, .125), (b - .04, .125), (b - .04, .098), (a + .03, .098)], n=48)
    for q in range(24):
        v = q * np.pi / 12; A = np.array([[np.cos(v), -np.sin(v), 0], [np.sin(v), np.cos(v), 0], [0, 0, 1.]])
        for z in (a + .022, b - .032): e.blk('estator', (.110, 0, z), (.012, .012, .010), CU, .005, (A, np.zeros(3)))
    e.lat('rotor', IR, [(a + .032, 0), (a + .032, .095), (b - .042, .095), (b - .042, 0)], n=40); e.lat('rotor', ST, [(a - .03, 0), (a - .03, .016), (b + .07, .016), (b + .07, 0)], n=20)
    for q in range(8): v = q * np.pi / 4; e.blk('rotor', (.0955, 0, (a + b) / 2 - .005), (.0012, .026, .10), ST, .0006, (np.array([[np.cos(v), -np.sin(v), 0], [np.sin(v), np.cos(v), 0], [0, 0, 1.]]), np.zeros(3)))
    for z in (a - .004, b - .006):
        e.lat('rodamientos', ST, [(-.008, .017), (-.008, .023), (.008, .023), (.008, .017), (-.008, .017)], (0, 0, z), 'z', 24); e.lat('rodamientos', ST, [(-.008, .032), (-.008, .040), (.008, .040), (.008, .032), (-.008, .032)], (0, 0, z), 'z', 24)
        for q in range(9): v = q * 2 * np.pi / 9; e.lat('rodamientos', BR, [(-.0055, 0), (-.004, .004), (0, .0055), (.004, .004), (.0055, 0)], (.0275 * np.cos(v), .0275 * np.sin(v), z), 'z', 8)
    e.lat('tapa_motor', AL, [(a - .030, .012), (a - .030, .044), (a - .016, .052), (a - .014, .138), (a - .001, .138), (a - .001, .012)], n=40)
    for q in range(8): v = q * np.pi / 4 + .2; e.bolt('tapa_motor', (.130 * np.cos(v), .130 * np.sin(v), a - .014), (0, 0, -1)); e.bolts.setdefault('estator', []) 
    e.bolt('estator', (.115, 0, a + .020), (0, 0, -1)); e.bolt('estator', (-.115, 0, a + .020), (0, 0, -1)); e.bolt('estator', (0, .115, a + .020), (0, 0, -1))
    e.sol('caja', lambda P: smin(smin(cyl(P, (0, 0), .120, b + .002, b + .11, 2), cyl(P, (-.05, -.10), .110, b + .002, b + .11, 2), .03), np.minimum(cyl(P, (-.05, -.10), .045, b - .10, b + .18, 2), bx(P, [-.03, .07, b + .03], [.03, .15, b + .06], .01)), .01), [-.18, -.23, b - .12], [.14, .17, b + .20], .0068, AL); e.lat('caja', ST, [(b + .18, 0), (b + .18, .036), (b + .195, .036), (b + .195, 0)], (-.05, -.10, 0), 'z', 20)
    for q in range(6): v = q * np.pi / 3 + .3; e.bolt('caja', (.112 * np.cos(v), .112 * np.sin(v), b + .111), (0, 0, 1))
    e.sol('inversor', lambda P: smin(bx(P, [-.13, .155, a - .01], [.13, .235, b + .02], .012), np.maximum(bx(P, [-.12, .23, a], [.12, .247, b + .01], .004), np.abs(((P[:, 0] / .022) % 1) - .5) * .022 - .003), .003), [-.15, .14, a - .03], [.15, .26, b + .04], .006, AL)
    for x in (-.06, 0, .06): e.pip('inversor', [(x, .19, a - .005), (x, .18, a - .05), (x * .8, .10, a - .055), (x * .7, .04, a - .03)], .009, 'EngOrange', None, 14)
    for x in (-.12, .12):
        for z in (a + .01, b): e.bolt('inversor', (x, .245, z), (0, 1, 0))
    e.sol('cargador', lambda P: bx(P, [.16, .02, a], [.27, .15, b - .02], .010), [.15, .01, a - .01], [.28, .16, b], .006, BK); e.pip('cargador', [(.215, .15, a + .04), (.215, .20, a + .03), (.14, .21, a + .03)], .009, 'EngOrange', None, 12); e.bolt('cargador', (.17, .150, a + .02), (0, 1, 0)); e.bolt('cargador', (.26, .150, b - .04), (0, 1, 0))
    e.lat('bomba_agua', BK, [(0, 0), (0, .030), (.05, .032), (.06, .040), (.085, .040), (.085, 0)], (-.21, -.02, a), 'z', 22); e.pip('bomba_agua', [(-.21, .02, a + .07), (-.21, .07, a + .07), (-.16, .10, a + .06)], .011, RU, None, 12); e.bolt('bomba_agua', (-.21, .012, a - .001), (0, 0, -1)); e.bolt('bomba_agua', (-.21, -.05, a - .001), (0, 0, -1))
    # batería: bandeja, ocho módulos, refrigeración y tapa (origen propio, delante del motor)
    X, Zb, y0 = .52, .80, -.62; e.sol('bandeja', lambda P: np.maximum(bx(P, [-X, y0, -Zb], [X, y0 + .11, Zb], .012), -bx(P, [-X + .02, y0 + .012, -Zb + .02], [X - .02, y0 + .3, Zb - .02], .006)), [-X - .02, y0 - .02, -Zb - .02], [X + .02, y0 + .13, Zb + .02], .012, AL)
    for i in range(8):
        n = 'modulo_%d' % (i + 1); x = -.25 if i % 2 == 0 else .25; z = -.585 + (i // 2) * .39; e.blk(n, (x, y0 + .058, z), (.225, .040, .175), 'EngCell', .006); e.blk(n, (x, y0 + .100, z), (.215, .004, .165), BK, .002)
        for q in np.linspace(-.13, .13, 6): e.blk(n, (x, y0 + .106, z + q), (.17, .002, .012), CU, .001)
        for sx in (-.2, .2): e.lat(n, 'EngOrange', [(0, 0), (0, .012), (.012, .012), (.016, .008), (.016, 0)], (x + sx, y0 + .104, z), 'y', 12); e.bolt(n, (x + sx, y0 + .104, z - .15), (0, 1, 0))
    e.sol('tapa_bat', lambda P: smin(bx(P, [-X, y0 + .113, -Zb], [X, y0 + .128, Zb], .005), np.maximum(bx(P, [-X + .05, y0 + .12, -Zb + .05], [X - .05, y0 + .136, Zb - .05], .004), np.abs(((P[:, 2] / .09) % 1) - .5) * .09 - .014), .004), [-X - .02, y0 + .10, -Zb - .02], [X + .02, y0 + .15, Zb + .02], .010, BK)
    for z in (-.77, -.26, .26, .77):
        for x in (-.505, .505): e.bolt('tapa_bat', (x, y0 + .129, z), (0, 1, 0))
    for i, x in enumerate((-.34, -.16, .16, .34)): e.pip('refrigeracion', [(x, y0 + .013, -Zb + .04), (x, y0 + .013, Zb - .04)], .006, CU)
    e.pip('refrigeracion', [(-.34, y0 + .013, -Zb + .04), (.34, y0 + .013, -Zb + .04)], .007, CU); e.bolt('refrigeracion', (-.40, y0 + .02, -.72), (0, 1, 0)); e.bolt('refrigeracion', (.40, y0 + .02, -.72), (0, 1, 0))
    W = e.way; W('inversor', (0, 1, 0)); W('cargador', (1, .3, 0)); W('bomba_agua', (-1, 0, 0)); W('tapa_motor', (0, 0, -1), ['inversor']); W('rodamientos', (0, 0, -1), ['rotor']); W('rotor', (0, 0, -1), ['tapa_motor']); W('estator', (0, 0, -1), ['rotor', 'rodamientos']); W('caja', (0, 0, 1)); W('carcasa', (0, -1, 0), ['estator', 'inversor', 'cargador', 'bomba_agua', 'caja']); W('tapa_bat', (0, 1, 0)); W('refrigeracion', (0, 1, 0), ['modulo_%d' % (i + 1) for i in range(8)]); W('bandeja', (0, -1, 0), ['refrigeracion'])
    for i in range(8): W('modulo_%d' % (i + 1), (0, 1, 0), ['tapa_bat'])
    return e


def ao_node(out, node, n=40, dist=.07):
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    sc = rs.EmbreeScene(); TriangleMesh(sc, np.concatenate([out.get(node, m)[0][out.get(node, m)[3]] for m in out.d[node]]).astype(np.float32)); i = np.arange(n) + .5; ph = np.arccos(np.sqrt(1 - i / n)); th = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph)], 1); res = {}
    for m in out.d[node]:
        V, N, _, _ = out.get(node, m); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); t = np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); X = np.cross(t, N); X /= np.maximum(np.linalg.norm(X, axis=1, keepdims=True), 1e-9); Y = np.cross(N, X); acc = np.zeros(len(V))
        for d in D: r = d[0] * X + d[1] * Y + d[2] * N; h = sc.run((V + N * .0012).astype(np.float32), r.astype(np.float32), dists=np.full(len(V), dist, np.float32), query='OCCLUDED'); acc += h < 0
        res[(node, m)] = .25 + .75 * acc / n
    return res


def save(kind, e, path):
    tol = .0012 if kind in ('v8', 'v10', 'v12') else .0009
    e.out.simplify(lambda k: tol if not k.startswith(('modulo', 'bandeja', 'tapa_bat')) else .0015); ao = {}
    for n in e.out.d: ao.update(ao_node(e.out, n))
    piv = {}
    for n, ms in e.out.d.items():      # cada pieza gira y vuela alrededor de su propio centro
        P = np.concatenate([v[0] for l in ms.values() for v in l]); c = (P.min(0) + P.max(0)) / 2; piv[n] = c; h = P.max(0) - P.min(0)
        for m, l in ms.items(): ms[m] = [(V - c, N, U, T) for V, N, U, T in l]
        e.size = getattr(e, 'size', {}); e.size[n] = [round(float(v), 3) for v in np.r_[c, h]]
    B = type('B', (), {}); B.pivots = piv; t, sz = parts.write_glb(path, B, e.out, ao, {}); return t, sz


def build(kind):
    import time; t0 = time.time(); e = rotary() if kind == 'rot' else electric() if kind == 'ev' else piston_engine(kind); t, sz = save(kind, e, R + '/assets/shop/motor_%s.glb' % kind); nodes = set(e.out.d)
    print(f'{kind}: {len(nodes)} piezas, {t} triángulos, {sz / 1e6:.2f} MB, {time.time() - t0:.0f} s', flush=True)
    return kind, {n: dict(d=e.dir.get(n, [0, 1, 0]), c=[q for q in e.cover.get(n, []) if q in nodes], b=e.bolts.get(n, []), s=e.size[n]) for n in e.out.d}


if __name__ == '__main__':
    os.makedirs(R + '/assets/shop', exist_ok=True); L = sys.argv[1:] or ['i2', 'i3', 'i4', 'i5', 'i6', 'h4', 'h6', 'v4', 'v6', 'v8', 'v10', 'v12', 'rot', 'ev']; p = R + '/data/engines.json'; J = json.load(open(p)) if os.path.exists(p) else {}
    from multiprocessing import Pool
    with Pool(int(os.environ.get('NP', 4)), maxtasksperchild=1) as q:
        for k, d in q.imap_unordered(build, L, 1): J[k] = d
    json.dump(J, open(p, 'w'), separators=(',', ':'))
