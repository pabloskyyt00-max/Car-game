"""Visor rápido de las motos: trazado de rayos sencillo en CPU, para modelar mirando. mira.py <id> <salida.jpg> [vistas]"""
import sys, numpy as np
from PIL import Image
COL = {'Paint 1 Carmine': (.55, .03, .03), 'Paint 2 Carmine': (.05, .05, .055), 'Material_2': (.035, .035, .037), 'Mechanical': (.22, .22, .23), 'Hardware': (.5, .5, .51), 'Exhaust': (.42, .39, .36), 'Rim1': (.06, .06, .065), 'Rim2': (.6, .6, .6), 'Headlight': (1, 1, .95), 'Brakelight': (.7, .02, .02), 'Signallight': (.9, .4, .03), 'Glass': (.25, .3, .33), 'Interior 1': (.045, .045, .05), 'Interior 2': (.05, .05, .05), 'Interior 3 Carmine': (.25, .12, .05), 'Plate': (.85, .85, .85), 'Livery': (.8, .8, .78), 'Brake': (.6, .12, .02), 'Mirror': (.75, .8, .85), 'Dashboard': (.02, .05, .08), 'Tireside': (.03, .03, .03), 'Tiretread': (.022, .022, .022), 'Disc': (.45, .44, .43), 'Chrome': (.8, .8, .82), 'Gold': (.62, .45, .14), 'Frame': (.16, .16, .17), 'Lens': (.6, .7, .75)}
MET = {'Hardware', 'Exhaust', 'Disc', 'Chrome', 'Gold', 'Mechanical', 'Rim2', 'Mirror'}
def scene(b):
    tri, nrm, mat = [], [], []; names = []
    for node, ms in b.o.d.items():
        p = b.pivots.get(node, np.zeros(3))
        for m in ms:
            V, N, _, T = b.o.get(node, m)
            if m == 'Lens': continue
            if m not in names: names.append(m)
            tri.append((V + p)[T]); nrm.append(N[T]); mat.append(np.full(len(T), names.index(m)))
    return np.concatenate(tri), np.concatenate(nrm), np.concatenate(mat), names
def render(b, views=('lado', 'delante', 'detras'), W=900, H=600, colors=None, ss=2):
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    tri, nrm, mat, names = scene(b); g = 6.; fl = np.array([[[-g, 0, -g], [g, 0, -g], [g, 0, g]], [[-g, 0, -g], [g, 0, g], [-g, 0, g]]]); sc = rs.EmbreeScene(); TriangleMesh(sc, np.concatenate([tri, fl]).astype(np.float32)); C = np.array([(colors or {}).get(n, COL.get(n, (1, 0, 1))) for n in names] + [(.42, .42, .43)]); K = np.array([n in MET for n in names] + [False]); gl = np.array([n.startswith('Paint') or n in ('Livery', 'Glass') for n in names] + [False])
    nrm = np.concatenate([nrm, np.tile([0, 1., 0], (2, 3, 1))]); mat = np.concatenate([mat, [len(names)] * 2]); out = []
    cams = dict(lado=((5.0, .80, 0), (0, .60, 0), 16.5), izq=((-5.0, .80, 0), (0, .60, 0), 16.5), delante=((2.4, 1.15, -3.2), (0, .56, 0), 20), detras=((2.3, 1.35, 3.2), (0, .56, 0), 20), frente=((0, .9, -3.6), (0, .62, 0), 28), cola=((0, .9, 3.6), (0, .62, 0), 28), arriba=((.01, 4.2, .0), (0, .6, 0), 30), izqd=((-2.0, 1.15, -2.5), (0, .60, 0), 38), cerca=((1.5, .75, -.5), (0, .5, -.05), 42), piloto=((0, 1.42, .05), (0, .95, -.6), 70), morro=((1.0, 1.0, -1.7), (0, .75, -.45), 40), culo=((1.0, 1.0, 1.7), (0, .7, .35), 42))
    for v in views:
        e, t, fov = cams[v]; fov *= max(1, b.wb / 1.46) if v in ('lado', 'izq', 'delante', 'detras') else 1; e, t = np.array(e, float), np.array(t, float); f = t - e; f /= np.linalg.norm(f); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); w, h = W * ss, H * ss; x, y = np.meshgrid((np.arange(w) + .5) / w * 2 - 1, 1 - (np.arange(h) + .5) / h * 2); k = np.tan(np.radians(fov / 2)); D = f + (x.ravel()[:, None] * k * w / h) * r + (y.ravel()[:, None] * k) * u; D /= np.linalg.norm(D, axis=1, keepdims=True); O = np.tile(e, (len(D), 1))
        q = sc.run(O.astype(np.float32), D.astype(np.float32), output=1); id_ = q['primID']; hit = id_ >= 0; img = np.tile([.72, .76, .80], (len(D), 1)); i = id_[hit]; uu, vv = q['u'][hit][:, None], q['v'][hit][:, None]; N = nrm[i, 0] * (1 - uu - vv) + nrm[i, 1] * uu + nrm[i, 2] * vv; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); d = D[hit]; back = (N * d).sum(1) > 0; N[back] *= -1; P = O[hit] + d * q['tfar'][hit][:, None]; L = np.array([.45, .78, -.42]); L /= np.linalg.norm(L)
        sh = sc.run((P + N * .003).astype(np.float32), np.tile(L, (len(P), 1)).astype(np.float32), query='OCCLUDED') < 0; lam = np.maximum(N @ L, 0) * sh; amb = .42 + .38 * N[:, 1]; c = C[mat[i]]; R = d - 2 * (d * N).sum(1, keepdims=True) * N; sky = np.where(R[:, 1:2] > 0, .55 + .45 * R[:, 1:2], .16); fr = .04 + .5 * (1 - np.abs((d * N).sum(1))) ** 5; col = c * (amb + 1.35 * lam)[:, None]; mt = K[mat[i]]; col[mt] = c[mt] * (.25 + .95 * sky[mt] + .5 * lam[mt][:, None]); go = gl[mat[i]]; col[go] += fr[go][:, None] * sky[go] * 1.4 + (np.maximum((R @ L), 0) ** 90 * sh)[go][:, None] * .9; img[hit] = col
        img = np.clip(img, 0, 1) ** (1 / 2.0); im = Image.fromarray((img.reshape(h, w, 3) * 255).astype(np.uint8)).resize((W, H), Image.LANCZOS); out.append(im)
    n = len(out); cols = min(n, 3); S = Image.new('RGB', (W * cols, H * ((n + cols - 1) // cols)))
    for i, im in enumerate(out): S.paste(im, (W * (i % cols), H * (i // cols)))
    return S
