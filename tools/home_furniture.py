"""Muebles de las casas. Cada uno: fn(e, n, …) dibuja en el nodo n, de frente hacia -Z y con el origen en el suelo."""
from home_kit import *
def cush(e, n, c, h, r, mat, puff=.02, res=.035, M=None):      # cojín: caja muy redondeada y algo hinchada
    c, h = np.array(c, float), np.array(h, float)
    F = lambda P: rbox(P, c, h - puff * .2, r) - puff * np.clip(1 - ((P - c) ** 2 / (h * 1.02) ** 2).sum(1) * .55, 0, 1)
    e.sol(n, F, c - h - puff - .03, c + h + puff + .03, res, mat, M)


def cama(e, n, w=.80, mat='HBed', col='HCloth2'):
    e.blk(n, (0, .17, .02), (w + .04, .09, 1.02), 'HWood2', .012); [e.blk(n, (sx * (w - .06), .04, sz), (.035, .04, .035), 'HBlack', .004) for sx in (-1, 1) for sz in (-.88, .9)]; e.blk(n, (0, .58, 1.045), (w + .08, .46, .04), 'HWood2', .015)
    cush(e, n, (0, .36, 0), (w, .12, 1.0), .06, mat, .01, .05); cush(e, n, (0, .465, -.22), (w + .035, .055, .80), .05, col, .025, .045); [cush(e, n, (sx * w * .5, .53, .74), (w * .42, .07, .19), .06, 'HWhite', .035, .03, None) for sx in ((-1, 1) if w > .6 else (0,))]
    e.blk(n, (0, .515, -.86), (w + .05, .02, .16), 'HCloth', .012)
def mesilla(e, n): e.blk(n, (0, .26, 0), (.24, .22, .20), 'HWood2', .008); [e.blk(n, (0, y, -.205), (.22, .095, .008), 'HWood', .004) for y in (.16, .37)]; [e.lat(n, 'HGold', [(0, 0), (0, .012), (.018, .012), (.02, 0)], (0, y, -.215), 'z', 12) for y in (.16, .37)]; e.blk(n, (.10, .50, .02), (.07, .012, .10), 'HCloth', .004)
def armario(e, n, w=.9):
    e.blk(n, (0, 1.10, 0), (w, 1.08, .29), 'HWood2', .008); k = max(2, round(w / .45)); u = 2 * w / k
    for i in range(k): x = -w + u * (i + .5); e.blk(n, (x, 1.10, -.30), (u / 2 - .006, 1.05, .010), 'HWood' if i % 2 else 'HMirror', .004); e.blk(n, (x + (u / 2 - .05) * (1 if i % 2 == 0 else -1), 1.05, -.325), (.008, .14, .010), 'HChrome', .003)
def sofa(e, n, w=1.05, col='HCloth', chaise=False):
    e.blk(n, (0, .16, .04), (w, .08, .40), 'HBlack', .01); k = max(1, round(w / .5)); u = (2 * w - .36) / k
    for i in range(k): x = -w + .18 + u * (i + .5); cush(e, n, (x, .33, -.05), (u / 2 - .004, .09, .36), .05, col, .02); cush(e, n, (0, .20, 0), (u / 2 - .006, .22, .09), .07, col, .03, .035, (rot('x', 12), np.array([x, .40, .27])))
    for sx in (-1, 1): cush(e, n, (sx * (w - .09), .37, .02), (.09, .20, .42), .06, col, .01)
    cush(e, n, (0, .40, .42), (w, .30, .07), .05, col, .005, .04); cush(e, n, (0, 0, 0), (.20, .19, .06), .06, 'HCloth2', .035, .03, (rot('z', 14) @ rot('x', 20), np.array([-w + .42, .60, .10])))
    if chaise: e.blk(n, (w - .36, .16, -.70), (.34, .08, .42), 'HBlack', .01); cush(e, n, (w - .36, .33, -.74), (.34, .09, .40), .05, col, .02)
def sillon(e, n, col='HCloth2'):
    cush(e, n, (0, .36, -.03), (.29, .08, .29), .06, col, .025, .03); cush(e, n, (0, .28, 0), (.31, .30, .07), .07, col, .02, .03, (rot('x', 14), np.array([0, .42, .27]))); [cush(e, n, (s * .33, .46, .02), (.05, .13, .30), .045, col, .008, .03) for s in (-1, 1)]; [e.pip(n, [(sx * .24, .28, sz * .22), (sx * .31, .0, sz * .29)], .016, 'HWood') for sx in (-1, 1) for sz in (-1, 1)]
def mesita(e, n, r=.45): e.lat(n, 'HWood', [(.34, 0), (.34, r), (.355, r + .01), (.375, r + .01), (.385, r - .005), (.385, 0)], (0, 0, 0), 'y', 40); [e.pip(n, [(r * .55 * np.cos(a), .34, r * .55 * np.sin(a)), (r * .8 * np.cos(a), 0, r * .8 * np.sin(a))], .013, 'HBlack') for a in (.5, 2.6, 4.7)]; [e.blk(n, (.08, .395 + .022 * i, .05), (.13 - .01 * i, .010, .10), m, .003, (rot('y', 12 * i), np.zeros(3))) for i, m in enumerate(('HCloth', 'HWhite', 'HCloth2'))]; e.lat(n, 'HWhite', [(.385, 0), (.385, .035), (.47, .042), (.47, .036), (.40, .03), (.40, 0)], (-.2, 0, -.12), 'y', 20)
def alfombra(e, n, w=1.2, d=.8, mat='HRug'): e.blk(n, (0, .009, 0), (w, .009, d), mat, .006); e.blk(n, (0, .0185, 0), (w - .10, .001, d - .10), 'HRug2', .0005)
def tele(e, n, w=.72):
    e.blk(n, (0, .24, .0), (w + .28, .17, .20), 'HWood', .008); [e.blk(n, (x, .24, -.203), ((w + .26) / 3 - .006, .15, .008), 'HWood2', .004) for x in np.linspace(-1, 1, 3) * (w + .28) * 2 / 3]; [e.blk(n, (sx * (w + .15), .035, sz * .13), (.02, .035, .02), 'HBlack', .003) for sx in (-1, 1) for sz in (-1, 1)]
    e.blk(n, (0, .43, .03), (.16, .012, .09), 'HBlack', .004); e.blk(n, (0, .50, .05), (.025, .08, .012), 'HBlack', .003); e.blk(n, (0, .58 + w * .5625, .05), (w + .012, w * .5625 + .012, .018), 'HBlack', .005)
def equipo(e, n):      # equipo de música: mueble con giradiscos, amplificador y dos altavoces de pie
    e.blk(n, (0, .34, 0), (.42, .30, .20), 'HWood', .008); e.blk(n, (0, .52, -.203), (.38, .075, .010), 'HChrome', .004); [e.lat(n, 'HBlack', [(0, 0), (0, .022), (.02, .02), (.02, 0)], (x, .52, -.235), 'z', 18) for x in (-.26, .26, .16)]; e.blk(n, (-.06, .53, -.215), (.12, .028, .003), 'HScreenS', .001)
    e.blk(n, (0, .30, -.203), (.38, .12, .004), 'HBlack', .003); [e.blk(n, (-.34 + .032 * i, .30, -.08), (.004, .11 , .11), ('HCloth', 'HWhite', 'HCloth2', 'HRed')[i % 4], .001) for i in range(22)]; e.blk(n, (0, .675, 0), (.24, .028, .18), 'HBlack', .008); e.lat(n, 'HChrome', [(.70, 0), (.70, .145), (.715, .145), (.715, 0)], (-.05, 0, 0), 'y', 40); e.lat(n, 'HBlack', [(.716, .05), (.716, .14), (.720, .14), (.720, .05)], (-.05, 0, 0), 'y', 40); e.pip(n, [(.17, .70, .12), (.17, .74, .12), (.17, .74, .0), (.06, .725, -.06)], .006, 'HChrome', None, 14)
    for s in (-1, 1):
        x = s * .72; e.blk(n, (x, .50, .02), (.13, .48, .16), 'HWood2', .012); e.blk(n, (x, .50, -.145), (.12, .47, .008), 'HBlack', .004)
        for y, r in ((.30, .095), (.52, .095), (.72, .045), (.84, .03)): e.lat(n, 'HGray', [(-.156, r + .012), (-.164, r + .008), (-.160, r), (-.146, r * .6), (-.150, r * .3), (-.156, 0)], (x, y, 0), 'z', 26)
def cocina(e, n, w=1.5, hood=True, isla=False):      # encimera con fregadero, placa, horno, campana y nevera a la derecha
    e.blk(n, (0, .46, .02), (w, .40, .29), 'HKit', .004); e.blk(n, (0, .05, .05), (w - .02, .05, .26), 'HBlack', .003); e.blk(n, (0, .885, 0), (w + .01, .02, .325), 'HStone', .006); k = round(2 * w / .6); u = 2 * w / k
    for i in range(k):
        x = -w + u * (i + .5)
        if i == k - 2: e.blk(n, (x, .50, -.275), (u / 2 - .006, .27, .012), 'HBlack', .006); e.pip(n, [(x - .22, .72, -.32), (x + .22, .72, -.32)], .010, 'HChrome'); e.blk(n, (x, .81, -.275), (u / 2 - .006, .035, .012), 'HChrome', .004); [e.lat(n, 'HBlack', [(0, 0), (0, .016), (.02, .015), (.02, 0)], (x + q, .81, -.305), 'z', 12) for q in (-.18, -.09, .09, .18)]; e.blk(n, (x, .908, 0), (.27, .004, .24), 'HGlassB', .002); [ring(e, n, 'HGray', (x + a, .9125, b), .075, .002, 'y', 26) for a in (-.13, .13) for b in (-.11, .11)]
        else: [e.blk(n, (x, y, -.275), (u / 2 - .005, h, .010), 'HKit2', .004) for y, h in ((.73, .11), (.35, .255))]; [e.pip(n, [(x - .10, y, -.305), (x + .10, y, -.305)], .007, 'HChrome') for y in (.80, .56)]
    x = -w + u * 1.5 if k > 3 else -w + u * .5; e.blk(n, (x, .900, -.02), (.25, .006, .20), 'HChrome', .004); e.blk(n, (x, .9065, -.02), (.21, .002, .16), 'HGray', .001); e.pip(n, [(x, .90, .22), (x, 1.18, .22), (x, 1.24, .15), (x, 1.20, .02), (x, 1.14, .0)], .013, 'HChrome', None, 22)
    if not isla:
        e.blk(n, (0, 1.24, .322), (w, .33, .006), 'HTile', .001); hx = -w + u * (k - 1.5)
        for i in range(k):
            x = -w + u * (i + .5)
            if i != k - 2: e.blk(n, (x, 1.86, .15), (u / 2 - .004, .32, .17), 'HKit2', .004)
        e.blk(n, (hx, 1.68, .10), (u / 2 - .01, .05, .23), 'HChrome', .006); e.blk(n, (hx, 1.95, .22), (.13, .24, .10), 'HChrome', .004)
        e.lat(n, 'HWhite', [(.905, 0), (.905, .05), (.99, .06), (.99, .05), (.92, .04), (.92, 0)], (w - .3, 0, .12), 'y', 20); e.lat(n, 'HRed', [(.905, 0), (.905, .06), (1.04, .055), (1.06, .02), (1.09, .02), (1.09, 0)], (hx, .008, .11), 'y', 22)
def nevera(e, n): e.blk(n, (0, .95, 0), (.33, .93, .33), 'HChrome', .015); e.blk(n, (0, 1.32, -.345), (.325, .54, .015), 'HChrome', .010); e.blk(n, (0, .40, -.345), (.325, .365, .015), 'HChrome', .010); [e.pip(n, [(-.26, a, -.385), (-.26, b, -.385)], .011, 'HGray') for a, b in ((.95, 1.45), (.45, .72))]; e.blk(n, (.08, 1.52, -.362), (.05, .035, .002), 'HRed', .001, None); e.blk(n, (.16, 1.40, -.362), (.04, .05, .002), 'HWhite', .001)
def silla(e, n, col='HWood'):
    e.blk(n, (0, .45, 0), (.21, .016, .20), col, .010); e.blk(n, (0, .22, 0), (.20, .11, .012), col, .010, (rot('x', 10), np.array([0, .50, .20]))); [e.pip(n, [(sx * .17, .44, sz * .16), (sx * .20, 0, sz * .20)], .012, 'HBlack') for sx in (-1, 1) for sz in (-1, 1)]; [e.pip(n, [(sx * .16, .44, .18), (sx * .17, .82, .25)], .010, 'HBlack') for sx in (-1, 1)]
def mesa(e, n, w=.8, d=.45): e.blk(n, (0, .735, 0), (w, .018, d), 'HWood', .008); e.blk(n, (0, .69, 0), (w - .10, .025, d - .08), 'HWood2', .004); [e.blk(n, (sx * (w - .07), .355, sz * (d - .07)), (.028, .355, .028), 'HWood2', .005, None) for sx in (-1, 1) for sz in (-1, 1)]; e.lat(n, 'HWhite', [(.753, 0), (.753, .07), (.83, .15), (.835, .145), (.77, .07), (.77, 0)], (0, 0, 0), 'y', 26); [e.sol(n, lambda P, c=c: np.linalg.norm(P - c, axis=1) - .036, np.array(c) - .045, np.array(c) + .045, .012, m) for c, m in (((.03, .815, .02), 'HRed'), ((-.04, .815, -.01), 'HGold'), ((.0, .815, -.05), 'HGreen'))]
def escritorio(e, n):
    e.blk(n, (0, .735, 0), (.70, .016, .33), 'HWood', .008); [e.blk(n, (s * .66, .36, 0), (.018, .36, .31), 'HBlack', .004) for s in (-1, 1)]; e.blk(n, (.45, .56, .0), (.18, .15, .29), 'HWood2', .005); [e.blk(n, (.45, y, -.295), (.17, .065, .008), 'HWood', .003) for y in (.49, .635)]
    e.blk(n, (0, .757, .14), (.13, .006, .09), 'HBlack', .003); e.blk(n, (0, .84, .17), (.02, .09, .012), 'HBlack', .003); e.blk(n, (0, 1.05, .16), (.31, .185, .014), 'HBlack', .005); e.blk(n, (0, 1.05, .1445), (.30, .175, .001), 'HScreenM', .0005); e.blk(n, (-.02, .760, -.12), (.20, .008, .065), 'HBlack', .003); [e.blk(n, (-.02, .770, z), (.185, .003, .009), 'HGray', .001) for z in (-.16, -.135, -.11, -.085)]; e.blk(n, (.26, .762, -.12), (.03, .012, .05), 'HBlack', .008)
def butaca(e, n):      # silla de despacho hecha con un baquet
    from shape import Out
    e.lat(n, 'HBlack', [(.05, 0), (.05, .03), (.40, .025), (.42, .12), (.43, 0)], (0, 0, 0), 'y', 16); [e.pip(n, [(0, .10, 0), (.28 * np.cos(a), .05, .28 * np.sin(a))], .018, 'HChrome') for a in np.linspace(0, 2 * np.pi, 5, endpoint=False)]; [e.lat(n, 'HBlack', [(-.02, 0), (-.02, .03), (.02, .03), (.02, 0)], (.28 * np.cos(a), .03, .28 * np.sin(a)), 'x', 14) for a in np.linspace(0, 2 * np.pi, 5, endpoint=False)]
    cush(e, n, (0, .50, -.02), (.21, .06, .23), .05, 'HBlack', .02, .03); [cush(e, n, (s * .22, .55, -.02), (.05, .08, .22), .045, 'HRed', .01, .03) for s in (-1, 1)]; cush(e, n, (0, .40, 0), (.21, .40, .06), .06, 'HBlack', .015, .03, (rot('x', 10), np.array([0, .52, .20]))); [cush(e, n, (s * .20, .30, -.05), (.05, .24, .06), .045, 'HRed', .01, .03, (rot('x', 10), np.array([0, .52, .20]))) for s in (-1, 1)]
def libreria(e, n, w=.6, h=1.0):
    e.blk(n, (0, h, .14), (w, h, .010), 'HWood2', .002); [e.blk(n, (s * w, h, 0), (.014, h, .15), 'HWood', .004) for s in (-1, 1)]; ys = np.linspace(.03, 2 * h - .012, 6); r = np.random.default_rng(int(w * 100)); [e.blk(n, (0, y, 0), (w, .013, .15), 'HWood', .004) for y in ys]; C = ('HCloth', 'HCloth2', 'HWhite', 'HRed', 'HGreen', 'HBlack', 'HGold')
    for y in ys[:-1]:
        x = -w + .04
        while x < w - .06:
            if r.random() < .18: x += r.uniform(.05, .18); continue
            t, k = r.uniform(.010, .024), r.uniform(.09, .14); x += t; e.blk(n, (x, y + .014 + k, .02), (t - .001, k, r.uniform(.08, .11)), C[r.integers(7)], .003); x += t
def planta(e, n, h=1.3, seed=3):
    e.lat(n, 'HWhite', [(0, 0), (0, .13), (.28, .18), (.30, .18), (.30, .165), (.26, .16), (.26, 0)], (0, 0, 0), 'y', 28); e.lat(n, 'HSoil', [(.27, 0), (.272, .16)][::-1], (0, 0, 0), 'y', 24); r = np.random.default_rng(seed)
    for i in range(13):      # hojas grandes y arqueadas
        a = i * 2.4 + r.uniform(-.2, .2); L = h * r.uniform(.55, 1.); lean = r.uniform(.18, .75); w = r.uniform(.055, .085); t = np.linspace(0, 1, 9); out = lean * L * (.25 * t + .75 * t ** 2.2); yy = .27 + L * (t - .32 * lean * t ** 3); C = np.stack([out * np.cos(a), yy, out * np.sin(a)], 1); S = np.array([-np.sin(a), 0, np.cos(a)]); q = w * np.sin(np.pi * np.clip(t * .92 + .08, 0, 1)) ** .7 * np.clip((t - .22) * 3, .06, 1)
        Vv = np.concatenate([C + S * q[:, None], C + [0, -.012, 0], C - S * q[:, None]]); m = len(t); k = np.arange(m - 1); T = np.concatenate([np.stack([k, k + 1, k + m + 1], 1), np.stack([k, k + m + 1, k + m], 1), np.stack([k + m, k + m + 1, k + 2 * m + 1], 1), np.stack([k + m, k + 2 * m + 1, k + 2 * m], 1)]); g = np.gradient(C, axis=0); nn = np.cross(np.tile(S, (m, 1)), g); nn /= np.linalg.norm(nn, axis=1, keepdims=True); nn = nn * np.sign(nn[:, 1:2] + 1e-6)
        e.out.add(n, 'HLeaf', Vv, np.concatenate([nn + S * .3, nn, nn - S * .3]), T)
def vitrina(e, n, w=.75):      # vitrina de trofeos: baldas de vidrio iluminadas; las copas las pone el juego
    e.blk(n, (0, .20, 0), (w, .20, .22), 'HWood2', .008); e.blk(n, (0, 1.20, .205), (w, .80, .012), 'HBlack', .003); [e.blk(n, (s * (w - .012), 1.20, 0), (.012, .80, .21), 'HBlack', .003) for s in (-1, 1)]; e.blk(n, (0, 2.02, 0), (w, .03, .22), 'HWood2', .006); [e.blk(n, (0, y, 0), (w - .02, .006, .19), 'HGlassB', .002) for y in (.80, 1.20, 1.60)]; e.blk(n, (0, 1.985, -.10), (w - .06, .004, .02), 'HLampW', .001)
def cuadro(e, n, w=.4, h=.3, y=1.5, mat='HArt0'): e.blk(n, (0, y, 0), (w, h, .014), 'HBlack', .004); e.blk(n, (0, y, -.0145), (w - .03, h - .03, .001), 'HWhite', .0004); e.quad = None; o = e.out; a, b = w - .07, h - .07; o.add(n, mat, np.array([[-a, y - b, -.0162], [a, y - b, -.0162], [a, y + b, -.0162], [-a, y + b, -.0162]]), np.tile([0, 0, -1.], (4, 1)), [[0, 1, 2], [0, 2, 3]], np.array([[1, 1], [0, 1], [0, 0], [1, 0.]]))
def vater(e, n): e.sol(n, lambda P: np.maximum(smin(ellipsoid(P * [1, 1, .85], (0, .38, -.12 * .85), (.18, .10, .22)), rbox(P, (0, .18, .02), (.10, .18, .15), .05), .06), P[:, 1] - .40), [-.25, 0, -.42], [.25, .43, .22], .025, 'HWhite'); e.lat(n, 'HWhite', [(.405, 0), (.405, .17), (.425, .18), (.435, .16), (.435, 0)], (0, 0, -.12), 'y', 30); e.blk(n, (0, .62, .18), (.19, .20, .085), 'HWhite', .02); e.blk(n, (0, .83, .18), (.20, .012, .092), 'HWhite', .006)
def lavabo(e, n): e.blk(n, (0, .42, .0), (.40, .40, .23), 'HWood', .006); e.blk(n, (0, .84, 0), (.42, .025, .25), 'HWhite', .012); e.lat(n, 'HGray', [(.866, 0), (.866, .15)][::-1], (0, 0, -.02), 'y', 26); e.pip(n, [(0, .86, .17), (0, 1.04, .17), (0, 1.05, .05)], .012, 'HChrome', None, 14); e.blk(n, (0, 1.55, .235), (.36, .42, .008), 'HMirror', .004); e.blk(n, (0, 2.02, .20), (.30, .015, .03), 'HLampW', .003)
def ducha(e, n): e.blk(n, (0, .03, 0), (.45, .03, .45), 'HWhite', .01); e.pip(n, [(0, .9, .42), (0, 2.1, .42), (0, 2.14, .30), (0, 2.12, .10)], .012, 'HChrome', None, 20); e.lat(n, 'HChrome', [(2.09, 0), (2.09, .11), (2.105, .11), (2.115, 0)], (0, 0, .10), 'y', 26); e.blk(n, (0, 1.05, .43), (.10, .03, .02), 'HChrome', .006)
def bancotrabajo(e, n):
    e.blk(n, (0, .86, 0), (1.1, .03, .34), 'HWood', .008); [e.blk(n, (s * .82, .41, .02), (.24, .41, .30), 'HRed', .008) for s in (-1, 1)]
    for s in (-1, 1): [e.blk(n, (s * .82, y, -.285), (.225, .085, .010), 'HRed', .005) for y in (.70, .50, .30, .11)]; [e.pip(n, [(s * .82 - .15, y + .05, -.315), (s * .82 + .15, y + .05, -.315)], .007, 'HChrome') for y in (.70, .50, .30, .11)]
    e.blk(n, (0, .20, .05), (.56, .015, .26), 'HGray', .004); e.blk(n, (0, 1.42, .32), (1.1, .48, .012), 'HGray', .004); r = np.random.default_rng(8)
    for i in range(9): x = -.95 + .115 * i; L = .10 + .014 * i; e.blk(n, (x, 1.55 - L * .3, .298), (.011, L, .005), 'HChrome', .003); [e.lat(n, 'HChrome', [(-.005, .010), (-.005, .022), (.005, .022), (.005, .010)], (x, 1.55 - L * .3 + q * L, .298), 'z', 14) for q in (-1, 1)]
    for i in range(6): x = .22 + .13 * i; e.blk(n, (x, 1.62, .296), (.014, .055, .012), ('HRed', 'HGold', 'HBlack')[i % 3], .006); e.pip(n, [(x, 1.57, .296), (x, 1.42, .296)], .005, 'HChrome')
    e.blk(n, (.45, 1.15, .298), (.24, .012, .02), 'HChrome', .004); [e.lat(n, 'HChrome', [(0, 0), (0, .012 + .002 * i), (.03, .012 + .002 * i), (.03, 0)], (.26 + .055 * i, 1.165, .298), 'y', 12) for i in range(8)]
    e.blk(n, (-.80, .94, -.12), (.10, .045, .07), 'HBlue', .01); e.blk(n, (-.80, 1.00, -.12), (.035, .035, .10), 'HBlue', .008); e.lat(n, 'HChrome', [(-.10, 0), (-.10, .012), (.10, .012), (.10, 0)], (-.80, .98, -.25), 'x', 12); [e.lat(n, m, [(.89, 0), (.89, .045), (1.02, .045), (1.05, .015), (1.08, .015), (1.08, 0)], (x, 0, .14), 'y', 18) for x, m in ((.15, 'HRed'), (.27, 'HBlack'), (.38, 'HBlue'))]; e.blk(n, (-.2, .90, -.05), (.17, .010, .11), 'HCloth2', .004)
def ruedas(e, n):
    TY = [(-.11, .19), (-.115, .23), (-.12, .29), (-.10, .32), (-.06, .33), (.06, .33), (.10, .32), (.12, .29), (.115, .23), (.11, .19), (-.11, .19)]
    [e.pip(n, [(s * .62, 0, z), (s * .62, 1.75, z)], .018, 'HBlack') for s in (-1, 1) for z in (-.22, .22)]; [e.pip(n, [(-.62, y, z), (.62, y, z)], .014, 'HBlack') for y in (.25, 1.05) for z in (-.16, .16)]
    for y in (.52, 1.32):
        for i in range(4): x = -.44 + .29 * i; e.lat(n, 'HBlack', TY, (x, y, 0), 'x', 30); e.lat(n, 'HChrome', [(-.09, .20), (-.02, .19), (.0, .06), (.02, 0)], (x, y, 0), 'x', 24); [e.blk(n, (0, .11, 0), (.012, .08, .018), 'HChrome', .004, (rot('x', q * 72), np.array([x + .0, y, 0]))) for q in range(5)]


# --- extras que se compran aparte ---------------------------------------------------------------------------------------------
def recreativa(e, n):
    P = np.array([(-.40, 0), (-.40, .78), (-.46, .92), (-.22, 1.02), (-.12, 1.42), (-.34, 1.62), (-.34, 1.86), (.36, 1.86), (.36, 0)]); S = P[:, ::-1]
    from shapely.geometry import Polygon; from shapely.ops import triangulate
    pg = Polygon(P); tr = [np.array(t.exterior.coords)[:3] for t in triangulate(pg) if pg.contains(t.representative_point())]
    for s in (-1, 1):
        for x, nx in ((s * .36, s), (s * .335, -s)): V = np.array([[x, q[1], q[0]] for t in tr for q in t]); e.out.add(n, 'HArtA', V, np.tile([nx, 0, 0.], (len(V), 1)), np.arange(len(V)).reshape(-1, 3), np.c_[V[:, 2] + .5, 1 - V[:, 1] / 1.9])
        a = P; b = np.roll(P, -1, 0); [e.blk(n, (0, 0, 0), (.0135, .008, np.linalg.norm(q - p) / 2), 'HChrome', .002, (rot('x', -np.degrees(np.arctan2(q[1] - p[1], q[0] - p[0]))), np.array([s * .3475, (p[1] + q[1]) / 2, (p[0] + q[0]) / 2]))) for p, q in zip(a, b)]
    def pan(a, b, m, t=.010, nn=None): a, b = np.array(a, float), np.array(b, float); d = b - a; e.blk(nn or n, (0, 0, 0), (.335, t, np.linalg.norm(d) / 2), m, .003, (rot('x', -np.degrees(np.arctan2(d[1], d[0]))), np.array([0, (a[1] + b[1]) / 2, (a[0] + b[0]) / 2])))
    pan((-.37, .02), (-.37, .78), 'HBlack'); pan((-.37, .78), (-.43, .90), 'HBlack'); pan((-.43, .90), (-.20, 1.0), 'HGray'); pan((-.20, 1.0), (-.10, 1.42), 'HBlack'); pan((-.31, 1.63), (-.31, 1.85), 'HArtM', .008); pan((-.31, 1.85), (.35, 1.85), 'HBlack'); pan((.35, .02), (.35, 1.85), 'HBlack'); pan((-.10, 1.42), (-.31, 1.61), 'HBlack')
    A = rot('x', -np.degrees(np.arctan2(.42, .10))); c = np.array([0, 1.21, -.166]); e.out.add(n, 'HScreenA', np.array([[-.25, 0, -.185], [.25, 0, -.185], [.25, 0, .185], [-.25, 0, .185]]) @ A.T + c, np.tile(A @ [0, 1, 0], (4, 1)), [[0, 1, 2], [0, 2, 3]], np.array([[1, 1], [0, 1], [0, 0], [1, 0.]]))
    B = rot('x', -np.degrees(np.arctan2(.10, .23))); k = np.array([0, .965, -.315]); e.lat(n, 'HBlack', [(.0, 0), (.0, .02), (.06, .012), (.06, 0)], (0, 0, 0), 'y', 16, (B, k)); ring(e, n, 'HBlack', (0, 0, 0), .12, .014, 'y', 34); L = e.out.d[n]['HBlack'].pop(); e.out.add(n, 'HBlack', L[0] @ (B @ rot('x', -28)).T + k + [0, .085, -.01], L[1] @ (B @ rot('x', -28)).T, L[3], L[2]); [e.lat(n, m, [(0, 0), (0, .018), (.018, .016), (.02, 0)], (x, .012, .02), 'y', 16, (B, k)) for x, m in ((-.24, 'HRed'), (.24, 'HGold'))]
    [e.blk(n, (s * .09, .45, -.385), (.055, .085, .006), 'HGray', .004) for s in (-1, 1)]; [e.blk(n, (s * .09, .49, -.393), (.004, .018, .004), 'HRed', .001) for s in (-1, 1)]
def billar(e, n):
    e.blk(n, (0, .80, 0), (1.10, .03, .60), 'HFelt', .003); [e.blk(n, (0, .81, s * .655), (1.22, .055, .06), 'HWood2', .012) for s in (-1, 1)]; [e.blk(n, (s * 1.16, .81, 0), (.06, .055, .60), 'HWood2', .012) for s in (-1, 1)]; e.blk(n, (0, .70, 0), (1.14, .08, .62), 'HWood2', .015); [e.lat(n, 'HWood2', [(0, 0), (0, .05), (.10, .06), (.35, .045), (.55, .08), (.64, .08)], (sx * .95, 0, sz * .48), 'y', 20) for sx in (-1, 1) for sz in (-1, 1)]
    [e.lat(n, 'HBlack', [(.831, 0), (.8325, .052), (.866, .058), (.868, .0)][::-1], (x, 0, z), 'y', 18) for x in (-1.08, 0, 1.08) for z in (-.58, .58)]; C = ('HRed', 'HGold', 'HBlue', 'HGreen', 'HBlack', 'HCloth2', 'HWhite'); r = np.random.default_rng(4); k = 0
    B = [(.45 + .052 * i, .030 * (2 * j - i)) for i in range(4) for j in range(i + 1)] + [(-.62, .05), (-.2, .33), (.1, -.3)]
    for q, (x, z) in enumerate(B): e.lat(n, C[q % 7] if q != 10 else 'HWhite', [(-.0285, 0), (-.024, .015), (-.012, .0258), (0, .0285), (.012, .0258), (.024, .015), (.0285, 0)], (x, .859, z), 'y', 16)
    e.pip(n, [(-1.0, .885, -.12), (.25, .87, .28)], .010, 'HWood')
def neon(e, n): pass
def barbacoa(e, n):
    e.lat(n, 'HBlack', [(.62, 0), (.62, .10), (.68, .22), (.80, .28), (.82, .28), (.82, .27), (.70, .20), (.70, 0)], (0, 0, 0), 'y', 30); e.lat(n, 'HBlack', [(.84, .285), (.92, .27), (1.02, .18), (1.07, .06), (1.075, 0)], (0, 0, 0), 'y', 30); e.pip(n, [(-.07, 1.07, 0), (-.07, 1.13, 0), (.07, 1.13, 0), (.07, 1.07, 0)], .010, 'HWood', None, 16); [e.pip(n, [(.16 * np.cos(a), .66, .16 * np.sin(a)), (.30 * np.cos(a), 0, .30 * np.sin(a))], .013, 'HChrome') for a in (.6, 2.7, 4.8)]; e.blk(n, (.48, .80, 0), (.20, .012, .20), 'HWood', .005)
def hamaca(e, n):
    [e.pip(n, [(s * .32, .28, -.95), (s * .32, .30, .20), (s * .32, .72, .92)], .018, 'HWood') for s in (-1, 1)]; [e.pip(n, [(s * .32, .28, z), (s * .32, 0, z)], .018, 'HWood') for s in (-1, 1) for z in (-.75, .25)]; cush(e, n, (0, .34, -.38), (.29, .04, .57), .03, 'HWhite', .008, .04); cush(e, n, (0, .04, .40), (.29, .04, .40), .03, 'HWhite', .008, .04, (rot('x', -30), np.array([0, .32, .18])))
def buzon(e, n): e.blk(n, (0, .55, 0), (.03, .55, .03), 'HBlack', .004); e.blk(n, (0, 1.16, 0), (.10, .10, .19), 'HRed', .03); e.blk(n, (0, 1.19, -.193), (.07, .008, .003), 'HBlack', .001)
def macetero(e, n, w=.6, seed=1):
    e.blk(n, (0, .22, 0), (w, .22, .20), 'HConcrete', .01); e.blk(n, (0, .432, 0), (w - .03, .004, .17), 'HSoil', .001); r = np.random.default_rng(seed)
    for _ in range(int(w * 26)):
        x, z = r.uniform(-w + .06, w - .06), r.uniform(-.13, .13); L = r.uniform(.25, .5); a = r.uniform(0, 6.28)
        for q in range(4): b = a + q * 1.57; d = np.array([np.cos(b), 0, np.sin(b)]) * L * .45; S = np.array([-np.sin(b), 0, np.cos(b)]) * .018; p = np.array([x, .43, z]); V = np.array([p - S * .5, p + S * .5, p + d * .5 + Y * L * .7 + S, p + d * .5 + Y * L * .7 - S, p + d + Y * L * .85]); e.out.add(n, 'HLeaf', V, np.tile((Y + d) / np.linalg.norm(Y + d), (5, 1)), [[0, 1, 2], [0, 2, 3], [3, 2, 4]])
FN = {k: v for k, v in globals().items() if callable(v) and getattr(v, '__module__', '') == __name__}
