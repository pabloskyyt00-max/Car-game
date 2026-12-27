"""Superficie implícita de una carrocería y operaciones de malla (corte exacto por campos, hundidos, simetría)."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from skimage.measure import marching_cubes


class Curve:
    """Curva suave por puntos: PCHIP + suavizado gaussiano, con extrapolación lineal."""
    def __init__(s, pts, smooth=.035, step=.004):
        p = np.array(sorted(pts), float)
        if len(p) == 1: p = np.array([[p[0, 0] - 1, p[0, 1]], [p[0, 0] + 1, p[0, 1]]])
        m = 6 * smooth + .8
        x = np.arange(p[0, 0] - m, p[-1, 0] + m, step)
        y = PchipInterpolator(p[:, 0], p[:, 1])(np.clip(x, p[0, 0], p[-1, 0]))
        a = (p[1, 1] - p[0, 1]) / (p[1, 0] - p[0, 0]); b = (p[-1, 1] - p[-2, 1]) / (p[-1, 0] - p[-2, 0])
        y = y + np.minimum(x - p[0, 0], 0) * a + np.maximum(x - p[-1, 0], 0) * b
        s.x = x; s.y = gaussian_filter1d(y, smooth / step, mode='nearest') if smooth > 0 else y
    def __call__(s, v): return np.interp(v, s.x, s.y)


def smax(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.maximum(a, b) + h * h * h * k / 6
def smin(a, b, k): return -smax(-a, -b, k)
def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * t * (t * (6 * t - 15) + 10)
def many(k, *a):
    r = a[0]
    for v in a[1:]: r = smax(r, v, k)
    return r


def poly_sdf(pts, r=0.0):
    """Distancia con signo a un polígono 2D (negativa dentro), con esquinas redondeadas de radio r."""
    from shapely.geometry import Polygon
    g = Polygon(pts)
    if not g.is_valid: g = g.buffer(0)
    if r > 0:
        k = r
        while g.buffer(-k).is_empty: k *= .9
        k *= .98 if k < r else 1; g = g.buffer(-k, quad_segs=8).buffer(k, quad_segs=8)
    if g.geom_type != 'Polygon': g = max(g.geoms, key=lambda q: q.area)
    q = np.array(g.exterior.coords)[:-1]; a = q; b = np.roll(q, -1, 0)
    def f(u, v):
        u = np.asarray(u, float); v = np.asarray(v, float); near = (u > lo[0]) & (u < hi[0]) & (v > lo[1]) & (v < hi[1]); r = np.full(u.shape, .25)
        if near.any(): r[near] = core(u[near], v[near])
        return r
    lo, hi = q.min(0) - .2, q.max(0) + .2
    def core(u, v):
        d = np.full(u.shape, 1e9); s = np.zeros(u.shape, bool)
        for (ax, ay), (bx, by) in zip(a, b):
            ex, ey = bx - ax, by - ay; wx, wy = u - ax, v - ay
            t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-15), 0, 1)
            d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
            c = (ay > v) != (by > v)
            if c.any(): s ^= c & (u < ex * (v - ay) / (ey if ey else 1e-12) + ax)
        d = np.sqrt(d); return np.where(s, -d, d)
    return f


def rbox(P, c, h, r, rx=0.0):
    """Caja redondeada; rx inclina alrededor de X."""
    q = P - np.asarray(c, float)
    if rx:
        co, si = np.cos(rx), np.sin(rx); q = np.stack([q[:, 0], q[:, 1] * co + q[:, 2] * si, -q[:, 1] * si + q[:, 2] * co], 1)
    q = np.abs(q) - (np.asarray(h, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def capsule(P, a, b, r):
    a = np.asarray(a, float); d = np.asarray(b, float) - a; t = np.clip((P - a) @ d / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1) - r
def ellipsoid(P, c, r):
    q = (P - np.asarray(c, float)) / np.asarray(r, float); k = np.linalg.norm(q, axis=1)
    return (k - 1) * min(r) * (.5 + .5 * np.clip(k, 0, 2))


def grad(F, P, e=.003):
    g = np.empty_like(P)
    for i in range(3):
        d = np.zeros(3); d[i] = e; g[:, i] = (F(P + d) - F(P - d)) / (2 * e)
    return g


class Mesh:
    """Malla sobre una superficie implícita. Los cortes siguen exactamente la línea de nivel de un campo."""
    def __init__(s, F, lo, hi, h, relax=3):
        s.F = F; lo = np.asarray(lo, float); n = np.ceil((np.asarray(hi, float) - lo) / h).astype(int) + 1
        ax = [lo[i] + h * np.arange(n[i]) for i in range(3)]
        G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
        val = np.concatenate([F(c) for c in np.array_split(G, max(1, len(G) // 150000))]).reshape(n)
        V, T, _, _ = marching_cubes(val, 0.0, spacing=(h, h, h), method='lewiner')
        s.V = V + lo; s.T = T.astype(np.int64); s.lock = np.zeros(len(V), bool); s.h = h
        s.V = s.proj(s.V, 4)
        for _ in range(relax):               # triángulos más regulares sin salir de la superficie
            E = np.concatenate([s.T[:, [0, 1]], s.T[:, [1, 2]], s.T[:, [2, 0]]]); A = np.zeros_like(s.V); c = np.zeros(len(s.V))
            np.add.at(A, E[:, 0], s.V[E[:, 1]]); np.add.at(c, E[:, 0], 1); np.add.at(A, E[:, 1], s.V[E[:, 0]]); np.add.at(c, E[:, 1], 1)
            s.V = s.proj(s.V + .6 * (A / np.maximum(c, 1)[:, None] - s.V), 2)
        g = s.normals(); q = s.V[s.T]; f = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        if (np.einsum('ij,ij->i', f, g[s.T[:, 0]]) < 0).mean() > .5: s.T = s.T[:, ::-1]
    def proj(s, P, n=2):
        P = P.copy()
        for _ in range(n):
            f = s.F(P); g = grad(s.F, P); d = (f / np.maximum((g * g).sum(1), .02))[:, None] * g
            l = np.linalg.norm(d, axis=1, keepdims=True); P -= d * np.minimum(1, .03 / np.maximum(l, 1e-9))
        return P
    def normals(s, P=None):
        g = grad(s.F, s.V if P is None else P); return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    def drop(s, mask):
        s.T = s.T[~mask]; u = np.unique(s.T); m = np.full(len(s.V), -1); m[u] = np.arange(len(u)); s.T = m[s.T]; s.V = s.V[u]; s.lock = s.lock[u]
    def cent(s): return s.V[s.T].mean(1)
    def plane_x(s):
        """Corta por el plano de simetría y se queda con x >= 0."""
        s.split(lambda P: P[:, 0], proj=False); s.V[np.abs(s.V[:, 0]) < 1e-6, 0] = 0; s.drop(s.cent()[:, 0] < 0)
    def split(s, fn, snap=.24, proj=True, only=None):
        """Corta los triángulos por fn = 0. 'only': campo que limita el corte a las caras donde es negativo."""
        f = fn(s.V); sel = np.ones(len(s.T), bool) if only is None else only(s.cent()) < 0
        def edges():
            T = s.T[sel]; q = f[T]; T = T[(q.min(1) < 0) & (q.max(1) > 0)]; E = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1); n = len(s.V)
            k = np.sort(E[:, 0] * n + E[:, 1]); k = k[np.r_[True, k[1:] != k[:-1]]] if len(k) else k; a, b = k // n, k % n; c = f[a] * f[b] < 0; return a[c], b[c]
        a, b = edges()
        if not len(a): return
        t = f[a] / (f[a] - f[b])
        vi = np.concatenate([a, b]); tt = np.concatenate([t, 1 - t]); tg = np.concatenate([b, a])      # aproxima vértices libres a la línea
        m = (tt < snap) & ~s.lock[vi]; o = np.argsort(tt[m]); vi, tt, tg = vi[m][o], tt[m][o], tg[m][o]
        u, i = np.unique(vi, return_index=True)
        if len(u):
            sx = s.V[u, 0] == 0
            new = s.V[u] + tt[i][:, None] * (s.V[tg[i]] - s.V[u]); ok = ~sx | (s.V[tg[i], 0] == 0); u, new = u[ok], new[ok]
            if proj: new = s.proj(new, 2)
            new[s.V[u, 0] == 0, 0] = 0; s.V[u] = new; f[u] = 0; s.lock[u] = True
        f[np.abs(f) < 2e-5] = 0
        a, b = edges()
        if len(a) == 0: return
        fa, fb = f[a].copy(), f[b].copy(); ta, tb = np.zeros(len(a)), np.ones(len(a)); A, B = s.V[a], s.V[b]
        for it in range(4):
            t = ta + (tb - ta) * fa / (fa - fb); X = A + t[:, None] * (B - A)
            if proj: X = s.proj(X, 1)
            if it == 3: break
            fx = fn(X); l = fx * fa > 0; ta = np.where(l, t, ta); fa = np.where(l, fx, fa); tb = np.where(l, tb, t); fb = np.where(l, fb, np.where(fx == 0, -fa * 1e-6, fx))
        X[(A[:, 0] == 0) & (B[:, 0] == 0), 0] = 0
        n = len(s.V); key = a * n + b; s.V = np.vstack([s.V, X]); s.lock = np.concatenate([s.lock, np.ones(len(a), bool)])
        T = s.T; M = np.full(T.shape, -1)            # M[:, k]: vértice nuevo en la arista k -> k+1
        for k in range(3):
            p, q = T[:, k], T[:, (k + 1) % 3]; e = np.minimum(p, q) * n + np.maximum(p, q); w = np.minimum(np.searchsorted(key, e), len(key) - 1); M[:, k] = np.where(key[w] == e, n + w, -1)
        cnt = (M >= 0).sum(1); out = [T[cnt == 0]]
        def roll(z, r): R = np.stack([(r + k) % 3 for k in range(3)], 1); return np.take_along_axis(T[z], R, 1), np.take_along_axis(M[z], R, 1)
        z = cnt == 1
        if z.any(): t, m = roll(z, np.argmax(M[z] >= 0, 1)); out += [np.stack([t[:, 0], m[:, 0], t[:, 2]], 1), np.stack([m[:, 0], t[:, 1], t[:, 2]], 1)]
        z = cnt == 2                                 # la arista sin cortar queda la última: el vértice común es el 1
        if z.any(): t, m = roll(z, (np.argmax(M[z] < 0, 1) + 1) % 3); out += [np.stack([m[:, 0], t[:, 1], m[:, 1]], 1), np.stack([t[:, 0], m[:, 0], m[:, 1]], 1), np.stack([t[:, 0], m[:, 1], t[:, 2]], 1)]
        z = cnt == 3
        if z.any(): t, m = T[z], M[z]; out += [np.stack([t[:, 0], m[:, 0], m[:, 2]], 1), np.stack([m[:, 0], t[:, 1], m[:, 1]], 1), np.stack([m[:, 2], m[:, 1], t[:, 2]], 1), m]
        s.T = np.concatenate(out)
    def band(s, fn, g, only=None):
        s.split(lambda P: fn(P) - g, only=only); s.split(lambda P: fn(P) + g, only=only)


class Out:
    """Acumulador de geometría: nodo -> material -> vértices. Con espejo, duplica en -X."""
    def __init__(s): s.d = {}
    def add(s, node, mat, V, N, T, uv=None, mirror=False):
        V = np.asarray(V, float); N = np.asarray(N, float); T = np.asarray(T, np.int64).reshape(-1, 3)
        if len(T) == 0: return
        u = np.unique(T); m = np.zeros(len(V), np.int64); m[u] = np.arange(len(u)); V, N, T = V[u], N[u], m[T]
        q = V[T]; g = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); bad = np.einsum('ij,ij->i', g, N[T].sum(1)) < 0; T = T.copy(); T[bad] = T[bad][:, ::-1]
        uv = np.stack([V[:, 2] + .5 * V[:, 0], V[:, 1] - V[:, 0]], 1) if uv is None else np.asarray(uv, float)[u]
        l = s.d.setdefault(node, {}).setdefault(mat, []); l.append((V, N, uv, T))
        if mirror:
            k = np.array([-1., 1, 1]); l.append((V * k, N * k, uv, T[:, ::-1]))
    def simplify(s, err):
        """Quita triángulos donde la superficie es casi plana, sin tocar los bordes de cada pieza (no abre juntas)."""
        import ctypes as ct; from meshoptimizer import simplifier as mo; fn = mo.lib.meshopt_simplifyWithAttributes; pt = ct.c_void_p; z_ = ct.c_size_t
        fn.argtypes = [pt, pt, z_, pt, z_, z_, pt, z_, pt, z_, pt, z_, ct.c_float, ct.c_uint, pt]; fn.restype = z_; W = np.array([.012] * 3, np.float32)
        for node, ms in s.d.items():
            e = err(node)
            if not e: continue
            for mat, l in ms.items():
                for i, (V, N, U, T) in enumerate(l):
                    if len(T) < 200: continue
                    dst = np.zeros(T.size, np.uint32); I = np.ascontiguousarray(T, np.uint32); P = np.ascontiguousarray(V, np.float32); A = np.ascontiguousarray(N, np.float32)
                    n = fn(dst.ctypes.data, I.ctypes.data, I.size, P.ctypes.data, len(P), 12, A.ctypes.data, 12, W.ctypes.data, 3, None, 0, e, 1 | 4, None)      # 1: bordes fijos, 4: error en metros
                    if n < 30: continue
                    t = dst[:n].reshape(-1, 3).astype(np.int64); u = np.unique(t); m = np.zeros(len(V), np.int64); m[u] = np.arange(len(u)); l[i] = (V[u], N[u], U[u], m[t])
    def get(s, node, mat):
        V, N, U, T, k = [], [], [], [], 0
        for v, n, u, t in s.d[node][mat]: V.append(v); N.append(n); U.append(u); T.append(t + k); k += len(v)
        return tuple(np.concatenate(a) for a in (V, N, U, T))


def boundary(T, V=None, skip_axis=True):
    """Aristas de borde de un conjunto de triángulos, orientadas. Sin las del plano de simetría."""
    if not len(T): return np.zeros((0, 2), np.int64)
    E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); n = T.max() + 1
    k = np.minimum(E[:, 0], E[:, 1]) * n + np.maximum(E[:, 0], E[:, 1]); _, i, c = np.unique(k, return_index=True, return_counts=True)
    E = E[i[c == 1]]
    if V is not None and skip_axis: E = E[~((V[E[:, 0], 0] == 0) & (V[E[:, 1], 0] == 0))]
    return E


def recess(out, node, V, N, T, off, mat, wall=None, mirror=True, floor=True):
    """Hunde un conjunto de caras un desplazamiento 'off' (vector o por vértice) y cierra el borde con paredes."""
    if len(T) == 0: return
    off = np.broadcast_to(np.asarray(off, float), V.shape); W = V + off
    if floor: out.add(node, mat, W, N, T, mirror=mirror)
    if wall: walls(out, node, V, W, boundary(T, V), wall, mirror)


def walls(out, node, A, B, E, mat, mirror=True, inward=True):
    if len(E) == 0: return
    a, b, c, d = A[E[:, 0]], A[E[:, 1]], B[E[:, 1]], B[E[:, 0]]; g = np.cross(b - a, d - a); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    if inward: g = -g if False else g
    nv = np.zeros((len(A), 3)); np.add.at(nv, E[:, 0], g); np.add.at(nv, E[:, 1], g)        # suaviza a lo largo del borde
    nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-9); m = len(E)
    na, nb = nv[E[:, 0]], nv[E[:, 1]]; na = np.where((na * g).sum(1)[:, None] < .7, g, na); nb = np.where((nb * g).sum(1)[:, None] < .7, g, nb)
    V = np.concatenate([a, b, c, d]); N = np.concatenate([na, nb, nb, na]); i = np.arange(m)
    out.add(node, mat, V, N, np.concatenate([np.stack([i, i + m, i + 2 * m], 1), np.stack([i, i + 2 * m, i + 3 * m], 1)]), mirror=mirror)


def lathe(out, node, mat, prof, c=(0, 0, 0), axis='x', n=32, mirror=False, crease=.6):
    """Sólido de revolución. prof: [(axial, radio)]. Normal hacia la derecha del sentido de avance del perfil."""
    p = np.asarray(prof, float); th = np.linspace(0, 2 * np.pi, n + 1); V, N, T = [], [], []; k = 0
    for i in range(len(p) - 1):
        d = p[i + 1] - p[i]; l = np.hypot(*d)
        if l < 1e-7: continue
        nr = np.array([-d[1], d[0]]) / l
        def nn(j, o):
            if 0 <= o < len(p) - 1:
                e = p[o + 1] - p[o]; L = np.hypot(*e)
                if L > 1e-7:
                    q = np.array([-e[1], e[0]]) / L
                    if q @ nr > crease: r = q + nr; return r / np.hypot(*r)
            return nr
        for j, o in ((i, i - 1), (i + 1, i + 1)):
            m = nn(j, o); V.append(np.stack([np.full(n + 1, p[j, 0]), p[j, 1] * np.cos(th), p[j, 1] * np.sin(th)], 1)); N.append(np.stack([np.full(n + 1, m[0]), m[1] * np.cos(th), m[1] * np.sin(th)], 1))
        a = k + np.arange(n); b = a + n + 1; T += [np.stack([a, a + 1, b], 1), np.stack([a + 1, b + 1, b], 1)]; k += 2 * (n + 1)
    V, N, T = np.concatenate(V), np.concatenate(N), np.concatenate(T)
    if axis == 'z': V = V[:, [1, 2, 0]]; N = N[:, [1, 2, 0]]
    elif axis == 'y': V = V[:, [2, 0, 1]]; N = N[:, [2, 0, 1]]
    out.add(node, mat, V + np.asarray(c, float), N, T, mirror=mirror)


def solid(out, node, F, lo, hi, h, mat, mirror=False, relax=2):
    """Pieza suelta definida por una función implícita. 'mat' puede ser función(centroides, normales) -> nombres."""
    m = Mesh(F, lo, hi, h, relax); N = m.normals()
    if callable(mat):
        c = m.cent(); k = np.asarray(mat(c, N[m.T].mean(1)))
        for u in np.unique(k): out.add(node, str(u), m.V, N, m.T[k == u], mirror=mirror)
    else: out.add(node, mat, m.V, N, m.T, mirror=mirror)
    return m
