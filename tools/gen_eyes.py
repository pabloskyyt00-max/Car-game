"""Ajusta los ojos del piloto de cada coche para que vea la carretera por el parabrisas: tools/cars/eyes.json {id: [dy, dz]}.
Lanza rayos contra el modelo y busca el menor desplazamiento que deja libre de -2 a +4 grados. Uso: gen_eyes.py [id ...] (después, gen_specs.py)"""
import json, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from multiprocessing import Pool
from gen_lite import read
OUT = R + '/tools/cars/eyes.json'; A = np.arange(-12, 12.1, 1.)
SKIP = ('Wipers', 'PedalAccel', 'PedalBrake', 'SteeringWheel')


def hits(V, P, d, far):
    e1, e2 = V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]; p = np.cross(d, e2); det = (e1 * p).sum(1); g = np.abs(det) > 1e-12; i = np.where(g, 1 / np.where(g, det, 1), 0)
    t = P - V[:, 0]; u = (t * p).sum(1) * i; w = np.cross(t, e1); v = (w @ d) * i; s = (e2 * w).sum(1) * i; return bool((g & (u >= 0) & (v >= 0) & (u + v <= 1) & (s > -.0) & (s < far)).any())


def eyes(k):
    d = json.load(open(R + '/data/vehicles/%s.json' % k)); old = json.load(open(OUT)).get(k, [0, 0]) if os.path.exists(OUT) else [0, 0]
    o = np.array(d['cameras']['cockpit'], float) - [0, old[0], old[1]]; tr = []; wh = []
    for node, parts in read(R + '/assets/car/gen/%s.glb' % k).items():
        for q in parts:
            T = [x for x in q if getattr(x, 'dtype', None) is not None and x.dtype.kind in 'iu'][0].reshape(-1, 3); V = q[1][T]
            if node == 'SteeringWheel': wh.append(q[1])
            if node in SKIP or q[0] in ('Glass', 'Lens', 'Mirror'): continue
            tr.append(V[(V[:, :, 0].min(1) < o[0] + .02) & (V[:, :, 0].max(1) > o[0] - .02)])
    V = np.concatenate(tr); wz = np.concatenate(wh)[:, 2].max(); best = None
    for dz in (0, -.05, -.10, -.15, -.20):
        if dz and o[2] + dz - wz < .30: break
        for dy in np.arange(-.12, .321, .02):
            P = o + [0, dy, dz]
            if P[1] > max(o[1] + .02, (9 if d['visual'].get('open') else d['dimensions'][1]) - .115): break      # sin sacar la cabeza por el techo
            if (abs(dy) > .001 or dz) and (hits(V, P, np.array([0, 1., 0]), .075) or hits(V, P, np.array([0, 0, 1.]), .05)): continue
            ok = np.array([not hits(V, P, np.array([0, np.sin(a), -np.cos(a)]), 3.) for a in np.radians(A)]); z = np.flatnonzero(ok)
            if len(z) == 0: continue
            run = max(np.split(z, np.flatnonzero(np.diff(z) > 1) + 1), key=lambda r: min(3, -A[r[0]]) + min(5, A[r[-1]]) if len(r) else -99); lo, hi = A[run[0]], A[run[-1]]
            sc = min(0, -2 - lo) * 1.0 + min(0, hi - 4) * 1.0 - abs(dy) * 6 - abs(dz) * 5
            if best is None or sc > best[0]: best = (sc, round(float(dy), 3), dz, float(lo), float(hi))
    return k, best


if __name__ == '__main__':
    ids = sys.argv[1:] or [f[:-5] for f in sorted(os.listdir(R + '/data/vehicles')) if 'seren_gt' not in f]
    E = json.load(open(OUT)) if os.path.exists(OUT) else {}
    with Pool(4) as p:
        for k, b in p.imap(eyes, ids):
            if b is None: print(k, 'SIN VISTA'); continue
            E[k] = [b[1], b[2]]
            if b[1] or b[2] or b[3] > -1 or b[4] < 4: print('%-22s dy %+.2f dz %+.2f · ve de %+.0f° a %+.0f°' % (k, *b[1:]))
            if not (b[1] or b[2]): E.pop(k)
    json.dump(E, open(OUT, 'w'), indent=0, sort_keys=True)
