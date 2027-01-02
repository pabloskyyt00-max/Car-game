"""Carrocería: campos implícitos a partir de los perfiles de cada coche, huecos, cristales, luces, juntas y molduras."""
import numpy as np
from shape import *

PAINT = 'Paint 1 Carmine'; BLACK = 'Material_2'; WELL = 'Well'; GLOSS = 'Tail Bezel'; CHROME = 'Rim2'; CARBON = 'Paint 2 Carmine'
BASE = dict(
    h=.026, fendt=(.28, .82), kst=.12, kf=.26, kr=.24, kb=.07, crown=.035, bowf=(.34, 2.6), bowr=(.24, 2.6),
    crease=[], flare=(.03, .24), flarer=None, arch=.045, bulge=[], sect_scale=1.0,
    ws=None, rs=None, roof=None, open=False, wg=None, tumble=20, tcurve=.10, crownr=.05, bow_ws=.16, bow_rs=.10, kroof=.20, kgs=.11, kj=.03, krs=.20,
    pa=.075, pc=.16, header=.055, belt_gap=.018, wincorner=.07, bpillar=None, frit=.026, wtrim=None, rwin=(.10, .06, .05), wwin=(.055, .05, .035),
    doors=[], hood=None, boot=None, hatch=None, lamps=[], tails=[], grilles=[], clad=[], fuel=None, plate_r=(0, .5), plate_f=None,
    mirror=None, handles=[], exhaust=[], roofmat=None, stripes=None, gap=.0024, fogs=[], vents=[], well=.52)


class Body:
    def __init__(s, c):
        s.c = {**BASE, **c}; c = s.c
        s.top = Curve(c['top'], .05); s.fend = Curve(c.get('fend', [(0, .02)]), .08); s.plan = Curve(c['plan'], .09); s.sh = Curve(c['shoulder'], .10); s.sill = Curve(c['sill'], .05)
        s.sect = Curve(c['sect'], .05); s.sect_r = Curve(c.get('sect_r', c['sect']), .05); s.nose = Curve(c['nose'], .018); s.tail = Curve(c['tail'], .018)
        s.zf, s.zr = c['zf'], c['zr']; s.W = max(p[1] for p in c['plan']); s.zw = (c['fz'], c['rz']); s.R = c['r'] + c['arch']; s.r = c['r']
        s.cre = [(Curve(q[0], .10), *q[1:]) for q in c['crease']]
        if c['roof']: s.roof = Curve(c['roof'], .08); s.wg = Curve(c['wg'], .08)
    # --- campos ---------------------------------------------------------------------------------
    def dome(s, z):
        """Altura mínima de la chapa sobre cada rueda, para que el hueco no la corte por arriba. c['dome'] = (holgura delante, detrás) o None en cada eje."""
        y = np.full(np.shape(z), -1.)
        for m, zw in zip(s.c.get('dome', (None, None)), s.zw):
            if m is None: continue
            b = 1.55 * s.R; d = np.clip(z - zw, -.98 * b, .98 * b); y = np.maximum(y, s.r + s.R + m - b + np.sqrt(b * b - d * d))
        return y
    def side(s, P):
        c = s.c; ax = np.sqrt(P[:, 0] ** 2 + 1e-6); y, z = P[:, 1], P[:, 2]; w = s.plan(z); ys, yb = s.sh(z), s.sill(z)
        if 'dome' in c: ys = smax(ys, s.dome(z) - c.get('domes', .10), .08)
        v = (y - yb) / np.maximum(ys - yb, .1)
        m = step(z, s.zw[0], s.zw[1]); ins = (s.sect(v) * (1 - m) + s.sect_r(v) * m) * c['sect_scale']
        for yc, a, sp, z0, z1 in s.cre:            # arista de luz: escalón hacia dentro que se recupera hacia abajo
            d = yc(z) - y; e = .5 + .5 * np.tanh(d / .006)
            ins = ins + a * e * np.exp(-np.maximum(d, 0) / sp) * step(z, z0, z0 + .45) * (1 - step(z, z1 - .45, z1))
        for i, zw in enumerate(s.zw):
            f = c['flare'] if i == 0 or c['flarer'] is None else c['flarer']; d = np.hypot(z - zw, y - s.r); ins = ins - f[0] * (1 - step(d, s.R + .015, s.R + f[1]))
        wd = w - ins
        if 'dome' in c:                            # labio de la aleta: cubre el neumático en todo el arco y se funde con el costado
            for m, zw in zip(c['dome'], s.zw):
                if m is None: continue
                e = np.maximum(np.hypot(z - zw, y - s.r) - s.R - .012, 0); wd = smax(wd, c['tw'] + c['rim']['w'] / 2 + c.get('domex', .014) - 7. * e * e, .03)
        return ax - wd, ax / np.maximum(w, .1)
    def topy(s, P, t):
        c = s.c; z = P[:, 2]; y = s.top(z) + s.fend(z) * step(t, *c['fendt']) - c['crown'] * t * t; ax = np.abs(P[:, 0])
        if 'dome' in c: y = y + step(t, *c.get('domet', (c['well'] / s.W - .26, c['well'] / s.W))) * (smax(y, s.dome(z), .08) - y)
        for b in c['bulge']:                       # (x, z, semiancho x, semilargo z, altura)
            y = y + b[4] * (1 - step(np.abs(ax - b[0]), b[2] * .55, b[2])) * (1 - step(np.abs(z - b[1]), b[3] * .5, b[3]))
        return y
    def nosez(s, P):
        b = s.c['bowf']; z = s.zf + s.nose(P[:, 1]) + b[0] * (np.sqrt(P[:, 0] ** 2 + 1e-6) / s.W) ** b[1]; d = s.c.get('dome', (None, None))[0]
        return z if d is None else smin(z, np.full(z.shape, s.zw[0] - s.R - s.c.get('domen', .05)), .10)
    def tailz(s, P):
        b = s.c['bowr']; z = s.zr - s.tail(P[:, 1]) - b[0] * (np.sqrt(P[:, 0] ** 2 + 1e-6) / s.W) ** b[1]; d = s.c.get('dome', (None, None))[1]
        return z if d is None else smax(z, np.full(z.shape, s.zw[1] + s.R + s.c.get('domen', .05)), .10)
    def lower(s, P):
        c = s.c; sd, t = s.side(P); z = P[:, 2]; e = .01
        sl = np.clip((s.top(z + e) - s.top(z - e)) / (2 * e), -1.5, 1.5)
        a = smax(sd, (P[:, 1] - s.topy(P, t)) / np.sqrt(1 + sl * sl), c['kst'])
        a = smax(a, s.nosez(P) - z, c['kf']); a = smax(a, z - s.tailz(P), c['kr'])
        return smax(a, s.sill(z) - P[:, 1], c['kb'])
    def gterms(s, P):
        c = s.c; ax = np.sqrt(P[:, 0] ** 2 + 1e-6); y, z = P[:, 1], P[:, 2]
        (z0, y0, aw), (z1, y1, ar) = c['ws'], c['rs']; aw, ar = np.radians(aw), np.radians(ar); x2 = P[:, 0] ** 2
        ws = (y - y0) * np.cos(aw) - (z - z0) * np.sin(aw) + c['bow_ws'] * x2 + c.get('ws_curve', .06) * ((y - y0) / .4) ** 2 * .4 * 0
        rs = (y - y1) * np.cos(ar) + (z - z1) * np.sin(ar) + c['bow_rs'] * x2
        ro = y - (s.roof(z) - c['crownr'] * x2)
        dy = np.maximum(y - c['belt'], -.1); gs = (ax - (s.wg(z) - np.tan(np.radians(c['tumble'])) * dy - c['tcurve'] * dy * dy)) * np.cos(np.radians(c['tumble']))
        return ws, rs, ro, gs
    def green(s, P):
        c = s.c; ws, rs, ro, gs = s.gterms(P); a = smax(ro, ws, c['kroof']); a = smax(a, rs, c['krs']); a = smax(a, gs, c['kgs']); z = P[:, 2]; return np.maximum(np.maximum(a, c['belt'] - c.get('gdeep', .13) - P[:, 1]), np.maximum(s.zf + .25 - z, z - s.zr + c.get('gtail', .10)))
    def F(s, P):
        f = s.lower(P)
        for g in s.c.get('scoops', []): f = smin(f, rbox(np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1), g[0], g[1], g[2], np.radians(g[3])), g[4])
        return f if s.c['roof'] is None or s.c['open'] else smin(f, s.green(P), s.c['kj'])
    # --- huecos --------------------------------------------------------------------------------
    def beltl(s, z): b = s.c.get('beltline'); return Curve(b, .05)(z) if b else np.full(np.shape(z), s.c['belt'])
    def w_side(s, P):
        c = s.c; ws, rs, ro, gs = s.gterms(P); k = c['wincorner']
        f = many(k, ws + c['pa'], rs + c['pc'], ro + c['header'], s.beltl(P[:, 2]) + c['belt_gap'] - P[:, 1])
        q = c.get('wcut')
        if q: f = smax(f, (P[:, 2] - q[0]) * np.cos(np.radians(q[1])) + (P[:, 1] - c['belt']) * np.sin(np.radians(q[1])), .05)
        return np.maximum(f, np.where(gs < -.06, .1, -1.))
    def w_front(s, P):
        c = s.c; ws, rs, ro, gs = s.gterms(P); a, b, d = c['wwin']; zm = (c['ws'][0] + c['rs'][0]) / 2; z0, y0, aw = c['ws']
        low = y0 + c.get('cowl', .02) + d - P[:, 1]
        return np.maximum(many(.05, gs + a, ro + b, low), P[:, 2] - zm)
    def w_rear(s, P):
        c = s.c; ws, rs, ro, gs = s.gterms(P); a, b, d = c['rwin']; zm = (c['ws'][0] + c['rs'][0]) / 2
        return np.maximum(many(.06, gs + a, ro + b, c['rs'][1] + d - P[:, 1]), zm - P[:, 2])

    def build(s, out):
        c = s.c; hh = c['h']; ymax = (max(p[1] for p in c['roof']) if c['roof'] and not c['open'] else max(p[1] for p in c['top'])) + .16
        m = Mesh(s.F, [-hh * 2.5, min(p[1] for p in c['sill']) - .08, s.zf - .10], [s.W + .14, ymax, s.zr + .10], hh); m.plane_x(); s.m = m; body = 'Body'
        rad = lambda P, zw: np.hypot(P[:, 2] - zw, P[:, 1] - s.r)
        xi = c['well']
        for zw in s.zw:                                   # pasos de rueda
            if zw in [s.zw[k] for k in c.get('free', ())]: continue      # rueda al descubierto (0 delante, 1 detrás)
            f = lambda P: np.maximum(rad(P, zw) - s.R, xi - P[:, 0]); m.split(f); k = f(m.cent()) < 0; E = boundary(m.T[k]); W = m.V.copy(); W[:, 0] = np.minimum(W[:, 0], xi + .0)
            walls(out, body, m.V, W, E, WELL); m.drop(k)
            yb = float(s.sill(zw)); a0 = np.arcsin(np.clip((yb - s.r) / s.R, -1, 1)); th = np.linspace(a0, np.pi - a0, 40); D = np.stack([np.full(40, xi), s.r + s.R * np.sin(th), zw + s.R * np.cos(th)], 1)
            D = np.vstack([D.mean(0), D]); out.add(body, WELL, D, np.tile([1., 0, 0], (41, 1)), np.array([[0, i, i + 1] for i in range(1, 40)]), mirror=True)
            lip = c.get('lip', None)
            if lip: m.split(lambda P: rad(P, zw) - s.R - lip[0])
        for q in s.cre: m.split(lambda P: P[:, 1] - q[0](P[:, 2]))
        skirt = lambda P: P[:, 1] - s.sill(P[:, 2]) - c.get('skirt', .035); m.split(skirt)
        if c['open']: s.cockpit(out, m)
        reg = []                                          # (campo, manejador) por prioridad
        cut = lambda f: m.split(f)
        if c['roof'] and not c['open']:
            for nm, f in (('side', s.w_side), ('front', s.w_front), ('rear', s.w_rear)):
                cut(f); cut(lambda P: f(P) + c['frit'])
                if c['wtrim'] and nm == 'side': cut(lambda P: f(P) - .013)
                if nm == 'side':
                    for (zb, sl, hw) in (c['bpillar'] or []):
                        m.band(lambda P: P[:, 2] - zb - sl * (P[:, 1] - c['belt']), hw, only=f)
                reg.append((f, 'glass', nm))
        views = dict(front=(lambda P: (P[:, 0], P[:, 1]), lambda P: P[:, 2] < s.zf + c.get('zlamp', 1.0)), rear=(lambda P: (P[:, 0], P[:, 1]), lambda P: P[:, 2] > s.zr - c.get('ztail', .9)),
                     side=(lambda P: (P[:, 2], P[:, 1]), lambda P: P[:, 0] > s.plan(P[:, 2]) * .72), top=(lambda P: (P[:, 0], P[:, 2]), lambda P: P[:, 1] > s.top(P[:, 2]) - .22))
        def fld(view, pts, r):
            uv, ok = views[view]; sdf = pts if callable(pts) else poly_sdf(pts, r)
            return lambda P: np.where(ok(P), sdf(*uv(P)), .5)
        s.fld = fld
        def circ(x, y, r): return lambda u, v: np.hypot(u - x, v - y) - r
        for L in c['lamps'] + c['fogs']:
            f = fld(L.get('view', 'front'), circ(*L['circle']) if 'circle' in L else L['poly'], L.get('r', .02)); cut(f)
            if L.get('ring'): cut(lambda P: f(P) - L['ring'])
            sub = []
            for d in L.get('drl') or []:                    # firma luminosa: banda paralela al contorno, acotada por un semiplano
                g = d.get('clip'); u = views[L.get('view', 'front')][0]
                def e(P, d=d, g=g, f=f, u=u):
                    a = np.abs(f(P) + d['in']) - d['w']
                    if g: x, y = u(P); a = np.maximum(a, g[0] * x + g[1] * y - g[2])
                    return a
                m.band(lambda P: f(P) + d['in'], d['w'], only=f)
                if g: m.split(lambda P: g[0] * u(P)[0] + g[1] * u(P)[1] - g[2], only=f)
                sub.append((e, d))
            reg.append((f, 'lamp', dict(L, sub=sub, f=f, view=L.get('view', 'front'))))
        for L in c['tails']:
            f = fld(L.get('view', 'rear'), circ(*L['circle']) if 'circle' in L else L['poly'], L.get('r', .02)); cut(f)
            if L.get('ring'): cut(lambda P: f(P) - L['ring'])
            sub = []
            for d in L.get('parts', []):
                g = poly_sdf(d['poly'], d.get('r', .01)) if 'poly' in d else (circ(*d['circle']) if 'circle' in d else None); u = views[L.get('view', 'rear')][0]
                if g is None: e = lambda P, d=d, f=f: np.abs(f(P) + d['in']) - d['w']; m.band(lambda P: f(P) + d['in'], d['w'], only=f)
                else: e = lambda P, g=g, f=f, u=u: np.maximum(g(*u(P)), f(P)); m.split(lambda P: g(*u(P)), only=f)
                sub.append((e, d))
            reg.append((f, 'tail', dict(L, sub=sub, f=f, view=L.get('view', 'rear'))))
        for L in c['grilles'] + c['vents']:
            vw = L.get('view', 'front'); f = fld(vw, L['poly'], L.get('r', .02)); cut(f); u = views[vw][0]
            if L.get('ring'): cut(lambda P: f(P) - L['ring'])
            bars = []
            for (ang, pitch, hw) in L.get('bars', []):
                ca, sa = np.cos(np.radians(ang)), np.sin(np.radians(ang)); q = np.array(L['poly']); r = q @ [ca, sa]; b0, b1 = r.min(), r.max(); k = np.arange(np.floor(b0 / pitch), np.ceil(b1 / pitch) + 1) * pitch
                g = lambda P, ca=ca, sa=sa, u=u: u(P)[0] * ca + u(P)[1] * sa
                for q0 in k:
                    for e in (-hw, hw): m.split(lambda P: g(P) - q0 - e, snap=.12, only=f)
                bars.append(lambda P, g=g, pitch=pitch, hw=hw: np.abs((g(P) / pitch + .5) % 1 - .5) * pitch - hw)
            reg.append((f, 'grille', dict(L, bars=bars, f=f, view=vw)))
        for L in c['clad']:                               # zonas en otro material (plástico, carbono, franjas)
            f = L['f'] if 'f' in L else fld(L['view'], L['poly'], L.get('r', .0)); f2 = (lambda P, f=f: f(s, P)) if 'f' in L else f; cut(f2); reg.append((f2, 'clad', L))
        gaps = []
        def gap(f): m.band(f, c['gap']); gaps.append(f)
        hw = s.hood_fields(fld)
        for f in hw: gap(f)
        # --- reparto ---------------------------------------------------------------------------
        C = m.cent(); N = m.normals(); s.N = N; free = np.ones(len(m.T), bool); T = m.T; V = m.V
        for f, kind, L in reg:
            v = f(C); k = free & (v < 0)
            if not k.any(): print('  región vacía', getattr(s, 'cid', ''), kind, *((L.get('view', ''), str(L.get('poly', L.get('circle', '')))[:90]) if isinstance(L, dict) else (L,))); continue
            free &= ~k; S = T[k]; Ck = C[k]; vk = v[k]
            if kind == 'glass':
                off = -N * .004; fr = vk > -c['frit']
                if L == 'side':
                    for (zb, sl, hw_) in (c['bpillar'] or []): fr |= np.abs(Ck[:, 2] - zb - sl * (Ck[:, 1] - c['belt'])) < hw_
                out.add(body, 'Glass', V + off, N, S[~fr], mirror=True); out.add(body, 'Dashboard', V + off, N, S[fr], mirror=True); walls(out, body, V, V - N * .042, boundary(S, V), BLACK)
                if c['wtrim'] and L == 'side':
                    t = free & (v < .013); free &= ~t; W = V + N * .0035; out.add(body, c['wtrim'], W, N, T[t], mirror=True); walls(out, body, V, W, boundary(T[t], V), c['wtrim'])
            elif kind == 'clad':
                if L.get('raise'): W = V + N * L['raise']; out.add(body, L['mat'], W, N, S, mirror=True); walls(out, body, V, W, boundary(S, V), L['mat'])
                else: out.add(body, L['mat'], V, N, S, mirror=True)
            else: s.fitting(out, body, V, N, S, Ck, kind, L)
            if kind != 'glass' and kind != 'clad' and L.get('ring'):
                t = free & (v < L['ring']); free &= ~t; W = V + N * L.get('ringh', .006); out.add(body, L.get('ringmat', CHROME), W, N, T[t], mirror=True); walls(out, body, V, W, boundary(T[t], V), L.get('ringmat', CHROME)); 
        for f in gaps:
            k = free & (np.abs(f(C)) < c['gap'] * 1.01); free &= ~k
            if k.any(): recess(out, body, V, N, T[k], -N * .011, GLOSS, GLOSS)
        rest = T[free]; low = skirt(C[free]) < 0
        out.add(body, BLACK, V, N, rest[low], mirror=True); out.add(body, PAINT, V, N, rest[~low], mirror=True)
        return s

    def cockpit(s, out, m):
        """Coches abiertos: hueco del habitáculo, reborde y parabrisas con marco."""
        c = s.c; q = c['open']; g = poly_sdf(q['poly'], q.get('r', .12)); f = lambda P: np.where(P[:, 1] > s.top(P[:, 2]) - .30, g(np.abs(P[:, 0]), P[:, 2]), .3); s.hole = f
        m.split(f); k = f(m.cent()) < 0; E = boundary(m.T[k], m.V); W = m.V - [0, .05, 0]; walls(out, 'Body', m.V, W, E, q.get('rim', BLACK)); m.drop(k)
        if q.get('screen', True):
            z0, y0, aw = c['ws']; G = Mesh(s.green, [-.06, y0 - .12, z0 - .30], [s.W, max(p[1] for p in c['roof']) + .05, z0 + .75], .022); G.plane_x(); w = c.get('frame', .018)
            G.split(s.w_front); G.split(lambda P: s.w_front(P) - w); k = s.w_front(G.cent()); G.drop(k > w); q3 = G.V[G.T]; n3 = np.cross(q3[:, 1] - q3[:, 0], q3[:, 2] - q3[:, 0]); G.drop(n3[:, 1] < -.5 * np.linalg.norm(n3, axis=1)); k = s.w_front(G.cent()); N = G.normals(); out.add('Body', 'Glass', G.V, N, G.T[k < 0], mirror=True); F = G.T[k >= 0]; A, B = G.V + N * .009, G.V - N * .011; mt = c.get('framemat', CHROME)
            out.add('Body', mt, A, N, F, mirror=True); out.add('Body', mt, B, -N, F, mirror=True); walls(out, 'Body', A, B, boundary(F, G.V)[:, ::-1], mt)

    def hood_fields(s, fld):
        c = s.c; g = []
        for d in c['doors']:
            f = poly_sdf(d['poly'], d.get('r', .07)); g.append(lambda P, f=f, d=d: np.where(P[:, 0] > .45 * s.W, smax(f(P[:, 2], P[:, 1]), P[:, 1] - s.beltl(P[:, 2]) - d.get('up', .004), .01), .3))
        if c['hood']:
            H = c['hood']; hx = Curve(H['x'], .06); g.append(lambda P: np.where((P[:, 1] > s.top(P[:, 2]) - .12) & (P[:, 2] < c['ws'][0] + .15), many(H.get('k', .09), np.abs(P[:, 0]) - hx(P[:, 2]), s.zf + H['z0'] + H.get('bow', .30) * (P[:, 0] / s.W) ** 2 - P[:, 2], P[:, 2] - H['z1']), .3))
        if c['boot']:
            B = c['boot']; g.append(lambda P: np.where(P[:, 2] > B['z0'] - .1, many(.08, np.abs(P[:, 0]) - B['x'], B['z0'] - P[:, 2], B['y0'] - P[:, 1]), .3))
        if c['hatch']:
            B = c['hatch']; hx = Curve(B['x'], .05); g.append(lambda P: np.where(P[:, 2] > B['z0'], many(.07, np.abs(P[:, 0]) - hx(P[:, 1]), s.gterms(P)[2] + B.get('top', .015), B['y0'] - P[:, 1]), .3))
        if c['fuel']: q = c['fuel']; f = poly_sdf([(q[0] - q[2], q[1] - q[3]), (q[0] + q[2], q[1] - q[3]), (q[0] + q[2], q[1] + q[3]), (q[0] - q[2], q[1] + q[3])], min(q[2], q[3]) * q[4]); g.append(lambda P, f=f: np.where(P[:, 0] > .5 * s.W, f(P[:, 2], P[:, 1]), .3))
        for q in c.get('lines', []):                      # juntas sueltas: (vista, polígono, radio)
            g.append(fld(*q))
        return g

    def fitting(s, out, node, V, N, S, C, kind, L):
        """Faros, pilotos y rejillas: hueco con fondo, elementos dentro y tapa transparente."""
        f = L['f']; dirv = dict(front=np.array([0, 0, 1.]), rear=np.array([0, 0, -1.]), side=np.array([-1., 0, 0]), top=np.array([0, -1., 0]))[L['view']]
        dep = L.get('depth', .045); fl = V + dirv * dep; used = np.zeros(len(S), bool)
        if kind == 'grille':
            for b in L['bars']:
                k = ~used & (b(C) < 0); used |= k
                if not k.any(): continue
                W = V + dirv * L.get('bard', .008); out.add(node, L.get('barmat', BLACK), W, N, S[k], mirror=True); walls(out, node, W, W + dirv * .018, boundary(S[k], V), L.get('barmat', BLACK))
            g = L.get('mat', WELL); out.add(node, WELL if g == GLOSS else g, fl, N, S, mirror=True); walls(out, node, V, fl, boundary(S, V), L.get('wall', WELL)); return      # el fondo va entero (de lado se ve por detrás de las barras) y mate: con brillo refleja el cielo y parece un agujero
        for e, d in L['sub']:
            k = ~used & (e(C) < 0); used |= k
            if not k.any(): print('  elemento de luz vacío', getattr(s, 'cid', ''), {k: v for k, v in d.items() if k != 'f'}, 'mínimo %.4f' % e(C).min(), 'caras', len(S), 'x', C[:, 0].min(), C[:, 0].max(), 'y', C[:, 1].min(), C[:, 1].max()); continue
            W = V + dirv * d.get('d', .012); mt = d.get('mat', 'Headlight' if kind == 'lamp' else 'Brakelight'); out.add(node, mt, W, N, S[k], mirror=True); walls(out, node, W, fl if dep > d.get('d', .012) else W + dirv * .01, boundary(S[k], V), mt if d.get('glow', True) else GLOSS)
        out.add(node, L.get('mat', GLOSS), fl, N, S[~used], mirror=True); walls(out, node, V, fl, boundary(S, V), L.get('wall', GLOSS))
        out.add(node, L.get('lens', 'Lens' if kind == 'lamp' else 'LensRed'), V + dirv * .0015, N, S, mirror=True)
        for (x, y, r) in L.get('proj', []):               # proyectores: aro cromado y lente
            p = s.m.proj(np.array([[x, y, C[:, 2].mean()]]), 6)[0] if False else np.array([x, y, 0.]); j = np.argmin(np.hypot(C[:, 0] - x, C[:, 1] - y)); z = C[j, 2] + dep * .55; sg = dirv[2]
            lathe(out, node, 'Hardware', [(z - sg * .012, r * 1.0), (z - sg * .018, r * 1.16), (z + sg * .03, r * 1.2)][::int(-sg)], (x, y, 0), 'z', 28, True)
            lathe(out, node, 'Headlight' if kind == 'lamp' else 'Brakelight', [(z - sg * .022, 0), (z - sg * .019, r * .45), (z - sg * .010, r * .8), (z, r)][::int(-sg)], (x, y, 0), 'z', 28, True)
    # --- consultas sobre la superficie ------------------------------------------------------------
    def hit(s, o, d, L=1.5, n=700):
        t = np.linspace(0, L, n); P = np.asarray(o, float) + t[:, None] * np.asarray(d, float); f = s.F(P); i = np.argmax(f < 0)
        if f[i] >= 0: return None
        a = t[max(0, i - 1)]; b = t[i]
        for _ in range(20):
            q = (a + b) / 2
            if s.F((np.asarray(o, float) + q * np.asarray(d, float))[None])[0] < 0: b = q
            else: a = q
        return np.asarray(o, float) + b * np.asarray(d, float)
