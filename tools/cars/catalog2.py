"""Segunda tanda del catálogo. Cada coche parte de una plataforma (proporciones y puesto de conducción coherentes) que se deforma a sus propias
medidas y recibe perfil, techo, cara, zaga, llantas, colores, motor y chasis propios. Medidas en metros; el frente es -Z."""
import copy, numpy as np
from catalog import C, BL, CH, PT, LV, CB, roof_f, arches_f, stripe, rect
W2, PAINT2 = {}, {}
GL, HW = 'Tail Bezel', 'Hardware'


def morph(b, zf, zr, fz, rz, W, belt, H, r, ws=None):
    """Deforma una plataforma por tramos: posiciones a lo largo, alturas y anchuras. Todo lo que cuelga de la carrocería la sigue."""
    q = copy.deepcopy({k: v for k, v in C[b].items() if k != 'extra'}); Wb = max(p[1] for p in q['plan']); op = 'open' in q; Hb = max(p[1] for p in q['roof'])
    wz = ws if ws is not None else fz + (q['ws'][0] - q['fz']) * (rz - fz) / (q['rz'] - q['fz'])
    Zi, Zo = [q['zf'], q['fz'], q['ws'][0], q['rz'], q['zr']], [zf, fz, wz, rz, zr]; Yi, Yo = [0, q['r'], q['belt'], Hb], [0, r, belt, H]
    def I(v, a, b_):
        if v < a[0]: return b_[0] + (v - a[0])
        if v > a[-1]: return b_[-1] + (v - a[-1])
        return float(np.interp(v, a, b_))
    Z = lambda v: I(v, Zi, Zo); Y = lambda v: v if v < 0 else I(v, Yi, Yo); k = W / Wb; X = lambda v: v * k; sr = r / q['r']
    for n in ('top', 'shoulder', 'sill', 'beltline', 'roof'):
        if q.get(n): q[n] = [(Z(a), Y(c)) for a, c in q[n]]
    q['fend'] = [(Z(a), c) for a, c in q.get('fend', [(0, .02)])]
    for n in ('plan', 'wg'): q[n] = [(Z(a), X(c)) for a, c in q[n]]
    for n in ('nose', 'tail'): q[n] = [(Y(a), c) for a, c in q[n]]
    q['crease'] = [([(Z(a), Y(c)) for a, c in p], e, w, Z(z0), Z(z1)) for p, e, w, z0, z1 in q['crease']]
    for n in ('ws', 'rs'): q[n] = (Z(q[n][0]), Y(q[n][1]), q[n][2])
    if q.get('bpillar'): q['bpillar'] = [(Z(a), s, w) for a, s, w in q['bpillar']]
    if q.get('wcut'): q['wcut'] = (Z(q['wcut'][0]), q['wcut'][1])
    view = lambda n, p, v: [(X(a), Y(c)) for a, c in p] if v in ('front', 'rear') else ([(Z(a), Y(c)) for a, c in p] if v == 'side' else [(X(a), Z(c)) for a, c in p])
    for n, dv in (('lamps', 'front'), ('fogs', 'front'), ('tails', 'rear'), ('grilles', 'front'), ('vents', 'front'), ('clad', 'front')):
        for L in q.get(n, []):
            v = L.get('view', dv)
            if 'poly' in L: L['poly'] = view(n, L['poly'], v)
            if 'circle' in L: x, y, c = L['circle']; L['circle'] = (X(x), Y(y), c)
            if 'proj' in L: L['proj'] = [(X(x), Y(y), c) for x, y, c in L['proj']]
            for d in L.get('parts', []):
                if 'poly' in d: d['poly'] = view(n, d['poly'], v)
                if 'circle' in d: x, y, c = d['circle']; d['circle'] = (X(x), Y(y), c)
            for d in L.get('drl') or []: d.pop('clip', None)
    for d in q.get('doors', []): d['poly'] = [(Z(a), Y(c)) for a, c in d['poly']]
    for n in ('hood', 'hatch', 'boot'):
        d = q.get(n)
        if not d: continue
        if isinstance(d['x'], list): d['x'] = [(Z(a) if n == 'hood' else Y(a), X(c)) for a, c in d['x']] if n == 'hood' else [(Y(a), X(c)) for a, c in d['x']]
        else: d['x'] = X(d['x'])
        if 'z1' in d: d['z1'] = Z(d['z1'])
        if n != 'hood': d['z0'] = Z(d['z0'])
        if 'y0' in d: d['y0'] = Y(d['y0'])
    if q.get('fuel'): f = q['fuel']; q['fuel'] = (Z(f[0]), Y(f[1])) + tuple(f[2:])
    q['bulge'] = [(X(a), Z(z), c, d, h) for a, z, c, d, h in q.get('bulge', [])]
    q['scoops'] = [((X(p[0]), Y(p[1]), Z(p[2])),) + tuple(o) for p, *o in q.get('scoops', [])]
    for n in ('plate_r', 'plate_f'):
        if q.get(n): q[n] = (0, Y(q[n][1]))
    q['exhaust'] = [(X(e[0]), Y(e[1])) + tuple(e[2:]) for e in q.get('exhaust', [])]
    if q.get('mirror'): q['mirror'] = dict(q['mirror'], z=Z(q['mirror']['z']), y=Y(q['mirror']['y']))
    q['handles'] = [(Z(h[0]), Y(h[1])) + tuple(h[2:]) for h in q.get('handles', [])]
    if q.get('wipers'): q['wipers'] = tuple(q['wipers'])
    for w in q.get('wings', []): w.update(x=X(w['x']), y=Y(w['y']), z=Z(w['z'])); w.pop('plate', None) if False else None
    for w in q.get('wings', []):
        if 'post' in w: w['post'] = (X(w['post'][0]), Y(w['post'][1]), Z(w['post'][2]))
    if op: q['open'] = dict(q['open'], poly=[(X(a), Z(c)) for a, c in q['open']['poly']])
    R = q['rim']
    for n in ('r', 'hub', 'boltr', 'disc', 'capr', 'gap1'):
        if n in R: R[n] *= sr
    c = q['cabin']
    for n in ('floor', 'dash_y', 'wheel_y', 'seat_y', 'cons_y'):
        if n in c: c[n] = Y(c[n])
    for n in ('z0', 'z1', 'dash_z', 'wheel_z', 'seat_z', 'pedal_z'):
        if n in c: c[n] = Z(c[n])
    c['hip'] = X(c.get('hip', .36))
    if c.get('rear'): c['rear'] = dict(c['rear'], y=Y(c['rear']['y']), z=Z(c['rear']['z']), w=X(c['rear']['w']))
    q.update(zf=zf, zr=zr, fz=fz, rz=rz, r=r, belt=belt, tw=round(W - (Wb - q['tw']), 3)); q['colors'] = {}
    return q


# --- piezas de estilo: faros, pilotos y rejillas ---------------------------------------------------------------------------
def Ls(x0, x1, y, h, rise=.05, drl=True): return dict(poly=[(x0, y), (x0 + .02, y + h * .75), ((x0 + x1) / 2, y + h + rise * .55), (x1 - .03, y + h + rise), (x1, y + h * .6 + rise), ((x0 + x1) / 2 + .04, y + rise * .3)], r=.012, depth=.05, drl=[{'in': .010, 'w': .005}] if drl else [], proj=[(x0 + (x1 - x0) * .32, y + h * .55 + rise * .28, min(.026, h * .32)), (x0 + (x1 - x0) * .62, y + h * .62 + rise * .6, min(.026, h * .32))])
def Lr(x0, x1, y0, y1, r=.012, n=2, mat=None, drl=False):
    d = dict(poly=rect(x0, x1, y0, y1), r=r, depth=.05, proj=[(x0 + (x1 - x0) * (i + .5) / n, (y0 + y1) / 2, min((y1 - y0) * .32, .034)) for i in range(n)])
    if mat: d['mat'] = mat
    if drl: d['drl'] = [{'in': .010, 'w': .005}]
    return d
def Lc(x, y, r, chrome=False, drl=False):
    d = dict(circle=(x, y, r), depth=.05, ring=.011 if chrome else .008, ringmat=CH if chrome else BL, proj=[(x, y, r * .36)])
    if chrome: d.update(mat=CH, wall=CH, ringh=.010)
    if drl: d['drl'] = [{'in': .010, 'w': .005}]
    return d
def Lw(x0, x1, y, h, up): return dict(poly=[(x0, y), (x1, y + up), (x1 - .01, y + up + h), (x0 + .05, y + h * .55)], r=.010, depth=.045, drl=[{'in': .009, 'w': .0045}], proj=[(x0 + (x1 - x0) * .5, y + up * .5 + h * .38, h * .24), (x0 + (x1 - x0) * .75, y + up * .75 + h * .46, h * .26)])
def Fc(x, y, r=.036): return dict(circle=(x, y, r), depth=.04, ring=.007, ringmat=BL, proj=[(x, y, r * .6)])
def Fi(x0, x1, y0, y1): return dict(poly=rect(x0, x1, y0, y1), r=.010, depth=.02, mat='Signallight', lens='Lens')
def Tr(xs, y, r=.055, halo=True): return [dict(circle=(x, y, r), depth=.03, ring=.008, ringmat=BL, parts=[{'in': r * .30, 'w': r * .20, 'd': .006}] if halo else [dict(circle=(x, y, r * .8), d=.005)]) for x in xs]
def Tb(x1, y, h, drop=.0): return [dict(poly=[(-.1, y), (-.1, y + h), (x1 - .06, y + h), (x1, y + h * .4 - drop), (x1 - .05, y - drop), (x1 - .2, y)], r=.008, depth=.025, parts=[{'in': h * .30, 'w': h * .17, 'd': .006}])]
def Tq(x0, x1, y0, y1, n=1): return [dict(poly=rect(x0 + (x1 - x0) * i / n + .004 * (i > 0), x0 + (x1 - x0) * (i + 1) / n - .004, y0, y1), r=.012, depth=.03, parts=[{'in': .014, 'w': .009, 'd': .006}]) for i in range(n)]
def Tl(x0, x1, y0, y1): m = y0 + (y1 - y0) * .55; return [dict(poly=[(x0, m), (x0 + .02, y1), (x1 - .05, y1), (x1, m), (x1 - .02, y0), (x1 - .10, y0), (x1 - .13, m)], r=.012, depth=.03, parts=[{'in': .013, 'w': .007, 'd': .006}])]
def G(x, y0, y1, ang=0, pitch=.03, w=.004, mat=None, k=.0, ring=None, r=.02, d=.06, x0=-.1):
    g = dict(poly=[(x0, y0), (x0, y1), (x - max(k, 0), y1), (x, (y0 + y1) / 2 if k else y1 - .001), (x - max(-k, 0) - abs(k) * .4, y0)], r=r, depth=d, bars=[(ang, pitch, w)] if np.isscalar(ang) else [(a, pitch, w) for a in ang], bard=.018)
    if mat: g['barmat'] = mat
    if ring: g.update(ring=.011, ringmat=ring, ringh=.006)
    return g
def Gs(x0, x1, y0, y1, slope=.05, ang=90, pitch=.05): return dict(poly=[(x0, y0), (x0 + .02, y1 - slope), (x1 - .02, y1), (x1, y0 + (y1 - y0) * .5), (x1 - .05, y0)], r=.018, depth=.06, bars=[(ang, pitch, .004)], bard=.025)
def V(view, poly, **k): return dict(view=view, poly=poly, r=k.pop('r', .015), depth=k.pop('depth', .05), **k)
RD = lambda x, y, m=BL: dict(view='rear', poly=[(-.1, 0), (-.1, y), (x - .06, y), (x, y - .08), (x + .02, 0)], r=.02, mat=m)
def rim(r, w, n, style, **k): d = dict(r=r, w=w, n=n, style=style, w0=.028, w1=.018, dish=.03, hub=.062, mat='Rim1', disc=r * .74); d.update(k); return d
def kill(*n): return {k: [] for k in n}


# --- fichas ------------------------------------------------------------------------------------------------------------------
def curve(T, rT, P, rP, red, idle, kind):
    """Curva de par que pasa por el par máximo T (Nm a rT) y la potencia P (CV a rP)."""
    p = P * 7023.5 / rP
    if kind == 'ev':      # par constante y luego potencia constante (hipérbola), con caída suave arriba
        k = np.linspace(rP, red, 9); return [(300, T), (rT, T)] + [(int(round(v, -1)), round(p * rP / v * (1 - .10 * ((v - rP) / (red - rP)) ** 2))) for v in k] + [(int(red * 1.04), round(p * rP / red * .6))]
    lo = dict(na=.62, turbo=.46, diesel=.50, clasico=.70)[kind]; pts = [(idle, T * lo), (idle + (rT - idle) * .35, T * (lo + (1 - lo) * (.55 if kind in ('na', 'clasico') else .72))), (idle + (rT - idle) * .72, T * .965 if kind != 'turbo' else T * .99), (rT, T)]
    if rP > rT * 1.25: pts += [(rT + (rP - rT) * .5, max(p, T * .5) + (T - p) * (.62 if kind != 'turbo' else .72))]
    pts += [(rP, p)]
    if red > rP * 1.02: pts += [(red, p * (rP / red) ** 1.6)]
    return [(int(round(a, -1)), round(b)) for a, b in pts + [(red * 1.045, p * .70)]]
def gears(n, red, r, vmax, v1):
    """Marchas progresivas entre v1 (km/h en primera al corte) y vmax."""
    k = red / 9.5493 * r * 3.6; g1, gn = k / v1, k / vmax; t = np.linspace(0, 1, n) if n > 1 else np.zeros(1); q = g1 * (gn / g1) ** (t ** .86); fd = max(2.6, min(4.6, round(gn / .82, 2))) if n > 1 else round(gn, 2); return [round(float(v / fd), 3) for v in q], fd
def N(i, base, dims, style, paint, tone=1.0, **s):
    q = morph(base, **dims); col = style.pop('colors', {}); rem = style.pop('rm', ()); cab = style.pop('cabin', {}); wm = style.pop('wmod', None); cr = style.pop('cabrm', ())
    for n in cr: q['cabin'].pop(n, None)
    for w in q.get('wings', []) if wm else (): w.update(wm)
    for n in rem: q.pop(n, None)
    q.update(style); q['colors'] = col; q['cabin'].update(cab); C[i] = q; PAINT2[i] = paint
    T, rT, P, rP, red, idle, kind = s.pop('eng'); n, vmax, v1 = s.pop('box'); H = dims['H']; dr = s['drv']; g, fd = gears(n, red, dims['r'], vmax, v1)
    d = dict(idle=idle, red=red, lim=red + (300 if red < 7500 else 200), ie=round(.035 + T * .00023, 3), tq=curve(T, rT, P, rP, red, idle, kind), gears=g, fd=fd, shift=.16, clutch=round(T * 1.5 + 90), diff=(45, .34, .20) if dr == 'RWD' else ((40, .22, .08) if dr == 'FWD' else (60, .32, .18)), ff=1.8, fr=1.9,
        arb=dict(RWD=(.42, .20), FWD=(.36, .32), AWD=(.38, .25))[dr], cg=round(H * .355, 3), brk=1.36, cda=round(dims['W'] * 2 * H * .82 * .33, 2), cl=(.0, .03), ty='deportivo', grip=(1, 1.03 if dr == 'RWD' else 1), lock=36, turns=440)
    if dr == 'AWD': d['split'] = .42
    if kind == 'turbo': d['turbo'] = (.45, .35)
    if kind == 'diesel': d['turbo'] = (.40, .30)
    if kind == 'ev': d.update(shift=.05, ie=.05, diff=(60, .40, .30))
    d.update(s); d['tone'] = tone; W2[i] = d

exec(open(__file__.replace('catalog2', 'models2')).read())
