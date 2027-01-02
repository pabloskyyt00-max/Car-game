"""Busca en la carrocería de cada coche dónde cabe una pegatina de patrocinador: solo sobre pintura, sin tapar tomas ni juntas gordas.
python tools/gen_ad_spots.py → data/ads.json   {coche: [z, ancho] de capó, techo, costado delantero y costado trasero; ancho 0 = no cabe}"""
import json, struct, glob, os
from multiprocessing import Pool
import numpy as np, warnings; warnings.filterwarnings("ignore")
T = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; C = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}; G = .01; K = 192 / 512
def body(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bb = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); t = T[a['componentType']]; c = C[a['type']]; st = v.get('byteStride') or t().nbytes * c
        raw = np.frombuffer(bb, np.uint8, st * (a['count'] - 1) + t().nbytes * c, o); w = np.lib.stride_tricks.as_strided(raw, (a['count'], t().nbytes * c), (st, 1)).copy(); return w.view(t).reshape(-1, c)
    m = [m for m in j['meshes'] if m['name'] == 'Body'][0]; P, A = [], []
    for p in m['primitives']:
        k = acc(p['indices']).ravel(); P.append(acc(p['attributes']['POSITION'])[k].reshape(-1, 3, 3).astype(float)); c = acc(p['attributes']['COLOR_0'])[k][:, 3].astype(float); A.append((c / (255 if c.max() > 1.5 and c.max() < 256 else 65535 if c.max() > 256 else 1)).reshape(-1, 3).mean(1))
    return np.concatenate(P), np.concatenate(A)
def view(t, a, u, v, d, sg):
    """Vista en planta: por celda de 1 cm, altura, si es pintura y cuánto mira hacia quien mira"""
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); L = np.linalg.norm(n, axis=1); n = n / np.maximum(L, 1e-12)[:, None]; m = np.clip(np.ceil(np.sqrt(L * .5) / G * 1.9).astype(int), 1, 260); out = []
    for q in np.unique(m):
        w = np.nonzero(m == q)[0]; g = (np.arange(q) + .5) / q; r, s = np.meshgrid(g, g); fl = r + s > 1; r, s = np.where(fl, 1 - r, r).ravel(), np.where(fl, 1 - s, s).ravel()
        p = t[w, None, 0] + r[None, :, None] * (t[w, 1] - t[w, 0])[:, None] + s[None, :, None] * (t[w, 2] - t[w, 0])[:, None]; out.append(np.c_[p.reshape(-1, 3), np.repeat(a[w], q * q), np.repeat(np.abs(n[w, d]), q * q)])
    p = np.concatenate(out); i = np.round(p[:, u] / G).astype(int) + 150; j = np.round(p[:, v] / G).astype(int) + 500; k = i * 1000 + j; o = np.lexsort((p[:, d] * sg, k)); k = k[o]; last = np.r_[k[1:] != k[:-1], True]
    H = np.full(500 * 1000, np.nan); PA = np.zeros(500 * 1000); N = np.zeros(500 * 1000); H[k[last]] = p[o[last], d]; PA[k[last]] = p[o[last], 3] > .9; N[k[last]] = p[o[last], 4]; H, PA, N = (x.reshape(500, 1000) for x in (H, PA, N))
    for _ in range(3):      # los triángulos muy alargados dejan celdas sueltas sin muestra, y por ahí se ve lo de detrás: valen lo que la de al lado
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
            h = np.roll(H, s, ax); w = ~np.isnan(h) & (np.isnan(H) | (h * sg > H * sg + .22)); H[w] = h[w]; PA[w] = np.roll(PA, s, ax)[w]; N[w] = np.roll(N, s, ax)[w]
    return H, PA, N
def best(V, uc, z0, z1, wmax, nmin, wmin, flat, sym=True):
    H, PA, N = V; g = 0., 0.
    for w in np.arange(wmax, wmin - .001, -.03):
        h = w * K if sym else w; a = w if sym else w * K; r = []      # en planta el ancho va en x; de costado, en z
        for zc in np.arange(z0 + h / 2, z1 - h / 2 + .001, .02):
            s = slice(int(round((uc - a / 2) / G)) + 150, int(round((uc + a / 2) / G)) + 151), slice(int(round((zc - h / 2) / G)) + 500, int(round((zc + h / 2) / G)) + 501); x = H[s]; ok = ~np.isnan(x)
            if ok.mean() < .97: continue
            if (PA[s] * (N[s] > nmin))[ok].mean() < .975: continue
            uu, vv = np.nonzero(ok); y = x[ok]; M = np.c_[uu, vv, uu ** 2, vv ** 2, np.ones(len(uu))]; e = np.abs(M @ np.linalg.lstsq(M, y, rcond=None)[0] - y); e = np.quantile(e, .985)
            if e < flat: r.append((e + abs(zc - (z0 + z1) / 2) * .01, zc))
        if r: return round(min(r)[1], 3), round(w, 3)
    return g
def one(f):
    i = os.path.basename(f)[:-4]; d = json.load(open(f'data/vehicles/{i}.json')); v = d['visual']; t, a = body(f); W, H, L = d['dimensions']; top = view(t, a, 0, 2, 1, 1); sd = view(t, a, 1, 2, 0, 1)
    zf, gf, gr, zr = v['z_front'], v['glass_front'], v['glass_rear'], v['z_rear']; hood = best(top, 0., zf + .04, gf + .02, min(1.05, W * .62), .42, .36, .012)
    hh = top[0][150 - 20:150 + 21]; tall = [z for z in np.arange(gf, zr, .02) if np.nanmedian(hh[:, int(round(z / G)) + 500]) > H * .84]; roof = best(top, 0., min(tall), max(tall), min(.90, W * .5), .75, .36, .012) if len(tall) > 8 and H > v['belt'] + .2 else (0., 0.)
    mid = (d['wheelbase_front_z'] + d['wheelbase_rear_z']) / 2 + .02; R = d['wheel_radius'] + .05; y = v['belt'] * .62; f1 = best(sd, y, d['wheelbase_front_z'] + R, mid - .255, .78, .60, .34, .016, False); f2 = best(sd, y, mid + .255, d['wheelbase_rear_z'] - R, .78, .60, .34, .016, False)
    return i, [float(x) for q in (hood, roof, f1, f2) for x in q]
if __name__ == '__main__':
    with Pool(4) as p: out = dict(p.map(one, sorted(f for f in glob.glob('assets/car/lite/*.glb') if os.path.exists(f'data/vehicles/{os.path.basename(f)[:-4]}.json')), chunksize=2))
    out['tarvos_seren_gt'] = [0.] * 8      # su carrocería viene de otro modelo, con otros ejes: no lleva pegatinas
    json.dump(out, open('data/ads.json', 'w'), separators=(',', ':')); print(len(out), [sum(v[2 * k + 1] > 0 for v in out.values()) for k in range(4)], 'sin ningún sitio:', [k for k, v in out.items() if max(v[1::2]) == 0])
    for k in ('solenne_pico', 'norrland_rask', 'dunmore_rampart', 'tarvos_seren_gt', 'hoshiro_sori'): print(k, out[k])
