"""Caja de herramientas de las casas: muros con huecos, forjados, tejados, mallas en cuadrícula, choques y la luz cocida (oclusión, lámparas y ventanas con rebotes)."""
import json, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from shape import *; import parts
from gen_shop import Eng, rot, at, ring, I3
X, Y, Z = np.eye(3)
LOTS = json.load(open(R + '/data/world/solares.json'))


class Casa:
    """Coordenadas de la casa: x a lo ancho, la calle en -Z, la fachada en z = 0 y el suelo de la planta baja en y = 0."""
    def __init__(s, id, name, price, W, D, dy):
        s.id, s.name, s.price, s.W, s.D, s.dy = id, name, price, W, D, dy; s.e = Eng(); s.col = []; s.lamps = []; s.doors = []; s.gates = []; s.bays = []; s.spots = {}; s.extras = {}; s.lights = []; s.rooms = []; s.furn = []
        L = LOTS[id]; s.H = np.array(L['h'], float); s.H[s.H < -90] = -1.; s.x0, s.z0 = L['x0'], L['z0']; s.lot = L

    # --- terreno del solar -----------------------------------------------------------------------------------------------
    def ground(s, x, z):      # altura del terreno respecto al suelo de la casa
        from scipy.ndimage import map_coordinates
        return map_coordinates(s.H, [np.ravel(z) - s.z0, np.ravel(x) - s.x0], order=1, mode='nearest').reshape(np.shape(x)) - s.dy

    # --- piezas ------------------------------------------------------------------------------------------------------------
    def quad(s, node, mat, o, u, v, step=.6):
        """Paño plano en cuadrícula: esquina o y lados u, v; mira hacia u × v"""
        o, u, v = (np.array(q, float) for q in (o, u, v)); lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        if lu < 1e-4 or lv < 1e-4: return
        a, b = max(1, int(np.ceil(lu / step))), max(1, int(np.ceil(lv / step))); i, j = np.meshgrid(np.linspace(0, 1, a + 1), np.linspace(0, 1, b + 1), indexing='ij'); n = np.cross(u, v); n /= np.linalg.norm(n)
        V = o + i.ravel()[:, None] * u + j.ravel()[:, None] * v; k = (np.arange(a)[:, None] * (b + 1) + np.arange(b)[None]).ravel(); T = np.concatenate([np.stack([k, k + b + 1, k + b + 2], 1), np.stack([k, k + b + 2, k + 1], 1)])
        s.e.out.add(node, mat, V, np.tile(n, (len(V), 1)), T, np.stack([i.ravel() * lu, j.ravel() * lv], 1))
    def box(s, node, mat, lo, hi, step=9., skip='', solid=False):
        lo, hi = np.minimum(lo, hi).astype(float), np.maximum(lo, hi).astype(float); d = hi - lo
        for ax, q in enumerate('xyz'):
            u, v = np.eye(3)[(ax + 1) % 3] * d, np.eye(3)[(ax + 2) % 3] * d
            if '+' + q not in skip: s.quad(node, mat, lo + np.eye(3)[ax] * d, u, v, step)
            if '-' + q not in skip: s.quad(node, mat, lo, v, u, step)
        if solid: s.solid(lo, hi)
    def solid(s, lo, hi): lo, hi = np.minimum(lo, hi), np.maximum(lo, hi); s.col.append([round(float(v), 3) for v in np.r_[(lo + hi) / 2, (hi - lo) / 2, 0, 0]])
    def ramp(s, a, b, w, t=.3):
        """Choque inclinado entre dos puntos (centro de cada borde), de ancho w"""
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); yaw = np.arctan2(-d[0], -d[2]); p = np.arcsin(d[1] / L); f = d / L; up = np.cross(np.cross(f, Y), f); up /= np.linalg.norm(up); c = (a + b) / 2 - up * t / 2
        s.col.append([round(float(v), 4) for v in np.r_[c, w / 2, t / 2, L / 2, yaw, p]])

    def wall(s, ax, c, a, b, y0, y1, mats, t=.2, holes=(), step=.45, nodes=('in', 'in'), col=True):
        """Muro a lo largo de x (ax='x', en z = c) o de z (ax='z', en x = c). mats: (cara que mira hacia -, cara que mira hacia +). holes: (desde, hasta, y0, y1, qué)"""
        along = X if ax == 'x' else Z; nrm = Z if ax == 'x' else X; base = nrm * c; hs = sorted(holes); ss = sorted({a, b, *[q for h in hs for q in h[:2]]}); jam = lambda k: mats[1] if nodes[1] == 'in' else mats[0]
        for l, r in zip(ss[:-1], ss[1:]):
            if r - l < 1e-4: continue
            m = (l + r) / 2; H = sorted([h for h in hs if h[0] < m < h[1]], key=lambda h: h[2]); ys = [y0]
            for h in H: ys += [h[2], h[3]]
            ys.append(y1)
            for k in range(0, len(ys), 2):
                p, q = ys[k], ys[k + 1]
                if q - p < 1e-3: continue
                for sg, mt, nd in ((-1, mats[0], nodes[0]), (1, mats[1], nodes[1])):
                    if mt is None: continue
                    o = base + nrm * sg * t / 2 + along * l + Y * p; u, v = along * (r - l), Y * (q - p)
                    if np.dot(np.cross(u, v), nrm) * sg < 0: u, v = v, u
                    s.quad(nd, mt, o, u, v, step if nd == 'in' else 3.)
                if col: s.solid(base + along * l + Y * p - nrm * t / 2, base + along * r + Y * q + nrm * t / 2)
        for h in hs:      # el canto del hueco
            m = jam(0); nd = 'in' if 'in' in nodes else 'out'
            for q, sg in ((h[0], 1), (h[1], -1)):
                u, v = nrm * t, Y * (h[3] - h[2]); o = base + along * q + Y * h[2] - nrm * t / 2
                if np.dot(np.cross(u, v), along) * sg < 0: u, v = v, u
                s.quad(nd, m, o, u, v, .5)
            for q, sg in ((h[2], 1), (h[3], -1)):
                if q <= y0 + .01 or q >= y1 - .01: continue
                u, v = nrm * t, along * (h[1] - h[0]); o = base + along * h[0] + Y * q - nrm * t / 2
                if np.dot(np.cross(u, v), Y) * sg < 0: u, v = v, u
                s.quad(nd, m, o, u, v, .5)
            if h[4] in ('win', 'glass'): s.window(ax, c, *h[:4], big=h[4] == 'glass', bars=h[5] if len(h) > 5 else None, fr=h[6] if len(h) > 6 else 'HFrame')
            if h[4] == 'gate': s.gates.append([round(float(v), 3) for v in (h[0], h[1], h[2], h[3], c)])
            if h[4] in ('front', 'inner'): s.door(ax, c, *h[:4], h[4])
    def window(s, ax, c, a, b, y0, y1, big=False, bars=None, fr='HFrame'):
        along = X if ax == 'x' else Z; nrm = Z if ax == 'x' else X; f = .045 if not big else .035; P = lambda u, y, w=0: along * u + Y * y + nrm * (c + w); H = lambda du, dy, dn: np.abs(along * du + Y * dy + nrm * dn)
        nx, ny = bars or (max(1, round((b - a) / (1.1 if not big else 1.6))), 1)
        for u in np.linspace(a, b, nx + 1): u = np.clip(u, a + f / 2, b - f / 2); s.e.blk('out', P(u, (y0 + y1) / 2), H(f / 2, (y1 - y0) / 2, .035), fr, .004)
        for y in np.linspace(y0, y1, ny + 1): y = np.clip(y, y0 + f / 2, y1 - f / 2); s.e.blk('out', P((a + b) / 2, y), H((b - a) / 2, f / 2, .034), fr, .004)
        s.quad('glass', 'HGlass', P(a, y0), along * (b - a), Y * (y1 - y0), 9.); s.solid(P(a, y0, -.03), P(b, y1, .03))
        s.wins = getattr(s, 'wins', []) + [(P(a, y0), along * (b - a), Y * (y1 - y0))]
        if not big: s.e.blk('out', P((a + b) / 2, y0 - .02, 0), H((b - a) / 2 + .06, .02, .15), 'HSill', .008)
    def door(s, ax, c, a, b, y0, y1, kind):
        """Hoja con bisagra en «a»: la mueve el juego. Aquí se apunta y se hace el cerco."""
        along = X if ax == 'x' else Z; nrm = Z if ax == 'x' else X; P = lambda u, y, w=0: along * u + Y * y + nrm * (c + w); H = lambda du, dy, dn: np.abs(along * du + Y * dy + nrm * dn); m = 'HWood2' if kind == 'inner' else 'HFrame'
        for u in (a + .025, b - .025): s.e.blk('mob', P(u, (y0 + y1) / 2), H(.03, (y1 - y0) / 2, .115), m, .006)
        s.e.blk('mob', P((a + b) / 2, y1 - .025), H((b - a) / 2, .03, .115), m, .006); s.doors.append(dict(at=[round(float(v), 3) for v in P(a + .05, y0)], yaw=0. if ax == 'x' else -90., w=round(b - a - .1, 3), h=round(y1 - y0 - .05, 3), kind=kind))
    def slab(s, x0, x1, z0, z1, y, mat, up=True, holes=(), step=.45, node='in'):
        """Paño horizontal con huecos rectangulares (x0, x1, z0, z1)"""
        xs = sorted({x0, x1, *[np.clip(v, x0, x1) for h in holes for v in h[:2]]}); zs = sorted({z0, z1, *[np.clip(v, z0, z1) for h in holes for v in h[2:]]})
        for a, b in zip(xs[:-1], xs[1:]):
            for c, d in zip(zs[:-1], zs[1:]):
                if any(h[0] < (a + b) / 2 < h[1] and h[2] < (c + d) / 2 < h[3] for h in holes) or b - a < 1e-4 or d - c < 1e-4: continue
                s.quad(node, mat, (a, y, c), *((Z * (d - c), X * (b - a)) if up else (X * (b - a), Z * (d - c))), step)
    def deck(s, x0, x1, z0, z1, y, t, top, bot, holes=(), step=.45, nodes=('in', 'in')):
        """Forjado macizo: suelo por arriba, techo por abajo y su choque"""
        s.slab(x0, x1, z0, z1, y, top, True, holes, step, nodes[0]); s.slab(x0, x1, z0, z1, y - t, bot, False, holes, step, nodes[1])
        xs = sorted({x0, x1, *[v for h in holes for v in h[:2]]}); zs = sorted({z0, z1, *[v for h in holes for v in h[2:]]})
        for a, b in zip(xs[:-1], xs[1:]):
            for c, d in zip(zs[:-1], zs[1:]):
                if not any(h[0] < (a + b) / 2 < h[1] and h[2] < (c + d) / 2 < h[3] for h in holes): s.solid((a, y - t, c), (b, y, d))
        for h in holes:
            for o, u, v in (((h[0], y - t, h[2]), Y * t, Z * (h[3] - h[2])), ((h[1], y - t, h[2]), Z * (h[3] - h[2]), Y * t), ((h[0], y - t, h[2]), X * (h[1] - h[0]), Y * t), ((h[0], y - t, h[3]), Y * t, X * (h[1] - h[0]))): s.quad('in', bot, o, u, v, .6)
    def base(s, x0, x1, z0, z1, mat='HConcrete', out=.12):
        """Zócalo: baja hasta el terreno por los cuatro lados y sostiene el suelo"""
        x0, x1, z0, z1 = x0 - out, x1 + out, z0 - out, z1 + out; s.solid((x0, -1.2, z0), (x1, 0, z1)); s.slab(x0, x1, z0, z1, -.012, mat, True, [(x0 + out + .1, x1 - out - .1, z0 + out + .1, z1 - out - .1)], 4., 'out')
        for (a, c), (b, d), n in (((x0, z0), (x1, z0), -Z), ((x0, z1), (x1, z1), Z), ((x0, z0), (x0, z1), -X), ((x1, z0), (x1, z1), X)): s.skirt([(a, -.012, c), (b, -.012, d)], n, mat)
    def skirt(s, pts, n, mat, deep=.5, node='out'):
        """Paño vertical desde una línea hasta medio metro bajo el terreno"""
        a, b = np.array(pts[0], float), np.array(pts[-1], float); k = max(2, int(np.linalg.norm(b - a) / 1.) + 1); P = a + np.linspace(0, 1, k)[:, None] * (b - a); Q = P.copy(); Q[:, 1] = np.minimum(P[:, 1] - .02, s.ground(P[:, 0], P[:, 2]) - deep)
        i = np.arange(k - 1); s.e.out.add(node, mat, np.concatenate([P, Q]), np.tile(n, (2 * k, 1)), np.concatenate([np.stack([i, i + 1, i + 1 + k], 1), np.stack([i, i + 1 + k, i + k], 1)]), np.concatenate([np.c_[P @ (X + Z), P[:, 1]], np.c_[Q @ (X + Z), Q[:, 1]]]))
    def drive(s, x0, x1, mat='HPave', y=0.):
        """Rampa del garaje: del suelo de la casa al borde de la calzada, pegada al terreno"""
        L = float(s.lot['set']) + .25; zs = np.linspace(0, -L, 15); e = float(np.max(s.ground(np.linspace(x0, x1, 5), np.full(5, -L)))) + .03
        f = np.linspace(0, 1, 15); ys = y + (e - y) * (f * f * (3 - 2 * f)); xs = np.linspace(x0, x1, 7)
        for i, z in enumerate(zs[1:-1], 1): ys[i] = max(ys[i], float(np.max(s.ground(xs, np.full(7, z)))) + .035)
        w = np.linspace(-.35, 0, 1); P = np.array([[(x, h, z) for x in xs] for z, h in zip(zs, ys)]); m, k = P.shape[:2]; i, j = np.meshgrid(np.arange(m - 1), np.arange(k - 1), indexing='ij'); a = (i * k + j).ravel(); V = P.reshape(-1, 3)
        T = np.concatenate([np.stack([a, a + 1, a + k + 1], 1), np.stack([a, a + k + 1, a + k], 1)]); s.e.out.add('out', mat, V, np.tile(Y, (len(V), 1)), T, V[:, [0, 2]])
        for x, n in ((x0, -X), (x1, X)):
            for q in range(m - 1): s.skirt([(x, ys[q], zs[q]), (x, ys[q + 1], zs[q + 1])], n, 'HConcrete', .3)
        for q in range(m - 1): s.ramp(((x0 + x1) / 2, ys[q], zs[q]), ((x0 + x1) / 2, ys[q + 1], zs[q + 1]), x1 - x0, .5)
        s.exit = [round(float((x0 + x1) / 2), 3), round(float(np.interp(4.2, -zs, ys)), 3), -4.2]
    def gable(s, x0, x1, z0, z1, y, h, mat, over=.45, along='x', wall='HOutA'):
        """Tejado a dos aguas, con sus aleros y sus hastiales"""
        zm = (z0 + z1) / 2; xm = (x0 + x1) / 2; t = .14
        if along == 'x':
            g = h / (zm - z0); eave = y - over * g; ex = over * .6
            for sg in (-1, 1):
                ze = zm + sg * (zm - z0 + over); A = np.array([x0 - ex, y + h + t, zm]); U = X * (x1 - x0 + 2 * ex); W = np.array([0, eave - y - h, ze - zm]); u, v = (U, W) if sg < 0 else (W, U)
                if np.cross(u, v)[1] < 0: u, v = v, u
                s.quad('out', mat, A, u, v, 4.); s.quad('out', 'HWoodOut', A - Y * t, v, u, 4.); s.quad('out', 'HWoodOut', np.array([x0 - ex, eave, ze]), *((Y * t, U) if sg < 0 else (U, Y * t)), 6.)
                for x, n in ((x0 - ex, -1), (x1 + ex, 1)): o = np.array([x, y + h, zm]); a, b = (Y * t, W) if (sg < 0) == (n > 0) else (W, Y * t); s.quad('out', 'HWoodOut', o, *((a, b) if np.cross(a, b)[0] * n > 0 else (b, a)), 6.)
            for x, n in ((x0, -X), (x1, X)): s.e.out.add('out', wall, np.array([[x, y, z0], [x, y, z1], [x, y + h, zm]]) + n * .001, np.tile(n, (3, 1)), [[0, 1, 2]], np.array([[z0, y], [z1, y], [zm, y + h]]))
            s.box('out', mat, (x0 - ex, y + h + t - .03, zm - .12), (x1 + ex, y + h + t + .05, zm + .12), 6.)
    def flat(s, x0, x1, z0, z1, y, mat='HGravel', edge='HOutB', h=.35, over=.0, t=.12, under=None, holes=()):
        """Cubierta plana con su peto"""
        x0, x1, z0, z1 = x0 - over, x1 + over, z0 - over, z1 + over; s.slab(x0 + t, x1 - t, z0 + t, z1 - t, y + .05, mat, True, holes, 4., 'out')
        for lo, hi in (((x0, y - .3 if over else y, z0), (x1, y + h, z0 + t)), ((x0, y - .3 if over else y, z1 - t), (x1, y + h, z1)), ((x0, y - .3 if over else y, z0 + t), (x0 + t, y + h, z1 - t)), ((x1 - t, y - .3 if over else y, z0 + t), (x1, y + h, z1 - t))): s.box('out', edge, lo, hi, 6.)
        if over: s.slab(x0 + t, x1 - t, z0 + t, z1 - t, y - .3 + .1, under or edge, False, [(x0 + over, x1 - over, z0 + over, z1 - over)], 4., 'out')
    def stairs(s, x0, x1, z0, z1, y0, y1, mat='HWood', side='HWallL', n=17, up=1, closed=True, rail=True, glass=False):
        """Tramo recto a lo largo de z: sube hacia +Z (up=1) o hacia -Z"""
        a, b = (z0, z1) if up > 0 else (z1, z0); zs = np.linspace(a, b, n + 1); r = (y1 - y0) / n; f = np.sign(b - a)
        for i in range(n):
            y = y0 + r * (i + 1); lo, hi = sorted((zs[i], zs[i + 1])); s.e.blk('mob', ((x0 + x1) / 2, y - .02, (lo + hi) / 2 - f * .012), ((x1 - x0) / 2, .02, (hi - lo) / 2 + .014), mat, .006)
            if closed: s.quad('in', side, (x0 if f > 0 else x1, y - r, zs[i]), X * (x1 - x0) * f * -1 if f < 0 else Y * (r - .04), Y * (r - .04) if f < 0 else X * (x1 - x0), 1.)
        if not closed: [s.e.blk('mob', (x, 0, 0), (.03, .12, np.hypot(z1 - z0, y1 - y0) / 2), 'HFrame', .004, (rot('x', -np.degrees(np.arctan2(y1 - y0, b - a)) if f > 0 else np.degrees(np.arctan2(y1 - y0, a - b))), np.array([0, (y0 + y1) / 2 - .16, (z0 + z1) / 2]))) for x in (x0 + .03, x1 - .03)]
        s.ramp(((x0 + x1) / 2, y0, a - f * .05), ((x0 + x1) / 2, y1, b), x1 - x0, .25)
    def rail(s, pts, y, h=1.0, glass=True, node='mob'):
        """Barandilla: pasamanos, montantes y vidrio (o barrotes) a lo largo de una línea quebrada (x, z[, y])"""
        for p, q in zip(pts[:-1], pts[1:]):
            a = np.array([p[0], p[2] if len(p) > 2 else y, p[1]], float); b = np.array([q[0], q[2] if len(q) > 2 else y, q[1]], float); L = np.linalg.norm((b - a)[[0, 2]]); n = max(1, round(L / 1.3))
            for t in np.linspace(0, 1, n + 1): c = a + t * (b - a); s.e.blk(node, c + Y * h / 2, (.018, h / 2, .018), 'HFrame', .003)
            s.e.pip(node, [tuple(a + Y * h), tuple(b + Y * h)], .024, 'HFrame')
            if glass: s.quad('glass', 'HGlassIn', a + Y * .08, b - a, Y * (h - .16), 9.)
            else: [s.e.pip(node, [tuple(a + (b - a) * t + Y * .02), tuple(a + (b - a) * t + Y * h)], .008, 'HFrame') for t in np.linspace(0, 1, int(L / .13))]
            d = b - a
            if abs(d[1]) < .01: k = np.abs(d) * .5; c = (a + b) / 2 + Y * h / 2; s.solid(c - k - np.array([.03, h / 2, .03]), c + k + np.array([.03, h / 2, .03]))
    def lamp(s, p, r=.16, kind='plafon', power=1., node='mob', mat='HLamp', real=True):
        """Lámpara: p es el punto del techo (o del suelo). Luce en la luz cocida y, si es real, también en el juego para coches y personas"""
        p = np.array(p, float); e = s.e
        if kind == 'plafon': e.lat(node, 'HWhite', [(0, 0), (0, r + .02), (-.05, r + .02), (-.055, r)], p, 'y', 28); e.lat(node, mat, [(-.052, r), (-.062, r * .9), (-.066, 0)], p, 'y', 28); q = p - Y * .10; n = -Y
        elif kind == 'tubo': e.blk(node, p - Y * .04, (.07, .035, .62), 'HWhite', .01); e.blk(node, p - Y * .085, (.045, .014, .60), mat, .01); q = p - Y * .12; n = -Y
        elif kind == 'campana': e.pip(node, [tuple(p), tuple(p - Y * r)], .008, 'HBlack'); e.lat(node, 'HBlack', [(0, .03), (-.04, .05), (-.10, .12), (-.20, .20), (-.205, .205), (-.19, .19), (-.09, .11), (-.03, .03)], p - Y * r, 'y', 28); e.lat(node, mat, [(-.10, .0), (-.10, .055), (-.15, .06), (-.18, .04), (-.19, 0)], p - Y * r, 'y', 18); q = p - Y * (r + .24); n = -Y
        elif kind == 'foco': e.lat(node, 'HWhite', [(0, .045), (0, .062), (-.012, .062), (-.012, .045)], p, 'y', 18); e.lat(node, mat, [(-.004, .045), (-.004, 0)], p, 'y', 18); q = p - Y * .03; n = -Y
        elif kind == 'pie': e.lat(node, 'HBlack', [(0, 0), (0, .15), (.02, .15), (.025, .012), (1.45, .012), (1.45, 0)], p, 'y', 22); e.lat(node, 'HShade', [(1.36, .20), (1.68, .14), (1.68, .13), (1.36, .19)], p, 'y', 26); q = p + Y * 1.52; n = None
        elif kind == 'mesa': e.lat(node, 'HGold', [(0, 0), (0, .07), (.02, .07), (.03, .015), (.20, .015), (.20, 0)], p, 'y', 20); e.lat(node, 'HShade', [(.17, .13), (.36, .09), (.36, .08), (.17, .12)], p, 'y', 24); q = p + Y * .28; n = None
        s.lamps.append((q, n, power, max(r, .06) if kind != 'campana' else .1))
        if real: s.lights.append([round(float(v), 3) for v in q] + [round(float(power), 2)])

    # --- muebles -----------------------------------------------------------------------------------------------------------
    def place(s, fn, x, z, yaw=0., y=0., hit=True, **k):
        """Pone un mueble: fn(e, n, M) dibuja de frente hacia -Z con el origen en el suelo"""
        t = Eng(); fn(t, 'q', **k); A = rot('y', yaw); P = []
        for mt, l in t.out.d['q'].items():
            for V, N, U, T in l: P.append(V); s.e.out.add('mob', mt, V @ A.T + [x, y, z], N @ A.T, T, U)
        P = np.concatenate(P); lo, hi = P.min(0), P.max(0)
        if hit: c = A @ ((lo + hi) / 2) + [x, y, z]; s.col.append([round(float(v), 3) for v in np.r_[c, (hi - lo) / 2, np.radians(yaw), 0]])
        return A

    # --- luz cocida --------------------------------------------------------------------------------------------------------
    def bake(s, rays=128):
        """Vértices de dentro: R oclusión, G luz de las lámparas (con sombras y rebotes), B luz que entra por las ventanas. Los de fuera solo llevan R."""
        from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
        O = s.e.out; keys = [(n, m) for n in O.d for m in O.d[n]]; geo = [k for k in keys if k[0] in ('in', 'mob', 'out')]; V, N, T, own = [], [], [], []; k = 0
        for q in geo: v, n, _, t = O.get(*q); V.append(v); N.append(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)); T.append(t + k); own.append(np.full(len(v), geo.index(q))); k += len(v)
        V, N, T, own = np.concatenate(V), np.concatenate(N), np.concatenate(T), np.concatenate(own); lit = np.array(['Lamp' in q[1] or 'Shade' in q[1] for q in geo]); opaque = ~lit[own[T[:, 0]]]; To = T[opaque]
        g = np.array([-60., 60.]); y = -.9; F = V[To].astype(np.float32); sc = rs.EmbreeScene(); TriangleMesh(sc, F); alb = np.array([ALB.get(q[1], .5) for q in geo]); Ta = alb[own[To[:, 0]]]
        inside = np.array([q[0] in ('in', 'mob') for q in geo])[own]; i = np.arange(rays) + .5; ph = np.arccos(np.sqrt(1 - i / rays)); th = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph)], 1)
        t = np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); Xx = np.cross(t, N); Xx /= np.maximum(np.linalg.norm(Xx, axis=1, keepdims=True), 1e-9); Yy = np.cross(N, Xx); W = V + N * .012
        rnd = np.random.default_rng(5); direct = np.zeros(len(V)); ii = np.where(inside)[0]
        for q, n, pw, r in s.lamps:      # luz directa, con la lámpara como disco para que la sombra sea blanda
            for u in range(8):
                a = rnd.uniform(0, 2 * np.pi); rr = r * np.sqrt((u + .5) / 8); p = q + np.array([rr * np.cos(a), 0, rr * np.sin(a)]); d = p - W[ii]; L = np.linalg.norm(d, axis=1); d /= L[:, None]; c = (d * N[ii]).sum(1); f = np.maximum(-d @ n, .0) * 1.3 + .10 if n is not None else np.full(len(d), .55)
                ok = np.where(c > 0)[0]; h = sc.run(W[ii][ok].astype(np.float32), d[ok].astype(np.float32), dists=(L[ok] - .03).astype(np.float32), query='OCCLUDED'); ok = ok[h < 0]; direct[ii[ok]] += pw * f[ok] * c[ok] / np.maximum(L[ok], .35) ** 2 / 8
        ao = np.zeros(len(V)); sky = np.zeros(len(V)); hits = np.full((len(V), rays), -1, np.int32); wt = (1.0 if s.W else 1)
        for j, dd in enumerate(D):
            r = dd[0] * Xx + dd[1] * Yy + dd[2] * N; h = sc.run(W.astype(np.float32), r.astype(np.float32), query='INTERSECT') if False else sc.run(W.astype(np.float32), r.astype(np.float32), output=True); pid = np.asarray(h['primID']); tf = np.asarray(h['tfar']); miss = pid < 0
            ao += np.where(miss | (tf > 1.4), 1., np.clip(tf / 1.4, 0, 1) ** .5 * .8); up = r[:, 1]; sky += np.where(miss, np.where(up > 0, .75 + .45 * up, .22), 0.); hits[:, j] = pid
        ao /= rays; sky /= rays
        def bounce(E, k=3):
            tot = E.copy(); cur = E
            for _ in range(k):
                q = cur[To].mean(1) * Ta; q = np.append(q, 0.); cur = q[hits].mean(1); tot = tot + cur
            return tot
        lampE = bounce(direct); dayE = bounce(sky); res = {}; k = 0
        for g_, q in enumerate(geo): n = (own == g_).sum(); res[q] = np.stack([.12 + .88 * ao[k:k + n], np.sqrt(np.clip(lampE[k:k + n] / LMAX, 0, 1)), np.sqrt(np.clip(dayE[k:k + n] / DMAX, 0, 1))], 1); k += n
        for q in keys:
            if q not in res: res[q] = np.ones((len(O.get(*q)[0]), 3))
        print('  luz: lámparas máx %.2f media %.2f · día máx %.2f media %.3f' % (lampE[ii].max(), lampE[ii].mean(), dayE[ii].max(), dayE[ii].mean())); return res


LMAX, DMAX = 2.0, 1.1
ALB = {'HWallL': .72, 'HWallG': .66, 'HFloorL': .36, 'HFloorG': .34, 'HCeil': .80, 'HWood': .30, 'HWood2': .25, 'HBlack': .04, 'HWhite': .78, 'HCloth': .30, 'HCloth2': .4, 'HBed': .70, 'HTile': .6, 'HBrick': .28, 'HConcrete': .38, 'HFrame': .06}
