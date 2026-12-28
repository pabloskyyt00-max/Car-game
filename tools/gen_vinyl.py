#!/usr/bin/env python3
"""Hoja de formas para el editor de vinilos. Cada forma se dibuja en grande, se convierte en un campo de distancias y se guarda en una casilla
de 256 px: así el borde sale limpio a cualquier tamaño. Escribe assets/tex/vinyl.png y vehicle/vinyl_shapes.gd."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter

N = 1024          # lienzo de trabajo
CELL, COLS = 256, 8
SPREAD = 16       # píxeles de la casilla que cubre el campo a cada lado del borde
IN = CELL - 2 * SPREAD - 8
rng = np.random.default_rng(7)
pi, sin, cos = math.pi, math.sin, math.cos


class C:
    """Lienzo de -1 a 1, con y hacia arriba"""
    def __init__(s): s.im = Image.new('L', (N, N), 0); s.d = ImageDraw.Draw(s.im)
    def q(s, p): return [((x * 0.96 + 1) * N / 2, (1 - y * 0.96) * N / 2) for x, y in p]
    def poly(s, p, v=255): s.d.polygon(s.q(p), fill=v); return s
    def disc(s, x, y, r, v=255, ry=None):
        ry = ry or r
        return s.poly([(x + r * cos(a), y + ry * sin(a)) for a in np.linspace(0, 2 * pi, 180, endpoint=False)], v)
    def rect(s, x0, y0, x1, y1, v=255): return s.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], v)
    def round(s, x0, y0, x1, y1, r, v=255):
        p = []
        for cx, cy, a in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180), (x1 - r, y0 + r, 270)):
            p += [(cx + r * cos(math.radians(a + t)), cy + r * sin(math.radians(a + t))) for t in range(0, 91, 6)]
        return s.poly(p, v)
    def line(s, p, w, v=255, caps=True):
        """trazo de grosor constante"""
        p = [np.array(a, float) for a in p]
        for a, b in zip(p, p[1:]):
            d = b - a; L = np.hypot(*d) or 1; n = np.array([-d[1], d[0]]) / L * w / 2
            s.poly([a + n, b + n, b - n, a - n], v)
        for a in (p if caps else p[1:-1]): s.disc(a[0], a[1], w / 2, v)
        return s
    def blade(s, p, w, v=255, peak=0.35, tail=0.0):
        """trazo que nace en punta, engorda y acaba en punta, siguiendo una curva"""
        c = curve(p); t = np.linspace(0, 1, len(c))
        g = np.where(t < peak, np.sin(np.minimum(t / peak, 1) * pi / 2), np.cos(np.clip((t - peak) / max(1e-6, 1 - peak), 0, 1) * pi / 2) ** 1.15)
        g = (tail + (1 - tail) * g) * w / 2
        d = np.gradient(c, axis=0); d /= np.hypot(d[:, 0], d[:, 1])[:, None] + 1e-9
        n = np.stack([-d[:, 1], d[:, 0]], 1)
        return s.poly(list(map(tuple, c + n * g[:, None])) + list(map(tuple, (c - n * g[:, None])[::-1])), v)
    def closed(s, p, v=255): return s.poly(list(map(tuple, spline(p))), v)
    def a(s): return np.asarray(s.im) > 127


def curve(p, n=160):
    """Bézier de cualquier grado"""
    p = np.array(p, float); k = len(p) - 1; t = np.linspace(0, 1, n)[:, None]
    return sum(math.comb(k, i) * (1 - t) ** (k - i) * t ** i * p[i] for i in range(k + 1))


def spline(p, n=26):
    """Catmull-Rom cerrada. Un punto con tercer valor es un pico."""
    pts = [np.array(q[:2], float) for q in p]; sharp = [len(q) > 2 for q in p]; m = len(p); o = []
    for i in range(m):
        a, b = pts[i], pts[(i + 1) % m]
        ta = np.zeros(2) if sharp[i] else (b - pts[i - 1]) / 2
        tb = np.zeros(2) if sharp[(i + 1) % m] else (pts[(i + 2) % m] - a) / 2
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        o.append((2*t**3 - 3*t**2 + 1) * a + (t**3 - 2*t**2 + t) * ta + (-2*t**3 + 3*t**2) * b + (t**3 - t**2) * tb)
    return np.concatenate(o)


def ngon(n, r=1.0, a0=90.0): return [(r * cos(math.radians(a0 + 360 * i / n)), r * sin(math.radians(a0 + 360 * i / n))) for i in range(n)]
def star(n, r, a0=90.0): return [((1 if i % 2 == 0 else r) * cos(math.radians(a0 + 180 * i / n)), (1 if i % 2 == 0 else r) * sin(math.radians(a0 + 180 * i / n))) for i in range(2 * n)]
def rot(p, a): c, s = cos(math.radians(a)), sin(math.radians(a)); return [(x * c - y * s, x * s + y * c) for x, y in p]
def at(p, x, y, k=1.0): return [(q[0] * k + x, q[1] * k + y) for q in p]
def noise(sig, seed):
    r = np.random.default_rng(seed).standard_normal((N, N)); g = gaussian_filter(r, sig, mode='wrap'); return g / g.std()
Y, X = np.mgrid[0:N, 0:N]; X = X / N * 2 - 1; Y = 1 - Y / N * 2

S = []      # (nombre, grupo, dibujo)
def shape(name, group):
    def f(fn):
        r = fn(); S.append((name, group, r.a() if isinstance(r, C) else r)); return fn
    return f

# --- básicas ---
B = "Básicas"
shape("Cuadrado", B)(lambda: C().rect(-1, -1, 1, 1))
shape("Cuadrado redondeado", B)(lambda: C().round(-1, -1, 1, 1, .34))
shape("Círculo", B)(lambda: C().disc(0, 0, 1))
shape("Aro", B)(lambda: C().disc(0, 0, 1).disc(0, 0, .74, 0))
shape("Marco", B)(lambda: C().rect(-1, -1, 1, 1).rect(-.78, -.78, .78, .78, 0))
shape("Semicírculo", B)(lambda: C().disc(0, 0, 1).rect(-1.1, -1.1, 1.1, 0, 0))
shape("Triángulo", B)(lambda: C().poly([(-1, -.87), (1, -.87), (0, .87)]))
shape("Triángulo recto", B)(lambda: C().poly([(-1, -1), (1, -1), (-1, 1)]))
shape("Rombo", B)(lambda: C().poly([(0, 1), (.72, 0), (0, -1), (-.72, 0)]))
shape("Trapecio", B)(lambda: C().poly([(-1, -.5), (1, -.5), (.55, .5), (-.55, .5)]))
shape("Paralelogramo", B)(lambda: C().poly([(-1, -.4), (.55, -.4), (1, .4), (-.55, .4)]))
shape("Pentágono", B)(lambda: C().poly(ngon(5)))
shape("Hexágono", B)(lambda: C().poly(ngon(6, 1, 0)))
shape("Cruz", B)(lambda: C().rect(-1, -.32, 1, .32).rect(-.32, -1, .32, 1))
shape("Cápsula", B)(lambda: C().round(-1, -.3, 1, .3, .299))
@shape("Cuña", B)
def _(): return C().poly([(-1, -.22), (1, -.02), (1, .02), (-1, .22)])

# --- competición ---
R = "Competición"
shape("Flecha", R)(lambda: C().poly([(1, 0), (.25, .6), (.25, .24), (-1, .24), (-1, -.24), (.25, -.24), (.25, -.6)]))
shape("Galón", R)(lambda: C().poly([(-.7, 1), (-.05, 1), (.7, 0), (-.05, -1), (-.7, -1), (.05, 0)]))
@shape("Tres galones", R)
def _():
    c = C()
    for k, w in ((-1, .46), (-.32, .34), (.26, .22)): c.poly([(k, .7), (k + w, .7), (k + w + .5, 0), (k + w, -.7), (k, -.7), (k + .5, 0)])
    return c
@shape("Tres franjas", R)
def _():
    c = C()
    for y in (-.34, 0, .34): c.rect(-1, y - .11, 1, y + .11)
    return c
@shape("Franjas de velocidad", R)
def _():
    c = C()
    for y, x0, h in ((.42, -.55, .05), (.26, -.95, .07), (.06, -.3, .09), (-.16, -1, .08), (-.36, -.62, .055)): c.poly([(x0, y), (1, y + h), (1, y - h)])
    return c
@shape("Franja con filete", R)
def _(): return C().rect(-1, -.10, 1, .22).rect(-1, -.22, 1, -.16)
@shape("Franja en gancho", R)
def _():
    p = curve([(-1, -.42), (-.1, -.42), (.1, .42), (1, .42)]); t = np.linspace(0, 1, len(p)); w = .05 + .15 * t
    return C().poly([(x, y + k) for (x, y), k in zip(p, w)] + [(x, y - k) for (x, y), k in zip(p[::-1], w[::-1])])
shape("Rayo", R)(lambda: C().poly([(.18, 1), (-.62, -.12), (-.08, -.12), (-.32, -1), (.62, .24), (.06, .24), (.46, 1)]))
@shape("Cuadros", R)
def _():
    c = C()
    for i in range(8):
        for j in range(4):
            if (i + j) % 2 == 0: c.rect(-1 + i * .25, -.5 + j * .25, -.75 + i * .25, -.25 + j * .25)
    return c
@shape("Cuadros que se deshacen", R)
def _():
    c = C()
    for i in range(14):
        for j in range(8):
            if (i + j) % 2: continue
            k = 1 - max(0, i - 3) / 11.0
            if rng.random() > k * 1.25: continue
            r = (1 / 14) * (0.35 + .65 * k); x = -1 + (i + .5) / 7; y = -.57 + (j + .5) / 7
            c.rect(x - r, y - r, x + r, y + r)
    return c
@shape("Bandera a cuadros", R)
def _():
    c = C()
    f = lambda u, v: (-.86 + 1.86 * u, .16 + .52 * (1 - 2 * v) * (1 - .10 * u) + .12 * sin(u * 5.2) + .10 * u)
    for i in range(8):
        for j in range(5):
            if (i + j) % 2 == 0: c.poly([f((i + a) / 8, (j + b) / 5) for a, b in [(t / 6, 0) for t in range(7)] + [(1, 1)] + [(1 - t / 6, 1) for t in range(1, 7)]])
    edge = [f(t / 40, 0) for t in range(41)] + [f(1 - t / 40, 1) for t in range(41)]
    c.line(edge + [edge[0]], .03); c.line([(-.88, .72), (-.97, -.98)], .07); c.disc(-.88, .76, .06)
    return c
@shape("Barras de peligro", R)
def _():
    c = C()
    for i in range(-3, 6): c.poly([(-1 + i * .4, -.25), (-.8 + i * .4, -.25), (-.5 + i * .4, .25), (-.7 + i * .4, .25)])
    return c.rect(-1.2, -.3, -1, .3, 0).rect(1, -.3, 1.2, .3, 0)
@shape("Puntos que se pierden", R)
def _():
    c = C()
    for i in range(15):
        for j in range(8):
            r = .068 * (1 - i / 15.5) ** .8
            c.disc(-.93 + i * .133 , -.47 + j * .133 + (.066 if i % 2 else 0), r)
    return c
@shape("Onda", R)
def _():
    t = np.linspace(-1, 1, 200); return C().poly([(x, .22 * sin(x * pi * 2) + .13) for x in t] + [(x, .22 * sin(x * pi * 2) - .13) for x in t[::-1]])
@shape("Zigzag", R)
def _():
    p = [(-1 + i * .25, .22 if i % 2 else -.22) for i in range(9)]
    return C().poly([(x, y + .14) for x, y in p] + [(x, y - .14) for x, y in p[::-1]])
@shape("Rodada", R)
def _():
    c = C()
    for i in range(16):
        x = -1 + i * .13
        for y, s in ((.30, 1), (-.30, -1)): c.poly([(x, y), (x + .08, y), (x + .17, y - s * .24), (x + .09, y - s * .24)])
        c.poly([(x, .40), (x + .085, .40), (x + .085, .34), (x, .34)]); c.poly([(x, -.40), (x + .085, -.40), (x + .085, -.34), (x, -.34)])
    return c.rect(-1.1, -.02, 1.1, .02, 0)

# --- fuego y tribales ---
F = "Fuego y tribales"
@shape("Llama", F)
def _(): return C().closed([(0, -1), (-.42, -.86), (-.60, -.45), (-.52, 0), (-.62, .36, 1), (-.30, .08), (-.14, .42), (-.20, 1, 1), (.16, .62), (.24, .22), (.36, .02), (.44, .38, 1), (.60, -.08), (.56, -.55), (.34, -.88)]).closed([(0, -.82), (-.22, -.66), (-.20, -.36), (-.06, -.10), (-.02, .18, 1), (.16, -.14), (.24, -.44), (.18, -.72)], 0)
def tongues(c, L, base=-1.0):
    """lenguas de fuego que salen de un costado y se van hacia atrás"""
    for y0, y1, x1, w, b in L: c.blade([(base, y0), (base + .7, y0 + b), (x1 - .7, y1 - b * 1.6), (x1, y1)], w, peak=.12, tail=.0)
    return c
@shape("Lenguas de fuego", F)
def _():
    p = [(-1, -.52, 1), (-1, .52, 1), (-.4, .50), (.0, .44), (.45, .60, 1), (.12, .30), (-.02, .20), (.1, .14), (.55, .22), (1, .34, 1), (.62, .06), (.3, -.02), (.12, -.05), (.3, -.12), (.62, -.12), (.86, -.05, 1), (.52, -.28), (.1, -.26), (-.05, -.30), (.12, -.40), (.4, -.58, 1), (-.1, -.52), (-.5, -.54)]
    return C().closed(p)
@shape("Fuego largo", F)
def _():
    c = C()
    for y, L, w, b in ((.34, .35, .20, .10), (.18, .8, .24, -.12), (0, 1, .26, .12), (-.18, .62, .24, -.10), (-.34, .2, .20, .08)):
        c.blade([(-1.05, y), (-.55, y + b * .2), (-.2 + L * .1, y + b * 2.6), (L * .55, y - b * 2.0), (L, y + b * .8)], w, peak=.05)
    return c.rect(-1.2, -.5, -1, .5, 0)
@shape("Fuego en el borde", F)
def _():
    p = [(-1, -.45, 1)]; H = (.10, .42, .20, .62, .30, .78, .26, .58, .16, .36)
    for i, h in enumerate(H):
        x = -1 + i * .2; p += [(x + .015, -.18 + h * .16), (x + .03, h * .62), (x + .115, h, 1), (x + .125, h * .42), (x + .165, -.12)]
    return C().closed(p + [(1, -.18), (1, -.45, 1)])
@shape("Tribal de costado", F)
def _():
    c = C()
    for p, w in (([(-1, -.10), (-.4, .42), (.3, -.34), (1, .12)], .22), ([(-.86, -.28), (-.3, .12), (.2, -.62), (.86, -.22)], .15), ([(-.55, .30), (-.1, .56), (.35, .02), (.8, .34)], .14),
                 ([(-.35, .06), (-.42, .34), (-.6, .44), (-.82, .40)], .12), ([(.05, -.12), (.02, -.42), (-.2, -.52), (-.45, -.46)], .12), ([(.42, -.10), (.5, .18), (.4, .36), (.18, .46)], .10)): c.blade(p, w, peak=.4)
    return c
@shape("Tribal en pico", F)
def _():
    c = C()
    for s in (1, -1):
        for p, w in (([(0, -1), (.10, -.4), (.62, -.2), (.42, .55)], .17), ([(.08, .05), (.02, .5), (.34, .62), (.30, 1)], .13), ([(.12, -.5), (.62, -.62), (.70, -.2), (.90, .10)], .13), ([(.0, -.2), (.10, .1), (.05, .5), (0, .82)], .11)): c.blade([(x * s, y) for x, y in p], w, peak=.35)
    return c
@shape("Tribal en espiral", F)
def _():
    c = C()
    for a in (0, 120, 240):
        for p, w in (([(.05, .02), (.55, .15), (.75, .62), (.20, .98)], .26), ([(.42, .20), (.80, .10), (.95, .30), (.93, .52)], .15), ([(.35, .55), (.30, .72), (.10, .72), (-.06, .60)], .12)): c.blade(rot(p, a), w, peak=.35)
    return c.disc(0, 0, .11)
@shape("Zarpazo", F)
def _():
    c = C()
    for i, (k, w) in enumerate(((.86, .16), (1.0, .20), (.96, .19), (.72, .14))):
        x = -.62 + i * .40; c.blade([(x + .34, k), (x + .10, .3), (x - .05, -.3), (x - .30, -k)], w, peak=.42)
    a = c.a(); e = gaussian_filter(a.astype(float), 7) + noise(5, 3) * .055; return e > .5
@shape("Salpicadura", F)
def _():
    c = C(); r = np.random.default_rng(12); p = []
    for i in range(34):
        a = i / 34 * 2 * pi; k = .40 + (.0 if i % 2 else r.uniform(.05, .34)); p.append((k * cos(a), k * sin(a)))
    c.closed(p)
    for _ in range(30):
        a = r.uniform(0, 2 * pi); d = r.uniform(.55, .95); c.disc(d * cos(a), d * sin(a), r.uniform(.015, .062) * (1.25 - d * .5))
    for _ in range(9):
        a = r.uniform(0, 2 * pi); d = r.uniform(.72, .92); c.line([(.3 * cos(a), .3 * sin(a)), (d * cos(a), d * sin(a))], .028); c.disc(d * cos(a), d * sin(a), .05)
    return c
@shape("Brochazo", F)
def _():
    L = gaussian_filter(np.random.default_rng(5).standard_normal((N, 1)), (5, 0), mode='wrap'); L = L / L.std()
    G = gaussian_filter(np.random.default_rng(6).standard_normal((N, N)), (3, 90), mode='wrap'); G = G / G.std()
    y = Y - .05 * np.sin(X * 2.2); h = .30 + .02 * np.sin(X * 7) + noise(9, 8) * .006
    xl, xr = -.88 + .05 * L, .72 + .13 * L
    return (np.abs(y) < h) & (X > xl) & (X < xr) & (G > -2.6 + 2.6 * np.clip((X + .1) / 1.0, 0, 1) ** 1.4)
@shape("Pintura que gotea", F)
def _():
    c = C().rect(-1, .42, 1, .72); r = np.random.default_rng(4); x = -.95
    for h in (.35, .9, .2, .62, 1.15, .4, .15, .75, .5, 1.0, .3):
        w = .115; c.rect(x, .42 - h, x + w, .5); c.disc(x + w / 2, .42 - h, w * .62); x += .1825
    a = c.a().astype(float); return gaussian_filter(a, 11) > .5
@shape("Espinas", F)
def _():
    c = C()
    for s in (0, 1): c.line([(x, .07 * sin(x * 9 + s * pi)) for x in np.linspace(-1, 1, 120)], .05)
    for x in (-.70, -.0, .70):
        for a in (62, 118, 242, 298): c.blade([(x - .07 * cos(math.radians(a)), -.07 * sin(math.radians(a))), (x + .15 * cos(math.radians(a)), .15 * sin(math.radians(a))), (x + .33 * cos(math.radians(a)), .33 * sin(math.radians(a)))], .085, peak=.2)
        c.line([(x - .05, -.09), (x - .05, .09)], .05); c.line([(x + .05, -.09), (x + .05, .09)], .05)
    return c
@shape("Telaraña", F)
def _():
    c = C(); n = 9; A = [i * 90 / (n - 1) for i in range(n)]
    for a in A: c.line([(-1, -1), (-1 + 2 * cos(math.radians(a)), -1 + 2 * sin(math.radians(a)))], .022)
    for k in (.35, .66, 1.0, 1.36, 1.72):
        for a, b in zip(A, A[1:]):
            m = (a + b) / 2; P = [(-1 + k * r * cos(math.radians(t)), -1 + k * r * sin(math.radians(t))) for t, r in ((a, 1), (m, .84), (b, 1))]; c.line(list(map(tuple, curve([P[0], P[1], P[2]], 14))), .020)
    return c
@shape("Grietas", F)
def _():
    c = C(); r = np.random.default_rng(21)
    def go(x, y, a, w, n):
        for _ in range(n):
            b = a + r.uniform(-34, 34); L = r.uniform(.10, .19); x2, y2 = x + L * cos(math.radians(b)), y + L * sin(math.radians(b)); w2 = w * .80
            d = np.array([-(y2 - y), x2 - x]) / L; c.poly([(x + d[0] * w, y + d[1] * w), (x2 + d[0] * w2, y2 + d[1] * w2), (x2 - d[0] * w2, y2 - d[1] * w2), (x - d[0] * w, y - d[1] * w)]); c.disc(x2, y2, w2)
            if r.random() < .5 and w > .010: go(x2, y2, b + r.choice([-1, 1]) * r.uniform(30, 65), w2 * .7, max(1, n - 3))
            x, y, w = x2, y2, w2
            if w < .004: return
    for a in range(0, 360, 51): go(0, 0, a + r.uniform(-14, 14), .040, 7)
    return c

# --- dibujos ---
D = "Dibujos"
shape("Estrella", D)(lambda: C().poly(star(5, .40)))
shape("Estrella de cuatro", D)(lambda: C().closed([(0, 1, 1), (.16, .16), (1, 0, 1), (.16, -.16), (0, -1, 1), (-.16, -.16), (-1, 0, 1), (-.16, .16)]))
shape("Estallido", D)(lambda: C().poly(star(14, .66)))
shape("Corazón", D)(lambda: C().poly([(.96 * sin(t) ** 3, .06 + (.80 * cos(t) - .31 * cos(2 * t) - .13 * cos(3 * t) - .06 * cos(4 * t))) for t in np.linspace(0, 2 * pi, 240)]))
shape("Gota", D)(lambda: C().closed([(0, 1, 1), (.30, .28), (.60, -.22), (.52, -.72), (0, -1), (-.52, -.72), (-.60, -.22), (-.30, .28)]))
shape("Luna", D)(lambda: C().disc(0, 0, 1).disc(.44, .16, .82, 0))
@shape("Amanecer", D)
def _():
    c = C()
    for i in range(12): c.poly([(0, -.5)] + [(2.4 * cos(math.radians(i * 16.36 + d)), -.5 + 2.4 * sin(math.radians(i * 16.36 + d))) for d in (-4.1, 4.1)])
    return c.disc(0, -.5, .42, 0).disc(0, -.5, .34).rect(-1.2, -1.2, 1.2, -.5, 0)
@shape("Copo de nieve", D)
def _():
    c = C()
    for a in range(0, 360, 60):
        c.line(rot([(0, 0), (0, .95)], a), .085)
        for y, l in ((.42, .24), (.68, .20)):
            for s in (1, -1): c.line(rot([(0, y), (s * l, y + l * .75)], a), .070)
    return c.poly(ngon(6, .2))
@shape("Flor de cerezo", D)
def _():
    c = C()
    for a in range(0, 360, 72): c.poly(rot(list(map(tuple, spline([(0, .10, 1), (-.26, .34), (-.36, .66), (-.16, .97), (0, .84, 1), (.16, .97), (.36, .66), (.26, .34)]))), a))
    for a in range(0, 360, 72): c.line(rot([(0, .14), (0, .42)], a), .035, 0); c.disc(*rot([(0, .46)], a)[0], .042, 0)
    return c.disc(0, 0, .09, 0)
@shape("Hoja", D)
def _():
    c = C().closed([(0, 1, 1), (.40, .52), (.56, -.02), (.34, -.50), (0, -.72, 1), (-.34, -.50), (-.56, -.02), (-.40, .52)]).line([(0, -1), (0, .74)], .05, 0).line([(0, -1), (0, -.70)], .07)
    for y in (-.40, -.08, .24):
        for s in (1, -1): c.line([(0, y), (s * .36, y + .30)], .038, 0)
    return c
@shape("Corona", D)
def _():
    c = C().poly([(-.82, -.42), (.82, -.42), (1, .46), (.46, .02), (0, .68), (-.46, .02), (-1, .46)]).rect(-.82, -.72, .82, -.52)
    for x, y in ((-1, .52), (0, .74), (1, .52)): c.disc(x * .985, y, .085)
    return c
shape("Escudo", D)(lambda: C().closed([(0, 1, 1), (.40, .80), (.84, .76, 1), (.86, .1), (.62, -.50), (0, -1, 1), (-.62, -.50), (-.86, .1), (-.84, .76, 1), (-.40, .80)]))
@shape("Laurel", D)
def _():
    c = C()
    for s in (1, -1):
        c.line([(s * .80 * cos(math.radians(t)), .80 * sin(math.radians(t))) for t in range(-84, 62, 4)], .035)
        for i in range(8):
            t = -66 + i * 17.5; x, y = .80 * cos(math.radians(t)), .80 * sin(math.radians(t))
            for k, L in ((44, .34), (-34, .28)):
                a = math.radians(t + 90 - k); c.blade([(s * x, y), (s * (x + L * .5 * cos(a)), y + L * .5 * sin(a)), (s * (x + L * cos(a)), y + L * sin(a))], .15, peak=.5)
    return c
@shape("Alas", D)
def _():
    c = C()
    for s in (1, -1):
        for i in range(7):
            k = i / 6; c.blade([(s * (.10 + k * .06), .12 - k * .36), (s * (.42 - k * .06), .34 - k * .46), (s * (.99 - k * .52), .40 - k * .92)], .17 - .03 * k, peak=.35, tail=0)
        c.blade([(s * .06, -.20), (s * .20, .26), (s * .60, .46), (s * .99, .44)], .16, peak=.35)
    return c.poly([(0, .34), (.11, .16), (.07, -.62), (0, -.74), (-.07, -.62), (-.11, .16)])
@shape("Calavera", D)
def _():
    c = C().closed([(0, .98), (.54, .84), (.80, .40), (.74, -.02), (.54, -.24), (.46, -.42), (.42, -.86), (0, -.94), (-.42, -.86), (-.46, -.42), (-.54, -.24), (-.74, -.02), (-.80, .40), (-.54, .84)])
    for s in (1, -1): c.closed([(s * .14, .12), (s * .30, .30), (s * .54, .22), (s * .56, -.02), (s * .36, -.14), (s * .17, -.06)], 0)
    c.poly([(0, -.08), (.12, -.34), (.03, -.32), (-.03, -.32), (-.12, -.34)], 0)
    for x in (-.24, -.08, .08, .24): c.line([(x, -.62), (x, -.90)], .035, 0)
    return c.line([(-.36, -.58), (0, -.62), (.36, -.58)], .035, 0)
@shape("Engranaje", D)
def _():
    c = C().disc(0, 0, .78)
    for a in range(0, 360, 36): c.poly(rot([(-.17, .70), (-.12, 1), (.12, 1), (.17, .70)], a))
    return c.disc(0, 0, .36, 0)
@shape("Pistón", D)
def _():
    c = C().round(-.52, .30, .52, 1, .07)
    for y in (.84, .72, .60): c.rect(-.60, y - .018, .60, y + .018, 0)
    c.poly([(-.13, .36), (.13, .36), (.20, -.62), (-.20, -.62)]).disc(0, -.70, .30).disc(0, -.70, .165, 0).disc(0, .42, .19, 0).disc(0, .42, .125)
    return c
@shape("Llaves cruzadas", D)
def _():
    c = C()
    for a, s in ((45, 1), (-45, -1)):
        c.poly(rot([(-.11, -.62), (.11, -.62), (.11, .62), (-.11, .62)], a)); x, y = rot([(0, .74)], a)[0]; c.disc(x, y, .27); c.poly(rot([(-.10, .66), (.10, .66), (.10, 1.1), (-.10, 1.1)], a), 0)
        x, y = rot([(0, -.74)], a)[0]; c.disc(x, y, .24); c.poly(at(ngon(6, .12, a), x, y), 0)
    return c
@shape("Ojo", D)
def _(): return C().closed([(-1, .0, 1), (-.45, .38), (.1, .44), (.6, .26), (1, -.05, 1), (.5, -.32), (0, -.40), (-.5, -.30)]).disc(.02, .02, .33, 0).disc(.02, .02, .24).disc(.10, .11, .07, 0)
@shape("Montañas", D)
def _(): return C().poly([(-1, -.6), (-.42, .32), (-.20, -.02), (.20, .66), (1, -.6)]).poly([(.20, .66), (.02, .36), (.12, .22), (.20, .32), (.30, .20), (.39, .36)], 0).poly([(.20, .60), (.06, .37), (.12, .29), (.20, .39), (.30, .27), (.35, .36)]).poly([(-.42, .32), (-.55, .115), (-.45, .04), (-.38, .12), (-.31, .15)], 0).poly([(-.42, .265), (-.50, .13), (-.44, .10), (-.38, .175), (-.345, .15)])
@shape("Palmera", D)
def _():
    c = C().blade([(.10, -1), (-.10, -.4), (-.06, .0), (.06, .38)], .17, peak=.02, tail=.35)
    for a, L in ((172, .82), (140, .78), (104, .60), (66, .66), (34, .82), (6, .80), (-22, .56), (202, .58)):
        x, y = L * cos(math.radians(a)), L * sin(math.radians(a)); c.blade([(.06, .38), (.06 + x * .45, .46 + y * .7 + .18), (.06 + x, .34 + y * .72 - .10)], .15, peak=.4)
    for x, y in ((.0, .32), (.12, .31)): c.disc(x, y, .062)
    return c
@shape("Ola", D)
def _():
    c = C().closed([(-1, -.62, 1), (-.72, -.1), (-.30, .40), (.22, .60), (.66, .44), (.82, .10), (.70, -.10, 1), (.56, .12), (.34, .16), (.14, .0), (.14, -.26), (.42, -.46), (1, -.62, 1)])
    c.closed([(-.62, -.30, 1), (-.30, .14), (.08, .36), (-.12, .10), (-.16, -.26), (-.02, -.50, 1), (-.32, -.42)], 0)
    return c.closed([(-.50, -.36, 1), (-.32, -.04), (-.20, .08), (-.27, -.18), (-.20, -.46, 1)])
@shape("Lobo", D)
def _():
    c = C(); H = [(0, .34), (.20, .42), (.40, .98), (.62, .50), (.72, .10), (.96, -.10), (.70, -.22), (.74, -.46), (.46, -.48), (.24, -.86), (0, -1)]
    c.poly(H + [(-x, y) for x, y in H[::-1]])
    for s in (1, -1):
        c.poly([(s * .40, .76), (s * .30, .46), (s * .50, .42)], 0)
        c.poly([(s * .12, -.02), (s * .46, .16), (s * .42, -.02), (s * .24, -.12)], 0)
        c.poly([(s * .10, -.16), (s * .24, -.30), (s * .20, -.62), (s * .135, -.50)], 0)
        c.poly([(s * .52, -.10), (s * .68, -.08), (s * .56, -.34), (s * .34, -.40)], 0)
    return c.poly([(-.12, -.56), (.12, -.56), (.05, -.72), (-.05, -.72)], 0)
@shape("Toro", D)
def _():
    c = C()
    for s in (1, -1): c.blade([(s * .18, .30), (s * .62, .26), (s * .98, .44), (s * .86, .98)], .30, peak=.22, tail=0); c.blade([(s * .34, .18), (s * .60, .16), (s * .80, -.02)], .20, peak=.5)
    H = [(0, .46), (.30, .40), (.40, .12), (.30, -.34), (.32, -.70), (.16, -.96), (0, -1)]
    c.poly(H + [(-x, y) for x, y in H[::-1]])
    for s in (1, -1): c.poly([(s * .12, .02), (s * .30, .14), (s * .27, -.02)], 0); c.closed([(s * .09, -.74), (s * .20, -.70), (s * .20, -.82), (s * .11, -.84)], 0)
    return c.poly([(-.05, .34), (.05, .34), (.0, -.30)], 0)
@shape("Águila", D)
def _():
    c = C()
    for s in (1, -1):
        for i in range(8):
            k = i / 7; c.blade([(s * .08, .02 - .12 * k), (s * (.46 - .10 * k), .62 - .62 * k), (s * (1.0 - .62 * k), .74 - 1.20 * k + .30 * k * k)], .17, peak=.4)
        c.blade([(0, -.30), (s * .10, -.6), (s * .26, -.92)], .17, peak=.4)
    c.closed([(0, .56), (.13, .44), (.12, .10), (.17, -.20), (0, -.60, 1), (-.17, -.20), (-.12, .10), (-.13, .44)]).blade([(-.08, .50), (.14, .62), (.26, .50), (.22, .34)], .14, peak=.3)
    return c.blade([(0, -.30), (0, -.7), (0, -1)], .20, peak=.4)
@shape("Serpiente", D)
def _():
    c = C(); t = np.linspace(0, 1, 260); p = [(.62 * sin(k * 9.6 + .4) * (1 - .25 * k), .80 - 1.72 * k) for k in t]; w = .20 * (1 - t ** 2.6) + .012
    P = np.array(p); d = np.gradient(P, axis=0); d /= np.hypot(d[:, 0], d[:, 1])[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1); c.poly(list(map(tuple, P + n * w[:, None] / 2)) + list(map(tuple, (P - n * w[:, None] / 2)[::-1])))
    x, y = p[0]; c.closed([(x - .13, y - .05), (x - .16, y + .10), (x - .03, y + .22), (x + .20, y + .17), (x + .28, y + .05), (x + .12, y - .06)]).disc(x + .07, y + .10, .032, 0).line([(x + .26, y + .06), (x + .42, y + .05)], .025).line([(x + .42, y + .05), (x + .50, y + .10)], .020).line([(x + .42, y + .05), (x + .50, y + .0)], .020)
    return c


def cell(a):
    ys, xs = np.nonzero(a); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = x1 - x0, y1 - y0; k = IN / max(w, h); m = int(math.ceil((SPREAD + 6) / k))
    p = np.pad(a, m); p = p[y0:y1 + 2 * m, x0:x1 + 2 * m]
    sd = (edt(p) - edt(~p)) * k      # en píxeles de casilla
    W, H = max(1, round(w * k)), max(1, round(h * k)); big = Image.fromarray(sd.astype(np.float32), 'F')
    # la casilla, centrada en la forma
    x = (np.arange(CELL) + .5 - CELL / 2) / k + p.shape[1] / 2; y = (np.arange(CELL) + .5 - CELL / 2) / k + p.shape[0] / 2
    from scipy.ndimage import map_coordinates
    s = map_coordinates(gaussian_filter(sd, .35 / k), np.meshgrid(y - .5, x - .5, indexing='ij'), order=1, mode='nearest')
    return np.clip(.5 + s / (2 * SPREAD), 0, 1), w * k / CELL, h * k / CELL


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
    rows = (len(S) + COLS - 1) // COLS; out = np.zeros((rows * CELL, COLS * CELL)); T = []
    for i, (n, g, a) in enumerate(S):
        c, w, h = cell(a); y, x = divmod(i, COLS); out[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = c; T.append((n, g, w, h))
    Image.fromarray((out * 255 + .5).astype(np.uint8)).save(os.path.join(root, 'assets/tex/vinyl.png'), optimize=True)
    with open(os.path.join(root, 'vehicle/vinyl_shapes.gd'), 'w') as f:
        f.write('class_name VinylShapes\nextends RefCounted\n## Formas del editor de vinilos. Lo escribe tools/gen_vinyl.py: no se toca a mano, y las nuevas van siempre al final de la lista.\n\n')
        f.write('const COLS := %d\nconst ROWS := %d\nconst SPREAD := %.6f      ## parte de la casilla que cubre el campo de distancias entero\n## nombre, grupo, ancho y alto que ocupa dentro de su casilla\nconst ALL := [\n' % (COLS, rows, 2 * SPREAD / CELL))
        for q in T: f.write('\t["%s", "%s", %.4f, %.4f],\n' % q)
        f.write(']\n')
    print(len(S), 'formas,', rows, 'filas')
    if len(sys.argv) > 1:
        k = Image.new('L', (COLS * 200, rows * 220), 30); d = ImageDraw.Draw(k)
        for i, (n, g, a) in enumerate(S):
            y, x = divmod(i, COLS); c = Image.fromarray((np.clip((out[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] - .5) * 16 + .5, 0, 1) * 225 + 30).astype(np.uint8)).resize((196, 196), Image.LANCZOS); k.paste(c, (x * 200, y * 220)); d.text((x * 200 + 6, y * 220 + 200), '%d %s' % (i, n), fill=255)
        k.save(sys.argv[1])


main()
