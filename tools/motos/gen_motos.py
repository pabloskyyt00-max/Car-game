"""Genera las motos: modelos.py -> assets/car/moto/<id>.glb + .json (medidas para la ficha). gen_motos.py [ids] · VER=salida.jpg para solo mirar"""
import sys, os, json, time
from chasis import *; from datos import W as DATA; import modelos2 as modelos, mira
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = ROOT + '/assets/car/moto'
ERR = dict(Body=.0011, Fork=.0009, ForkLow=.0009, Swing=.0009, RimF=.0006, RimR=.0006, DiscF=.0004, DiscR=.0004, TyreF=0, TyreR=0, Stand=.0011)


def make(i):
    q = DATA[i]; g = q['g']; m = modelos.M[i]; b = B(i, *g, **m.get('k', {})); m['f'](b); o = b.o
    piv = dict(Fork=b.H, ForkLow=b.F, Swing=b.SP, TyreF=b.F, RimF=b.F, DiscF=b.F, TyreR=b.R, RimR=b.R, DiscR=b.R); b.pivots = {}; b.c = {}
    for n, p in piv.items():
        if n in ('Fork', 'ForkLow', 'Swing') and n in o.d:
            for mt in o.d[n]: o.d[n][mt] = [(V - p, N, U, T) for V, N, U, T in o.d[n][mt]]
        b.pivots[n] = np.array(p, float)
    if 'DiscR' not in o.d: o.add('DiscR', HW, np.zeros((3, 3)) + [[0, .01, 0], [0, 0, .01], [0, 0, 0]], np.tile([1., 0, 0], (3, 1)), [[0, 1, 2]])
    if 'DiscF' not in o.d: o.add('DiscF', HW, np.zeros((3, 3)) + [[0, .01, 0], [0, 0, .01], [0, 0, 0]], np.tile([1., 0, 0], (3, 1)), [[0, 1, 2]])
    if os.environ.get('VER'):
        import re; P_ = [[float(v) for v in x.split(',')] for x in re.findall(r'metalizado|\["[^"]+", Color\(([^)]+)\)', open(ROOT + '/vehicle/car_visual.gd').read()) if x]; cl = m.get('colors', {}); L_ = {'Paint 1 Carmine': P_[m.get('paint', 0)]}; [L_.__setitem__(k, cl[n]) for k, n in (('Livery', 'livery'), ('Rim1', 'rim'), ('Rim2', 'rim2'), ('Brake', 'caliper'), ('Interior 3 Carmine', 'accent')) if n in cl]; m['ver'] = L_
        S = mira.render(b, os.environ.get('VISTAS', 'lado,delante,detras').split(','), int(os.environ.get('AN', 760)), int(os.environ.get('AL', 520)), m.get('ver')); S.save(os.environ['VER'].replace('%', i), quality=88); return
    t = time.time(); n0 = sum(len(q[3]) for ms in o.d.values() for l in ms.values() for q in l); o.simplify(lambda k: .0016 if b.k.get('knob') and k in ('TyreF', 'TyreR') else ERR.get(k, 0)); ao = parts.bake_ao(b, o); os.makedirs(OUT, exist_ok=True); n, sz = parts.write_glb(f'{OUT}/{i}.glb', b, o, ao, b.uv2)
    A_ = np.concatenate([o.get(nd, mt)[0] + b.pivots.get(nd, np.zeros(3)) for nd, ms in o.d.items() if nd != 'Stand' for mt in ms]); lo, hi = A_.min(0), A_.max(0); M = b.meta
    meta = dict(size=[float(2 * abs(b.grip[0]) + .16), float(hi[1]), float(hi[2] - lo[2])], zf=float(lo[2]), zr=float(hi[2]), lamp=[float(v) for v in b.lamp], tail=[float(v) for v in b.tail], dash=M['dash'], dash_node=M.get('dash_node', 'Fork'), dash_type=M['dash_kind'], seat=[float(v) for v in m['seat']], grip=[float(v) for v in b.grip], peg=b.peg, eye=[0, float(m['eye'][0]), float(m['eye'][1])], belt=float(m['seat'][0]), colors=m.get('colors', {}), paint=m.get('paint', 0),
        piv={k: [float(x) for x in v] for k, v in b.pivots.items() if k in ('Fork', 'ForkLow', 'Swing')}, rake=float(np.degrees(b.a)), stand=M.get('stand', 0.), lean=float(m.get('lean', 30)), knee=float(m.get('knee', 0)), mir=M.get('mir'))
    json.dump(meta, open(f'{OUT}/{i}.json', 'w')); print(f'{i}: {n0} -> {n} triángulos, {sz / 1e6:.1f} MB, {time.time() - t:.0f} s', flush=True)


if __name__ == '__main__':
    L = sys.argv[1:] or list(modelos.M); n = int(os.environ.get('NP', 1))
    if n > 1:
        from multiprocessing import Pool
        with Pool(n, maxtasksperchild=3) as p: p.map(make, L, 1)
    else:
        for i in L: make(i)
