"""Vocabulario de la tercera tanda: perfiles completos en una línea, secciones, morros, zagas, luces, rejillas, llantas y piezas sueltas
(guardabarros exentos, brazos de suspensión, cajas de carga, jaulas, defensas...)."""
import numpy as np
from catalog import C, BL, CH, PT, LV, CB, roof_f, arches_f, stripe, rect
from catalog2 import *
from catalog2 import N as N2, W2, PAINT2, rim, V, G, Gs, RD, Ls, Lr, Lc, Lw, Fc, Fi, Tr, Tb, Tq, Tl
from shape import rbox, capsule, smax, smin, solid, lathe, poly_sdf, boundary

ip = lambda pts, v: float(np.interp(v, *zip(*pts)))
# --- secciones transversales: cuánto se mete el costado según la altura (0 en el faldón, 1 en el hombro) ------------------------------
SEC = dict(
    plano=[(-.15, .07), (0, .03), (.2, .008), (.6, .002), (1.0, 0), (1.2, .012), (1.5, .045), (1.8, .10)],
    caja=[(-.15, .05), (0, .015), (.15, 0), (.6, 0), (1.0, 0), (1.2, .008), (1.5, .03), (1.8, .07)],
    redondo=[(-.2, .13), (0, .075), (.2, .028), (.5, .005), (1.0, 0), (1.25, .016), (1.5, .06), (1.9, .18)],
    barril=[(-.2, .17), (0, .11), (.25, .040), (.5, .010), (.8, 0), (1.0, .006), (1.25, .03), (1.5, .08), (1.8, .19)],
    moderno=[(-.15, .10), (0, .045), (.10, .012), (.28, .022), (.6, .026), (.88, .006), (1.0, 0), (1.15, .012), (1.4, .06), (1.7, .14)],
    cintura=[(-.15, .08), (0, .025), (.15, .012), (.42, .040), (.72, .020), (1.0, 0), (1.2, .022), (1.5, .07), (1.8, .16)],
    cuna=[(-.15, .13), (0, .085), (.3, .035), (.58, 0), (.80, .010), (1.0, .022), (1.2, .040), (1.5, .085), (1.8, .16)],
    hueco=[(-.15, .04), (0, 0), (.12, .0), (.35, .065), (.62, .055), (.85, .010), (1.0, 0), (1.15, .012), (1.4, .06), (1.8, .16)],
    liso=[(-.15, .09), (0, .040), (.12, .012), (.4, .006), (.75, .002), (1.0, 0), (1.15, .010), (1.4, .05), (1.7, .13)])
def _alto(p): (a, b) = p[-1]; return p + [(a + .10, b + .05), (a + .70, b + .16)]      # por encima del borde del capó ya no se retranquea más
def morro(k, h, lo): return _alto(_morro(k, h, lo))
def zaga(k, h, lo): return _alto(_zaga(k, h, lo))
def _morro(k, h, lo):
    """Perfil del frontal visto de lado: (altura, retranqueo). h: altura del borde del capó; lo: bajos."""
    y = lambda t: lo + (h - lo) * t
    return dict(redondo=[(y(0), .13), (y(.2), .04), (y(.5), 0), (y(.78), .025), (y(.95), .085), (y(1.12), .22)], recto=[(y(0), .05), (y(.12), .008), (y(.3), 0), (y(.86), .004), (y(1.0), .03), (y(1.15), .14)],
        cuna=[(y(0), .05), (y(.14), .004), (y(.30), 0), (y(.55), .035), (y(.80), .11), (y(1.05), .26)], tiburon=[(y(0), .17), (y(.25), .09), (y(.6), .035), (y(.85), .004), (y(.97), 0), (y(1.08), .03), (y(1.2), .15)],
        bala=[(y(0), .30), (y(.2), .11), (y(.45), .01), (y(.6), 0), (y(.8), .05), (y(1.0), .18), (y(1.15), .40)], moderno=[(y(0), .06), (y(.12), .010), (y(.28), 0), (y(.6), .014), (y(.82), .045), (y(1.0), .11), (y(1.15), .30)],
        labio=[(y(0), .0), (y(.08), 0), (y(.22), .025), (y(.55), .02), (y(.80), .035), (y(1.0), .12), (y(1.15), .30)], alto=[(y(0), .16), (y(.18), .05), (y(.4), .01), (y(.7), 0), (y(.92), .03), (y(1.1), .15)])[k]
def _zaga(k, h, lo):
    y = lambda t: lo + (h - lo) * t
    return dict(redondo=[(y(0), .18), (y(.2), .06), (y(.45), 0), (y(.72), .015), (y(.95), .07), (y(1.12), .19)], recto=[(y(0), .08), (y(.12), .02), (y(.3), 0), (y(.9), .010), (y(1.05), .05), (y(1.15), .12)],
        corte=[(y(0), .28), (y(.25), .14), (y(.55), .06), (y(.85), .008), (y(.96), 0), (y(1.05), .02), (y(1.15), .10)], pato=[(y(0), .22), (y(.22), .08), (y(.45), .03), (y(.70), .035), (y(.93), .0), (y(1.0), 0), (y(1.06), .02), (y(1.16), .12)],
        moderno=[(y(0), .20), (y(.15), .08), (y(.32), .01), (y(.45), 0), (y(.72), .03), (y(.92), .045), (y(1.06), .11)], caida=[(y(0), .14), (y(.2), .03), (y(.4), 0), (y(.6), .06), (y(.8), .16), (y(1.0), .32), (y(1.12), .5)],
        bala=[(y(0), .34), (y(.25), .11), (y(.5), .0), (y(.7), .04), (y(.9), .16), (y(1.1), .42)], buzo=[(y(0), .30), (y(.18), .16), (y(.36), .02), (y(.45), 0), (y(.60), .05), (y(.9), .04), (y(1.05), .10)])[k]


# --- constructor ---------------------------------------------------------------------------------------------------------------
def D3(L, wb, fo, W, H, belt, r, ws=None):
    """Medidas de ficha técnica (longitud, batalla, voladizo delantero, anchura, altura, cintura, radio de rueda) a cotas del modelo."""
    zf = -(fo + wb / 2); return dict(zf=round(zf, 3), zr=round(zf + L, 3), fz=-wb / 2, rz=wb / 2, W=W / 2, belt=belt, H=H, r=r, ws=ws)
def d2(z0, z1, lo, hi, k=.05, r=.06): return [dict(poly=[(z0 + .05, lo + .08), (z0 - k, (lo + hi) * .5), (z0, hi), (z1 - .04, hi), (z1 + k * .8, (lo + hi) * .52), (z1 - .06, lo + .07), (z1 - .17, lo), (z0 + .13, lo)], r=r)]
def d4(z0, zb, z1, lo, hi, r=.05, k=.06, cut=.26):
    return [dict(poly=[(z0 + .06, lo + .07), (z0 - k, (lo + hi) * .5), (z0, hi), (zb - .015, hi), (zb + .005, lo + .09), (zb - .06, lo), (z0 + .14, lo)], r=r), dict(poly=[(zb + .02, lo), (zb + .01, hi), (z1, hi), (z1 - .02, (lo + hi) * .62), (z1 - cut * .7, (lo + hi) * .5), (z1 - cut, lo + .12), (z1 - cut - .08, lo)], r=r)]
def fit_rear(c):
    """La banqueta trasera tiene que caber debajo de la luneta."""
    q = c['cabin']; r = q.get('rear')
    if not r or c.get('open') or not c.get('roof'): return
    zr, yb, ar = c['rs']; r = q['rear'] = dict(r); t = np.radians(24); lim = lambda y: zr - max(0, y - yb) / np.tan(np.radians(ar)) - .07
    for hd in ((True, False) if r.get('heads', True) else (False,)):
        H = r.get('h', .28); top = r['y'] + ((2 * H + .13) if hd else 2 * H + .06) * np.cos(t); end = .27 + ((2 * H + .10) if hd else 2 * H + .04) * np.sin(t); z = lim(max(top, yb)) - end; r['heads'] = hd
        if z >= r['z']: return
        if z >= q['seat_z'] + .56: r['z'] = round(z, 3); return
    r['h'] = min(r.get('h', .28), .20); r['z'] = round(min(r['z'], max(q['seat_z'] + .50, lim(r['y'] + .44) - .27 - .18)), 3)
    if lim(r['y'] + .44) - .27 - .18 < q['seat_z'] + .40: q['rear'] = None      # no cabe: biplaza
def car(i, base, d, paint, pf=None, cb=None, sc=None, nz=None, tz=None, dr=None, spec=None, **st):
    """pf: alturas del capó y la cintura en 8 puntos. cb: cristales y techo. sc/nz/tz: sección, morro y zaga. dr: puertas."""
    zf, zr, fz, rz = d['zf'], d['zr'], d['fz'], d['rz']; b = C[base]; q = morph(base, **d); s = {}; W = d['W']
    ws = cb[0] if cb else q['ws'][0]
    if pf:
        rs_ = cb[6] if cb else q['rs'][0]; s['top'] = [(zf, pf[0]), (zf + .11, pf[1]), (min(fz + .02, ws - .25), pf[2]), (ws, pf[3]), ((ws + min(rs_, zr - .3)) / 2, pf[4]), (min(max(rz, (ws + rs_) / 2 + .2), zr - .36), pf[5]), (zr - .18, pf[6]), (zr, pf[7])]
    top = s.get('top', q['top'])
    if cb:
        ws, aw, yr, za, zb, ye, rs, ar, *o = cb; ye = max(ye, yr - .075) if ar < 60 else ye; yw = ip(top, ws) - .006; yb = ip(top, min(rs, zr)) - .012; s['ws'] = (ws, yw, aw); s['rs'] = (rs, yb, ar); s['tumble'] = o[0] if o else q['tumble']
        z1 = ws + (yr - .07 - yw) / np.tan(np.radians(aw)); z2 = rs - (ye - yb) / np.tan(np.radians(ar)); m = [(min(z1, za - .12), yr - .045), (za, yr), (zb, yr - .003)] if zb > za + .1 else [(min(z1, za - .12), yr - .045), (za, yr)]
        if z2 > m[-1][0] + .15: m.append((z2, ye))
        s['roof'] = m; g = o[1] if len(o) > 1 else .86; s['wg'] = [(ws, W * g), ((ws + rs) / 2, W * g * 1.012), (rs, W * g * (o[2] if len(o) > 2 else .84))]; s['beltline'] = [(ws + .1, ip(top, ws + .15) - .015), (0, ip(top, 0) - .012), (rs - .1, ip(top, min(rs, zr)) - .005)]
    lo0, lo1 = ip(q['sill'], zf), ip(q['sill'], zr)
    if sc: s['sect'] = SEC[sc]
    if pf: k = st.pop('shk', .74); fe = st.get('fend') or q['fend']; s['shoulder'] = [(z, ip(q['sill'], z) + (y - ip(q['sill'], z)) * k + ip(fe, z) * .85) for z, y in sorted({z: y for z, y in top + [(fz, ip(top, fz)), (rz, ip(top, rz))]}.items())]; s['shoulder'] = [p for i, p in enumerate(s['shoulder']) if i == 0 or p[0] - s['shoulder'][i - 1][0] > .02]
    if nz: s['nose'] = morro(nz, top[0][1], lo0)
    if tz: s['tail'] = zaga(tz, top[-1][1], lo1)
    if dr: s['doors'] = dr
    for k in ('top', 'roof'): s[k] = st.pop(k, s.get(k)) if (k in st or k in s) else q.get(k)
    if 'nose' in st: s['nose'] = st.pop('nose')
    s = {k: v for k, v in s.items() if v is not None}; s = {**{k: [] for k in ('fogs', 'vents', 'clad', 'wings', 'scoops', 'bulge')}, **s, **st}
    if not s.get('free') and not s.get('nofix'):      # la aleta tapa siempre la rueda
        e = {**q, **s}; fe = sorted(e['fend'])
        for z in (fz, rz):
            need = 2 * d['r'] + e.get('arch', .035) + .055 - ip(sorted(e['top']), z) - ip(fe, z)
            if need > 0: g = sorted({round(p[0], 3) for p in fe} | {round(z + o, 3) for o in (-.62, -.30, 0, .30, .62)}); fe = [(v, round(ip(fe, v) + need * max(0, min(1, (.62 - abs(v - z)) / .32)), 4)) for v in g]; fe = [p for i, p in enumerate(fe) if i == 0 or p[0] - fe[i - 1][0] > .04]
        s['fend'] = fe
    if 'tw' not in s and not s.get('free'): e = {**q, **s}; w = e['rim']['w'] / 2; ff, fr = e.get('flare', (0, 0))[0], (e.get('flarer') or e.get('flare', (0, 0)))[0]; s['tw'] = round(min(ip(e['plan'], fz) + ff * .6, ip(e['plan'], rz) + fr * .6) - w - .006, 3)
    N2(i, base, d, s, paint, **spec); fit_rear(C[i])
    return C[i]


# --- luces ---------------------------------------------------------------------------------------------------------------------
DR = lambda i=.010, w=.005: [{'in': i, 'w': w}]
def ell(x, y, a, b, n=16): t = np.linspace(0, 2 * np.pi, n, endpoint=False); return [(x + a * np.cos(v), y + b * np.sin(v)) for v in t]
def Lo(x, y, a, b, chrome=False, drl=False, n=1):
    """Faro ovalado."""
    e = dict(poly=ell(x, y, a, b), r=.004, depth=.05, ring=.010 if chrome else .007, ringmat=CH if chrome else BL, proj=[(x + (j - (n - 1) / 2) * a * .95, y, min(b * .52, .036)) for j in range(n)])
    if chrome: e.update(mat=CH, wall=CH, ringh=.008)
    if drl: e['drl'] = DR()
    return e
def Lsp(x0, x1, y, rise, yl, xl=.60, w=.20, h=.075):
    """Dos pisos: firma fina arriba y proyector abajo, en su propio hueco."""
    return [dict(poly=[(x0, y), (x0 + .01, y + .020), (x1, y + rise + .026), (x1 - .01, y + rise)], r=.004, depth=.03, drl=[{'in': .008, 'w': .0055}]), dict(poly=[(xl, yl), (xl + .01, yl + h), (xl + w, yl + h + rise * .4), (xl + w - .02, yl + .015)], r=.012, depth=.055, proj=[(xl + w * .30, yl + h * .52, h * .30), (xl + w * .68, yl + h * .62, h * .30)])]
def Lb(x1, y, h=.020, rise=.0, x0=-.1): return dict(poly=[(x0, y), (x0, y + h), (x1 - .04, y + h + rise), (x1, y + rise + h * .4), (x1 - .02, y + rise)], r=.004, depth=.025, drl=[{'in': h * .32, 'w': h * .20}])      # barra continua
def Lq(x0, x1, y0, y1, drl=False):      # rectangular con marco cromado
    e = Lr(x0, x1, y0, y1, .010, 1, CH, drl); e.update(ring=.010, ringmat=CH, ringh=.006); return e
def Lg(xs, y, s=.038, r=.006): return [dict(poly=rect(x - s / 2, x + s / 2, y - s / 2, y + s / 2), r=r, depth=.03, proj=[(x, y, s * .30)]) for x in xs]       # píxeles
def Lt(p, k=.45, **o): c = np.mean(p, 0); return dict(dict(poly=p, r=.012, depth=.05, drl=DR(), proj=[(float(c[0]), float(c[1]), .024)]), **o)            # polígono libre
def Lcc(x0, x1, y0, y1, t=.022): return dict(poly=[(x0, y0), (x0, y1), (x1, y1 + .01), (x1, y1 - t), (x0 + t, y1 - t), (x0 + t, y0 + t), (x1 - .02, y0 + t), (x1 - .02, y0)], r=.004, depth=.03, drl=[{'in': t * .36, 'w': t * .20}])      # corchete
def Pop(x0, x1, z0, z1): return ('top', rect(x0, x1, z0, z1), .02)      # tapa del faro escamoteable
def Tbar(x1, y, h, drop=.0): return dict(poly=[(-.1, y), (-.1, y + h), (x1 - .03, y + h - drop), (x1, y + h * .3 - drop), (x1 - .03, y - drop)], r=.004, depth=.025, parts=[{'in': h * .32, 'w': h * .18, 'd': .006}])
def Tp(p, i=.014, w=.007, r=.010): return dict(poly=p, r=r, depth=.03, parts=[{'in': i, 'w': w, 'd': .006}])
def Tc(x0, x1, y0, y1, t=.030): return Tp([(x1, y0), (x1, y1), (x0, y1), (x0, y1 - t), (x1 - t, y1 - t), (x1 - t, y0 + t), (x0 + .05, y0 + t), (x0 + .05, y0)], t * .32, t * .17, .005)
def To(x, y, a, b, halo=True): return dict(poly=ell(x, y, a, b), r=.004, depth=.03, ring=.007, ringmat=BL, parts=[{'in': b * .35, 'w': b * .16, 'd': .006}] if halo else [dict(poly=ell(x, y, a * .85, b * .8), r=.004, d=.005)])
def Tcr(x, y, r): return dict(circle=(x, y, r), depth=.02, ring=.009, ringmat=CH, parts=[dict(circle=(x, y, r * .8), d=.004)])      # redondo de época con aro cromado
def Tg(xs, y, s=.045, h=None): h = h or s; return [dict(poly=rect(x - s / 2, x + s / 2, y - h / 2, y + h / 2), r=.005, depth=.02, parts=[{'in': .010, 'w': .006, 'd': .004}]) for x in xs]
Ts = lambda x0, x1, y0, y1, s=.05: Tp([(x0, y0), (x0 + s, y1), (x1 + s * .5, y1), (x1 - s * .5, y0)])                         # romboidal
# --- rejillas -------------------------------------------------------------------------------------------------------------------
def Go(x, y0, y1, bars=((90, .030, .004),), mat=None, ring=None, d=.07, v='front'):      # boca ovalada
    ym, a = (y0 + y1) / 2, (y1 - y0) / 2; t = np.linspace(np.pi / 2, -np.pi / 2, 11); p = [(-.1, y1)] + [(max(0, x - a * 1.5) + min(x, a * 1.5) * np.cos(v_), ym + a * np.sin(v_)) for v_ in t] + [(-.1, y0)]
    g = dict(view=v, poly=p, r=.006, depth=d, bars=list(bars), bard=.016)
    if mat: g['barmat'] = mat
    if ring: g.update(ring=.012, ringmat=ring, ringh=.008)
    return g
def Gt(xt, xb, y0, y1, ang=0, pitch=.034, w=.005, mat=None, ring=None, d=.07, r=.02):      # trapecio: xt arriba, xb abajo
    g = dict(poly=[(-.1, y0), (-.1, y1), (xt, y1), (max(xt, xb) + .01, (y0 + y1) / 2), (xb, y0)], r=r, depth=d, bars=[(a, pitch, w) for a in np.atleast_1d(ang)], bard=.016)
    if mat: g['barmat'] = mat
    if ring: g.update(ring=.012, ringmat=ring, ringh=.007)
    return g
def Gl(x0, x1, ys, h=.022, r=.006): return [dict(poly=rect(x0 if x0 > 0 else -.1, x1, y, y + h), r=r, depth=.05) for y in ys]        # ranuras horizontales sueltas
def Gv(xs, y0, y1, w=.05, r=.02): return [dict(poly=rect(x - w / 2, x + w / 2, y0, y1), r=r, depth=.05) for x in xs]                  # ranuras verticales
def bandz(y, h, x=.5, m=BL): return dict(f=lambda s, P: np.maximum(np.abs(P[:, 1] - y) - h, x - np.abs(P[:, 0])), mat=m)
def belt_cl(d=.06, m=BL): return dict(f=lambda s, P: np.maximum(P[:, 1] - s.sill(P[:, 2]) - d - .035, .30 - np.abs(P[:, 0])), mat=m)        # faldón de plástico
def upcol(d=.10, m=LV): return dict(f=lambda s, P: s.sh(P[:, 2]) + d - P[:, 1], mat=m)
def lowcol(d=.0, m=LV): return dict(f=lambda s, P: P[:, 1] - s.sh(P[:, 2]) - d, mat=m)
def flr(x, y0, y1, m=BL): return dict(view='front', poly=[(-.1, y0), (-.1, y1), (x - .05, y1), (x, (y0 + y1) / 2), (x, y0)], r=.015, mat=m)
def rer(x, y0, y1, m=BL): return dict(view='rear', poly=[(-.1, y0), (-.1, y1), (x - .05, y1), (x, (y0 + y1) / 2), (x, y0)], r=.015, mat=m)
def nose_cl(z, k=.0, m=LV): return dict(f=lambda s, P: P[:, 2] - z - k * P[:, 1], mat=m)
def tail_cl(z, k=.0, m=LV): return dict(f=lambda s, P: z + k * P[:, 1] - P[:, 2], mat=m)
def two(z, k, w, m=LV): return dict(f=lambda s, P: np.abs(P[:, 2] - z - k * P[:, 1]) - w, mat=m)      # franja oblicua en el costado
SV = lambda z0, z1, y0, y1, s=.08: V('side', [(z0, y0), (z0 + s, y1), (z1 + s * .4, y1), (z1, y0 + (y1 - y0) * .3)], depth=.06)      # toma lateral
HV = lambda x0, x1, z0, z1, s=.03, p=.05: V('top', [(x0, z0), (x0 + s, z1), (x1 + s, z1), (x1, z0)], bars=[(90, p, .008)], bard=.008)     # salida en el capó


# --- piezas sueltas ----------------------------------------------------------------------------------------------------------------
def add(*fs): return lambda b, out, p: [f(b, out, p) for f in fs if f]
def block(out, c, h, mat, node='Body', ch=.012, taper=(0, 0), mirror=None):
    """Prisma de aristas matadas. taper: cuánto se estrecha arriba en x y en z."""
    c, h = np.array(c, float), np.array(h, float); ch = min(ch, h.min() * .9); Vs, Ns, Ts, k = [], [], [], 0
    def P(s, a):      # vértice de la esquina s que mira al eje a
        v = np.array([s[i] * (h[i] if i == a else h[i] - ch) for i in range(3)]); t = (v[1] / h[1] + 1) / 2; v[0] -= np.sign(v[0]) * taper[0] * t; v[2] -= np.sign(v[2]) * taper[1] * t; return c + v
    def quad(ps, n):
        nonlocal k; Vs.extend(ps); Ns.extend([n] * len(ps)); Ts.extend([[k, k + i, k + i + 1] for i in range(1, len(ps) - 1)]); k += len(ps)
    for a in range(3):
        u, w = (a + 1) % 3, (a + 2) % 3
        for s in (-1, 1):
            n = np.zeros(3); n[a] = s; r = []
            for su, sw in ((-1, -1), (1, -1), (1, 1), (-1, 1)): q = np.zeros(3); q[a], q[u], q[w] = s, su, sw; r.append(P(q, a))
            quad(r, n)
        for su in (-1, 1):
            for sw in (-1, 1):      # chaflán de la arista paralela al eje a
                n = np.zeros(3); n[u], n[w] = su, sw; n /= np.linalg.norm(n); q0, q1 = np.zeros(3), np.zeros(3); q0[a], q0[u], q0[w] = -1, su, sw; q1[:] = q0; q1[a] = 1; quad([P(q0, u), P(q1, u), P(q1, w), P(q0, w)], n)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1): q = np.array([sx, sy, sz], float); quad([P(q, 0), P(q, 1), P(q, 2)], q / 3 ** .5)
    out.add(node, mat, np.array(Vs), np.array(Ns), np.array(Ts), mirror=(c[0] > h[0]) if mirror is None else mirror)
def strip(out, yz, x0, x1, t, mat, crown=.0, node='Body', n=9, mirror=True, dx=None):
    """Chapa curvada que sigue un perfil (y, z), con bombeo transversal. dx: desplazamiento lateral a lo largo del perfil."""
    p = np.array(yz, float); d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); nn = np.stack([d[:, 1], -d[:, 0]], 1); nn *= np.sign(nn[len(nn) // 2, 0] or 1); s = np.linspace(-1, 1, n); xs = (x0 + x1) / 2 + s * (x1 - x0) / 2; dxx = np.zeros(len(p)) if dx is None else np.asarray(dx, float)
    drop = crown * s ** 2; S = []
    for o in (0, -t): S.append(np.stack([xs[None] + dxx[:, None], p[:, :1] + nn[:, :1] * (o - drop[None]), p[:, 1:] + nn[:, 1:] * (o - drop[None])], -1))
    k = len(p); i, j = np.meshgrid(np.arange(k - 1), np.arange(n - 1), indexing='ij'); A = (i * n + j).ravel(); T = np.concatenate([np.stack([A, A + 1, A + n], 1), np.stack([A + 1, A + n + 1, A + n], 1)]); cr = 2 * crown * s / max((x1 - x0) / 2, 1e-6); Nm = np.stack([np.tile(cr, (k, 1)), np.repeat(nn[:, :1], n, 1), np.repeat(nn[:, 1:], n, 1)], -1); Nm /= np.linalg.norm(Nm, axis=-1, keepdims=True)
    out.add(node, mat, S[0].reshape(-1, 3), Nm.reshape(-1, 3), T, mirror=mirror); out.add(node, BL, S[1].reshape(-1, 3), -Nm.reshape(-1, 3), T, mirror=mirror)
    for sl, nv in ((np.s_[:, 0], [-1., 0, 0]), (np.s_[:, -1], [1., 0, 0])):
        a, b_ = S[0][sl], S[1][sl]; m = len(a); q = np.arange(m - 1); out.add(node, mat, np.vstack([a, b_]), np.tile(nv, (2 * m, 1)), np.concatenate([np.stack([q, q + 1, q + m], 1), np.stack([q + 1, q + m + 1, q + m], 1)]), mirror=mirror)
    for e, sg in ((0, -1), (-1, 1)):
        a, b_ = S[0][e], S[1][e]; m = n; q = np.arange(m - 1); nv = np.r_[0, d[e] * sg]; out.add(node, mat, np.vstack([a, b_]), np.tile(nv, (2 * m, 1)), np.concatenate([np.stack([q, q + 1, q + m], 1), np.stack([q + 1, q + m + 1, q + m], 1)]), mirror=mirror)
def arc(z, y, r, a0, a1, n=26): t = np.radians(np.linspace(a0, a1, n)); return [(y + r * np.sin(v), z - r * np.cos(v)) for v in t]
def cycle(front=True, a0=10, a1=165, gap=.055, w=1.12, mat=PT, crown=.03):
    """Guardabarros de ciclista, pegado a la rueda."""
    def f(b, out, p): c = b.c; z = c['fz'] if front else c['rz']; h = c['rim']['w'] * w / 2 + .01; strip(out, arc(z, c['r'], c['r'] + gap, a0, a1), c['tw'] - h, c['tw'] + h, .012, mat, crown); p.pipe(out, [(c['tw'] - h * .6, c['r'], z), (c['tw'] - h * .6, c['r'] + c['r'] + gap - .02, z)], .010, BL)
    return f
def arms(front=True, dz=.26, yu=.10, yl=-.09, r=.013, mat=BL, push=True, xb=None):
    """Triángulos superpuestos, dirección y buje de una rueda al descubierto."""
    def f(b, out, p):
        c = b.c; z = c['fz'] if front else c['rz']; x1 = c['tw'] - c['rim']['w'] * .32; R = c['r']
        def bx(zz, y): h = b.hit((1.4, y, zz), (-1, 0, 0)); return max(.05, (h[0] if h is not None else .12) - .02) if xb is None else xb
        for y in (R + yu, R + yl):
            yb = min(max(y, b.sill(np.array(z)) + .05), float(b.top(np.array(z))) - .05)
            for s in (-1, 1): p.pipe(out, [(bx(z + s * dz, yb), yb, z + s * dz), (x1, y, z)], r, mat)
        if push: yb = float(b.top(np.array(z))) - .06; p.pipe(out, [(bx(z, yb), yb, z), (x1 - .04, R + yl + .02, z)], r * .9, mat)
        yb = min(R, float(b.top(np.array(z))) - .05); p.pipe(out, [(bx(z + .10, yb), yb, z + .10 * (1 if front else -1)), (x1, R, z + .08 * (1 if front else -1))], r * .8, mat); block(out, (x1 + .01, R, z), (.022, abs(yu) + .03, .05), HW, ch=.008)
    return f
def axle(front=True, r=.022, y=None, mat=BL, xs=.0):      # eje rígido
    return lambda b, out, p: p.pipe(out, [(xs, y or b.c['r'], b.c['fz'] if front else b.c['rz']), (b.c['tw'] - .02, y or b.c['r'], b.c['fz'] if front else b.c['rz'])], r, mat)
def spat(z=None, y1=None, mat=PT):
    """Rueda trasera carenada: tapa la mitad de arriba del paso de rueda siguiendo el costado."""
    def f(b, out, p):
        c = b.c; zc = c['rz'] if z is None else z; R = b.R + .006; y0 = c['r'] * 1.0 if y1 is None else y1; Z = np.linspace(-R, R, 25); Q, T, n = [], [], 11
        for dz in Z:
            h = np.sqrt(max(R * R - dz * dz, 0)); ya, yb = y0, max(c['r'] + h, y0 + .001)
            for t in np.linspace(0, 1, n): y = ya + (yb - ya) * t; P = np.array([[0., y, zc + dz]]); Q.append([float(b.plan(P[:, 2])[0] - b.sect((y - b.sill(P[:, 2])) / max(float(b.sh(P[:, 2])[0] - b.sill(P[:, 2])[0]), .1))[0]) + .007, y, zc + dz])
        Q = np.array(Q); i, j = np.meshgrid(np.arange(24), np.arange(n - 1), indexing='ij'); A = (i * n + j).ravel(); T = np.concatenate([np.stack([A, A + 1, A + n], 1), np.stack([A + 1, A + n + 1, A + n], 1)]); G_ = np.zeros_like(Q); g = np.cross(Q[T[:, 1]] - Q[T[:, 0]], Q[T[:, 2]] - Q[T[:, 0]]); g *= np.sign(g[:, :1]); [np.add.at(G_, T[:, k], g) for k in range(3)]; G_ /= np.maximum(np.linalg.norm(G_, axis=1, keepdims=True), 1e-9); G_[np.abs(G_).sum(1) < .5] = [1, 0, 0]
        out.add('Body', mat, Q, G_, T, mirror=True); E = np.arange(25) * n; lo = Q[E]; out.add('Body', mat, np.vstack([lo, lo - [.03, 0, 0]]), np.tile([0, -1., 0], (50, 1)), np.concatenate([np.stack([np.arange(24), np.arange(24) + 1, np.arange(24) + 25], 1), np.stack([np.arange(24) + 1, np.arange(24) + 26, np.arange(24) + 25], 1)]), mirror=True)
    return f
def bar(pts, r=.02, mat=HW, n=26): return lambda b, out, p: p.pipe(out, p.bez(pts, n) if len(pts) > 2 else pts, r, mat)
def blk(c, h, mat=BL, ch=.012, taper=(0, 0)): return lambda b, out, p: block(out, c, h, mat, 'Body', ch, taper)
def rack(z0, z1, x, y, mat=BL, n=5):
    """Baca de tubo con travesaños."""
    return lambda b, out, p: (p.pipe(out, p.bez([(0, y, z0), (x - .12, y, z0), (x, y, z0 + .12), (x, y, (z0 + z1) / 2), (x, y, z1 - .12), (x - .12, y, z1), (0, y, z1)], 40), .015, mat), [p.pipe(out, [(0, y - .012, z), (x, y - .012, z)], .010, mat) for z in np.linspace(z0 + .15, z1 - .15, n)], [p.pipe(out, [(x, y, z), (x - .03, y - .10, z)], .012, mat) for z in (z0 + .2, z1 - .2)])
def rails(z0, z1, x, mat=HW): return lambda b, out, p: rail(z0, z1, x, mat)(b, out, p)
def spare(z, y, r=None, w=.20, mat=BL, cover=True):
    """Rueda de repuesto colgada del portón."""
    def f(b, out, p): R = r or b.c['r'] * .96; lathe(out, 'Body', 'Tireside', [(z - w / 2, R * .5), (z - w / 2, R * .92), (z - w * .30, R), (z + w * .30, R), (z + w / 2, R * .92), (z + w / 2, R * .58)][::-1], (0, y, 0), 'z', 40); lathe(out, 'Body', mat, [(z + w * .40, .02), (z + w * .46, R * .3), (z + w * .40, R * .60)][::-1] if cover else [(z + w * .1, .02), (z + w * .2, R * .6)][::-1], (0, y, 0), 'z', 40)
    return f
def pods(xs, y, z, r=.075, mat=BL, sg=-1):
    """Faros auxiliares redondos."""
    def f(b, out, p):
        for x in xs: lathe(out, 'Body', mat, [(z - sg * .07, .012), (z - sg * .05, r * .6), (z, r), (z + sg * .012, r * 1.05), (z + sg * .012, r * .92)][::int(-sg)], (x, y, 0), 'z', 28, x > .01); lathe(out, 'Body', 'Headlight', [(z + sg * .010, 0), (z + sg * .006, r * .92)][::int(-sg)], (x, y, 0), 'z', 28, x > .01)
    return f
def ledbar(x, y, z, h=.03, mat=BL): return lambda b, out, p: (block(out, (0, y, z), (x, h, .035), mat), block(out, (0, y, z - .034), (x - .02, h * .62, .006), 'Headlight', ch=.003))
def pipes(x, y, z0, z1, r=.035, n=1, mat='Exhaust'): return lambda b, out, p: [p.pipe(out, [(x + i * r * 1.1, y - i * r * 1.6, z0), (x + i * r * 1.1, y - i * r * 1.6, z1)], r, mat) for i in range(n)]
def splitter(x, y, z, l=.14, mat=CB): return lambda b, out, p: block(out, (0, y, z), (x, .009, l), mat, ch=.006)
def skirts(x, y, z0, z1, w=.05, mat=CB): return lambda b, out, p: block(out, (x, y, (z0 + z1) / 2), (w, .010, (z1 - z0) / 2), mat, ch=.006)
def canards(y, z, l=.10, w=.06, mat=CB, n=2): return lambda b, out, p: [(lambda h: h is not None and p.box(out, (h[0] + w * .45, y + i * .09, z + i * .10), (w, .005, l), .004, mat, -14))(b.hit((1.5, y + i * .09, z + i * .10), (-1, 0, 0))) for i in range(n)]
def fin(z, y, l, h, mat=PT, w=.007): return lambda b, out, p: solid(out, 'Body', lambda P: np.maximum(np.abs(P[:, 0]) - w, poly_sdf([(z - l, y), (z + l, y + h), (z + l * 1.02, y), (z + l * .9, y - .06), (z - l, y - .04)], .01)(P[:, 2], P[:, 1])), [-.04, y - .10, z - l - .04], [.04, y + h + .05, z + l + .05], .014, mat, False, 0)
def hoop(x, y0, y1, z, r=.022, mat=HW, back=.45): return lambda b, out, p: (p.pipe(out, p.bez([(x, y0, z), (x, (y0 + y1) / 2, z), (x - .06, y1 - .06, z), (x - .18, y1, z), (0, y1, z)], 26), r, mat), p.pipe(out, [(x - .10, y1 - .03, z), (x - .06, y0, z + back)], r * .85, mat))
def halo(z0, z1, y, x=.27, mat=CB): return lambda b, out, p: (p.pipe(out, p.bez([(x, y - .10, z1), (x, y, z1 - .20), (x * .88, y + .015, (z0 + z1) / 2 - .05), (x * .45, y + .01, z0 + .10), (0, y, z0)], 30), .028, mat), p.pipe(out, [(0, y, z0), (0, y - .20, z0 - .10)], .024, mat, mirror=False))
def visor(y, z, x, ang=25, l=.10, mat=BL): return lambda b, out, p: p.box(out, (0, y, z), (x, .008, l), .007, mat, ang)
def snorkel(x, z, y0, y1, mat=BL): return lambda b, out, p: (p.pipe(out, p.bez([(x - .06, y0, z - .35), (x + .02, y0 + .10, z - .18), (x - .02, (y0 + y1) / 2 + .1, z), (x - .10, y1 - .05, z + .20), (x - .10, y1 + .05, z + .22)], 24), .035, mat, mirror=False), block(out, (x - .10, y1 + .10, z + .21), (.045, .055, .06), mat, mirror=False))
def bull(b_y, x, z, h=.32, mat=BL, r=.028): return lambda b, out, p: (p.pipe(out, p.bez([(x * .55, b_y, z), (x * .55, b_y + h * .7, z - .02), (x * .42, b_y + h, z), (0, b_y + h, z)], 20), r, mat), p.pipe(out, p.bez([(0, b_y + h * .35, z), (x * .6, b_y + h * .35, z), (x, b_y + h * .30, z + .10)], 16), r, mat), block(out, (0, b_y - .02, z + .05), (x * .85, .06, .06), mat, ch=.02))
def louv(z, n=4, x=.40, s=.09): return [V('top', rect(-.1, x, z + i * s, z + i * s + .045), depth=.03) for i in range(n)]
OPENC = lambda z0, z1, x, r=.10, rimm='Interior 3 Carmine', screen=True: dict(poly=[(-.1, z0), (x - .10, z0), (x, z0 + .16), (x, z1 - .18), (x - .10, z1), (-.1, z1)], r=r, rim=rimm, screen=screen)
def spec(brand, model, year, cat, price, layout, asp, pos, snd, drv, m, wf, eng, box, d, **k): return dict(dict(brand=brand, model=model, year=year, cat=cat, price=price, layout=layout, asp=asp, pos=pos, snd=snd, drv=drv, m=m, wf=wf, eng=eng, box=box, d=d), **k)
AT, TU, CA, TD, EL = 'Atmosférico', 'Turbo', 'Carburadores', 'Turbodiésel', 'Eléctrico'
DT, DL, DC, CT, TR = 'Delantero transversal', 'Delantero longitudinal', 'Delantero central', 'Central trasero', 'Trasero'
# --- valores habituales por época ------------------------------------------------------------------------------------------------------
def OLD(**k): return dict(dict(style='classic', seat='classic', seat_w=.23, seat_h=.46, wheel_r=.190, dash_accent='Wood', rim_mat='Interior 1', spokes=[180, 0, 270], grip=.012), **k)
def RACE(**k): return dict(dict(style='race', seat='bucket', single=True, rear=None, door=.08, spokes=[180, 0, 270], wheel_r=.165, seat_mats=('Interior 1', 'Interior 3 Carmine')), **k)
def MOD(**k): return dict(dict(style='modern', seat='sport'), **k)
def mc(z, y, mat=CH, s=1., x=None): d = dict(z=z, y=y, size=(.060 * s, .046 * s, .042 * s), style='classic', mat=mat, low=mat, gap=.03); return dict(d, x=x) if x else d
def mm(z, y, mat=None, s=(.10, .058, .055)): d = dict(z=z, y=y, size=s); return dict(d, mat=mat) if mat else d
def Rst(r, w, n=8, mat='Rim1', cap=CH, k=1.): return rim(r, w, n, 'plain', w0=.046 * k, w1=.040 * k, dish=.012, hub=.075, mat=mat, bolts=0, capr=.050, cap=.016, capmat=cap)      # chapa con tapacubos
def Rh(r, w, n=12, mat='Rim1', cap=CH, rh=.70, hs=.018): return rim(r, w, n, 'holes', w0=.02, w1=.02, rhole=r * rh, hole=hs, hasp=1., dish=.016, hub=.055, deep=.012, mat=mat, bolts=0, capr=.055, cap=.018, capmat=cap)
def Rwi(r, w, mat=CH, n=18): return dict(r=r, w=w, n=n, style='mesh', cross=.30, w0=.0045, w1=.0045, dish=.050, hub=.048, mat=mat, bolts=0, capr=.030, cap=.050, bevel=.0015, round=.002, deep=.006, disc=r * .62, disc_x=-.02)
def Rmesh(r, w, n=16, cr=.36, mat='Rim1', **k): return rim(r, w, n, 'mesh', **dict(dict(cross=cr, w0=.0085, w1=.0075, dish=.040, hub=.058, bolts=0, capr=.040, bevel=.003, round=.004, deep=.018), **k), mat=mat)
def Rtb(r, w, n=14, tw=.5, mat='Rim1', **k): return rim(r, w, n, 'plain', **dict(dict(twist=tw, w0=.024, w1=.020, dish=.018, hub=.074), **k), mat=mat)
def Ry(r, w, n=5, g=.09, f=.30, mat='Rim1', **k): return rim(r, w, n, 'y', **dict(dict(w0=.044, w1=.018, gap1=g, fork=f, dish=.035, hub=.066), **k), mat=mat)
def Rd(r, w, n=5, g=.022, g1=.07, a=.022, mat='Rim1', **k): return rim(r, w, n, 'double', **dict(dict(w0=a, w1=a * .85, gap=g, gap1=g1, dish=.030, hub=.066), **k), mat=mat)
def Rp(r, w, n=5, a=.06, b=.036, mat='Rim1', **k): return rim(r, w, n, 'plain', **dict(dict(w0=a, w1=b, dish=.035, hub=.066), **k), mat=mat)
CLK = dict(bolts=0, capr=.042, cap=.026, capmat='Brake')      # tuerca central
# --- monoplazas y ruedas al descubierto ------------------------------------------------------------------------------------------------
def mono(zs, ys=.20, yd=.56, wr=.135, hipw=.21, z0=None, z1=None, zw=None, **k):
    """Puesto de conducción central. zs: asiento; ys: altura del asiento; yd: altura del salpicadero."""
    zw = zs - .42 if zw is None else zw
    return RACE(**dict(dict(hip=0, driver=1, dash_w=.19, dash_d=.20, dash_y=yd, dash_z=zw - .12, wheel_y=yd - .015, wheel_z=zw, wheel_tilt=8, wheel_r=wr, seat_y=ys, seat_z=zs, seat_w=hipw, seat_h=.50, z0=zs - 1.25 if z0 is None else z0, z1=zs + .42 if z1 is None else z1, floor=ys - .11, pedal_z=zs - 1.02, spokes=[180, 0], door=.05), **k))
def hole1(z0, z1, x, rimm=BL, r=.08): return dict(poly=[(-.1, z0), (x * .55, z0), (x, z0 + .22), (x, z1 - .15), (x * .7, z1), (-.1, z1)], r=r, rim=rimm, screen=False)
def aero_screen(z, y, x, h=.10, l=.10): return lambda b, out, p: strip(out, [(y + h * t, z + l * t ** .7) for t in np.linspace(0, 1, 6)], 0, x, .005, GL, .03, 'Glass', 9, True)
def fwing(z, y, x, c=.24, ang=4, mat=CB, plate=(.10, .04, .40), n=2): return [dict(x=x, y=y + i * .055, z=z + i * .17, chord=c * (1 - .25 * i), ang=ang + 9 * i, thick=.09, mat=mat if i == 0 else PT, **(dict(plate=plate) if i == 0 else {})) for i in range(n)]
def stack(x, y, z, n=4, dz=.10, r=.028, h=.10, mat=HW): return lambda b, out, p: [lathe(out, 'Body', mat, [(y, r * .75), (y + h * .6, r * .8), (y + h, r * 1.25), (y + h, r * 1.05), (y + h * .7, r * .6)], (x, 0, z + (i - (n - 1) / 2) * dz), 'y', 18, x > .01) for i in range(n)]
def headers(x0, y0, z0, x1, y1, z1, n=4, dz=.13, r=.018, mat='Exhaust'):
    """Colectores vistos que se juntan en un tubo largo."""
    return lambda b, out, p: ([p.pipe(out, p.bez([(x0, y0, z0 + i * dz), ((x0 + x1) / 2 + .03, (y0 + y1) / 2 + .02, z0 + i * dz + .04), (x1, y1, z0 + n * dz + .10)], 12), r, mat) for i in range(n)], p.pipe(out, [(x1, y1, z0 + n * dz + .06), (x1, y1, z1)], r * 1.9, mat))
def fender(zc, r, x0, x1, tail=.9, nose=.35, t=.012, crown=.06, y1=.30, mat=PT):
    """Aleta de preguerra: nace delante de la rueda, la cubre y cae hacia el estribo."""
    def f(b, out, p):
        R = r + .075; a = [(r + R * np.sin(v), zc - R * np.cos(v)) for v in np.radians(np.linspace(-8 - 60 * (.35 - nose), 95, 20))]; q = [(y1 + (r + R - y1) * (1 - s) ** 1.7 if s > 0 else r + R, zc + tail * s) for s in np.linspace(.08, 1, 14)]; strip(out, a + q, x0, x1, t, mat, crown)
    return f
def runboard(z0, z1, x0, x1, y, mat=BL): return lambda b, out, p: block(out, ((x0 + x1) / 2, y, (z0 + z1) / 2), ((x1 - x0) / 2, .012, (z1 - z0) / 2), mat)
def lampod(x, y, z, r=.095, mat=CH): return pods((x,), y, z, r, mat)
def straps(zs, mat='Interior 3 Carmine'): return [dict(f=lambda s, P, z=z: np.maximum(np.abs(P[:, 2] - z) - .016, .3 - P[:, 1]), mat=mat) for z in zs]
def sidecl(z0, z1, y0, y1, m=LV): return dict(view='side', poly=rect(z0, z1, y0, y1), r=.03, mat=m)
