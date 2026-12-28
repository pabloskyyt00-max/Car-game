"""Gente de cerca: cuerpos vestidos modelados con campos de distancia. Uso: python tools/gen_people.py [0 1 2 ...]
UV = (miembro + oclusión, prenda); UV2 = (peso de la articulación de arriba, peso de la de abajo) o, en la cabeza, (labios, vello).
Miembros: 0 tronco, 1 pierna izquierda, 3 derecha, 5 brazo izquierdo, 7 derecho, 9 paraguas, 10 cabeza.
Prendas: 0 piel, 1 arriba, 2 pantalón, 3 pelo, 4 zapatos, 5 oscuro, 6 paraguas, 7 ojos, 8 detalle de color, 9 suela."""
import ctypes as ct, os, sys
import numpy as np
from meshoptimizer import simplifier as mo
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshlib
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L = np.random.default_rng(11).standard_normal((32, 32, 32)).astype(np.float32)
V3 = lambda *a: np.array(a, np.float32)
sst = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
LEAN = np.radians(26.0)      # separación de los brazos en reposo


def noise(p, f):
    q = p * np.asarray(f, np.float32)
    return map_coordinates(L, [q[..., 0] % 32, q[..., 1] % 32, q[..., 2] % 32], order=1, mode='grid-wrap')


def ell(p, c, r):
    q = p - V3(*c); r = V3(*r); a = np.linalg.norm(q / r, axis=-1); b = np.linalg.norm(q / (r * r), axis=-1)
    return a * (a - 1) / np.maximum(b, 1e-6)


def cap(p, a, b, ra, rb, sz=1.0):
    """Cápsula de radio variable; sz: cuánto se estira de delante atrás"""
    a, b = V3(*a), V3(*b); q = p - a; d = b - a; t = np.clip((q @ d) / (d @ d), 0, 1); e = q - t[..., None] * d
    e = e / V3(1, 1, sz); return (np.linalg.norm(e, axis=-1) - (ra + (rb - ra) * t)) * min(1.0, sz)


def box(p, c, h, r):
    q = np.abs(p - V3(*c)) - V3(*h) + r; return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def smin(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * 0.25
def smax(a, b, k): return -smin(-a, -b, k)
def mir(p): q = p.copy(); q[..., 0] = np.abs(q[..., 0]); return q


# --- Cuerpos --------------------------------------------------------------------------------------------------------------
KIND = [
    dict(sh=.198, chest=(.158, .110), waist=(.140, .100), hip=(.158, .112), bust=0, arm=.050, leg=1.0, top='cazadora', hair='corto', beard=.35, jaw=1.0),
    dict(sh=.172, chest=(.136, .098), waist=(.112, .086), hip=(.166, .116), bust=.030, arm=.040, leg=.93, top='jersey', hair='largo', beard=0, jaw=.86),
    dict(sh=.198, chest=(.160, .114), waist=(.146, .106), hip=(.158, .114), bust=0, arm=.050, leg=1.0, top='abrigo', hair='peinado', beard=.15, jaw=1.03),
    dict(sh=.190, chest=(.152, .106), waist=(.142, .102), hip=(.156, .110), bust=0, arm=.049, leg=1.02, top='sudadera', hair='gorra', beard=0, jaw=.95),
    dict(sh=.172, chest=(.138, .099), waist=(.114, .087), hip=(.162, .114), bust=.028, arm=.041, leg=.94, top='chupa', hair='coleta', beard=0, jaw=.88),
    dict(sh=.196, chest=(.162, .122), waist=(.166, .134), hip=(.162, .122), bust=0, arm=.050, leg=1.02, top='camisa', hair='canoso', beard=1.0, jaw=1.06)]


def arm_pts(k):
    s = k['sh']; c, n = np.cos(LEAN), np.sin(LEAN); at = lambda d, z: (s + d * n, 1.435 - d * c, z)
    return (s - .020, 1.396, .004), at(.295, .006), at(.545, .000), at(.62, -.006)      # hombro, codo, muñeca, palma


def along(p, k):
    """Altura que tendría cada punto del brazo con el brazo a plomo"""
    return 1.435 - (np.abs(p[..., 0]) - k['sh']) * np.sin(LEAN) - (1.435 - p[..., 1]) * np.cos(LEAN)


def torso(p, k, puff):
    """Tronco vestido, sin brazos"""
    q = mir(p); (cx, cz), (wx, wz), (hx, hz) = k['chest'], k['waist'], k['hip']; g = puff
    d = ell(p, (0, 1.30, .004), (cx + g, .165, cz + g))
    d = smin(d, ell(p, (0, 1.12, .002), (wx + g, .17, wz + g)), .08)
    d = smin(d, ell(p, (0, .965, .004), (hx + g, .12, hz + g)), .07)
    d = smin(d, cap(q, (0, 1.425, .012), (k['sh'] - .040, 1.402, .006), .054 + g, .042 + g * .5), .08)
    d = smin(d, cap(q, (0, 1.500, .016), (k['sh'] * .62, 1.447, .012), .052, .036), .05)
    d = smin(d, ell(q, (.055, 1.335, .062), (.075, .10, .048 + g)), .06)      # omóplatos
    if k['bust']: d = smin(d, ell(q, (.062, 1.292, -.070 - k['bust'] * .35), (.060 + g, .062, .036 + k['bust'] + g)), .045)
    else: d = smin(d, ell(q, (.070, 1.335, -.068), (.078, .062, .040 + g)), .05)
    return d


def sleeves(p, k, puff, end=.560):
    q = mir(p); A, B, C, _ = arm_pts(k); A, B, C = V3(*A), V3(*B), V3(*C); w = B + (C - B) * ((end - .295) / .25); r = k['arm'] + puff
    d = cap(q, A, B, r + .002, r - .003, 1.08); return smin(d, cap(q, B, w, r - .002, r - .010, 1.08), .02)


def folds_arm(p, k):
    """Arrugas de la manga: apretadas en el codo y junto al puño"""
    q = mir(p); y = along(p, k); m = np.exp(-((y - 1.145) / .055) ** 2) + .8 * np.exp(-((y - .93) / .045) ** 2) + .25
    return m * noise(q + noise(q, (9, 9, 9))[..., None] * .012, (13, 62, 17)) * .0034


def legs(p, k, g, end=.075):
    q = mir(p); s = k['leg']
    d = cap(q, (.082, .87, .004), (.086, .49, .000), .080 * s + g, .053 * s + g, 1.12); d = smin(d, cap(q, (.086, .49, .000), (.086, .10, .012), .053 * s + g, .040 * s + g * 1.7, 1.12), .03)
    d = smin(d, ell(q, (.086, .33, .030), (.050 * s + g, .105, .050 * s + g)), .03)      # gemelo
    b = smin(ell(p, (0, .935, .004), (k['hip'][0] + g * .5, .105, k['hip'][1] + g * .5)), ell(q, (.066, .885, .052), (.088, .085, .075)), .05)
    d = smin(d, b, .045); d = smax(d, end - p[..., 1], .006)
    y = q[..., 1]; m = .9 * np.exp(-((y - .50) / .06) ** 2) + 1.2 * np.exp(-((y - .13) / .05) ** 2) + .6 * np.exp(-((y - .84) / .05) ** 2) + .22
    d = d + m * noise(q + noise(q, (8, 8, 8))[..., None] * .014, (11, 40, 13)) * .0040
    d = d + .0016 * np.exp(-((np.abs(q[..., 2] - .004)) / .004) ** 2) * (q[..., 0] > .10)      # costura
    return d


def shoes(p, k):
    q = mir(p); u = ell(q, (.088, .052, -.075), (.043, .050, .105)); u = smin(u, ell(q, (.087, .075, .030), (.038, .068, .050)), .05); u = smin(u, cap(q, (.087, .08, .018), (.087, .115, .018), .036, .037), .02)
    u = smax(u, .022 - p[..., 1], .004); lace = np.sin(q[..., 2] * 330 + 1.0) * .0016 * ((np.abs(q[..., 0] - .087) < .016) & (q[..., 2] < -.02) & (q[..., 2] > -.095) & (p[..., 1] > .06)); return u + lace


def soles(p, k):
    q = mir(p); d = smin(cap(q, (.088, .017, -.100), (.087, .017, .032), .038, .037), cap(q, (.090, .017, -.110), (.089, .017, -.06), .043, .045), .02)
    return np.maximum(d, np.abs(p[..., 1] - .016) - .016)


def head(p, k):
    q = mir(p); j = k['jaw']; w = 1.0 if k['bust'] else 0.0; m = 1 - w
    d = ell(p, (0, 1.690, .014), (.076, .098, .098)); d = smin(d, ell(p, (0, 1.625, -.026), (.060 * j, .066, .072)), .045)
    d = smin(d, ell(p, (0, 1.572, -.070), (.026 * j, .018, .022)), .032)      # barbilla
    d = smin(d, cap(q, (.056 * j, 1.628, .000), (.022 * j, 1.574, -.062), .012, .013), .030)      # mandíbula
    d = smin(d, ell(q, (.041, 1.638 + .003 * w, -.062), (.024, .018, .022 + .002 * w)), .030)      # pómulo
    d = smin(d, cap(q, (.010, 1.692, -.085 + .004 * w), (.046, 1.694, -.066 + .002 * w), .0070 + .0026 * m, .0060 + .001 * m), .018)      # arco de la ceja
    d = smax(d, -ell(q, (.0315, 1.669, -.104), (.0205, .0125, .0195)), .014)      # cuenca
    d = smin(d, cap(p, (0, 1.684, -.0875), (0, 1.647 + .002 * w, -.1125 + .004 * w), .0056 + .0012 * m, .0080 + .0018 * m), .014)      # nariz
    d = smin(d, ell(q, (.0088 + .0017 * m, 1.6425, -.0990), (.0064 + .0008 * m, .0062, .0090)), .007)
    d = smax(d, -ell(q, (.0062, 1.6365, -.1050), (.0032, .0028, .0052)), .003)
    d = smin(d, ell(q, (.0045, 1.6078, -.0888), (.0190, .0058 + .001 * w, .0108 + .001 * w)), .006); d = smin(d, ell(p, (0, 1.5962, -.0868), (.0185, .0064 + .0012 * w, .0118 + .0012 * w)), .006)      # labios
    d = d + .0016 * np.exp(-((p[..., 1] - 1.6022) / .0016) ** 2) * sst(.026, .016, q[..., 0]) * sst(-.070, -.080, p[..., 2])
    lid = np.maximum(ell(q, (.0315, 1.669, -.0835), (.0150, .0136, .0142)), -(np.abs(p[..., 1] - 1.6685 + (q[..., 0] - .0315) ** 2 * 14) - .0040 - .0005 * w))      # párpados con su abertura
    d = smin(d, np.where(p[..., 2] < -.07, lid, 9.0), .004)
    ear = np.maximum(ell(q, (.0790, 1.660, .014), (.0085, .0310, .0190)), -ell(q, (.0885, 1.663, .010), (.0060, .0200, .0105))); d = smin(d, ear, .006)
    n = cap(p, (0, 1.440, .020), (0, 1.605, .012), .057 * (.84 if k['bust'] else 1.0), .049 * (.84 if k['bust'] else 1.0)); n = smin(n, cap(q, (.012, 1.455, -.028), (.050, 1.610, .022), .013, .015), .022)
    return smin(d, n, .030)


def hairline(p, k):
    """Altura a la que nace el pelo: arriba en la frente, baja por la sien, rodea la oreja y cierra en la nuca"""
    x, z = np.abs(p[..., 0]), p[..., 2]; h = k['hair']; n = noise(p, (90, 90, 90)) * .0035 + noise(p, (30, 30, 30)) * .003
    front = 1.746 - .30 * np.maximum(x - .030, 0) + (.012 if h == 'corto' else 0) * np.exp(-((x - .038) / .012) ** 2); side = np.where(z < .004, 1.640 + .4 * np.abs(z + .012), 1.690 - .10 * np.clip(z - .004, 0, .1) / .03)
    low = {'corto': 1.592, 'peinado': 1.586, 'gorra': 1.600, 'canoso': 1.596}.get(h, 1.575); back = np.maximum(low, 1.690 - 1.9 * np.maximum(z - .012, 0))
    if h == 'canoso': front = np.full_like(front, 1.86)
    t = sst(-.052, -.030, z); l = front * (1 - t) + side * t; u = sst(.004, .020, z); return l * (1 - u) + back * u + n


def hair(p, k):
    q = mir(p); h = k['hair']; skull = ell(p, (0, 1.690, .014), (.076, .098, .098)); st = noise(p + noise(p, (14, 14, 14))[..., None] * .010, (150, 34, 60)) * .0022 + noise(p, (40, 14, 30)) * .0022
    z = p[..., 2]; y = p[..., 1]; line = hairline(p, k); t = {'corto': .0115, 'peinado': .016, 'largo': .017, 'coleta': .010, 'gorra': .008, 'canoso': .009}[h]
    if h == 'canoso': t = t * sst(1.752, 1.722, y - .10 * (z - .05))      # corona de pelo: ralo hacia arriba
    t = t * sst(-.002, .030, y - line) + (.0004 if h != 'canoso' else -.0006)      # la raíz sale de la piel sin escalón
    crown = .012 * sst(1.72, 1.80, y) * (h in ('peinado', 'corto', 'largo'))
    d = skull - t - crown + st; d = np.maximum(d, line - y)
    if h != 'largo': d = smax(d, -ell(q, (.084, 1.655, .014), (.014, .031, .020)), .004)      # deja libre la oreja
    if h == 'peinado': d = smin(d, ell(p, (.012, 1.778, -.046), (.056, .022, .034)) + st, .025)
    if h == 'largo':
        m = np.minimum(cap(q, (.070, 1.72, .020), (.082, 1.47, .030), .026, .024, 1.5), cap(p, (0, 1.72, .070), (0, 1.40, .088), .062, .058, .62)); d = smin(d, smax(m, 1.375 + noise(p, (60, 1, 60)) * .012 - y, .01) + st * 1.8, .03)
        d = smin(d, cap(q, (.018, 1.792, -.036), (.070, 1.715, -.050), .009, .011) + st, .016); d = smin(d, cap(q, (.070, 1.715, -.050), (.076, 1.560, -.020), .011, .012, 1.4) + st, .014)      # raya al medio
    if h == 'coleta': d = smin(d, ell(p, (0, 1.735, .112), (.022, .022, .020)), .012); d = smin(d, cap(p, (0, 1.735, .130), (0, 1.52, .128), .030, .014) + st * 1.6, .012)
    return d


def beardline(p):
    """Hasta dónde sube la barba: de la patilla a la comisura, y el bigote"""
    x, z = np.abs(p[..., 0]), p[..., 2]; t = sst(-.074, .0, z); return np.where((x < .030) & (z < -.07), 1.627 - .25 * x, 1.606 + .050 * t) + noise(p, (80, 80, 80)) * .0025


def beard(p, k):
    y = p[..., 1]; t = sst(-.001, .018, beardline(p) - y); t = t * sst(.018, -.006, p[..., 2]); mouth = ell(p, (0, 1.602, -.095), (.0225, .0095, .03))
    d = head(p, k) - .0085 * k['beard'] * t * sst(1.545, 1.572, y) + noise(p, (170, 70, 170)) * .0022; return np.maximum(np.maximum(np.maximum(d, y - beardline(p)), 1.552 + .035 * sst(-.055, .005, p[..., 2]) - y), np.maximum(-mouth, p[..., 2] - .012))


def hands(p, k):
    q = mir(p); A, B, C, D = [V3(*v) for v in arm_pts(k)]; g = .86 if k['bust'] else 1.0; ax = (C - B) / np.linalg.norm(C - B); f = V3(0, 0, -1)
    d = cap(q, C - ax * .030, C + ax * .020, .0240 * g, .0235 * g, 1.25); palm = C + ax * .062; e = q - palm; u = e @ ax; w = e @ f; v = e @ np.cross(ax, f)
    d = smin(d, np.linalg.norm(np.stack([u / .044, w / (.040 * g), v / (.0150 * g)], -1), axis=-1) * .015 - .015, .018)
    for i, (o, l) in enumerate(((-.030, .062), (-.0105, .072), (.0095, .068), (.028, .052))):      # dedos algo doblados
        a = palm + ax * .034 - f * o * g * .95; m = a + ax * l * .55 * g + np.cross(ax, f) * -.006; n = m + ax * l * .42 * g + np.cross(ax, f) * -.016
        d = smin(d, np.minimum(cap(q, a, m, .0090 * g, .0080 * g), cap(q, m, n, .0080 * g, .0066 * g)), .005)
    a = palm - ax * .022 + f * .030 * g; m = a + ax * .030 + f * .018 * g; d = smin(d, np.minimum(cap(q, a, m, .0120 * g, .0095 * g), cap(q, m, m + ax * .030 + f * .001, .0095 * g, .0076 * g)), .012)
    return d


def parts(k):
    """[(campo, prenda, tipo, caja, paso, triángulos)]"""
    t = k['top']; puff = {'cazadora': .017, 'jersey': .008, 'abrigo': .020, 'sudadera': .020, 'chupa': .012, 'camisa': .010}[t]; hem = {'cazadora': .905, 'jersey': .905, 'abrigo': .60, 'sudadera': .875, 'chupa': .985, 'camisa': .850}[t]; end = .555
    def neck(p): return cap(p, (0, 1.40, .014), (0, 1.62, .010), .062 if not k['bust'] else .056, .062 if not k['bust'] else .058)
    def top(p):
        q = mir(p); d = torso(p, k, puff); y = p[..., 1]; x = p[..., 0]; front = p[..., 2] < 0
        if t == 'abrigo': d = smin(d, cap(p, (0, .95, .006), (0, .60, .006), .166, .196, .74), .06)
        if t in ('cazadora', 'sudadera'): d = d - .005 * np.exp(-((y - hem - .035) / .030) ** 2)      # se abomba sobre la cinturilla
        m = .55 * np.exp(-((y - 1.06) / .07) ** 2) + .45 * np.exp(-((y - hem - .05) / .04) ** 2) + .22
        d = d + m * (noise(p + noise(p, (7, 7, 7))[..., None] * .03 + V3(0, 1, 0) * (q[..., 0] * .5)[..., None], (11, 34, 13)) * .0044 + noise(p, (26, 60, 26)) * .0012)
        a = sleeves(p, k, puff * .75, end) + folds_arm(p, k); d = smin(d, a, .030)
        d = smax(d, hem - y + (.012 * np.cos(x * 14) if t == 'camisa' else 0), .008); d = smax(d, -neck(p) + .0, .008)
        rib = np.sin(np.arctan2(p[..., 2], x) * 95) * .0007
        if t in ('cazadora', 'jersey', 'sudadera'): d = np.where(y < hem + .045, d + .003 + rib, d)
        if t in ('cazadora', 'chupa', 'abrigo'): d = d + .0030 * np.exp(-(x / .0035) ** 2) * front * (y < 1.47)      # cremallera o botonadura
        if t in ('cazadora', 'chupa', 'camisa'):
            for s in (.078,): d = d + .0022 * np.exp(-((np.abs(q[..., 0] - s - (y - 1.05) * .30)) / .003) ** 2) * front * (y < 1.10) * (y > .97)      # bolsillos
        if t == 'camisa': d = d + .0022 * np.exp(-(x / .0030) ** 2) * front
        d = d + .0016 * np.exp(-((q[..., 0] - k['sh'] + .012 + (1.44 - y) * .12) / .0035) ** 2) * (y > 1.30)      # costura del hombro
        return d
    def collar(p):
        h, r = {'cazadora': (.030, .012), 'jersey': (.014, .010), 'abrigo': (.052, .013), 'sudadera': (.030, .020), 'chupa': (.034, .011), 'camisa': (.034, .009)}[t]; n = neck(p) ; band = np.abs(n - .004) - r * .55; c = 1.492 + p[..., 2] * .34 + .004
        d = smax(band, np.abs(p[..., 1] - c + .012) - h * .5 - .016, .006); q = mir(p)
        if t != 'jersey': d = smax(d, -(cap(p, (0, 1.44, -.10), (0, 1.56, -.10), .010, .042)), .008)
        if t == 'sudadera': d = smin(d, cap(q, (.050, 1.475, .065), (0, 1.430, .115), .026, .036), .03) + noise(p, (20, 30, 20)) * .002      # capucha caída
        if t == 'abrigo': d = smin(d, smax(box(q, (.052, 1.385, -.108 + 0), (.034, .080, .010), .005), -(q[..., 0] - .014 - (1.46 - q[..., 1]) * .10), .005), .008)
        return d
    lo = min(hem - .03, .84); X = k['sh'] + .36
    out = [(head, 0, 'cabeza', ((-.10, 1.425, -.135), (.10, 1.80, .125)), .0027, 3400), (hair, 3, 'cabeza', ((-.14, 1.35, -.13), (.14, 1.84, .18)), .0032, 1700),
           (lambda p, _: top(p), 1, 'ropa', ((-X, lo, -.21), (X, 1.53, .21)), .0052, 4200), (lambda p, _: collar(p), 1, 'ropa', ((-.14, 1.28, -.15), (.14, 1.60, .17)), .0040, 700),
           (lambda p, _: np.maximum(legs(p, k, {'jersey': .006, 'chupa': .005, 'sudadera': .015}.get(t, .010)), p[..., 1] - (.72 if t == 'abrigo' else 9)), 2, 'pierna', ((-.20, .06, -.17), (.20, 1.02, .19)), .0056, 2300), (shoes, 4, 'pierna', ((-.15, .015, -.20), (.15, .165, .10)), .0036, 900), (soles, 9, 'pierna', ((-.15, -.004, -.19), (.15, .038, .09)), .0030, 420),
           (hands, 0, 'brazo', ((-X - .02, .72, -.10), (X + .02, .975, .07)), .0028, 1900),
           (lambda p, _: ell(mir(p), (.0315, 1.669, -.0835), (.0133, .0133, .0133)), 7, 'cabeza', ((-.05, 1.65, -.10), (.05, 1.69, -.065)), .0022, 300)]
    def cuffs(p, _): q = mir(p); A, B, C, D = [V3(*v) for v in arm_pts(k)]; ax = (C - B) / np.linalg.norm(C - B); c = C + ax * .004; s = (q - c) @ ax; return smax(np.abs(cap(q, B, C + ax * .05, k['arm'] + .004, k['arm'] - .008, 1.08)) - .004, np.abs(s) - .020, .003) + np.sin(np.arctan2(q[..., 2], q[..., 0] - c[0]) * 40) * .0005
    out.append((cuffs, 8 if t in ('cazadora', 'sudadera') else 1, 'ropa', ((-X, .86, -.08), (X, 1.03, .08)), .0032, 700))
    if k['beard'] > .5: out.append((beard, 3, 'cabeza', ((-.085, 1.54, -.125), (.085, 1.67, .03)), .0028, 900))
    def belt(p, _): return smax(np.abs(legs(p, k, .004)) - .006, np.abs(p[..., 1] - .957) - .017, .003)
    if t == 'chupa': out.append((belt, 5, 'ropa', ((-.21, .92, -.17), (.21, .99, .18)), .0042, 500))
    if t in ('cazadora', 'sudadera', 'chupa'):      # franjas de color
        def stripe(p, _): q = mir(p); d = sleeves(p, k, puff * .75 + .0022, end) + folds_arm(p, k); return np.maximum(d, np.maximum(np.abs(np.abs(along(p, k) - 1.245) - .014) - .0075, .16 - q[..., 0]))
        out.append((stripe, 8, 'ropa', ((-X, 1.18, -.09), (X, 1.33, .09)), .0036, 900))
    if t in ('cazadora', 'chupa', 'abrigo'):
        def zip_(p, _): return np.maximum(np.abs(torso(p, k, puff)) - .0032, np.maximum(np.abs(p[..., 0]) - .0030, np.maximum(p[..., 2] + .02, np.maximum(hem + .01 - p[..., 1], p[..., 1] - 1.45)))) if t != 'abrigo' else np.where((p[..., 2] < 0), np.minimum.reduce([np.linalg.norm((p - V3(.020, y, 0)) * V3(1, 1, 0), axis=-1) for y in (1.30, 1.19, 1.08, .97)]) - .0085, 9) + np.maximum(np.abs(torso(p, k, puff) - .002) - .004, 0)
        out.append((zip_, 5, 'ropa', ((-.04, hem, -.19), (.04, 1.46, -.02)), .0030, 500))
    if k['hair'] == 'gorra':
        def visor(p, _):
            q = p - V3(0, 1.742, 0); c = ell(p, (0, 1.722, .010), (.092, .094, .112)); c = np.maximum(c, 1.727 + p[..., 2] * .10 - p[..., 1]); s = np.minimum.reduce([np.abs(p[..., 0] * np.cos(a) + (p[..., 2] - .01) * np.sin(a)) for a in (0, 1.047, 2.094)]); c = c + .0014 * np.exp(-(s / .0022) ** 2); c = smin(c, ell(p, (0, 1.816, .010), (.007, .004, .007)), .003)
            b = np.maximum(np.maximum(ell(p, (0, 1.727, -.105), (.070, .5, .085)), np.abs(p[..., 1] - 1.727 + .10 * (-.10 - p[..., 2]) * -1.0 + (p[..., 0] / .075) ** 2 * .012 - .002) - .0026), p[..., 2] + .070); return np.minimum(c, b)
        out.append((visor, 8, 'cabeza', ((-.11, 1.68, -.20), (.11, 1.835, .13)), .0032, 1100))
        def bag(p, _): d = box(p, (0, 1.235, .198), (.135, .195, .072), .045); d = smin(d, box(p, (0, 1.150, .262), (.100, .085, .030), .025), .012); return d + noise(p, (16, 22, 16)) * .0022 + .0028 * np.exp(-((p[..., 1] - 1.335 + (p[..., 0] / .13) ** 2 * .03) / .004) ** 2)
        def straps(p, _): q = mir(p); return np.maximum(np.abs(np.minimum(torso(p, k, puff), sleeves(p, k, puff * .75) + .03) - .004) - .005, np.maximum(np.abs(q[..., 0] - .098 - (1.42 - q[..., 1]) * .10 * (q[..., 2] < 0)) - .019, np.maximum(1.12 - p[..., 1], p[..., 2] - .15)))
        out += [(bag, 5, 'rigido', ((-.17, 1.0, .10), (.17, 1.46, .32)), .0050, 900), (straps, 5, 'rigido', ((-.17, 1.10, -.19), (.17, 1.53, .16)), .0040, 900)]
    if k['hair'] == 'canoso':
        def gafas(p, _): q = mir(p); r = np.sqrt((np.abs(q[..., 0] - .033) / 1.12) ** 2 + (p[..., 1] - 1.668) ** 2); a = np.sqrt((r - .0195) ** 2 + (p[..., 2] + .1085 - (q[..., 0] / .07) ** 2 * .008) ** 2) - .0017; return np.minimum(np.minimum(a, cap(q, (.054, 1.674, -.1030), (.0835, 1.676, .010), .0016, .0016)), cap(q, (0, 1.674, -.1100), (.014, 1.673, -.1088), .0016, .0016))
        out.append((gafas, 5, 'cabeza', ((-.095, 1.64, -.125), (.095, 1.70, .02)), .0018, 1300))
    return out


# --- Mallas ----------------------------------------------------------------------------------------------------------------
def simplify(V, T, target, err):
    fn = mo.lib.meshopt_simplify; p, z = ct.c_void_p, ct.c_size_t; fn.argtypes = [p, p, z, p, z, z, z, ct.c_float, ct.c_uint, p]; fn.restype = z
    P = np.ascontiguousarray(V, np.float32); I = np.ascontiguousarray(T, np.uint32); dst = np.zeros(I.size, np.uint32)
    n = fn(dst.ctypes.data, I.ctypes.data, I.size, P.ctypes.data, len(P), 12, target * 3, err, 4, None); t = dst[:n].reshape(-1, 3).astype(np.int64)
    u = np.unique(t); m = np.zeros(len(V), np.int64); m[u] = np.arange(len(u)); return V[u], m[t]


def weights(V, kind, k):
    x, y, z = V.T; side = x > 0; w1 = np.zeros(len(V)); w2 = np.zeros(len(V)); limb = np.zeros(len(V))
    if kind == 'pierna':
        limb = np.where(side, 3, 1); w1 = sst(.985, .78, y); w1 = w1 * (1 - (1 - sst(0, .045, np.abs(x))) * sst(.72, .80, y)); w2 = sst(.535, .425, y)
    elif kind == 'brazo': limb = np.where(side, 7, 5); w1[:] = 1; w2[:] = 1
    elif kind == 'ropa':
        P = V.astype(np.float32); a = sleeves(P, k, .010, .60); b = torso(P, k, .012); arm = sst(-.020, .045, b - a) * sst(k['sh'] * .55, k['sh'] * .98, np.abs(x)); b = np.minimum(b, cap(P, (0, .95, .006), (0, .60, .006), .175, .205, .74)); arm = np.where(y < 1.30, (a < b) * 1.0, arm)
        A, B, C, _ = [V3(*v) for v in arm_pts(k)]; ax = (C - B) / np.linalg.norm(C - B); s = (mir(P) - B) @ ax; is_arm = arm > .001
        limb = np.where(is_arm, np.where(side, 7, 5), np.where(side, 3, 1)); w1 = np.where(is_arm, arm, 0); w2 = np.where(is_arm, sst(-.05, .05, s) * (arm > .5), 0)
        w1 = np.where(is_arm, w1, sst(.985, .78, y) * (1.0 if k['top'] == 'abrigo' else .8)); w2 = np.where(is_arm, w2, sst(0, .09, np.abs(x)))      # el faldón acompaña a las piernas
    elif kind == 'cabeza': limb[:] = 10
    return limb, w1, w2


def build(n, q=1.0):
    k = KIND[n]; out = meshlib.Mesh(); fields = parts(k); done = []
    for f, part, kind, (lo, hi), h, target in fields:
        ax = [np.arange(a, b + h, h, np.float32) for a, b in zip(lo, hi)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = np.pad(f(G, k).astype(np.float32), 1, constant_values=h * 2)
        V, T, _, _ = marching_cubes(D, 0.0, spacing=(h, h, h)); V = V - h + V3(*lo); V, T = simplify(V, T, int(target * q), .02)
        P = V.astype(np.float32); e = .0016 if kind == 'cabeza' else .0030; N = np.stack([f(P + V3(*(np.eye(3)[i] * e)), k) - f(P - V3(*(np.eye(3)[i] * e)), k) for i in range(3)], -1); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        c = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); flip = (c * N[T].mean(1)).sum(1) < 0; T[flip] = T[flip][:, ::-1]
        done.append((P, N, T, part, kind))
    solid = [f for f, part, kind, *_ in fields if part in (0, 1, 2, 4)]
    for P, N, T, part, kind in done:
        ao = np.ones(len(P))
        for d, w in ((.012, .35), (.035, .35), (.09, .35)): q = P + N * d; s = np.minimum.reduce([f(q, k) for f in solid]); ao -= w * np.clip(1 - s / d, 0, 1)
        limb, w1, w2 = weights(P, kind, k)
        if kind == 'cabeza':
            x, y, z = P.T; w1 = np.zeros(len(P)); w2 = np.zeros(len(P))
            if part == 0: w2 = sst(-.006, .006, P[:, 1] - hairline(P.astype(np.float32), k)) * (P[:, 1] > 1.57) * sst(1.0, 1.25, np.sqrt(((np.abs(x) - .084) / .014) ** 2 + ((y - 1.655) / .031) ** 2 + ((z - .014) / .020) ** 2)); w2 = w2 * (k['hair'] != 'canoso') + (k['hair'] == 'canoso') * 0
        out.add(P, N, np.stack([limb + .04 + .92 * np.clip(ao, 0, 1), np.full(len(P), part)], -1), T, np.stack([w1, w2], -1))
    return out


if __name__ == '__main__':
    for n in ([int(a) for a in sys.argv[1:]] or range(len(KIND))): [meshlib.write_glb(f'{R}/assets/people/p{n}{s}.glb', {f'P{n}': {'Persona': build(n, q)}}) for s, q in (('', 1.0), ('_b', .30))]
