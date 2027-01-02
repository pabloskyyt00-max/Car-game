"""Interior, espejos, escapes, alerones, llantas y neumáticos."""
import numpy as np, json, struct, os
from shape import *
from body import PAINT, BLACK, GLOSS, CHROME, CARBON
I1, I2, I3, FLOOR, HARD = 'Interior 1', 'Interior 2', 'Interior 3 Carmine', 'Floormat', 'Hardware'
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def cabin(b, out):
    """Forro interior: desplazamiento hacia dentro de la carrocería, con los huecos de los cristales recortados."""
    c = b.c; q = c['cabin']; dx = q.get('door', .10); t = .036
    if c['open']: return tub(b, out)
    def F(P):
        ax = np.sqrt(P[:, 0] ** 2 + 1e-6)
        return many(.07, b.F(P) + t, ax - (b.plan(P[:, 2]) - dx), q['floor'] - P[:, 1], q['z0'] - P[:, 2] + (P[:, 1] - .5) * .25, P[:, 2] - q['z1'] + max(0, 0) * P[:, 1])
    m = Mesh(F, [-.1, q['floor'] - .1, q['z0'] - .2], [b.W, max(p[1] for p in c['roof']) + .05, q['z1'] + .1], .036, 2); m.plane_x()
    def pj(P):
        Q = P.copy()
        for _ in range(3): g = grad(b.F, Q); Q -= (b.F(Q) / np.maximum((g * g).sum(1), .05))[:, None] * g
        return Q
    fs = [lambda P: b.w_side(pj(P)), lambda P: b.w_front(pj(P)), lambda P: b.w_rear(pj(P))]
    lim = lambda f: (lambda P: np.where(b.F(P) > -.075, f(P), .2))
    for f in fs: m.split(lim(f))
    for y in (c['belt'] - .11, c['belt'] - .28, c['belt'] + .02, q['floor'] + .045): m.split(lambda P, y=y: P[:, 1] - y)
    m.split(lambda P: P[:, 2] - q['z0'] - .16)
    C = m.cent(); k = np.zeros(len(C), bool)
    for f in fs: k |= lim(f)(C) < 0
    m.drop(k); C = m.cent(); N = m.normals(); ny = N[m.T].mean(1)[:, 1]
    side = (C[:, 1] < c['belt'] - .11) & (C[:, 1] > c['belt'] - .28) & (C[:, 0] > .4) & (C[:, 2] > q['z0'] + .16) & (np.abs(N[m.T].mean(1)[:, 2]) < .8)
    mat = np.where(C[:, 1] > c['belt'] + .02, q.get('head', I2), np.where(side, q.get('accent', I3), I1)); mat = np.where(C[:, 1] < q['floor'] + .045, FLOOR, mat)
    for u in np.unique(mat): out.add('Interior', str(u), m.V, -N, m.T[mat == u], mirror=True)


def tub(b, out):
    """Bañera de los coches abiertos."""
    c = b.c; q = c['cabin']; dx = q.get('door', .10)
    F = lambda P: many(.06, b.lower(P) + .032, np.sqrt(P[:, 0] ** 2 + 1e-6) - (b.plan(P[:, 2]) - dx), q['floor'] - P[:, 1], q['z0'] - P[:, 2], P[:, 2] - q['z1'])
    m = Mesh(F, [-.1, q['floor'] - .1, q['z0'] - .1], [b.W, max(p[1] for p in c['top']) + .15, q['z1'] + .1], .034, 2); m.plane_x(); g = lambda P: b.hole(P) - .0; m.split(g); C = m.cent(); N = m.normals(); ny = N[m.T].mean(1)[:, 1]; m.drop((g(C) < 0) & (ny > .2))
    for y in (q['floor'] + .045, q['floor'] + .16): m.split(lambda P, y=y: P[:, 1] - y)
    m.split(lambda P: np.abs(P[:, 0]) - .4); C = m.cent(); N = m.normals()
    mat = np.where(C[:, 1] < q['floor'] + .045, FLOOR, np.where((C[:, 1] > q['floor'] + .16) & (C[:, 0] > .4), q.get('accent', I3), I1))
    for u in np.unique(mat): out.add('Interior', str(u), m.V, -N, m.T[mat == u], mirror=True)


def box(out, c, h, r, mat, rx=0, node='Body', mirror=True, step=None):
    c = np.array(c, float); h = np.array(h, float); e = h + .03 + (abs(np.sin(np.radians(rx))) * max(h[1], h[2])); s = step or max(.007, min(.022, min(h) * .9)); solid(out, node, lambda P: rbox(P, c, h, r, np.radians(rx)), c - e, c + e, s, mat, mirror, 1 if r > .01 else 0)
def pipe(out, pts, r, mat, node='Body', mirror=True, h=None, closed=False):
    """Tubo que sigue una lista de puntos."""
    p = np.array(pts, float); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); u = np.array([0, 1., 0]) if abs(t[:, 1]).max() < .8 else np.array([0, 0, 1.]); u = u if abs(t @ u).max() < .97 else np.array([1., 0, 0]); n = 12; a = np.linspace(0, 2 * np.pi, n + 1); X = np.cross(t, u); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(X, t); N = np.cos(a)[None, :, None] * X[:, None] + np.sin(a)[None, :, None] * Y[:, None]
    V = p[:, None] + r * N; k = n + 1; i, j = np.meshgrid(np.arange(len(p) - 1), np.arange(n), indexing='ij'); A = (i * k + j).ravel(); out.add(node, mat, V.reshape(-1, 3), N.reshape(-1, 3), np.concatenate([np.stack([A, A + 1, A + k], 1), np.stack([A + 1, A + k + 1, A + k], 1)]), mirror=mirror)
    for e, s in ((0, -1), (-1, 1)): out.add(node, mat, np.vstack([p[e], V[e]]), np.tile(t[e] * s, (n + 2, 1)), np.array([[0, q + 1, q + 2] for q in range(n)]), mirror=mirror)
def bez(pts, n=24):
    """Curva suave que pasa por los puntos."""
    from scipy.interpolate import make_interp_spline
    p = np.array(pts, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; return make_interp_spline(d, p, k=min(3, len(p) - 1))(np.linspace(0, d[-1], n))


def seat(out, x, y, z, st, back=.62, w=.25, mat=(I1, I3)):
    """Butaca. st: 'sport' (muy envolvente), 'comfort', 'classic' (baja, sin apoyacabezas), 'bucket' (competición)."""
    p = dict(sport=(.060, .085, 22, True), comfort=(.035, .045, 20, True), classic=(.012, .015, 18, False), bucket=(.095, .12, 24, False))[st]; tl = np.radians(p[2]); H = back / 2
    bc = np.array([0, y + .06 + H * np.cos(tl), z + .20 + H * np.sin(tl)])
    def F(P):
        Q = np.stack([np.abs(P[:, 0] - x), P[:, 1], P[:, 2]], 1); f = rbox(Q, (0, y, z), (w, .075, .26), .06, np.radians(8))
        f = smin(f, rbox(Q, (w - .035, y + .03 + p[0] * .5, z), (.04, .05 + p[0] * .6, .24), .035, np.radians(8)), .05)
        k = np.clip((P[:, 1] - bc[1]) / H, -1, 1); ww = w - .02 - .05 * np.clip(k, 0, 1)
        q = Q - bc; co, si = np.cos(tl), np.sin(tl); q = np.stack([q[:, 0], q[:, 1] * co + q[:, 2] * si, -q[:, 1] * si + q[:, 2] * co], 1)
        a = np.abs(np.stack([q[:, 0] * w / ww, q[:, 1], q[:, 2]], 1)) - np.array([w - .05, H - .05, .055 - .05]); f = smin(f, np.linalg.norm(np.maximum(a, 0), axis=1) + np.minimum(a.max(1), 0) - .05, .06)
        a = np.abs(np.stack([q[:, 0] - (ww - .03), q[:, 1] + .04, q[:, 2] + p[1] * .5], 1)) - np.array([.004, H - .16, .02 + p[1] * .5]); f = smin(f, np.linalg.norm(np.maximum(a, 0), axis=1) + np.minimum(a.max(1), 0) - .032, .05)
        if st == 'bucket': a = np.abs(np.stack([q[:, 0] - .15, q[:, 1] - H + .06, q[:, 2] + .07], 1)) - np.array([.004, .07, .08]); f = smin(f, np.linalg.norm(np.maximum(a, 0), axis=1) + np.minimum(a.max(1), 0) - .03, .04)
        if p[3]: f = smin(f, rbox(Q, bc + np.array([0, (H + .085) * co, (H + .085) * si]) + np.array([0, 0, -.015]), (.135, .085, .045), .04, tl), .015)
        return f
    solid(out, 'Interior', F, [x - w - .05, y - .12, z - .32], [x + w + .05, y + back + .42, z + .22 + back * .55 + .12], .026, lambda C, N: np.where((np.abs(C[:, 0] - x) < w * .56) & (N[:, 1] - N[:, 2] > .55), mat[1], mat[0]), relax=2)
    for sx in (-.2, .2): solid(out, 'Interior', lambda P: rbox(P, (x + sx, y - .11, z + .02), (.018, .05, .24), .01), [x + sx - .04, y - .19, z - .25], [x + sx + .04, y - .03, z + .3], .022, BLACK, relax=0)


def interior(b, out):
    c = b.c; q = c['cabin']; z0, y0, aw = c['ws']; s = q.get('driver', -1); dxs = q.get('hip', .36); yd = q['dash_y']; zd = q['dash_z']; hw = q.get('dash_w', b.W - .13); st = q.get('style', 'modern')
    hx = s * dxs; cabin(b, out)
    # Salpicadero: volumen a todo lo ancho, visera del cuadro y consola
    dep = q.get('dash_d', .50)
    def F(P):
        ax = np.abs(P[:, 0]); y, z = P[:, 1], P[:, 2]; cz = zd - dep / 2
        f = rbox(np.stack([ax, y, z], 1), (0, yd - .085, cz), (hw, .085, dep / 2), .055, np.radians(-3))
        f = smin(f, rbox(np.stack([ax, y, z], 1), (0, yd - .24, cz - .05), (hw, .13, dep / 2 - .02), .06), .07)
        f = smax(f, .012 - np.abs(y - (yd - .125)) - .012 * 0 - np.where(z > zd - .1, 0, .05), .012)              # hendidura horizontal
        if st == 'classic':
            for x in (hx - .085, hx + .085): f = smin(f, np.maximum(np.hypot(P[:, 0] - x, y - (yd - .02)) - .078, np.abs(z - zd + .04) - .06) , .03)
        else: f = smin(f, np.maximum(rbox(P, (hx, yd + .015, zd - .10), (.185, .065, .13), .05, np.radians(6)), -rbox(P, (hx, yd + .0, zd + .015), (.165, .052, .06), .02)), .03)
        return f
    zz = [zd - dep - .14, zd + .12]
    solid(out, 'Interior', F, [-hw - .05, yd - .42, zz[0]], [hw + .05, yd + .14, zz[1]], .024, lambda C, N: np.where((C[:, 1] < yd - .13) & (C[:, 1] > yd - .20) & (N[:, 2] > .4), q.get('dash_accent', I3), np.where(N[:, 1] > .55, I2, I1)))
    if st != 'race':
        W = q.get('cons_w', .105); zc1 = q.get('cons_z1', zd + .85); yc = q.get('cons_y', q['floor'] + .30)
        def G(P): f = rbox(np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1), (0, (yc + q['floor']) / 2 - .02, (zd - .2 + zc1) / 2), (W, (yc - q['floor']) / 2 + .02, (zc1 - zd + .2) / 2), .035); return smin(f, rbox(np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1), (0, yd - .25, zd + .0), (W + .04, .19, .07), .03, np.radians(-28)), .06)
        solid(out, 'Interior', G, [-W - .1, q['floor'] - .06, zd - .3], [W + .1, yd + .05, zc1 + .06], .024, lambda C, N: np.where(N[:, 1] > .8, 'Dashboard' if st == 'modern' else I1, I1))
        solid(out, 'Interior', lambda P: smin(capsule(P, (0, yc - .02, zd + .26), (0, yc + .09, zd + .25), .008), ellipsoid(P, (0, yc + .11, zd + .25), (.024, .032, .026)), .01), [-.05, yc - .04, zd + .18], [.05, yc + .17, zd + .32], .010, lambda C, N: np.where(C[:, 1] > yc + .085, I1 if st == 'modern' else 'Dashboard', HARD), relax=1)
    if st == 'modern':
        solid(out, 'Interior', lambda P: rbox(P, (0, yd - .03, zd + .018), (.135, .078, .009), .006, np.radians(-14)), [-.17, yd - .14, zd - .05], [.17, yd + .08, zd + .08], .012, 'Dashboard', relax=0)
    for sx in (-1, 1):                                    # aireadores
        for x in ((hw - .10), .20 if st == 'modern' else .06):
            if st == 'race' and x < .1: continue
            solid(out, 'Interior', lambda P: rbox(P, (sx * x, yd - .055 if x > .3 else yd - .16, zd + .002), (.055, .022, .012), .008), [sx * x - .08, yd - .21, zd - .03], [sx * x + .08, yd - .01, zd + .03], .013, 'Dashboard', relax=0)
    # Volante sobre su columna
    R = q.get('wheel_r', .182); tl = np.radians(q.get('wheel_tilt', 22)); hub = np.array([hx, q['wheel_y'], q['wheel_z']]); ct = np.array([0, np.sin(tl), np.cos(tl)]); up = np.array([0, np.cos(tl), -np.sin(tl)])
    nsp = q.get('spokes', [180, 0, 270]); flat = q.get('flat', st == 'modern')
    def S(P):
        x = P[:, 0]; u = P @ up; w = P @ ct; r = np.hypot(x, u); rr = R
        if flat: u2 = np.where(u < -R * .80, u + (u + R * .80) * 1.6, u); r = np.hypot(x, u2)
        f = np.hypot(r - rr, w) - q.get('grip', .0155)
        f = smin(f, np.sqrt((np.hypot(x, u * 1.1) / .062) ** 2 + ((w + .006) / .030) ** 2) * .028 - .028, .02)
        for a in nsp:
            a = np.radians(a); l = x * np.cos(a) + u * np.sin(a); h = -x * np.sin(a) + u * np.cos(a)
            f = smin(f, np.maximum(np.maximum(np.abs(h) - (.022 if st != 'classic' else .010) + l * .02, np.abs(w + .012 - .010 * l / R) - (.007 if st != 'classic' else .002)), np.maximum(-l, l - R)), .012)
        return f
    o2 = Out(); solid(o2, 'S', S, [-R - .03] * 3, [R + .03] * 3, .0085, lambda C, N: np.where((np.hypot(C[:, 0], C @ up) > .068) & (np.hypot(C[:, 0], C @ up) < R - .02), HARD if q.get('spoke_metal', True) else I1, np.where(np.hypot(C[:, 0], C @ up) <= .068, I1, q.get('rim_mat', I1))), relax=1)
    for mt in o2.d['S']: V, N, U, T = o2.get('S', mt); out.add('SteeringWheel', mt, V, N, T, U)
    b.pivots['SteeringWheel'] = hub; b.column = ct
    if st == 'classic':
        for x in (hx - .085, hx + .085): lathe(out, 'Interior', 'Hardware', [(zd + .022, .070), (zd + .026, .077), (zd + .018, .081)][::-1], (x, yd - .02, 0), 'z', 32); lathe(out, 'Interior', 'Dashboard', [(zd + .019, .0), (zd + .019, .071)][::-1], (x, yd - .02, 0), 'z', 32)
    solid(out, 'Interior', lambda P: capsule(P, hub - ct * .03, hub - ct * .34, .032), hub - ct * .36 - .08, hub + .06, .016, BLACK, relax=0)
    # Pedales con su propio pivote
    fy, fz = q['floor'], q.get('pedal_z', zd - .28)
    for nm, x, hh, ww in (('PedalAccel', hx + .10, .075, .024), ('PedalBrake', hx - .01, .032, .045)):
        o3 = Out(); solid(o3, 'S', lambda P: np.minimum(rbox(P, (0, -.19, .06), (ww, hh, .006), .005, np.radians(-32)), capsule(P, (0, 0, 0), (0, -.17, .045), .008)), [-.07, -.30, -.04], [.07, .03, .15], .0095, 'Hardware', relax=0)
        for mt in o3.d['S']: V, N, U, T = o3.get('S', mt); out.add(nm, mt, V, N, T, U)
        b.pivots[nm] = np.array([x, fy + .30, fz])
    # Asientos
    sy, sz = q['seat_y'], q['seat_z']; mats = q.get('seat_mats', (I1, I3))
    for sx in (-1, 1):
        if q.get('single') and sx != (np.sign(hx) or 1): continue
        seat(out, sx * dxs, sy, sz, q.get('seat', 'sport'), q.get('seat_h', .62), q.get('seat_w', .25), mats)
    if q.get('rear'):
        r = q['rear']; W = r.get('w', .60)
        def B(P):
            Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1); f = rbox(Q, (0, r['y'], r['z']), (W, .08, .25), .06, np.radians(8)); H = r.get('h', .28); t = np.radians(24)
            f = smin(f, rbox(Q, (0, r['y'] + H * np.cos(t) + .03, r['z'] + .22 + H * np.sin(t)), (W, H, .06), .05, t), .06)
            if r.get('heads', True): f = smin(f, rbox(Q, (W * .55, r['y'] + (2 * H + .07) * np.cos(t), r['z'] + .20 + (2 * H + .07) * np.sin(t)), (.12, .065, .04), .035, t), .015)
            return f
        solid(out, 'Interior', B, [-W - .05, r['y'] - .14, r['z'] - .32], [W + .05, r['y'] + .95, r['z'] + .75], .032, lambda C, N: np.where((np.abs(np.abs(C[:, 0]) - W * .52) < W * .30) & (N[:, 1] - N[:, 2] > .6), mats[1], mats[0]))
    # Retrovisor interior
    if not c['open'] and st != 'race':
        zt = q.get('mirror_z'); P0 = b.hit((0, c['belt'] + .05 if zt is None else 2, -2), (0, 0, 1)) if False else None; yr = q.get('mirror', (0, max(p[1] for p in c['roof']) - .13, z0 + .62))
        solid(out, 'Interior', lambda P: rbox(P, yr, (.115, .030, .012), .011, np.radians(8)), np.array(yr) - (.14, .06, .05), np.array(yr) + (.14, .06, .05), .012, lambda C, N: np.where(N[:, 2] > .85, 'Mirror', BLACK), relax=0)
        solid(out, 'Interior', lambda P: capsule(P, yr, (0, yr[1] + .07, yr[2] - .05), .010), (-.03, yr[1] - .02, yr[2] - .09), (.03, yr[1] + .1, yr[2] + .03), .012, BLACK, relax=0)


def mirrors(b, out):
    c = b.c; q = c['mirror']
    if not q: return
    z, y, sz = q['z'], q['y'], q.get('size', (.105, .062, .060)); w0 = None; ya = y - .03
    while w0 is None and ya > .3: w0 = b.hit((1.4, ya, z + .02), (-1, 0, 0)); ya -= .02
    ya = min(w0[1], y - sz[1] * .9 - .01); x = q.get('x', w0[0] + sz[0] + q.get('gap', .055)); zc = z + q.get('back', .0)
    fr = q.get('mat', PAINT); st = q.get('style', 'modern')
    def F(P):
        a = ellipsoid(P, (x, y, zc), (sz[0] * 1.08, sz[1] * 1.1, sz[2] * 1.7)) if st == 'modern' else ellipsoid(P, (x, y, zc), (sz[0], sz[1], sz[2] * 1.6))
        if st == 'modern': a = smax(a, rbox(P, (x, y, zc), (sz[0], sz[1], sz[2] * 1.6), .03), .03)
        a = smax(a, P[:, 2] - zc - sz[2] * .30, .012)
        r = .016 if st == 'modern' else .009
        return smin(a, capsule(P * [1, 1, .6], np.array([w0[0] - .02, ya, (z + .02) * .6]), np.array([x - sz[0] * .2, y - sz[1] * .5, zc * .6]), r), .02)
    zp = zc + sz[2] * .30
    m = Mesh(F, [w0[0] - .06, min(y - sz[1], ya) - .12, zc - .2], [x + sz[0] + .06, y + sz[1] + .06, zc + .14], .014, 2); m.split(lambda P: P[:, 1] - (y - sz[1] * .45)); m.split(lambda P: np.maximum(F(P + [0, 0, -.02]) + .010, zp - .006 - P[:, 2])); C = m.cent(); N = m.normals()
    k = (np.maximum(F(C + [0, 0, -.02]) + .010, zp - .006 - C[:, 2]) < 0); mat = np.where(k, 'Mirror', np.where(C[:, 1] < y - sz[1] * .45, q.get('low', BLACK), fr))
    for u in np.unique(mat): out.add('Body', str(u), m.V, N, m.T[mat == u], mirror=True)


def tube(out, node, mat, x, y, z, r, L=.16, mirror=True, inner=GLOSS, oval=1.0):
    o = Out(); lathe(o, 'S', 'a', [(z - L, r), (z - .006, r), (z, r - .003), (z - .004, r - .007), (z - L * .9, r - .010)][::-1], (0, 0, 0), 'z', 30); lathe(o, 'S', 'b', [(z - L * .8, 0), (z - L * .8, r)][::-1], (0, 0, 0), 'z', 20)
    for k, m in (('a', mat), ('b', inner)): V, N, U, T = o.get('S', k); out.add(node, m, V * [oval, 1, 1] + [x, y, 0], N, T, U, mirror=mirror)


def wing(out, w, node='Body', mat=CARBON):
    """Alerón: perfil alar barrido, derivas y soportes. w: x, y, z, cuerda, ángulo, derivas, soportes."""
    a = np.radians(w['ang']); ch = w['chord']; X = w['x']; t = np.linspace(0, 1, 18); th = .6 * w.get('thick', .12) * (1.4845 * np.sqrt(t) - .63 * t - 1.758 * t ** 2 + 1.4215 * t ** 3 - .5075 * t ** 4) * 2; cb = -.05 * 4 * t * (1 - t)
    up, lo = np.stack([t, cb + th / 2], 1), np.stack([t, cb - th / 2], 1); pr = np.vstack([up, lo[::-1]]) * ch; co, si = np.cos(a), np.sin(a); zz = pr[:, 0] * co + pr[:, 1] * si * 0; yy = pr[:, 1] * co + pr[:, 0] * si
    n = 25; xs = np.linspace(0, X, n); arc = w.get('arc', .0); V = np.stack([np.repeat(xs[:, None], len(pr), 1), w['y'] + yy[None] - arc * (xs[:, None] / X) ** 2, w['z'] + zz[None] + w.get('sweep', 0) * (xs[:, None] / X) ** 2], -1)
    dz, dy = np.gradient(zz), np.gradient(yy); nn = np.stack([np.zeros_like(zz), dz, -dy], 1); nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9; k = len(pr); I = np.arange((n - 1) * k).reshape(n - 1, k)[:, :-1].ravel()
    out.add(node, w.get('mat', mat), V.reshape(-1, 3), np.tile(nn, (n, 1)), np.concatenate([np.stack([I, I + 1, I + k], 1), np.stack([I + 1, I + k + 1, I + k], 1)]), mirror=True)
    m = len(pr); out.add(node, w.get('mat', mat), V[-1], np.tile([1., 0, 0], (m, 1)), np.array([[i, i + 1, m - 1 - i] for i in range(m // 2)] + [[i + 1, m - 2 - i, m - 1 - i] for i in range(m // 2 - 1)]), mirror=True)
    if w.get('plate'):
        h0, h1, l = w['plate']; solid(out, node, lambda P: rbox(P, (X + .004, w['y'] + (h1 - h0) / 2 - arc, w['z'] + ch * .5 + w.get('sweep', 0)), (.007, (h0 + h1) / 2, l / 2), .006), [X - .03, w['y'] - h0 - .04 - arc, w['z'] - .3 + w.get('sweep', 0)], [X + .04, w['y'] + h1 + .04 - arc, w['z'] + ch + .3 + w.get('sweep', 0)], .016, w.get('platemat', w.get('mat', mat)), True, 0)
    if w.get('post'):
        x, yb, zb = w['post']; swan = w.get('swan')
        if swan: solid(out, node, lambda P: np.maximum(np.abs(P[:, 0] - x) - .007, smin(capsule(P * [0, 1, 1], (0, yb, zb), (0, w['y'] + .075, w['z'] + .0), .03), capsule(P * [0, 1, 1], (0, w['y'] + .075, w['z'] + .0), (0, w['y'] + .02, w['z'] + ch * .45), .024), .03)), [x - .03, yb - .06, min(zb, w['z']) - .12], [x + .03, w['y'] + .2, max(zb, w['z'] + ch) + .05], .016, BLACK, True, 0)
        else: solid(out, node, lambda P: np.maximum(np.abs(P[:, 0] - x) - .008, capsule(P * [0, 1, 1], (0, yb, zb), (0, w['y'], w['z'] + ch * .45), .045)), [x - .03, yb - .08, min(zb, w['z']) - .1], [x + .03, w['y'] + .06, max(zb, w['z'] + ch) + .1], .016, w.get('postmat', BLACK), True, 0)


def plate(b, out, y, z0, sg, hw=.26, hh=.055):
    p = b.hit((0, y, sg * 4), (0, 0, -sg), 3.0, 900); p2 = b.hit((0, y + hh, sg * 4), (0, 0, -sg), 3.0, 900); p3 = b.hit((0, y - hh, sg * 4), (0, 0, -sg), 3.0, 900); z = max(q[2] * sg for q in (p, p2, p3) if q is not None) * sg + sg * .008
    V = np.array([[-hw, y - hh, z], [hw, y - hh, z], [hw, y + hh, z], [-hw, y + hh, z]]) * [sg, 1, 1]; out.add('Body', 'Plate', V, np.tile([0, 0, float(sg)], (4, 1)), [[0, 1, 2], [0, 2, 3]], [[0, 1], [1, 1], [1, 0], [0, 0]])
    a, b_, z1, z2 = hw + .012, hh + .012, z - sg * .004, z - sg * .024; Q = [(-a, y - b_), (a, y - b_), (a, y + b_), (-a, y + b_)]      # soporte: cara y cuatro cantos
    out.add('Body', BLACK, np.array([[u, v, z1] for u, v in Q]), np.tile([0, 0, float(sg)], (4, 1)), [[0, 1, 2], [0, 2, 3]])
    for k in range(4):
        (u0, v0), (u1, v1) = Q[k], Q[(k + 1) % 4]; n = [(0, -1., 0), (1., 0, 0), (0, 1., 0), (-1., 0, 0)][k]
        out.add('Body', BLACK, np.array([[u0, v0, z1], [u1, v1, z1], [u1, v1, z2], [u0, v0, z2]]), np.tile(n, (4, 1)), [[0, 1, 2], [0, 2, 3]])


# --- Ruedas -------------------------------------------------------------------------------------------
def seren_wheel():
    f = open(ROOT + '/assets/car/seren_gt.glb', 'rb'); f.read(12); n, _ = struct.unpack('<II', f.read(8)); j = json.loads(f.read(n)); f.read(8); B = f.read(); r = {}
    def acc(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; t = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[a['componentType']]; return np.frombuffer(B, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    for m in j['meshes']:
        if m['name'] in ('Tyre', 'Disc', 'Caliper'): r[m['name']] = {j['materials'][p['material']]['name']: [acc(p['attributes'][k]).astype(float) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'TEXCOORD_1')] + [acc(p['indices']).reshape(-1, 3).astype(int)] for p in m['primitives']}
    return r


def wheels(b, out, uv2):
    """Neumático, disco y pinza a la medida del coche (malla del Seren GT reescalada) y llanta propia."""
    c = b.c; q = c['rim']; R = c['r']; rr = q['r']; w = q['w']; src = seren_wheel(); R0, r0, w0 = .384, .2985, .1399
    for mt, (V, N, U, U2, T) in src['Tyre'].items():
        V = V.copy(); N = N.copy(); r = np.hypot(V[:, 1], V[:, 2]); k = np.maximum(rr + (r - r0) / (R0 - r0) * (R - rr), .5 * rr) / r; V[:, 1:] *= k[:, None]; V[:, 0] *= w / 2 / w0; N[:, 0] /= w / 2 / w0; N[:, 1:] /= ((R - rr) / (R0 - r0)); N /= np.linalg.norm(N, axis=1, keepdims=True)
        out.add('Tyre', mt, V, N, T, U); uv2[('Tyre', mt)] = U2
    kd = q.get('disc', rr * .72) / .2007; kc = kd
    for nm in ('Disc', 'Caliper'):
        for mt, (V, N, U, U2, T) in src[nm].items(): out.add(nm, mt, V * [kc if nm == 'Caliper' else 1, kd, kd] * ([.8, 1, 1] if q.get('small_cal') and nm == 'Caliper' else [1, 1, 1]) + [q.get('disc_x', 0.0), 0, 0], N, T, U); uv2[(nm, mt)] = U2
    hw = w / 2; m1, m2 = q.get('mat', 'Rim1'), q.get('mat2', q.get('mat', 'Rim1')); xf = hw - q.get('inset', .012)          # plano exterior del aro
    lathe(out, 'Rim', q.get('barrel', m1), [(xf - .004, rr + .006), (xf + .004, rr + .002), (xf + .004, rr - .006), (xf - .012, rr - .014), (xf - .05, rr - .020), (xf - .07, rr - .030), (-hw + .03, rr - .030), (-hw + .008, rr - .004), (-hw + .002, rr + .004)][::-1], n=72)
    n, st = q['n'], q['style']; rh = q.get('hub', .075); d0 = q.get('dish', .035); rw = rr - .012                          # cara: superficie de revolución recortada
    def face(r): t = np.clip((r - rh) / (rw - rh), 0, 1); return xf - .010 - d0 * (1 - t) ** q.get('pow', 1.6) + q.get('hubout', .0) * step(rh * 1.6 - r, 0, rh * .8)
    def spoke(r, a):
        """Campo de los huecos: negativo donde hay hueco."""
        t = np.clip((r - rh) / (rw - rh), 0, 1); p = 2 * np.pi / n; tw = q.get('twist', 0.) * t; u = (a + tw + p / 2) % p - p / 2; wd = q['w0'] * (1 - t) + q['w1'] * t
        if st == 'plain': d = np.abs(u) * r - wd / 2
        elif st == 'double': g = q['gap'] * (1 - t) + q['gap1'] * t; d = np.abs(np.abs(u) * r - g / 2) - wd / 2
        elif st == 'y': g = q['gap1'] * np.clip((t - q.get('fork', .35)) / (1 - q.get('fork', .35)), 0, 1); d = np.abs(np.abs(u) * r - g / 2) - wd / 2
        elif st == 'mesh': d = np.minimum(np.abs((a + q['cross'] * t + p / 2) % p - p / 2), np.abs((a - q['cross'] * t + p / 2) % p - p / 2)) * r - wd / 2
        elif st == 'holes': d = -(np.hypot((np.abs(u)) * r, (r - q['rhole']) * q.get('hasp', 1.)) - q['hole'])
        rim = (rw - q.get('lipw', .014)) - r; hubd = r - rh * q.get('hubk', 1.12); return smax(smax(d, rim * -1 * -1 if False else -(r - (rw - q.get('lipw', .014))) * -1, .010), -hubd, .014) if False else d, r - (rw - q.get('lipw', .014)), rh * q.get('hubk', 1.12) - r
    def hole(r, a): d, o, i = spoke(r, a); return smax(smax(-d, o, q.get('fil', .016)), i, q.get('fil', .016))
    nr, na = 30, max(144, n * 24); rs = np.linspace(.004, rw, nr); an = np.linspace(0, 2 * np.pi, na, endpoint=False); G = np.stack([np.zeros(nr * na), np.repeat(rs, na) * np.cos(np.tile(an, nr)), np.repeat(rs, na) * np.sin(np.tile(an, nr))], 1)
    i, j = np.meshgrid(np.arange(nr - 1), np.arange(na), indexing='ij'); A = (i * na + j).ravel(); B = (i * na + (j + 1) % na).ravel(); T = np.concatenate([np.stack([A, B, A + na], 1), np.stack([B, B + na, A + na], 1)])
    M = Mesh.__new__(Mesh); M.V, M.T, M.lock, M.h = G, T, np.zeros(len(G), bool), .01; M.F = lambda P: P[:, 0]
    pol = lambda P: (np.hypot(P[:, 1], P[:, 2]), np.arctan2(P[:, 2], P[:, 1])); H = lambda P: hole(*pol(P)); M.split(H, proj=False); bv = q.get('bevel', .006); M.split(lambda P: H(P) - bv, proj=False, snap=.1); M.drop(H(M.cent()) < 0)
    r, a = pol(M.V); cr = q.get('round', .010); X = lambda P: face(pol(P)[0]) - bv * .8 * (1 - np.clip(H(P) / bv, 0, 1)) - cr * (1 - np.clip(H(P) / .03, 0, 1)) ** 2 * q.get('rounded', 1)
    V = M.V.copy(); V[:, 0] = X(M.V); e = .0015; gy = (X(M.V + [0, e, 0]) - X(M.V - [0, e, 0])) / (2 * e); gz = (X(M.V + [0, 0, e]) - X(M.V - [0, 0, e])) / (2 * e); N = np.stack([np.ones(len(V)), -gy, -gz], 1); N /= np.linalg.norm(N, axis=1, keepdims=True)
    k = H(M.cent()) < bv if q.get('mat2') else np.zeros(len(M.T), bool)
    out.add('Rim', m2, V, N, M.T[~k]); out.add('Rim', m1, V, N, M.T[k]); E = boundary(M.T, None); rE = np.hypot(V[E[:, 0], 1], V[E[:, 0], 2]); E = E[(rE < rw - .002) & (rE > .006)]; W = V.copy(); W[:, 0] -= q.get('deep', .030) * (.6 + .4 * np.clip(np.hypot(V[:, 1], V[:, 2]) / rr, 0, 1)); walls(out, 'Rim', V, W, E[:, ::-1], m1, False)
    lathe(out, 'Rim', q.get('capmat', m1), [(face(np.array(.03)) + q.get('cap', .006), 0), (face(np.array(.03)) + q.get('cap', .006), q.get('capr', .028) - .004), (face(np.array(.03)) - .004, q.get('capr', .028))][::-1], n=32)
    for kk in range(q.get('bolts', 5)):
        a = 2 * np.pi * (kk + .5) / q.get('bolts', 5) + np.pi / 2; x0 = float(face(np.array(q.get('boltr', .052)))); lathe(out, 'Rim', 'Hardware', [(x0 + .010, 0), (x0 + .010, .0085), (x0 - .004, .0095)][::-1], (0, q.get('boltr', .052) * np.cos(a), q.get('boltr', .052) * np.sin(a)), n=8)
    lathe(out, 'Rim', BLACK, [(-.02, .02), (-.02, rr * .86)][::-1], n=24) if False else None


def wipers(b, out):
    c = b.c
    if c['open'] or c['roof'] is None: return
    z0, y0, aw = c['ws']; a = np.radians(aw); L = c.get('wiper', .56); d = c['cabin'].get('driver', -1)
    for x0, x1 in c.get('wipers', ((d * .62, d * .08), (d * .05, -d * .50))):
        t = np.linspace(0, 1, 14); P = np.stack([x0 + (x1 - x0) * t, np.full(14, 0.), np.full(14, 0.)], 1); s0 = c.get('cowl', .02) + c['wwin'][2] * .4
        P[:, 1] = y0 + s0 + .035 * np.sin(np.pi * t * .5) + .02; Q = []
        for p in P: h = b.hit((p[0], p[1], b.zf), (0, 0, 1), 3, 900); Q.append(h)
        if any(q is None for q in Q): continue
        Q = np.array(Q) + np.array([0, np.cos(a), -np.sin(a)]) * .014
        for i in range(0, 13, 1): o = solid if False else None
        F = lambda S: np.min([capsule(S, Q[i], Q[i + 1], .0065) for i in range(13)], axis=0); solid(out, 'Wipers', F, Q.min(0) - .03, Q.max(0) + .03, .0085, BLACK, relax=0)


# --- Oclusión ambiental por vértice --------------------------------------------------------------------
def bake_ao(b, out, n=48, dist=.9):
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    skip = {'Glass', 'Lens', 'LensRed'}; tri = []; c = b.c
    def place(node, V):
        if node in b.pivots: return [V + b.pivots[node]]
        if node in ('Tyre', 'Rim', 'Disc', 'Caliper'): return [V * [s, 1, 1] + [s * c['tw'], c['r'], z] for s in (1, -1) for z in (c['fz'], c['rz'])]
        return [V]
    for node, ms in out.d.items():
        for mt in ms:
            if mt in skip: continue
            V, _, _, T = out.get(node, mt)
            for W in place(node, V): tri.append(W[T])
    g = 8.; tri.append(np.array([[[-g, 0, -g], [g, 0, -g], [g, 0, g]], [[-g, 0, -g], [g, 0, g], [-g, 0, g]]])); sc = rs.EmbreeScene(); TriangleMesh(sc, np.concatenate(tri).astype(np.float32)); res = {}
    i = np.arange(n) + .5; ph = np.arccos(np.sqrt(1 - i / n)); th = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph)], 1)
    for node, ms in out.d.items():
        for mt in ms:
            V, N, _, _ = out.get(node, mt); W = place(node, V)[0]; N = np.where(np.linalg.norm(N, axis=1, keepdims=True) < 1e-6, [[0., 1, 0]], N); N = N / np.linalg.norm(N, axis=1, keepdims=True); t = np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); X = np.cross(t, N); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(N, X); acc = np.zeros(len(V))
            for d in D:
                r = d[0] * X + d[1] * Y + d[2] * N; h = sc.run((W + N * .004).astype(np.float32), r.astype(np.float32), dists=np.full(len(V), dist, np.float32), query='OCCLUDED'); acc += (h < 0)
            res[(node, mt)] = acc / n
    return res


def write_glb(path, b, out, ao, uv2):
    buf = bytearray(); views = []; acc = []; mats = []; meshes = []; ns = []; tris = 0
    def put(a, comp, typ, target, mm=False, norm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=target)); buf.extend(a.tobytes()); d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=typ)
        if norm: d['normalized'] = True
        if mm: d['min'] = [float(v) for v in a.min(0)]; d['max'] = [float(v) for v in a.max(0)]
        acc.append(d); return len(acc) - 1
    for node, ms in out.d.items():
        pr = []
        for mt in ms:
            V, N, U, T = out.get(node, mt); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); a = ao[(node, mt)]; tris += len(T)
            K = np.repeat((np.clip(a, 0, 1) * 255).astype(np.uint8)[:, None], 4, 1); K[:, 3] = 255; X = uv2.get((node, mt)); mats += [mt] if mt not in mats else []
            at = dict(POSITION=put(V.astype('<f4'), 5126, 'VEC3', 34962, True), NORMAL=put(N.astype('<f4'), 5126, 'VEC3', 34962), TEXCOORD_0=put(U.astype('<f4'), 5126, 'VEC2', 34962), COLOR_0=put(K, 5121, 'VEC4', 34962, norm=True))
            if X is not None and len(X) == len(V): at['TEXCOORD_1'] = put(X.astype('<f4'), 5126, 'VEC2', 34962)
            pr.append(dict(attributes=at, indices=put(T.astype('<u4').ravel(), 5125, 'SCALAR', 34963), material=mats.index(mt)))
        meshes.append(dict(name=node, primitives=pr)); d = dict(name=node, mesh=len(meshes) - 1)
        if node in b.pivots: d['translation'] = [float(v) for v in b.pivots[node]]
        ns.append(d)
    g = dict(asset=dict(version='2.0', generator='vertice'), scene=0, scenes=[dict(nodes=list(range(len(ns))))], nodes=ns, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[dict(name=m) for m in mats])
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); B = bytes(buf) + b'\0' * (-len(buf) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + B)
    return tris, len(B)


def bumper(b, out, y, x1, sg, r=.03, off=.035, mat=CHROME, oval=1.7, wrap=.0):
    """Paragolpes tubular cromado de época, ceñido a la carrocería."""
    P = []
    for x in np.linspace(0, x1, 14):
        h = b.hit((x, y, sg * 4), (0, 0, -sg), 4, 900)
        if h is None: break
        P.append(h + [0, 0, sg * off])
    P = np.array(P); d = np.vstack([P[1] * [-1, 1, 1], P[0]]); C = P; F = lambda S: np.min([capsule(S * [1, 1 / oval, 1], C[i] * [1, 1 / oval, 1], C[i + 1] * [1, 1 / oval, 1], r) for i in range(len(C) - 1)], axis=0)
    solid(out, 'Body', F, [-.06, y - r * oval - .05, C[:, 2].min() - r - .05], [C[:, 0].max() + r + .05, y + r * oval + .05, C[:, 2].max() + r + .05], .015, mat, True, 1)
def cage(b, out, x=.52, zr=.62, zf=-.62, y0=.3, col='Livery'):
    """Jaula antivuelco: arco principal, arco delantero y diagonales."""
    c = b.c; top = lambda z: float(b.roof(z)) - .075; xt = x * .78
    pipe(out, bez([(x, y0, zr), (x, .75, zr), (xt + .02, top(zr) - .10, zr), (xt - .10, top(zr), zr), (0, top(zr) + .005, zr)], 30), .019, col, 'Interior')
    pipe(out, bez([(x + .06, y0, zf - .1), (x + .06, .80, zf - .02), (xt + .03, top(0) - .06, -.05), (xt, top(.2) - .02, .2), (xt, top(zr) - .03, zr)], 34), .019, col, 'Interior')
    pipe(out, [(x, .45, zr), (x + .05, .62, zf + .1)], .017, col, 'Interior'); pipe(out, [(x, .62, zr), (x + .05, .45, zf + .1)], .017, col, 'Interior'); pipe(out, [(xt - .02, top(zr) - .04, zr), (x - .1, .62, zr + .75)], .017, col, 'Interior'); pipe(out, [(x - .02, y0 + .05, zr), (-xt + .1, top(zr) - .04, zr)], .016, col, 'Interior', False)
