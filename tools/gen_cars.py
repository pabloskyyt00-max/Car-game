"""Genera los modelos 3D del catálogo. Uso: python tools/gen_cars.py [id ...] (sin argumentos, todos)."""
import sys, os, time, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cars'))
import numpy as np
from shape import *; from body import Body, BLACK; import parts; import catalog3; from catalog import C
OUT = os.environ.get('CARS_OUT', os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets/car/gen'))
def make(cid):
    t = time.time(); c = C[cid]; out = Out(); b = Body(c); b.pivots = {}; b.cid = cid; b.column = (0, 0, 1); uv2 = {}; b.build(out); t1 = time.time()
    parts.interior(b, out); parts.mirrors(b, out); parts.wipers(b, out); parts.wheels(b, out, uv2)
    for (x, y, r, *o) in b.c['exhaust']:
        p = b.hit((x, y, 4), (0, 0, -1), 3, 900); parts.tube(out, 'Body', 'Exhaust', x, y, (p[2] if p is not None else c['zr']) + (o[0] if o else .02), r, mirror=x > .01)
    for w in b.c.get('wings', []): parts.wing(out, w)
    if b.c['plate_r']: parts.plate(b, out, b.c['plate_r'][1], 0, 1)
    if b.c['plate_f']: parts.plate(b, out, b.c['plate_f'][1], 0, -1)
    for (z, y, *o) in b.c['handles']:
        p = b.hit((1.4, y, z), (-1, 0, 0)); L = o[0] if o else .085
        solid(out, 'Body', lambda P: smax(capsule(P * [1, 1, 1], (p[0] + .012, y, z - L), (p[0] + .012, y, z + L), .013), .0 - (P[:, 0] - p[0] + .02), .01), [p[0] - .04, y - .04, z - L - .04], [p[0] + .05, y + .04, z + L + .04], .011, o[1] if len(o) > 1 else 'Paint 1 Carmine', True, 1)
    if b.c.get('extra'): b.c['extra'](b, out, parts)
    n0 = sum(len(t[3]) for ms in out.d.values() for l in ms.values() for t in l); out.simplify(lambda k: dict(Body=.0012, Interior=.0025, SteeringWheel=.0008, Rim=.0005, Wipers=.0012, PedalAccel=.001, PedalBrake=.001).get(k, 0)); print('  triángulos antes de simplificar', n0)
    t2 = time.time(); ao = parts.bake_ao(b, out); os.makedirs(OUT, exist_ok=True); n, sz = parts.write_glb(f'{OUT}/{cid}.glb', b, out, ao, uv2)
    c = b.c; q = c['cabin']; H = lambda x, y: b.hit((x, y, -4), (0, 0, 1), 4, 900)
    L = (c['lamps'] or [dict(circle=(*c.get('lampat', (.25, c['belt'] * .6)), .05))])[0]; lx, ly = (L['circle'][:2] if 'circle' in L else np.mean(L['poly'], 0)); p = H(lx, ly); D = q.get('driver', -1) * q.get('hip', .36); ys = np.concatenate([out.get('Body', m)[0] for m in out.d['Body']])
    meta = dict(fz=c['fz'], rz=c['rz'], r=c['r'], tw=c['tw'], lamp=[float(lx), float(ly), float(p[2]) if p is not None else c['zf'] + .1], tail=[0, float(np.mean([np.mean(t['poly'], 0)[1] if 'poly' in t else t['circle'][1] for t in c['tails']])), c['zr']], column=[float(v) for v in b.column], hub=[float(v) for v in b.pivots['SteeringWheel']],
        dash=q.get('dash_pos', [D, q['dash_y'] + .0, q['dash_z'] + .032, -10]), dashtype=q.get('style', 'modern'), size=[2 * c.get('wide', b.W), float(ys[:, 1].max()), float(ys[:, 2].max() - ys[:, 2].min())], zf=float(ys[:, 2].min()), zr=float(ys[:, 2].max()), belt=c['belt'], ws=c['ws'][0], rs=c['rs'][0], open=bool(c['open']), driver=q.get('driver', -1), hip=q.get('hip', .36), seat=[q['seat_y'], q['seat_z']],
        colors=c.get('colors', {}), free=list(c.get('free', ())))
    json.dump(meta, open(f'{OUT}/{cid}.json', 'w'))
    if os.environ.get('DET'): print({k: {m: len(out.get(k, m)[3]) for m in v} for k, v in out.d.items()})
    print(f'{cid}: {n} triángulos, {sz/1e6:.1f} MB · carrocería {t1-t:.0f} s, piezas {t2-t1:.0f} s, oclusión {time.time()-t2:.0f} s', flush=True)
def safe(i):
    try: make(i)
    except Exception as e: import traceback; print('FALLO', i, traceback.format_exc()[-500:], flush=True)


if __name__ == '__main__':
    L = sys.argv[1:] or list(C); n = int(os.environ.get('NP', 1))
    if n > 1:
        from multiprocessing import Pool
        with Pool(n, maxtasksperchild=4) as p: p.map(safe, L, 1)
    else:
        for i in L: make(i)
