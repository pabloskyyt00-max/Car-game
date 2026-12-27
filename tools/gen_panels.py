"""Contorno de cada panel de carrocería (puertas, capó, portón, parachoques) para el taller: data/panels.json.
Lo usan el sombreador que rompe, quita y pinta los paneles por separado y el código que sabe qué panel se ha tocado."""
import json, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from skimage.measure import find_contours
from shapely.geometry import Polygon
from shape import *; from body import Body; import catalog3; from catalog import C
from gen_lite import read


def outline(f, u0, u1, v0, v1, nmax, h=.006):
    """Polígono simplificado de la zona f(u, v) < 0"""
    u = np.arange(u0, u1, h); v = np.arange(v0, v1, h); U, V = np.meshgrid(u, v, indexing='ij'); F = f(U.ravel(), V.ravel()).reshape(U.shape); F[0], F[-1], F[:, 0], F[:, -1] = .1, .1, .1, .1
    L = find_contours(F, 0.0)
    if not L: return []
    p = max(L, key=lambda q: Polygon(q).area if len(q) > 3 else 0); P = Polygon(np.stack([u0 + p[:, 0] * h, v0 + p[:, 1] * h], 1)); t = .002
    while True:
        q = list(P.simplify(t).exterior.coords)[:-1]
        if len(q) <= nmax: return [round(float(x), 3) for a in q for x in a]
        t *= 1.25


def panels(cid):
    c0 = C[cid]; b = Body(c0); c = b.c; W = b.W; out = {}; ds = []
    for d in c['doors']:
        f = poly_sdf(d['poly'], d.get('r', .07)); p = np.array(d['poly'])
        ds.append(outline(lambda z, y: smax(f(z, y), y - b.beltl(z) - d.get('up', .004), .01), p[:, 0].min() - .05, p[:, 0].max() + .05, p[:, 1].min() - .05, p[:, 1].max() + .15, 14))
    out['d'] = [d for d in sorted(ds, key=lambda q: min(q[::2])) if d]
    if c['hood']:
        H = c['hood']; hx = Curve(H['x'], .06); g = lambda x, z: many(H.get('k', .09), np.abs(x) - hx(z), b.zf + H['z0'] + H.get('bow', .30) * (x / W) ** 2 - z, z - H['z1'])
        q = outline(g, -.02, W, b.zf - .05, H['z1'] + .05, 12); out['h'] = q; zs = np.linspace(b.zf + H['z0'] + .03, H['z1'], 6); out['hy'] = round(float(min(b.top(zs) - .13)), 3)
    if c['boot']: B = c['boot']; out['b'] = dict(x=round(B['x'], 3), z=round(B['z0'], 3), y=round(B['y0'], 3))
    if c['hatch']:
        B = c['hatch']; hx = Curve(B['x'], .05)
        V = np.concatenate([q[1] for q in read(R + '/assets/car/gen/%s.glb' % cid)['Body'] if q[0] == 'Paint 1 Carmine'])
        k = (many(.07, np.abs(V[:, 0]) - hx(V[:, 1]), b.gterms(V)[2] + B.get('top', .015), B['y0'] - V[:, 1]) < -.004) & (V[:, 2] > B['z0']); V = V[k]
        if len(V): yt = float(V[:, 1].max()); out['t'] = outline(lambda x, y: many(.07, np.abs(x) - hx(y), B['y0'] - y, y - yt - .01), -.02, W, B['y0'] - .1, yt + .06, 12); out['tz'] = round(float(V[:, 2].min()) - .01, 3); out['ty'] = round(yt + .02, 3)
    if 'b' not in out and not out.get('t'):      # sin tapa trasera dibujada: la del motor en los centrales y la trampilla en las camionetas
        mid = json.load(open(R + '/data/vehicles/%s.json' % cid))['visual'].get('engine_z', -1) > 0
        out['b'] = dict(x=round(W * .60, 3), z=round(c['rs'][0] - .55, 3), y=round(c['belt'] - .02, 3)) if mid else dict(x=round(W * .86, 3), z=round(float(b.zr) - .16, 3), y=round(c['belt'] * .62, 3))
    lamps = c['lamps']; ly = min((l['circle'][1] - l['circle'][2] if 'circle' in l else min(p[1] for p in l['poly'])) for l in lamps) if lamps else c['belt'] * .6
    tl = c['tails']; ty = min((l['circle'][1] - l['circle'][2] if 'circle' in l else min(p[1] for p in l['poly'])) for l in tl) if tl else c['belt'] * .7
    out['fb'] = [round(c['fz'] - c['r'] * 1.02, 3), round(float(np.clip(ly - .02, .34, c['belt'] - .08)), 3)]; out['rb'] = [round(c['rz'] + c['r'] * 1.02, 3), round(float(np.clip(ty - .03, .36, c['belt'] - .08)), 3)]
    zs = np.linspace(b.zf, b.zr, 9); out['belt'] = [round(float(v), 3) for v in b.beltl(zs)]; out['bz'] = [round(float(b.zf), 3), round(float(b.zr), 3)]; out['W'] = round(float(W), 3)
    out['ws'] = [round(float(v), 3) for v in c['ws'][:2]]; out['open'] = bool(c.get('open')); out['free'] = list(c.get('free', ()))
    m = c.get('mirror') or {}; out['mir'] = [round(float(m.get('z', -.5)), 3), round(float(m.get('y', .95)), 3)] if m else []
    q = c['cabin']; r = q.get('rear') or {}; s = q.get('driver', -1)      # habitáculo: asientos y salpicadero, para poder quitarlos
    out['cab'] = [round(float(v), 3) for v in (q.get('hip', .36), q.get('seat_w', .25) + .05, q['seat_z'] - .36, q['seat_z'] + .62, q['floor'] + .035, q['dash_z'] + .10, q['dash_y'] - .36, (r['z'] - .30) if r else 9, s, float(bool(q.get('single'))))]
    return out


if __name__ == '__main__':
    P = {}
    for f in sorted(os.listdir(R + '/data/vehicles')):
        d = json.load(open(R + '/data/vehicles/' + f)); i = d['id']
        if i in C: P[i] = panels(i)
        else:      # Seren GT: modelo propio, medido sobre sus piezas
            P[i] = dict(d=[[-.95, .30, -.99, .55, -.90, .80, -.62, .93, .40, .95, .62, .80, .67, .55, .45, .22, .30, .17, -.80, .17]], h=[0, -2.02, .50, -1.95, .62, -1.50, .60, -1.19, 0, -1.17], hy=.55, fb=[-1.80, .50], rb=[1.75, .55], belt=[.72, .74, .80, .90, .93, .95, .95, .93, .88], bz=[-2.42, 2.3], W=1.04, ws=[-1.0, .88], open=False, free=[], mir=[-.43, .98], cab=[0, .30, -.62, .42, .17, -.93, .35, 9, 0, 0])
        print(i, len(P[i]['d']), 'puertas', 'capó' if P[i].get('h') else '-', 'maletero' if 'b' in P[i] else 'portón' if P[i].get('t') else '-', 'motor', 'delante' if d['visual'].get('engine_z', -1) < 0 else 'detrás', d['visual'].get('engine_z'))
    json.dump(P, open(R + '/data/panels.json', 'w'), separators=(',', ':'))
