"""Piezas para modelar motos: superficies por puntos de control, barridos, ruedas, horquillas, motores. +X derecha, +Y arriba, -Z delante."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'cars'))
from shape import *; import parts
from scipy.interpolate import make_interp_spline, PchipInterpolator
PT, CB, BL, MEC, HW, EXH = 'Paint 1 Carmine', 'Paint 2 Carmine', 'Material_2', 'Mechanical', 'Hardware', 'Exhaust'
R1, R2, HL, TL, SG, GL, SEAT, PL, LV, BRK, MIR, GLS, TS, TT, DSC, DSH = 'Rim1', 'Rim2', 'Headlight', 'Brakelight', 'Signallight', 'Glass', 'Interior 1', 'Plate', 'Livery', 'Brake', 'Mirror', 'Dashboard', 'Tireside', 'Tiretread', 'Disc', 'Dashboard'
CH, GOLD, FRAME = 'Chrome', 'Gold', 'Frame'
A = lambda *v: np.array(v, float)


def _n(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)
def spl(p, t, k=3):
    """Interpola puntos de control (n, ...) en t de 0 a 1, repartidos por distancia."""
    p = np.asarray(p, float); d = np.linalg.norm(np.diff(p.reshape(len(p), -1), axis=0), axis=1); d = np.r_[0, np.cumsum(np.maximum(d, 1e-4) ** .75)]
    return make_interp_spline(d / d[-1], p, k=min(k, len(p) - 1))(t)


def grid_mesh(P, flip=False):
    n, m = P.shape[:2]; i, j = np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing='ij'); a = (i * m + j).ravel()
    T = np.concatenate([np.stack([a, a + 1, a + m], 1), np.stack([a + 1, a + m + 1, a + m], 1)]); return T[:, ::-1] if flip else T


def _symrow(c, v, k):      # la fila continúa reflejada al otro lado: así no queda pico ni surco en la línea central
    M = A(-1, 1, 1); O = c[0] * [2, 0, 0]; Q = c[-1] * [2, 0, 0]; n = min(2, len(c) - 1); e = np.vstack([(c[1:n + 1] * M + O)[::-1], c, (c[-n - 1:-1] * M + Q)[::-1]]); d = np.linalg.norm(np.diff(e, axis=0), axis=1); d = np.r_[0, np.cumsum(np.maximum(d, 1e-4) ** .75)]
    return make_interp_spline(d, e, k=min(k, len(e) - 1))(d[n] + (d[n + len(c) - 1] - d[n]) * v)
def skin(ctrl, nu=28, nv=24, ku=3, kv=3, sym=False):
    """Superficie suave que pasa por una rejilla de puntos de control [fila][columna] = (x, y, z)."""
    c = np.asarray(ctrl, float); u = np.linspace(0, 1, nu); v = np.linspace(0, 1, nv)
    S = np.stack([(_symrow if sym else spl)(c[i], v, kv) for i in range(len(c))]); d = np.linalg.norm(np.diff(c, axis=0), axis=2).mean(1); d = np.r_[0, np.cumsum(np.maximum(d, 1e-4) ** .75)]
    P = make_interp_spline(d / d[-1], S, k=min(ku, len(c) - 1))(u)
    du = np.gradient(P, axis=0); dv = np.gradient(P, axis=1); N = _n(np.cross(du, dv)); return P, N


def slice_(V, N, T, f):
    """Corta los triángulos justo por f(P) = 0. Devuelve vértices, normales, los triángulos del lado negativo y los del positivo."""
    d = np.asarray(f(V), float); d = np.where(np.abs(d) < 1e-6, 1e-6, d); s = d[T] > 0; c = s.sum(1); neg, pos = [T[c == 0]], [T[c == 3]]; Vn, Nn = [V], [N]; k = len(V)
    for one in (1, 2):      # un vértice a un lado y dos al otro
        t = T[c == one]; q = s[c == one] if one == 1 else ~s[c == one]
        if not len(t): continue
        r = np.argmax(q, 1); R = np.stack([(r + i) % 3 for i in range(3)], 1); t = np.take_along_axis(t, R, 1); a, b, e = t[:, 0], t[:, 1], t[:, 2]; n = len(t)
        for x in (b, e): w = (d[a] / (d[a] - d[x]))[:, None]; Vn.append(V[a] + w * (V[x] - V[a])); Nn.append(_n(N[a] + w * (N[x] - N[a])))
        p = np.arange(k, k + n); u = p + n; k += 2 * n; A1 = np.stack([a, p, u], 1); B = np.concatenate([np.stack([p, b, e], 1), np.stack([p, e, u], 1)]); (pos if one == 1 else neg).append(A1); (neg if one == 1 else pos).append(B)
    return np.concatenate(Vn), np.concatenate(Nn), np.concatenate(neg), np.concatenate(pos)
def paint_(out, node, V, W, T, mat, zones, mirror):
    """zones: [(campo, material)]; donde el campo es negativo manda ese material (gana el primero)."""
    for f, m in zones or ():
        if isinstance(f, tuple):      # franja: dos cortes seguidos, que sale entera aunque sea más fina que la malla
            _, g, w, h = f; V, W, a, T = slice_(V, W, T, lambda P: g(P) - w); V, W, b, a = slice_(V, W, a, lambda P: g(P) + w); T = np.concatenate([T, b])
            if h is not None: V, W, a, b = slice_(V, W, a, h); T = np.concatenate([T, b])
        else: V, W, a, T = slice_(V, W, T, f)
        out.add(node, m, V, W, a, mirror=mirror)
    out.add(node, mat, V, W, T, mirror=mirror)


def panel(out, ctrl, mat, nu=28, nv=24, thick=.004, node='Body', mirror=True, inner=BL, out_dir=(1, 0, 0), ku=3, kv=3, mats=None, hole=None):
    """Panel de carrocería con grosor. mats: función(P) -> material por cara (franjas); hole: función(P) < 0 donde hay hueco."""
    P, N = skin(ctrl, nu, nv, ku, kv); o = np.asarray(out_dir, float)
    if (N.reshape(-1, 3) @ o).mean() < 0: N = -N
    V, W = P.reshape(-1, 3), N.reshape(-1, 3); T = grid_mesh(P); Q = V - W * thick
    if hole is not None: V, W, _, T = slice_(V, W, T, hole); Q = V - W * thick
    paint_(out, node, V, W, T, mat, mats, mirror)
    out.add(node, inner, Q, -W, T, mirror=mirror); E = boundary(T); walls(out, node, V, Q, E, inner if thick < .006 else mat, mirror)
    return P, N


def loft(out, ctrl, mat, nu=30, nv=22, node='Body', ku=3, kv=3, mats=None, caps=True, x0=0.0, rc=.016):
    """Volumen cerrado y simétrico: cada fila va de la línea central de abajo a la de arriba (x = 0) por el lado derecho. rc: radio de los cantos de los extremos."""
    P, N = skin(ctrl, nu, nv, ku, kv, True)
    if caps and rc:
        for r in (0, -1):
            q = P[r]; m = q.mean(0) * [0, 1, 1] + [q[:, 0].min(), 0, 0]; w = m - q; l = np.linalg.norm(w, axis=1, keepdims=True); d = _n(np.cross(q[len(q) // 2] - q[0], q[-1] - q[0])); d = d * np.sign(d @ (P[r] - P[1 if r == 0 else -2]).mean(0)); e = np.minimum(rc, l.max() * .30); w = w / np.maximum(l, 1e-6) * np.minimum(e, l * .8); a = np.radians([30, 60, 90])[:, None, None]; Q = q + w * (1 - np.cos(a)) + d * e * np.sin(a); P = np.concatenate([Q[::-1], P]) if r == 0 else np.concatenate([P, Q])
        du = np.gradient(P, axis=0); dv = np.gradient(P, axis=1); N = _n(np.cross(du, dv))
    c = P.mean((0, 1)) * [0, 1, 1]
    if np.einsum('ijk,ijk->ij', N, P - c).mean() < 0: N = -N
    P[:, 0, 0] = np.where(np.abs(P[:, 0, 0]) < .004, 0, P[:, 0, 0]); P[:, -1, 0] = np.where(np.abs(P[:, -1, 0]) < .004, 0, P[:, -1, 0]); P[..., 0] = np.maximum(P[..., 0], 0)
    for j in (0, -1):
        m = P[:, j, 0] == 0; N[m, j, 0] = 0
    N = _n(N); V, W = P.reshape(-1, 3), N.reshape(-1, 3); T = grid_mesh(P)
    paint_(out, node, V, W, T, mat, mats, True)
    if caps:
        for r, s in ((0, -1), (-1, 1)):
            q = P[r]; c = q.mean(0) * [0, 1, 1]; X = np.vstack([c, q]); d = _n(P[r] - P[r + (1 if r == 0 else -1)]).mean(0) * [0, 1, 1]; m = next((z for f, z in mats or () if not isinstance(f, tuple) and f(q.mean(0)[None])[0] < 0), mat)
            out.add(node, m, X, np.tile(_n(d), (len(X), 1)), np.array([[0, i + 1, i + 2] for i in range(len(q) - 1)]), mirror=True)
    return P, N


def sweep(out, pts, hw, hh, mat, node='Body', mirror=True, up=(0, 1, 0), n=32, e=2.6, m=20, k=3, caps=True, raw=False):
    """Barrido de una sección (superelipse de medio ancho hw y medio alto hh, fijos o por punto) a lo largo de una curva."""
    pts = np.asarray(pts, float); t = np.linspace(0, 1, n); p = spl(pts, t, k) if len(pts) > 2 and not raw else pts if raw else spl(pts, t, 1); n = len(p); s = np.linspace(0, 1, n)
    f = lambda v: np.interp(s, np.linspace(0, 1, len(v)), v) if np.ndim(v) else np.full(n, v); hw, hh = f(hw), f(hh)
    d = _n(np.gradient(p, axis=0)); u = np.asarray(up, float); X = _n(np.cross(d, u)); Y = _n(np.cross(X, d)); a = np.linspace(0, 2 * np.pi, m + 1); ca, sa = np.cos(a), np.sin(a)
    cx = np.sign(ca) * np.abs(ca) ** (2 / e); cy = np.sign(sa) * np.abs(sa) ** (2 / e); nx = np.sign(ca) * np.abs(ca) ** (2 - 2 / e); ny = np.sign(sa) * np.abs(sa) ** (2 - 2 / e)
    P = p[:, None] + X[:, None] * (cx[None] * hw[:, None])[..., None] + Y[:, None] * (cy[None] * hh[:, None])[..., None]
    N = _n(X[:, None] * (nx[None] / hw[:, None])[..., None] + Y[:, None] * (ny[None] / hh[:, None])[..., None]); out.add(node, mat, P.reshape(-1, 3), N.reshape(-1, 3), grid_mesh(P), mirror=mirror)
    if caps:
        for r, sg in ((0, -1), (-1, 1)): out.add(node, mat, np.vstack([p[r], P[r]]), np.tile(d[r] * sg, (m + 2, 1)), np.array([[0, i + 1, i + 2] for i in range(m)]), mirror=mirror)
    return p


def tube(out, pts, r, mat, node='Body', mirror=True, n=28, m=12, caps=True): return sweep(out, pts, r, r, mat, node, mirror, (0, 1, 0) if abs(_n(A(*pts[-1]) - A(*pts[0]))[1]) < .9 else (0, 0, 1), n, 2., m, caps=caps)
def rod(out, a, b, r, mat, node='Body', mirror=True, m=14): return tube(out, [a, b], r, mat, node, mirror, 2, m)


def turn(out, prof, a, d, mat, node='Body', n=28, mirror=False, crease=.6):
    """Pieza torneada: prof [(avance, radio)] sobre el eje que sale de a en la dirección d."""
    o = Out(); lathe(o, 'S', 'a', prof, n=n, crease=crease); V, N, U, T = o.get('S', 'a'); d = _n(A(*d)); u = A(0, 1, 0) if abs(d[1]) < .9 else A(0, 0, 1); X = _n(np.cross(d, u)); Y = np.cross(X, d); M = np.stack([d, X, Y])
    c = (N * (V - [np.mean([q[0] for q in prof]), 0, 0])).sum(1)
    if (N[:, 0].mean() if np.ptp([q[0] for q in prof]) < 1e-9 else c.mean()) < 0: N = -N      # un disco plano mira hacia d
    out.add(node, mat, V @ M + a, N @ M, T, mirror=mirror)


def cut(out, node, mat, r0, r1, fields, x, th, n=180, nr=10, mirror=False, c=(0, 0, 0)):
    """Disco plano con agujeros exactos (freno, corona). fields: funciones(y, z) negativas donde falta material."""
    rs = np.linspace(r0, r1, nr); an = np.linspace(0, 2 * np.pi, n, endpoint=False); G = np.stack([np.zeros(nr * n), np.repeat(rs, n) * np.cos(np.tile(an, nr)), np.repeat(rs, n) * np.sin(np.tile(an, nr))], 1)
    i, j = np.meshgrid(np.arange(nr - 1), np.arange(n), indexing='ij'); a = (i * n + j).ravel(); b = (i * n + (j + 1) % n).ravel(); T = np.concatenate([np.stack([a, b, a + n], 1), np.stack([b, b + n, a + n], 1)])
    M = Mesh.__new__(Mesh); M.V, M.T, M.lock, M.h = G, T, np.zeros(len(G), bool), .01; M.F = lambda P: P[:, 0]
    for f in fields: g = lambda P, f=f: f(P[:, 1], P[:, 2]); M.split(g, proj=False); M.drop(g(M.cent()) < 0)
    c = np.asarray(c, float)
    for s in (1, -1): out.add(node, mat, M.V + [x + s * th / 2, 0, 0] + c, np.tile([s * 1., 0, 0], (len(M.V), 1)), M.T, np.stack([M.V[:, 1] * 3, M.V[:, 2] * 3], 1), mirror=mirror)
    E = boundary(M.T, None); walls(out, node, M.V + [x + th / 2, 0, 0] + c, M.V + [x - th / 2, 0, 0] + c, E, mat, mirror)


def bolt(out, p, d, r=.006, h=.005, mat=HW, node='Body', mirror=True): turn(out, [(0, r), (h, r), (h, r * .55), (h * .4, r * .5), (h * .4, 0)], p, d, mat, node, 8, mirror)
def block(out, c, h, r, mat, rx=0, node='Body', mirror=False): 
    """Caja con cantos redondeados, exacta y ligera: esquinas de esfera, sin marcha por cubos."""
    c, h = A(*c), A(*h); r = min(r, h.min() * .98); k = 3; a = np.linspace(-np.pi / 2, np.pi / 2, 2 * k); a = np.r_[a[:k], a[k:]]; la = a; lo = np.linspace(0, 2 * np.pi, 8 * k + 1)[:-1] + np.pi / (8 * k); V, N = [], []
    for i, t in enumerate(la):
        sy = -1 if i < k else 1
        for p in lo: n = A(np.cos(t) * np.cos(p), np.sin(t), np.cos(t) * np.sin(p)); s = A(np.sign(np.cos(p)), sy, np.sign(np.sin(p))); V.append(s * (h - r) + n * r); N.append(n)
    m = len(lo); T = [[i * m + j, (i + 1) * m + j, i * m + (j + 1) % m] for i in range(2 * k - 1) for j in range(m)] + [[i * m + (j + 1) % m, (i + 1) * m + j, (i + 1) * m + (j + 1) % m] for i in range(2 * k - 1) for j in range(m)]
    T += [[0, j, j + 1] for j in range(1, m - 1)] + [[(2 * k - 1) * m, (2 * k - 1) * m + j, (2 * k - 1) * m + j + 1] for j in range(1, m - 1)]; V, N = np.array(V), np.array(N)
    if rx: q = np.radians(rx); M = np.array([[1, 0, 0], [0, np.cos(q), np.sin(q)], [0, -np.sin(q), np.cos(q)]]); V, N = V @ M, N @ M
    out.add(node, mat, V + c, N, T, mirror=mirror)


def below(k0, kz=0.0, kx=0.0): return lambda P: P[:, 1] - k0 - kz * P[:, 2] - kx * np.abs(P[:, 0])
def ahead(z0, ky=0.0): return lambda P: P[:, 2] - z0 - ky * P[:, 1]
def both_(f, g): return ('franja', f[1], f[2], g) if isinstance(f, tuple) else lambda P: np.maximum(f(P), g(P))
def neg_(f): return lambda P: -f(P)
def belt_(f, w): return ('franja', f, w, None)      # franja a los dos lados de una línea
def oval(z, y, rz, ry, e=2.0): return lambda P: (np.abs((P[:, 2] - z) / rz) ** e + np.abs((P[:, 1] - y) / ry) ** e) ** (1 / e) * min(rz, ry) - min(rz, ry)
def rows(*r): return [[(x, y, z) for x, y in q] for z, q in r]


# --- Ruedas -----------------------------------------------------------------------------------------------------------------------
def tyre(out, node, R, w, rr, knob=0, crown=.62):
    """Neumático de sección redonda. knob: tacos de campo (cuántos alrededor)."""
    x = np.linspace(-1, 1, 23); H = R - rr; top = R - H * crown * (1 - np.sqrt(np.maximum(0, 1 - (x * .985) ** 2))); prof = [(xi * w / 2, r) for xi, r in zip(x, top)]
    k = [i for i in range(len(x)) if abs(x[i]) <= .93]; a, b = k[0], k[-1]; n = 72
    def ring(P, mat, uv):
        P = np.array(P); d = np.gradient(P, axis=0); nr = _n(np.stack([-d[:, 1], d[:, 0]], 1)); nr *= np.sign((nr * (P - [0, rr + H * .45])).sum(1, keepdims=True)); th = np.linspace(0, 2 * np.pi, n + 1); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        V = np.stack([np.repeat(P[:, :1], n + 1, 1), P[:, 1:] * np.cos(th), P[:, 1:] * np.sin(th)], -1); N = np.stack([np.repeat(nr[:, :1], n + 1, 1), nr[:, 1:] * np.cos(th), nr[:, 1:] * np.sin(th)], -1)
        U = np.stack([np.repeat((s / s[-1])[:, None], n + 1, 1), np.repeat((th / (2 * np.pi) * uv)[None], len(P), 0)], -1); out.add(node, mat, V.reshape(-1, 3), N.reshape(-1, 3), grid_mesh(V), U.reshape(-1, 2))
    ring(prof[a:b + 1], TT, round(2 * np.pi * R / .24))
    for s, e in ((-1, prof[a]), (1, prof[b])):
        q = [(s * w * .36, rr - .004), (s * w * .455, rr + H * .20), (s * w * .495, rr + H * .42 * (1 - crown * .3)), e]; q = spl(np.array(q), np.linspace(0, 1, 9)); ring(q, TS, 1)
    if knob:
        for i in range(knob):
            for l, (xs, hx, off) in enumerate((((0,), .16, 0), ((-.52, .52), .13, .5), ((-.90, .90), .10, 0))):
                th = 2 * np.pi * (i + off) / knob
                for xv in xs:
                    r = np.interp(xv, x, top); nx = np.clip((top[np.searchsorted(x, xv) - 2] - np.interp(min(1, xv + .1), x, top)) * 9, -1, 1) if abs(xv) > .1 else 0; o = Out(); hz = np.pi * R / knob * (.50 if l != 1 else .42); block(o, (0, 0, 0), (hx * w / 2, .010, hz), .003, 'k'); V, N, U, T = o.get('Body', 'k'); q = nx * .75; M = np.array([[np.cos(q), -np.sin(q), 0], [np.sin(q), np.cos(q), 0], [0, 0, 1]]); V, N = V @ M, N @ M
                    c, s = np.cos(th), np.sin(th); M = np.array([[1, 0, 0], [0, c, s], [0, -s, c]]); out.add(node, TT, (V + [xv * w / 2, r + .003, 0]) @ M, N @ M, T, np.tile([.5, .5], (len(V), 1)))


def rim_ring(out, node, rr, w, mat, n=64): lathe(out, node, mat, [(w * .40, rr + .006), (w * .42, rr - .002), (w * .40, rr - .010), (w * .28, rr - .014), (w * .16, rr - .026), (0, rr - .030), (-w * .16, rr - .026), (-w * .28, rr - .014), (-w * .40, rr - .010), (-w * .42, rr - .002), (-w * .40, rr + .006)], n=n, crease=.3)


def cast(out, node, rr, w, n=5, style='y', mat=R1, hub=.040, hw=.034, s0=.030, s1=.018, t0=.013, t1=.008, fork=.35, gap=.055, tw=.0, mat2=None):
    """Llanta fundida: aro, radios macizos (rectos, en Y, dobles o de turbina) y buje."""
    rim_ring(out, node, rr, w, mat); ri = rr - .024
    def F(P):
        r = np.hypot(P[:, 1], P[:, 2]); a = np.arctan2(P[:, 2], P[:, 1]); t = np.clip((r - hub) / (ri - hub), 0, 1); p = 2 * np.pi / n; u = (a + tw * t + p / 2) % p - p / 2; wd = s0 * (1 - t) + s1 * t; th = t0 * (1 - t) + t1 * t + .006 * step(t, .85, 1.0)
        if style == 'y': g = gap * np.clip((t - fork) / (1 - fork), 0, 1); d = np.abs(np.abs(u) * r - g) - wd / 2
        elif style == 'x2': d = np.abs(np.abs(u) * r - gap * (.35 + .65 * t)) - wd / 2
        else: d = np.abs(u) * r - wd / 2
        s = smax(smax(d, np.abs(P[:, 0]) - th, .008), r - ri - .006, .004); c = smax(r - hub, np.abs(P[:, 0]) - hw, .006); return smin(s, c, .020)
    solid(out, node, F, [-hw - .012, -ri - .012, -ri - .012], [hw + .012, ri + .012, ri + .012], .0062, mat, relax=2)
    lathe(out, node, HW, [(-hw - .010, 0), (-hw - .010, .016), (hw + .010, .016), (hw + .010, 0)], n=18)


def wire(out, node, rr, w, n=36, mat=CH, hub=.034, hw=.040, hubmat=HW, sp=HW, r=.0022):
    rim_ring(out, node, rr, w * .92, mat, 72)
    lathe(out, node, hubmat, [(-hw, .012), (-hw, hub), (-hw + .008, hub), (-hw + .014, hub * .62), (hw - .014, hub * .62), (hw - .008, hub), (hw, hub), (hw, .012)], n=28)
    for i in range(n):
        s = 1 if i % 2 else -1; a = 2 * np.pi * i / n; b = a + (.42 if (i // 2) % 2 else -.42); rod(out, (s * (hw - .006), hub * .92 * np.cos(b), hub * .92 * np.sin(b)), (s * w * .06, (rr - .024) * np.cos(a), (rr - .024) * np.sin(a)), r, sp, node, False, 5)
    lathe(out, node, HW, [(-hw - .012, 0), (-hw - .012, .014), (hw + .012, .014), (hw + .012, 0)], n=14)


def brake(out, node, r, x, holes=30, wave=0, both=True, carrier=GOLD):
    f = [lambda y, z: np.hypot(y, z) - r * .69]
    if wave: f.append(lambda y, z: -(np.hypot(y, z) - r * (.975 + .025 * np.cos(wave * np.arctan2(z, y)))))
    def dots(y, z):
        q = np.hypot(y, z); a = np.arctan2(z, y); b = np.full(q.shape, 1.)
        for k, rk in enumerate((.76, .84, .92)): p = 2 * np.pi / holes; u = (a + p * k / 3 + p / 2) % p - p / 2; b = np.minimum(b, np.hypot(u * q, q - rk * r) - r * .026)
        return b
    f.append(dots)
    for s in ((1, -1) if both else (1,)):
        cut(out, node, DSC, r * .66, r, f, s * x, .005, n=240, nr=12)
        cut(out, node, carrier, .030, r * .68, [lambda y, z: np.where(np.hypot(y, z) < .046, 1., np.abs(((np.arctan2(z, y) + np.pi / 6) % (np.pi / 3)) - np.pi / 6) * np.hypot(y, z) * -1 + .014) * -1 if False else 1 - 0 * y], s * x * .94, .004, n=60, nr=3) if False else None
        for i in range(6):
            a = np.pi / 3 * i; c, z = np.cos(a), np.sin(a); rod(out, (s * x * .9, .034 * c, .034 * z), (s * x * .98, r * .70 * c, r * .70 * z), .0085, carrier, node, False, 8)


def caliper(out, node, c, ang, x, sc=1., mat=BRK, mirror=True):
    """Pinza abrazando el disco: c es el centro de la rueda, ang (grados) dónde queda, x la cara."""
    a = np.radians(ang); d = A(0, np.cos(a), np.sin(a)); t = A(0, -np.sin(a), np.cos(a)); o = Out(); block(o, (0, 0, 0), (.028 * sc, .026 * sc, .056 * sc), .010, mat); block(o, (.0, .006, .03 * sc), (.031 * sc, .015 * sc, .014 * sc), .006, HW); block(o, (.0, .006, -.03 * sc), (.031 * sc, .015 * sc, .014 * sc), .006, HW)
    for m in o.d['Body']: V, N, U, T = o.get('Body', m); M = np.stack([A(1, 0, 0), d, t]); out.add(node, m, V @ M + np.asarray(c, float) + [x, 0, 0] + d * .128, N @ M, T, mirror=mirror)
