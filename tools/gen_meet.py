"""Mobiliario de las quedadas: altavoces, mesa de pinchadiscos, torre de luz, carpa, puesto de comida, arco, conos, sillas…
Uso: python tools/gen_meet.py. Escribe assets/shop/quedada.glb (origen en el suelo, de frente hacia -Z), con la oclusión en los vértices."""
import sys, os
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from gen_shop import Eng, rot, at, ring, rng, save, I3
from shape import *
DK, PL, CR, RD, BL, Y, WD = 'SDark', 'SPlastic', 'SChrome', 'SRed', 'SBlue', 'SYellow', 'SWood'
def tube(e, n, pts, r, mat, smooth=0): e.pip(n, [tuple(p) for p in pts], r, mat, None, smooth)


def quedada():
    e = Eng()
    # pila de altavoces: dos cajas de graves y una de medios, con sus conos
    for y, h in ((.36, .33), (1.05, .33)):
        e.blk('altavoz', (0, y, .02), (.50, h, .40), DK, .012); e.blk('altavoz', (0, y, -.385), (.485, h - .015, .006), PL, .003)
        for s in (-1, 1):
            e.lat('altavoz', PL, [(-.400, .205), (-.408, .200), (-.404, .165), (-.372, .10), (-.360, .062), (-.366, .055), (-.376, .030), (-.379, 0)], (s * .24, y, 0), 'z', 26)
            e.lat('altavoz', CR, [(-.402, .212), (-.410, .212), (-.410, .200), (-.402, .200)], (s * .24, y, 0), 'z', 26)
        [e.blk('altavoz', (s * .503, y, .02), (.004, .035, .09), PL, .002) for s in (-1, 1)]; [e.blk('altavoz', (s * .47, y + t * (h - .02), .02), (.032, .022, .402), CR, .004) for s in (-1, 1) for t in (-1, 1)]
    e.blk('altavoz', (0, 1.72, .06), (.40, .31, .32), DK, .012); e.blk('altavoz', (0, 1.72, -.262), (.385, .295, .005), PL, .003); e.lat('altavoz', PL, [(-.272, .175), (-.280, .17), (-.276, .14), (-.250, .08), (-.243, .045), (-.250, 0)], (-.13, 1.66, 0), 'z', 24); e.lat('altavoz', CR, [(-.274, .182), (-.283, .182), (-.283, .170), (-.274, .170)], (-.13, 1.66, 0), 'z', 24)
    e.blk('altavoz', (.21, 1.72, -.268), (.13, .20, .006), DK, .004); [e.blk('altavoz', (.21, y, -.276), (.12, .006, .004), PL, .001) for y in np.linspace(1.56, 1.88, 9)]; e.blk('altavoz', (0, 2.05, -.27), (.05, .012, .004), 'MLed', .001)
    # mesa de pinchadiscos
    e.blk('mesa_dj', (0, .94, 0), (1.15, .025, .42), DK, .006); e.blk('mesa_dj', (0, .47, -.405), (1.13, .455, .010), 'MCloth', .004); [e.blk('mesa_dj', (s * 1.13, .47, 0), (.010, .455, .40), 'MCloth', .004) for s in (-1, 1)]
    for q, x in enumerate(np.linspace(-1.0, 1.0, 21)): h = .06 + .30 * abs(np.sin(q * 1.9)) * (1 - .4 * abs(x)); e.blk('mesa_dj', (x, .44, -.418), (.030, h, .004), 'MLed', .001)
    for s in (-1, 1):
        e.blk('mesa_dj', (s * .56, 1.00, .02), (.23, .035, .20), PL, .008); e.lat('mesa_dj', CR, [(0, 0), (0, .135), (.016, .140), (.022, .130), (.022, 0)], (s * .56, 1.037, .0), 'y', 36); e.lat('mesa_dj', DK, [(.0, 0), (.0, .10), (.004, .10), (.005, 0)], (s * .56, 1.059, .0), 'y', 30); e.blk('mesa_dj', (s * .56, 1.040, .165), (.09, .004, .022), 'MLed', .001); e.blk('mesa_dj', (s * .56 + .195, 1.045, .06), (.010, .012, .012), CR, .002)
    e.blk('mesa_dj', (0, 1.00, .02), (.18, .035, .20), DK, .006)
    for i in range(4): [e.lat('mesa_dj', CR, [(0, 0), (0, .011), (.022, .009), (.022, 0)], (-.12 + .08 * i, 1.035, -.12 + .05 * j), 'y', 10) for j in range(4)]; e.blk('mesa_dj', (-.12 + .08 * i, 1.038, .14), (.006, .002, .05), PL, .001); e.blk('mesa_dj', (-.12 + .08 * i, 1.046, .12 + .015 * (i % 3)), (.014, .008, .008), 'EngWhite', .002)
    e.blk('mesa_dj', (.92, .985, .10), (.16, .008, .11), CR, .003); e.blk('mesa_dj', (0, .11, 0), (.16, .105, .006), CR, .003, (rot('x', -14), np.array([.92, .985, -.02]))); e.blk('mesa_dj', (0, .11, .008), (.148, .092, .002), 'MScreen', .001, (rot('x', -14), np.array([.92, .985, -.02])))
    # torre de luz con su generador
    e.blk('torre', (0, .62, 0), (.55, .38, .85), Y, .03); e.blk('torre', (0, .22, 0), (.50, .05, .95), DK, .01); [e.blk('torre', (s * .553, .66, z), (.004, .012, .25), DK, .002) for s in (-1, 1) for z in (-.4, .4)]; [e.blk('torre', (s * .553, .66 + .05 * k, z), (.004, .010, .25), DK, .002) for s in (-1, 1) for z in (-.4, .4) for k in range(-3, 4)]
    for s in (-1, 1): e.lat('torre', 'EngRubber', [(-.08, .12), (-.09, .24), (-.06, .29), (.06, .29), (.09, .24), (.08, .12)], (s * .66, .29, .1), 'x', 24); e.lat('torre', CR, [(-.05, 0), (-.05, .12), (.05, .12), (.06, .03), (.06, 0)], (s * .66, .29, .1), 'x', 16)
    for x, z in ((-.8, -.9), (.8, -.9), (-.8, .9), (.8, .9)): tube(e, 'torre', [(np.sign(x) * .45, .30, z * .85), (x, .30, z)], .028, DK); tube(e, 'torre', [(x, .02, z), (x, .42, z)], .022, CR); e.lat('torre', DK, [(0, 0), (0, .10), (.02, .09), (.02, 0)], (x, .0, z), 'y', 14)
    tube(e, 'torre', [(0, 1.0, .3), (0, 3.2, .3)], .070, 'SGray'); tube(e, 'torre', [(0, 3.0, .3), (0, 5.0, .3)], .052, 'SGray'); tube(e, 'torre', [(0, 4.8, .3), (0, 6.6, .3)], .036, 'SGray'); [e.lat('torre', DK, [(-.05, .03), (-.05, r), (.05, r), (.05, .03)], (0, y, .3), 'y', 14) for y, r in ((3.2, .088), (5.0, .068))]
    e.blk('torre', (0, 6.62, .3), (.85, .030, .030), 'SGray', .006); e.blk('torre', (0, 6.22, .3), (.85, .030, .030), 'SGray', .006)
    for x in (-.62, .62):
        for y in (6.62, 6.22): A = rot('x', -28); p = np.array([x, y, .12]); e.blk('torre', (0, 0, 0), (.20, .14, .07), DK, .02, (A, p)); e.blk('torre', (0, 0, -.074), (.18, .12, .004), 'MFlood', .002, (A, p)); [e.blk('torre', (k, 0, .085), (.006, .11, .025), DK, .002, (A, p)) for k in np.linspace(-.15, .15, 7)]
    tube(e, 'torre', [(.0, 1.0, .3), (.12, .98, .1), (.3, 1.01, .0)], .016, 'EngRubber', 20)
    # carpa de 3 × 3
    for x in (-1.5, 1.5):
        for z in (-1.5, 1.5): e.blk('carpa', (x, 1.08, z), (.022, 1.08, .022), 'SGray', .004); e.blk('carpa', (x, .02, z), (.07, .015, .07), DK, .004)
    def roof(o):
        n = 14; V, N, F = [], [], []
        for q in range(4):
            A = rot('y', 90 * q); b = len(V)
            for i in range(n + 1):
                for j in range(n + 1): u, v = i / n, j / n; s = u * 1.56; x = (2 * v - 1) * s; y = 3.05 - .92 * u - .16 * np.sin(np.pi * u) + .035 * np.sin(np.pi * v) * u; V.append(A @ [x, y, -s])
            for i in range(n):
                for j in range(n): a = b + i * (n + 1) + j; F += [(a, a + n + 1, a + n + 2), (a, a + n + 2, a + 1)]
            for i in range(n + 1):
                for j in range(n + 1): N.append(A @ (np.array([0, 1.56, -.92 - .16 * np.pi * np.cos(np.pi * i / n)]) / np.linalg.norm([1.56, .92 + .16 * np.pi * np.cos(np.pi * i / n)])))
        V, N, F = np.array(V), np.array(N), np.array(F); c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); f = (c * N[F[:, 0]]).sum(1) < 0; F[f] = F[f][:, [0, 2, 1]]
        o.add('n', 'MTent', V, N, F)
    e.put('carpa', roof)
    for q in range(4): A = rot('y', 90 * q); e.blk('carpa', (0, 2.03, -1.555), (1.56, .10, .004), 'MTent2', .002, (A, np.zeros(3))); tube(e, 'carpa', [A @ np.array([-1.5, 2.10, -1.5]), A @ np.array([1.5, 2.10, -1.5])], .014, 'SGray')
    tube(e, 'carpa', [(0, 2.35, 0), (0, 3.06, 0)], .018, 'SGray'); [tube(e, 'carpa', [(0, 2.45, 0), (x, 2.10, z)], .012, 'SGray') for x in (-1.5, 1.5) for z in (-1.5, 1.5)]
    # mostrador del puesto de comida, con toldo de rayas, plancha y neveras (se arrima al costado de una furgoneta, que queda detrás, en +Z)
    e.blk('puesto', (0, .52, 0), (1.45, .50, .30), 'MCloth2', .012); e.blk('puesto', (0, 1.04, -.04), (1.52, .025, .40), WD, .008); e.blk('puesto', (-.70, 1.10, .02), (.42, .045, .24), CR, .008); [e.blk('puesto', (-.70, 1.150, z), (.38, .004, .008), DK, .001) for z in np.linspace(-.17, .20, 9)]
    for i, (x, z) in enumerate([(-.95, -.08), (-.80, .05), (-.62, -.05), (-.50, .10)]): e.lat('puesto', 'SRust', [(0, 0), (0, .048), (.018, .052), (.026, .02), (.026, 0)], (x, 1.155, z), 'y', 14)
    for i in range(5): e.lat('puesto', [RD, Y, 'EngWhite'][i % 3], [(0, 0), (0, .032), (.13, .032), (.16, .012), (.19, .010), (.19, 0)], (.10 + .10 * i, 1.065, .12), 'y', 12)
    e.blk('puesto', (.98, 1.17, .02), (.30, .105, .20), 'SGlass', .02); [e.lat('puesto', c, [(0, 0), (0, .030), (.115, .030), (.118, 0)], (.80 + .09 * i, 1.28, -.05 + .05 * (i % 2)), 'y', 12) for i, c in enumerate([RD, BL, 'SGreen', Y])]
    for i in range(12): A = rot('x', 20); x = -1.60 + (i + .5) * 3.2 / 12; e.blk('puesto', (x, 0, -.55), (3.2 / 24, .008, .62), 'MTent' if i % 2 else 'MTent2', .002, (A, np.array([0, 2.42, .30]))); e.blk('puesto', (x, 2.12, -.80), (3.2 / 24, .07, .004), 'MTent2' if i % 2 else 'MTent', .002)
    for s in (-1, 1): tube(e, 'puesto', [(s * 1.56, 0, -.78), (s * 1.56, 2.20, -.78)], .020, 'SGray'); tube(e, 'puesto', [(s * 1.56, 2.19, -.78), (s * 1.56, 2.42, .30)], .016, 'SGray'); tube(e, 'puesto', [(s * 1.56, 0, .28), (s * 1.56, 2.42, .30)], .020, 'SGray')
    e.blk('puesto', (0, 2.12, .20), (1.30, .03, .03), 'MFlood', .006)
    # arco hinchable de entrada: 9 m de luz
    t = np.linspace(0, np.pi, 9); P = [(-5.0, .0, 0), (-5.0, 3.6, 0)] + [(-5.0 + 1.3 * (1 - np.cos(a)), 3.6 + 1.3 * np.sin(a), 0) for a in np.linspace(0, np.pi / 2, 7)[1:]] + [(5.0 - 1.3 * (1 - np.cos(a)), 3.6 + 1.3 * np.sin(a), 0) for a in np.linspace(np.pi / 2, 0, 7)] + [(5.0, 0, 0)]
    tube(e, 'arco', P, .46, 'MInflate'); [e.lat('arco', 'MInflate2', [(-.20, .468), (-.20, .482), (.20, .482), (.20, .468)], (s * 5.0, y, 0), 'y', 24) for s in (-1, 1) for y in (.8, 1.9, 3.0)]; [e.blk('arco', (s * 5.0, .03, 0), (.62, .03, .62), DK, .01) for s in (-1, 1)]; [tube(e, 'arco', [(s * 5.0, 3.4, z * .4), (s * 6.4, .02, z * 1.8)], .008, 'EngRubber') for s in (-1, 1) for z in (-1, 1)]
    e.blk('arco', (0, 4.90, 0), (3.25, .62, .30), 'MInflate2', .12)
    # cono, silla plegable, nevera, poste de guirnalda, valla, mesa de trofeos, extintor, bidón
    e.blk('cono', (0, .015, 0), (.17, .015, .17), 'SOrange', .008); e.lat('cono', 'SOrange', [(.02, .125), (.60, .032), (.62, .026), (.62, 0)], (0, 0, 0), 'y', 20); [e.lat('cono', 'EngWhite', [(a, .1285 - .160 * (a - .02) + .001), (a, .1285 - .160 * (a - .02) + .004), (b, .1285 - .160 * (b - .02) + .004), (b, .1285 - .160 * (b - .02) + .001)], (0, 0, 0), 'y', 20) for a, b in ((.20, .32), (.40, .49))]
    for s in (-1, 1): tube(e, 'silla', [(s * .25, .02, -.24), (s * .25, .80, .28)], .011, CR); tube(e, 'silla', [(s * .23, .02, .24), (s * .23, .44, -.22)], .011, CR)
    e.blk('silla', (0, .43, -.01), (.225, .010, .20), 'MCloth2', .006); e.blk('silla', (0, .68, .20), (.24, .12, .008), 'MCloth2', .006, None); tube(e, 'silla', [(-.25, .80, .28), (.25, .80, .28)], .011, CR); tube(e, 'silla', [(-.25, .02, -.24), (.25, .02, -.24)], .010, CR); tube(e, 'silla', [(-.23, .02, .24), (.23, .02, .24)], .010, CR)
    e.blk('nevera', (0, .17, 0), (.29, .16, .18), BL, .025); e.blk('nevera', (0, .355, 0), (.30, .030, .19), 'EngWhite', .020); tube(e, 'nevera', [(-.31, .24, 0), (-.32, .42, 0), (.32, .42, 0), (.31, .24, 0)], .010, 'EngWhite')
    e.lat('poste', DK, [(0, 0), (0, .24), (.06, .24), (.08, .20), (.08, .03), (.09, 0)], (0, 0, 0), 'y', 20); tube(e, 'poste', [(0, .05, 0), (0, 3.6, 0)], .024, 'SGray'); e.lat('poste', DK, [(0, 0), (0, .035), (.05, .030), (.05, 0)], (0, 3.58, 0), 'y', 12)
    tube(e, 'valla', [(-1.10, .20, 0), (-1.10, 1.02, 0), (-1.02, 1.10, 0), (1.02, 1.10, 0), (1.10, 1.02, 0), (1.10, .20, 0), (-1.10, .20, 0)], .019, 'SSteel'); [tube(e, 'valla', [(x, .20, 0), (x, 1.10, 0)], .007, 'SSteel') for x in np.linspace(-1.0, 1.0, 17)]; [tube(e, 'valla', [(s * .85, .20, 0), (s * .85, .03, z), (s * .85, .015, z * 1.15)], .015, 'SSteel') for s in (-1, 1) for z in (-.28, .28)]
    e.blk('premios', (0, .75, 0), (.90, .02, .35), WD, .006); e.blk('premios', (0, .38, 0), (.88, .365, .33), 'MCloth', .006)
    for x, h, m in ((0, 1.25, 'MGold'), (-.45, 1.0, 'MSilver'), (.45, .85, 'MBronze')): e.blk('premios', (x, .80, 0), (.075, .03, .075), 'EngBlack', .006); e.lat('premios', m, [(.83, 0), (.83, .045), (.85, .040), (.90, .014), (.80 + .20 * h, .014), (.82 + .22 * h, .035), (.80 + .36 * h, .085), (.80 + .40 * h, .095), (.80 + .40 * h, .088), (.81 + .24 * h, .02), (.81 + .24 * h, 0)], (x, 0, 0), 'y', 22); [tube(e, 'premios', [(x + s * .075, .80 + .36 * h, 0), (x + s * .135, .80 + .37 * h, 0), (x + s * .13, .80 + .29 * h, 0), (x + s * .055, .80 + .26 * h, 0)], .008, m, 14) for s in (-1, 1)]
    e.lat('bidon', RD, [(0, 0), (0, .285), (.02, .295), (.29, .285), (.30, .297), (.31, .285), (.58, .285), (.59, .297), (.60, .285), (.86, .285), (.88, .295), (.88, .275), (.865, .270), (.865, 0)], (0, 0, 0), 'y', 28)
    return e


if __name__ == '__main__': save('quedada', quedada())
