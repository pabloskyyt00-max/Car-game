"""Taller y desguace: herramientas, elevador, grúas, camión de asistencia, nave y piezas de chasis.
Uso: python tools/gen_shop.py [chasis|taller|desguace]. Escribe assets/shop/<nombre>.glb con la oclusión en los vértices."""
import json, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path[:0] = [R + '/tools', R + '/tools/cars']
import numpy as np
from shape import *; import parts; from kit3 import block
from gen_engines import Eng, cyl, bx, gear, belt, hull, ao_node, AL, IR, ST, BK, RU, PA, CU, HO, BR, WH
I3 = np.eye(3)
def rot(ax, deg): a = np.radians(deg); c, s = np.cos(a), np.sin(a); return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax], float)
def at(p, A=I3): return (A, np.array(p, float))
def rng(n, r): return [(r * np.cos(a), r * np.sin(a)) for a in np.linspace(0, 2 * np.pi, n, endpoint=False)]
def ring(e, n, mat, c, r, t, ax='z', k=26): e.lat(n, mat, [(-t, r - t), (-t, r + t), (t, r + t), (t, r - t), (-t, r - t)], c, ax, k)


def chasis():
    e = Eng()
    # suspensión: amortiguador con muelle, brazo y buje, con el centro de la rueda en el origen y el coche hacia -X
    e.lat('amort', BK, [(-.05, 0), (-.05, .026), (.20, .026), (.20, .022), (.21, .010)], (-.10, 0, 0), 'y', 18); e.lat('amort', ST, [(.20, .010), (.40, .010)], (-.10, 0, 0), 'y', 12); e.lat('amort', IR, [(.12, .02), (.12, .062), (.126, .064), (.13, .03)], (-.10, 0, 0), 'y', 24); e.lat('amort', IR, [(.395, 0), (.395, .066), (.405, .070), (.42, .05), (.42, 0)], (-.10, 0, 0), 'y', 24)
    t = np.linspace(0, 1, 120); e.pip('amort', np.stack([-.10 + .052 * np.cos(t * 6.5 * 2 * np.pi), .135 + .25 * t, .052 * np.sin(t * 6.5 * 2 * np.pi)], 1), .0068, PA); e.blk('amort', (-.10, -.065, 0), (.020, .022, .016), IR)
    e.bolt('amort', (-.10, .42, .035), (0, 1, 0)); e.bolt('amort', (-.10, .42, -.035), (0, 1, 0)); e.bolt('amort', (-.08, -.065, 0), (1, 0, 0)); e.way('amort', (-.4, .5, 0))
    e.sol('brazo', lambda P: np.maximum(smin(smin(capsule(P, (-.09, -.12, 0), (-.40, -.10, -.16), .024), capsule(P, (-.09, -.12, 0), (-.40, -.10, .16), .024), .03), capsule(P, (-.36, -.10, -.14), (-.36, -.10, .14), .014), .01), np.abs(P[:, 1] + .12 - (P[:, 0] + .09) * -.065) - .020), [-.46, -.17, -.22], [-.04, -.05, .22], .006, IR)
    for z in (-.16, .16): e.lat('brazo', RU, [(-.03, .008), (-.03, .024), (.03, .024), (.03, .008)], (-.41, -.10, z), 'z', 16); e.bolt('brazo', (-.41, -.10, z + .032), (0, 0, 1))
    e.lat('brazo', ST, [(-.02, .0), (-.02, .018), (.02, .016), (.045, .008), (.045, 0)], (-.085, -.115, 0), 'y', 14); e.way('brazo', (-.2, -1, 0))
    e.sol('buje', lambda P: smin(smin(cyl(P, (0, 0), .052, -.08, -.02, 0), capsule(P, (-.06, 0, 0), (-.085, -.10, 0), .022), .02), capsule(P, (-.06, 0, 0), (-.10, .09, 0), .022), .02), [-.15, -.14, -.07], [.0, .13, .07], .005, IR); e.lat('buje', ST, [(-.022, .0), (-.022, .070), (-.010, .072), (-.010, .036), (.018, .033), (.018, 0)], (0, 0, 0), 'x', 28)
    for y, z in rng(5, .053): e.lat('buje', ST, [(-.01, .006), (.022, .006), (.024, 0)], (0, y, z), 'x', 8)
    e.bolt('buje', (.019, 0, 0), (1, 0, 0)); e.way('buje', (1, 0, 0))
    # línea de escape, catalizador, transmisión, depósito (a lo largo de Z, origen en el centro del coche)
    e.pip('escape_sis', [(.10, .0, -.55), (.10, 0, .30), (.16, .02, .62), (.16, .06, .95), (.12, .02, 1.25), (.10, 0, 1.45)], .028, HO, None, 40); e.sol('escape_sis', lambda P: np.maximum(np.sqrt(((P[:, 0] - 0) / 1.6) ** 2 + (P[:, 1]) ** 2) - .085, np.abs(P[:, 2] - 1.55) - .16) if False else rbox(P, (0, .01, 1.62), (.26, .075, .13), .065), [-.30, -.09, 1.44], [.30, .12, 1.80], .010, HO); e.pip('escape_sis', [(-.18, 0, 1.70), (-.18, -.005, 1.95)], .026, ST); e.pip('escape_sis', [(.18, 0, 1.70), (.18, -.005, 1.95)], .026, ST); e.sol('escape_sis', lambda P: ellipsoid(P, (.10, 0, .10), (.075, .055, .20)), [0, -.08, -.14], [.20, .08, .34], .009, HO)
    for z in (-.55, .62, 1.45): e.bolt('escape_sis', (.13, .03, z), (0, -1, 0))
    e.way('escape_sis', (0, -1, 0))
    e.sol('catalizador', lambda P: smin(capsule(P * [1, 1.25, 1], (0, 0, -.10), (0, 0, .10), .066), capsule(P, (0, 0, -.22), (0, 0, .22), .028), .04), [-.09, -.08, -.27], [.09, .08, .27], .007, HO); e.lat('catalizador', IR, [(-.25, .02), (-.25, .05), (-.238, .05), (-.238, .02)], n=20); e.lat('catalizador', IR, [(.238, .02), (.238, .05), (.25, .05), (.25, .02)], n=20); e.lat('catalizador', ST, [(0, .010), (.03, .010), (.03, .006), (.06, .005)], (0, .05, -.06), 'y', 8); e.pip('catalizador', [(0, .11, -.06), (.06, .13, .02), (.10, .13, .16)], .004, BK, None, 10)
    for z in (-.25, .25): e.bolt('catalizador', (.038, 0, z), (0, 0, np.sign(z)))
    e.way('catalizador', (0, -1, 0))
    e.lat('transmision', ST, [(-.50, .0), (-.50, .030), (-.46, .034), (.46, .034), (.50, .030), (.50, 0)], n=20); [e.blk('transmision', (0, 0, z), (.042, .014, .018), IR) for z in (-.52, .52)]; [e.blk('transmision', (0, 0, z), (.014, .042, .018), IR) for z in (-.55, .55)]
    for z in (-.57, .57): e.bolt('transmision', (.02, .0, z), (0, 0, np.sign(z)))
    e.way('transmision', (0, -1, 0))
    e.sol('diferencial', lambda P: smin(smin(ellipsoid(P, (0, 0, 0), (.115, .115, .105)), cyl(P, (0, 0), .040, -.19, 0, 2), .03), capsule(P, (-.20, 0, .0), (.20, 0, .0), .034), .02), [-.25, -.13, -.21], [.25, .13, .13], .007, IR); e.lat('diferencial', AL, [(.085, .10), (.105, .085), (.115, .05), (.115, 0)], n=26)
    for s in (-1, 1): e.pip('diferencial', [(s * .24, 0, 0), (s * .62, 0, 0)], .014, ST); [e.lat('diferencial', RU, [(-.05, .016), (-.03, .026), (-.02, .022), (0, .034), (.01, .028), (.03, .042), (.04, .042), (.04, .01)][::1], (s * x, 0, 0), 'x', 16, at((0, 0, 0))) for x in (.28, .58)]
    for x, y in rng(8, .092): e.bolt('diferencial', (x, y, .098), (0, 0, 1))
    e.way('diferencial', (0, -1, 0))
    e.sol('deposito', lambda P: smin(rbox(P, (0, 0, 0), (.36, .095, .22), .05), np.maximum(rbox(P, (0, 0, 0), (.365, .100, .20), .05), np.abs(np.abs(P[:, 0]) - .16) - .016), .006), [-.42, -.14, -.28], [.42, .14, .28], .012, BK); [e.blk('deposito', (x, -.105, 0), (.018, .003, .24), ST) for x in (-.16, .16)]; e.pip('deposito', [(.34, .05, .05), (.48, .14, .05), (.52, .30, .05)], .022, BK, None, 14)
    for x in (-.16, .16):
        for z in (-.23, .23): e.bolt('deposito', (x, -.108, z), (0, -1, 0))
    e.way('deposito', (0, -1, 0))
    e.lat('bomba_comb', BK, [(-.09, 0), (-.09, .048), (.05, .052), (.05, .070), (.06, .072), (.06, 0)], (0, 0, 0), 'y', 24); e.lat('bomba_comb', ST, [(-.10, 0), (-.10, .02), (-.09, .02)], (.012, 0, 0), 'y', 12); e.pip('bomba_comb', [(.02, .06, 0), (.02, .10, .01), (.10, .11, .03)], .007, BK, None, 10); e.bolt('bomba_comb', (.055, .06, 0), (0, 1, 0)); e.bolt('bomba_comb', (-.055, .06, 0), (0, 1, 0)); e.way('bomba_comb', (0, 1, 0))
    e.pip('direccion', [(-.60, 0, 0), (.60, 0, 0)], .009, ST); e.lat('direccion', AL, [(-.30, .0), (-.30, .026), (.30, .026), (.30, 0)], (0, 0, 0), 'x', 18); [e.lat('direccion', RU, [(q * .022 - .055, .030 if q % 2 else .022) for q in range(6)], (s * .36, 0, 0), 'x', 14) for s in (-1, 1)]; e.sol('direccion', lambda P: capsule(P, (-.18, 0, 0), (-.18, .10, .03), .030), [-.24, -.05, -.05], [-.12, .15, .08], .006, AL); e.pip('direccion', [(-.18, .10, .03), (-.18, .20, .16)], .010, ST)
    for x in (-.22, .22): e.blk('direccion', (x, 0, .03), (.016, .03, .012), IR); e.bolt('direccion', (x, .015, .043), (0, 0, 1))
    e.way('direccion', (0, -.4, -1))
    # vano: radiador con ventiladores, batería, filtro y centralita
    e.blk('radiador', (0, 0, 0), (.30, .19, .014), IR, .002); [e.blk('radiador', (0, y, -.015), (.295, .0022, .002), ST, .0005) for y in np.linspace(-.18, .18, 26)]; [e.blk('radiador', (s * .325, 0, 0), (.024, .20, .026), BK, .008) for s in (-1, 1)]; e.blk('radiador', (0, 0, .030), (.29, .185, .012), BK, .004)
    for s in (-1, 1): ring(e, 'radiador', BK, (s * .145, 0, .045), .125, .006); [e.blk('radiador', (0, 0, 0), (.012, .058, .003), BK, .002, (rot('z', q * 60) @ rot('y', 25), np.array([s * .145, 0, .046]) + rot('z', q * 60) @ np.array([0, .062, 0]))) for q in range(6)]; e.lat('radiador', BK, [(.03, 0), (.03, .032), (.055, .032), (.055, 0)], (s * .145, 0, 0), 'z', 16)
    e.lat('radiador', ST, [(.19, .0), (.19, .022), (.205, .026), (.212, 0)], (.325, 0, 0), 'y', 14); e.pip('radiador', [(.325, .14, .02), (.32, .15, .10), (.22, .17, .20)], .019, RU, None, 14); e.pip('radiador', [(-.325, -.14, .02), (-.31, -.15, .10), (-.18, -.13, .20)], .019, RU, None, 14)
    for s in (-1, 1): e.bolt('radiador', (s * .325, .205, 0), (0, 1, 0)); e.bolt('radiador', (s * .325, -.17, -.027), (0, 0, -1))
    e.way('radiador', (0, 1, 0))
    e.blk('bateria', (0, 0, 0), (.12, .085, .086), BK, .008); e.blk('bateria', (0, .088, 0), (.122, .006, .088), 'EngWhite', .003); [e.lat('bateria', m, [(.094, 0), (.094, .010), (.112, .009), (.112, 0)], (x, 0, -.05), 'y', 12) for x, m in ((-.085, PA), (.085, BK))]; e.pip('bateria', [(-.085, .112, -.05), (-.085, .13, .0), (-.03, .11, .13)], .008, PA, None, 12); e.pip('bateria', [(.085, .112, -.05), (.085, .13, .0), (.05, .10, .13)], .008, BK, None, 12); e.blk('bateria', (0, .03, -.087), (.09, .035, .001), PA, .0005); e.bolt('bateria', (-.085, .115, -.05), (0, 1, 0)); e.bolt('bateria', (.085, .115, -.05), (0, 1, 0)); e.way('bateria', (0, 1, 0))
    e.sol('filtro_aire', lambda P: smin(rbox(P, (0, 0, 0), (.13, .07, .10), .02), np.maximum(rbox(P, (0, .03, 0), (.136, .045, .106), .02), np.abs(((P[:, 0] / .03) % 1) - .5) * .03 - .005), .004), [-.16, -.09, -.13], [.16, .10, .13], .007, BK); [e.lat('filtro_aire', RU, [(q * .016, .040 if q % 2 else .034) for q in range(10)], (.12, .0, 0), 'x', 18)]; e.bolt('filtro_aire', (-.11, .075, .08), (0, 1, 0)); e.bolt('filtro_aire', (-.11, .075, -.08), (0, 1, 0)); e.bolt('filtro_aire', (.11, .075, .08), (0, 1, 0)); e.way('filtro_aire', (0, 1, 0))
    e.blk('centralita', (0, 0, 0), (.085, .018, .065), AL, .005); [e.blk('centralita', (0, .019, z), (.08, .004, .003), AL, .001) for z in np.linspace(-.055, .055, 8)]; e.blk('centralita', (0, 0, .075), (.06, .014, .012), BK, .002); e.pip('centralita', [(0, 0, .085), (0, -.02, .16), (-.06, -.06, .22)], .016, BK, None, 12); e.bolt('centralita', (.075, .018, .055), (0, 1, 0)); e.bolt('centralita', (-.075, .018, -.055), (0, 1, 0)); e.way('centralita', (0, 1, 0))
    # estructura que queda a la vista al faltar paneles (x en semianchos de 1 m: se escala en el juego)
    e.sol('travesano', lambda P: (lambda Q: smin(rbox(Q, (0, 0, 0), (.74, .055, .022), .012), rbox(Q, (0, .20, .05), (.66, .018, .018), .008), .004))(np.c_[P[:, 0], P[:, 1], P[:, 2] - .10 * P[:, 0] ** 2]), [-.80, -.10, -.05], [.80, .26, .20], .012, IR); [e.blk('travesano', (s * .46, .09, .05), (.030, .15, .020), IR) for s in (-1, 1)]; [e.blk('travesano', (s * .46, 0, .16), (.045, .055, .14), IR) for s in (-1, 1)]
    e.way('travesano', (0, 0, -1)); return e


def taller():
    e = Eng(); Y, RD, BL, DK, WD, PL, CD = 'SYellow', 'SRed', 'SBlue', 'SDark', 'SWood', 'SPlastic', 'SCard'; CR = 'SChrome'
    # elevador de dos columnas: columna (se repite en espejo) y carro con sus brazos
    e.blk('columna', (0, 1.55, 0), (.09, 1.55, .15), BL, .012); e.blk('columna', (-.085, 1.5, 0), (.012, 1.48, .075), DK, .004); e.blk('columna', (0, .012, 0), (.24, .012, .30), BL, .006); e.blk('columna', (0, 3.13, 0), (.12, .03, .18), DK, .01); [e.lat('columna', CR, [(.024, 0), (.024, .022), (.05, .022), (.05, .010), (.09, .010), (.09, 0)], (x, 0, z), 'y', 6) for x in (-.18, .18) for z in (-.24, .24)]
    e.blk('columna', (.10, 1.45, 0), (.03, .16, .10), PL, .01); e.lat('columna', RD, [(0, .0), (0, .026), (.014, .022), (.016, 0)], (.13, 1.52, .04), 'x', 14); e.lat('columna', 'SGreen', [(0, .0), (0, .020), (.010, .018), (.012, 0)], (.13, 1.44, -.03), 'x', 14); e.lat('columna', DK, [(1.7, 0), (1.7, .07), (2.05, .07), (2.05, 0)], (.17, 0, 0), 'y', 18); e.pip('columna', [(.13, 1.60, 0), (.14, 1.66, 0), (.17, 1.70, 0)], .008, BK, None, 8)
    [e.blk('columna', (-.0, y, -.151), (.088, .05, .001), Y, .0005) for y in (.25, .45, .65)]
    e.blk('carro', (-.05, 0, 0), (.055, .24, .17), Y, .010); e.blk('carro', (-.14, -.14, 0), (.055, .035, .20), Y, .008)
    for s in (-1, 1):
        a = np.array([-.17, -.14, s * .16]); b = np.array([-.76, -.14, s * .62]); d = b - a; L = np.linalg.norm(d); A = rot('y', -np.degrees(np.arctan2(d[2], d[0]))); e.blk('carro', (L * .32, 0, 0), (L * .34, .036, .048), Y, .006, (A, a)); e.blk('carro', (L * .74, 0, 0), (L * .28, .026, .036), DK, .005, (A, a)); e.lat('carro', DK, [(-.03, 0), (-.03, .055), (.03, .055), (.03, .035), (.07, .035), (.07, .062), (.09, .062), (.09, 0)], b, 'y', 22); e.lat('carro', CR, [(-.05, .0), (-.05, .02), (.05, .02), (.05, 0)], a, 'y', 14)
    # grúa de motor
    for s in (-1, 1): e.pip('grua', [(s * .28, .10, .55), (s * .42, .10, -.85)], .032, RD); [e.lat('grua', DK, [(-.02, 0), (-.02, .045), (.02, .045), (.02, 0)], (s * x, .045, z), 'x', 18) for x, z in ((.28, .58), (.42, -.85))]
    e.blk('grua', (0, .10, .55), (.32, .035, .035), RD, .006); e.blk('grua', (0, .80, .50), (.035, .72, .040), RD, .006); e.pip('grua', [(0, .12, .20), (0, .75, .48)], .022, RD); [e.pip('grua', [(s * .28, .10, .2), (0, .10, .2)], .022, RD) for s in (-1, 1)]; e.lat('grua', DK, [(0, 0), (0, .040), (.10, .044), (.42, .044), (.42, 0)], (0, .55, .40), 'y', 20); e.pip('grua', [(.04, .60, .40), (.10, .62, .46), (.10, 1.0, .75)], .011, CR, None, 14)
    e.blk('grua_brazo', (0, 0, -.55), (.030, .038, .62), RD, .006); e.blk('grua_brazo', (0, 0, -1.16), (.022, .028, .18), DK, .004); e.lat('grua_brazo', CR, [(-.045, 0), (-.045, .018), (.045, .018), (.045, 0)], (0, 0, 0), 'x', 14); e.pip('grua_brazo', [(0, -.02, -1.28), (0, -.18, -1.28)], .008, CR); e.pip('grua_brazo', [(0, -.18, -1.28), (.03, -.22, -1.28), (.02, -.27, -1.28), (-.02, -.26, -1.28)], .010, CR, None, 14); e.pip('grua_brazo', [(-.26, -.42, -1.28), (0, -.24, -1.28), (.26, -.42, -1.28)], .006, CR)
    e.lat('grua_piston', CR, [(0, 0), (0, .020), (1, .020), (1, 0)], (0, 0, 0), 'y', 16)
    # soporte de motor giratorio
    for s in (-1, 1): e.pip('soporte', [(s * .10, .09, .52), (s * .36, .09, -.38)], .028, BL); e.lat('soporte', DK, [(-.02, 0), (-.02, .045), (.02, .045), (.02, 0)], (s * .36, .045, -.38), 'x', 18); e.lat('soporte', DK, [(-.02, 0), (-.02, .045), (.02, .045), (.02, 0)], (s * .16, .045, .54), 'x', 18)
    e.blk('soporte', (0, .09, .52), (.20, .032, .032), BL, .006); e.blk('soporte', (0, .50, .52), (.036, .42, .036), BL, .006); e.lat('soporte', BL, [(.36, 0), (.36, .055), (.66, .055), (.66, 0)], (0, .92, 0), 'z', 22); e.pip('soporte', [(0, .92, .66), (0, 1.02, .68), (0, 1.16, .68)], .010, CR); e.lat('soporte', BL, [(.33, 0), (.33, .10), (.36, .10), (.36, 0)], (0, .92, 0), 'z', 26); e.blk('soporte', (0, .11, .05), (.24, .010, .30), DK, .004)
    for q in range(4): p = rot('z', 45 + 90 * q) @ np.array([.15, 0, 0]); e.blk('soporte', (.07, 0, 0), (.09, .018, .010), BL, .003, (rot('z', 45 + 90 * q), np.array([0, .92, .325]))); e.pip('soporte', [p + [0, .92, .33], p + [0, .92, .20]], .012, CR)
    # banco de trabajo con tornillo, carro de herramientas, bandeja, estantería, compresor…
    e.blk('banco', (0, .90, 0), (1.10, .035, .36), WD, .008); [e.blk('banco', (x, .43, z), (.035, .43, .035), DK, .004) for x in (-1.02, 1.02) for z in (-.29, .29)]; e.blk('banco', (0, .28, 0), (1.04, .014, .32), DK, .003); [e.blk('banco', (.62, .72, z), (.38, .125, .30), RD if z == 0 else RD, .008) for z in (0,)]; [e.blk('banco', (.62, y, -.303), (.36, .035, .006), DK, .003) for y in (.80, .72, .64)]; [e.pip('banco', [(.48, y + .01, -.33), (.76, y + .01, -.33)], .007, CR) for y in (.80, .72, .64)]
    e.sol('banco', lambda P: smin(rbox(P, (-.70, 1.00, -.22), (.075, .060, .10), .02), np.minimum(rbox(P, (-.70, 1.07, -.30), (.090, .035, .022), .008), rbox(P, (-.70, 1.07, -.38), (.090, .035, .018), .008)), .01), [-.83, .92, -.44], [-.58, 1.13, -.08], .008, BL); e.pip('banco', [(-.70, 1.02, -.10), (-.70, 1.02, -.48)], .016, CR); e.pip('banco', [(-.78, 1.02, -.48), (-.62, 1.02, -.48)], .007, CR)
    e.blk('banco', (-.10, .965, .10), (.10, .03, .06), 'SGreen', .006); e.lat('banco', DK, [(.935, 0), (.935, .045), (1.10, .045), (1.12, .02), (1.15, .02), (1.15, 0)], (.20, 0, .15), 'y', 18); e.lat('banco', Y, [(.935, 0), (.935, .038), (1.08, .038), (1.10, .014), (1.13, .014), (1.13, 0)], (.34, 0, .17), 'y', 18)
    e.blk('carro_her', (0, .52, 0), (.34, .40, .23), RD, .012); [e.blk('carro_her', (0, y, -.234), (.315, h, .006), RD, .004) for y, h in ((.86, .025), (.79, .035), (.70, .042), (.59, .055), (.45, .070), (.26, .10))]; [e.blk('carro_her', (0, y, -.246), (.28, .007, .008), CR, .002) for y in (.875, .815, .73, .635, .51, .345)]; e.blk('carro_her', (0, .93, 0), (.35, .012, .24), DK, .006); [e.lat('carro_her', DK, [(-.018, 0), (-.018, .055), (.018, .055), (.018, 0)], (x, .055, z), 'x', 18) for x in (-.28, .28) for z in (-.17, .17)]; e.pip('carro_her', [(.35, .84, -.14), (.42, .86, -.14), (.42, .86, .14), (.35, .84, .14)], .012, CR, None, 18)
    for i, x in enumerate(np.linspace(-.24, .10, 7)): e.pip('carro_her', [(x, .95, -.12 + .01 * i), (x + .01, .95, .04)], .005 + .0006 * i, CR); ring(e, 'carro_her', CR, (x, .952, -.13 + .01 * i), .011 + .001 * i, .004, 'y', 10)
    e.lat('carro_her', DK, [(0, 0), (0, .032), (.09, .034), (.10, .022), (.13, .020), (.13, 0)], (.22, .975, .02), 'z', 16); e.blk('carro_her', (.22, .90 + .02, .05), (.016, .05, .024), DK, .006)
    e.blk('bandeja', (0, .78, 0), (.46, .008, .30), DK, .004); [e.blk('bandeja', (0, .80, s * .295), (.46, .025, .006), DK, .003) for s in (-1, 1)]; [e.blk('bandeja', (s * .455, .80, 0), (.006, .025, .30), DK, .003) for s in (-1, 1)]; e.blk('bandeja', (0, .30, 0), (.46, .008, .30), DK, .004); [e.pip('bandeja', [(x, .08, z), (x, .80, z)], .014, CR) for x in (-.44, .44) for z in (-.28, .28)]; [e.lat('bandeja', DK, [(-.014, 0), (-.014, .04), (.014, .04), (.014, 0)], (x, .04, z), 'x', 16) for x in (-.44, .44) for z in (-.28, .28)]
    for y in (.12, .72, 1.32, 1.92): e.blk('estanteria', (0, y, 0), (1.0, .018, .26), DK, .004)
    [e.blk('estanteria', (x, 1.05, z), (.022, 1.05, .022), BL, .004) for x in (-.98, .98) for z in (-.24, .24)]; r = np.random.default_rng(4)
    for y in (.138, .738, 1.338, 1.938):
        x = -.90
        while x < .80: w = r.uniform(.09, .20); h = r.uniform(.07, .20); m = r.choice([CD, CD, CD, PL, RD, BL]); e.blk('estanteria', (x + w, y + h, r.uniform(-.05, .05)), (w, h, r.uniform(.12, .20)), m, .006); x += 2 * w + r.uniform(.02, .12)
    e.lat('compresor', RD, [(-.52, 0), (-.50, .12), (-.42, .20), (.42, .20), (.50, .12), (.52, 0)], (0, .34, 0), 'x', 28); e.blk('compresor', (.12, .66, 0), (.16, .10, .10), DK, .02); [e.blk('compresor', (-.18, .60 + .03 * q, 0), (.10, .006, .10), AL, .002) for q in range(8)]; e.lat('compresor', DK, [(-.02, .05), (-.02, .15), (.02, .15), (.02, .05)], (-.18, .66, .14), 'z', 24); [e.lat('compresor', DK, [(-.03, 0), (-.03, .09), (.03, .09), (.03, 0)], (-.38, .09, z), 'z', 18) for z in (-.22, .22)]; e.blk('compresor', (.38, .08, 0), (.03, .08, .12), DK, .005)
    # hidráulico de transmisión (bajo el coche), bidones, neumáticos, extintor, panel de herramientas
    [e.pip('gato', [(0, .10, 0), (x, .06, z)], .024, RD) for x, z in ((.36, .30), (-.36, .30), (.36, -.30), (-.36, -.30))]; [e.lat('gato', DK, [(-.016, 0), (-.016, .04), (.016, .04), (.016, 0)], (x, .04, z), 'x', 14) for x, z in ((.36, .30), (-.36, .30), (.36, -.30), (-.36, -.30))]; e.lat('gato', RD, [(.06, 0), (.06, .06), (.95, .06), (.95, 0)], (0, 0, 0), 'y', 18)
    e.lat('gato_plato', CR, [(-1.0, .03), (0, .03), (0, .05), (.02, .05), (.02, 0)], (0, 0, 0), 'y', 16); e.blk('gato_plato', (0, .035, 0), (.20, .014, .22), RD, .006); [e.blk('gato_plato', (s * .19, .075, 0), (.012, .05, .16), RD, .004) for s in (-1, 1)]
    e.lat('bidon', BL, [(0, 0), (0, .28), (.02, .29), (.29, .285), (.30, .296), (.32, .296), (.33, .285), (.58, .285), (.59, .296), (.61, .296), (.62, .285), (.87, .29), (.89, .28), (.87, .27), (.87, 0)], (0, 0, 0), 'y', 32); e.lat('bidon', CR, [(.87, 0), (.87, .03), (.89, .03), (.89, 0)], (.18, 0, 0), 'y', 12)
    TY = [(-.10, .19), (-.105, .23), (-.11, .29), (-.095, .315), (-.06, .325), (.06, .325), (.095, .315), (.11, .29), (.105, .23), (.10, .19), (-.10, .19)]; [e.lat('neumaticos', RU, TY, (r.uniform(-.03, .03), .11 + .215 * q, r.uniform(-.03, .03)), 'y', 36) for q in range(5)]; e.lat('neumatico', RU, TY, (0, 0, 0), 'x', 40)
    e.lat('extintor', RD, [(0, 0), (0, .07), (.38, .075), (.45, .05), (.47, .02), (.47, 0)], (0, 0, 0), 'y', 22); e.blk('extintor', (0, .50, 0), (.02, .03, .05), DK, .006); e.pip('extintor', [(0, .50, .03), (.08, .46, .05), (.085, .20, .04)], .010, BK, None, 14)
    e.blk('tablero', (0, 0, 0), (1.10, .55, .012), WD, .004)
    for i, x in enumerate(np.linspace(-1.0, .0, 10)): L = .30 - .018 * i; e.pip('tablero', [(x, .38, -.022), (x, .38 - L, -.022)], .0085, CR); ring(e, 'tablero', CR, (x, .39, -.022), .018, .006, 'z', 12); ring(e, 'tablero', CR, (x, .38 - L, -.022), .014, .006, 'z', 12)
    for i, x in enumerate((.20, .34, .48)): e.pip('tablero', [(x, .36, -.03), (x, .02, -.03)], .013, WD if i < 2 else RD); e.blk('tablero', (x, .40, -.03), (.060, .024, .022), IR, .006)
    for i, x in enumerate(np.linspace(.62, 1.0, 6)): e.pip('tablero', [(x, .36, -.025), (x, .24, -.025)], .013, [RD, Y, BL, 'SGreen', RD, Y][i]); e.pip('tablero', [(x, .24, -.025), (x, .08, -.025)], .004, CR)
    for i, x in enumerate(np.linspace(-.95, .95, 14)): e.lat('tablero', CR, [(-.05, 0), (-.05, .010 + .0016 * i), (.0, .010 + .0016 * i), (.0, 0)], (x, -.30, 0), 'z', 14)
    e.pip('tablero', [(-.6, -.10, -.03), (-.3, -.12, -.03), (0, -.10, -.03)], .010, 'SGreen', None, 12)
    # nave: suelo, paredes, techo, vigas, persiana, lámparas y ventanas
    X0, X1, Z0, Z1, HH = -5.4, 6.0, -6.4, 6.0, 4.3
    def grid(node, mat, o, u, v, n, step=.22, sk=None):
        o, u, v, n = (np.array(q, float) for q in (o, u, v, n)); a, b = np.linalg.norm(u), np.linalg.norm(v); i, j = max(1, int(a / step)), max(1, int(b / step)); s, t = np.meshgrid(np.linspace(0, 1, i + 1), np.linspace(0, 1, j + 1), indexing='ij'); V = o + s.ravel()[:, None] * u + t.ravel()[:, None] * v; q = (np.arange(i)[:, None] * (j + 1) + np.arange(j)).ravel(); T = np.concatenate([np.stack([q, q + 1, q + j + 1], 1), np.stack([q + 1, q + j + 2, q + j + 1], 1)])
        if sk is not None: T = T[~sk(V[T].mean(1))]
        U = np.stack([s.ravel() * a, t.ravel() * b], 1); e.put(node, lambda q_: q_.add('n', mat, V, np.tile(n, (len(V), 1)), T, U))
    door = lambda c: (np.abs(c[:, 0]) < 1.9) & (c[:, 1] < 3.2); win = lambda c: (np.abs(np.abs(c[:, 2] + .2) - 2.2) < 1.3) & (np.abs(c[:, 1] - 2.75) < .66)
    grid('nave', 'SFloor', (X0, 0, Z0), (X1 - X0, 0, 0), (0, 0, Z1 - Z0), (0, 1, 0), .16); grid('nave', 'SCeil', (X0, HH, Z0), (X1 - X0, 0, 0), (0, 0, Z1 - Z0), (0, -1, 0), .4)
    grid('nave', 'SWall', (X0, 0, Z1), (X1 - X0, 0, 0), (0, HH, 0), (0, 0, -1)); grid('nave', 'SWall', (X0, 0, Z0), (X1 - X0, 0, 0), (0, HH, 0), (0, 0, 1), .1, door); grid('nave', 'SWall', (X1, 0, Z0), (0, 0, Z1 - Z0), (0, HH, 0), (-1, 0, 0)); grid('nave', 'SWall', (X0, 0, Z0), (0, 0, Z1 - Z0), (0, HH, 0), (1, 0, 0), .1, win)
    for z in (-2.4, 2.0): e.blk('nave', (X0 - .03, 2.75, z), (.05, .70, 1.34), DK, .006) if False else None
    for z in (-2.4, 2.0):
        for dz in (-1.3, -.43, .43, 1.3): e.blk('nave', (X0, 2.75, z + dz), (.03, .68, .025), DK, .004)
        for dy in (-.66, 0, .66): e.blk('nave', (X0, 2.75 + dy, z), (.03, .025, 1.32), DK, .004)
        grid('nave', 'SSky', (X0 - .05, 2.0, z - 1.35), (0, 0, 2.7), (0, 1.5, 0), (1, 0, 0), 1)
    for z in (-4.2, -1.4, 1.4, 4.2): e.blk('nave', ((X0 + X1) / 2, HH - .16, z), ((X1 - X0) / 2, .16, .05), DK, .006); e.blk('nave', ((X0 + X1) / 2, HH - .31, z), ((X1 - X0) / 2, .012, .11), DK, .004)
    for x in (-2.2, 2.2):
        for z in (-2.8, 0, 2.8): e.blk('nave', (x, HH - .55, z), (.10, .035, .72), DK, .006); e.blk('nave', (x, HH - .59, z), (.075, .010, .68), 'SLight', .003); [e.pip('nave', [(x, HH - .52, z + q), (x, HH - .16, z + q)], .006, CR) for q in (-.5, .5)]
    [e.blk('nave', (s * 1.97, 1.6, Z0 + .05), (.07, 1.62, .09), Y, .006) for s in (-1, 1)]; e.lat('nave', DK, [(-1.95, 0), (-1.95, .17), (1.95, .17), (1.95, 0)], (0, 3.42, Z0 + .22), 'x', 22)
    for q in range(24): e.blk('persiana', (0, .068 + q * .133, 0), (1.90, .062, .012), 'SShutter', .008)
    e.blk('nave', (X1 - .10, 1.0, Z0 + .8), (.08, .55, .32), 'SGray', .01); e.pip('nave', [(X1 - .06, 1.5, Z0 + .8), (X1 - .06, HH - .2, Z0 + .8)], .018, 'SGray'); e.pip('nave', [(X1 - .06, HH - .45, Z0 + .2), (X1 - .06, HH - .45, Z1 - .2)], .03, BL)
    # fachada y patio de llegada de la grúa
    grid('fachada', 'SFacade', (-7.5, 0, 0), (15, 0, 0), (0, 5.2, 0), (0, 0, -1), .25, door); e.blk('fachada', (0, 5.25, .1), (7.6, .10, .25), DK, .02); [e.blk('fachada', (s * 2.0, 1.6, -.03), (.10, 1.62, .10), Y, .01) for s in (-1, 1)]; e.blk('fachada', (0, 3.34, -.03), (2.1, .10, .12), Y, .01); e.blk('fachada', (0, 4.30, -.05), (2.7, .48, .05), DK, .02)
    for s in (-1, 1): e.blk('fachada', (s * 4.6, 1.9, -.02), (1.2, .75, .04), DK, .01); e.blk('fachada', (s * 4.6, 1.9, -.045), (1.12, .67, .02), 'SGlass', .004); e.lat('fachada', DK, [(-.30, 0), (-.30, .14), (-.22, .16), (0, .03), (0, 0)], (s * 3.0, 3.75, -.30), 'y', 18); e.lat('fachada', 'SLight', [(-.31, 0), (-.31, .12)], (s * 3.0, 3.75, -.30), 'y', 18)
    camion(e); return e


def camion(e):
    """Grúa de asistencia: cabina, bastidor y plataforma basculante. Frente en -Z, ruedas aparte."""
    W, G, D, O = 'SWhite', 'SGlass', 'SDark', 'SOrange'
    def cab(P):
        f = poly_sdf([(-3.95, .55), (-3.98, 1.35), (-3.80, 1.62), (-3.35, 2.52), (-3.20, 2.62), (-2.15, 2.62), (-2.10, 2.55), (-2.10, .55)], .07); return smax(f(P[:, 2], P[:, 1]), np.abs(P[:, 0]) - 1.08 + .06 * np.clip(P[:, 1] - 1.6, 0, 9), .10)
    arch = lambda P: np.hypot(P[:, 1] - .50, P[:, 2] + 3.05) - .60
    def side(P): return poly_sdf([(-3.52, 1.62), (-3.20, 2.38), (-2.42, 2.38), (-2.42, 1.62)], .05)(P[:, 2], P[:, 1])
    def front(P): return poly_sdf([(-.92, 1.68), (-.80, 2.42), (.80, 2.42), (.92, 1.68)], .06)(P[:, 0], P[:, 1])
    def mt(c, N):
        r = np.full(len(c), O, object); r[(np.abs(N[:, 0]) > .7) & (side(c) < 0)] = G; r[(N[:, 2] < -.3) & (front(c) < 0) & (c[:, 1] > 1.6)] = G; r[c[:, 1] < .86] = D; r[(np.abs(c[:, 1] - 1.12) < .05) & (np.abs(N[:, 0]) > .7)] = W; r[(c[:, 2] < -3.8) & (np.abs(c[:, 1] - 1.13) < .13) & (np.abs(c[:, 0]) < .62)] = D; return r
    e.sol('camion', lambda P: np.maximum(np.maximum(cab(P), -arch(P)), -np.minimum(np.maximum(np.abs(side(P)) - .012, 1.0 - np.abs(P[:, 0])), np.maximum(np.abs(front(P)) - .012, P[:, 2] + 3.2) * np.where(P[:, 1] > 1.55, 1, 1) + np.where(P[:, 1] > 1.6, 0, 1))), [-1.2, .45, -4.1], [1.2, 2.75, -2.0], .040, mt)
    for s in (-1, 1): e.blk('camion', (s * .84, 1.13, -3.955), (.15, .09, .03), 'SLight', .02); e.blk('camion', (s * 1.17, 1.95, -3.55), (.05, .20, .09), D, .02); e.pip('camion', [(s * 1.03, 2.1, -3.45), (s * 1.17, 2.1, -3.55)], .014, D); e.blk('camion', (s * .43, .62, .3), (.05, .11, 3.0), D, .01); e.blk('camion', (s * .95, .55, -1.2), (.16, .22, .45), D, .03); [e.blk('camion', (s * .92, .98, z), (.20, .014, .56), D, .01) for z in (1.75,)]; e.blk('camion', (s * .85, .62, 3.28), (.16, .06, .02), 'SRedLight', .008)
    e.blk('camion', (0, .60, -3.98), (1.08, .13, .05), D, .03); e.blk('camion', (0, 2.72, -2.7), (.62, .06, .13), D, .03); [e.blk('camion', (s * .38, 2.75, -2.7), (.20, .055, .12), 'SBeacon', .03) for s in (-1, 1)]; e.blk('camion', (0, .60, 3.25), (1.05, .035, .04), D, .01); [e.lat('camion', D, [(-1.0, 0), (-1.0, .06), (1.0, .06), (1.0, 0)], (0, .50, z), 'x', 12) for z in (-3.05, 1.75)]
    # plataforma: origen en la bisagra trasera, se inclina hacia atrás
    e.blk('plataforma', (0, .0, -2.55), (1.14, .035, 2.55), 'SSteel', .008); [e.blk('plataforma', (0, .037, z), (1.10, .004, .012), D, .002) for z in np.arange(-5.0, 0, .22)]; [e.blk('plataforma', (s * 1.14, .055, -2.55), (.030, .055, 2.55), O, .008) for s in (-1, 1)]; [e.blk('plataforma', (s * .43, -.085, -2.6), (.045, .05, 2.45), D, .006) for s in (-1, 1)]; e.blk('plataforma', (0, .35, -5.06), (1.10, .33, .03), O, .01); [e.blk('plataforma', (0, y, -5.02), (1.0, .02, .012), D, .004) for y in (.2, .4, .6)]; e.lat('plataforma', D, [(-.18, 0), (-.18, .10), (-.15, .10), (-.15, .06), (.15, .06), (.15, .10), (.18, .10), (.18, 0)], (0, .16, -4.85), 'x', 20); e.pip('plataforma', [(0, .16, -4.78), (0, .14, -4.3)], .007, 'SChrome'); e.blk('plataforma', (0, -.01, .12), (1.10, .012, .14), 'SSteel', .004)
    e.lat('camion_rueda', RU, [(-.13, .29), (-.14, .36), (-.13, .46), (-.09, .485), (.09, .485), (.13, .46), (.14, .36), (.13, .29), (-.13, .29)], (0, 0, 0), 'x', 36); e.lat('camion_rueda', 'SWhite', [(-.12, .29), (.10, .29), (.06, .24), (.03, .20), (.03, .12), (.09, .10), (.09, 0)], (0, 0, 0), 'x', 30); [e.lat('camion_rueda', 'SChrome', [(.03, .0), (.03, .018), (.055, .018), (.055, 0)], (0, y, z), 'x', 6) for y, z in rng(8, .155)]


def desguace():
    e = Eng(); Y, RD, BL, DK, CR = 'SYellow', 'SRed', 'SBlue', 'SDark', 'SChrome'
    # valla de chapa ondulada (tramo de 4 m), poste, contenedor-oficina, grúa pórtico con imán, prensa, farol, cartel
    x = np.linspace(-2, 2, 129); w = .025 * np.sin(x * 2 * np.pi / .16); n = np.stack([-.025 * 2 * np.pi / .16 * np.cos(x * 2 * np.pi / .16), 0 * x, 1 + 0 * x], 1); n /= np.linalg.norm(n, axis=1, keepdims=True); h = np.linspace(0, 2.6, 5); V = np.concatenate([np.stack([x, 0 * x + q, w], 1) for q in h]); N = np.tile(n, (5, 1)); m = len(x); q = (np.arange(4)[:, None] * m + np.arange(m - 1)).ravel(); T = np.concatenate([np.stack([q, q + 1, q + m], 1), np.stack([q + 1, q + m + 1, q + m], 1)]); U = np.stack([V[:, 0], V[:, 1]], 1)
    e.put('valla', lambda o: (o.add('n', 'SSheet', V, N, T, U), o.add('n', 'SSheet', V, -N, T, U))); [e.blk('valla', (0, y, -.05), (2.0, .04, .03), 'SRust', .004) for y in (.5, 2.1)]; e.blk('valla', (-2, 1.35, -.06), (.05, 1.35, .05), 'SRust', .006)
    for s in (-1, 1): X = np.linspace(-3, 3, 97); ww = .03 * np.sign(np.sin(X * 2 * np.pi / .25)) * .9; e.blk('oficina', (0, 1.3, s * 1.2), (3.0, 1.24, .02), 'SContainer', .004); [e.blk('oficina', (xx, 1.3, s * 1.225), (.05, 1.18, .018), 'SContainer', .008) for xx in np.arange(-2.8, 2.9, .22) if s > 0 or not (-2.5 < xx < -1.4 or -.6 < xx < 1.9)]
    [e.blk('oficina', (s * 3.0, 1.3, 0), (.03, 1.3, 1.22), 'SContainer', .008) for s in (-1, 1)]; e.blk('oficina', (0, 2.6, 0), (3.05, .05, 1.27), 'SContainer', .01); e.blk('oficina', (0, .06, 0), (3.05, .06, 1.27), DK, .01); e.blk('oficina', (.65, 1.65, -1.235), (1.15, .55, .025), DK, .01); e.blk('oficina', (.65, 1.65, -1.262), (1.08, .48, .006), 'SGlassLit', .003); e.blk('oficina', (-1.95, 1.12, -1.24), (.48, 1.02, .03), BL, .01); e.lat('oficina', CR, [(-.0, 0), (0, .02), (.05, .02), (.05, 0)], (-1.58, 1.1, -1.32), 'z', 10); [e.blk('oficina', (-1.95, .10 * q, -1.45 - .28 * (1 - q)), (.60, .10, .16), DK, .01) for q in (1,)]
    e.blk('cartel', (0, 0, 0), (3.2, .62, .05), DK, .02); e.blk('cartel', (0, 0, -.052), (3.1, .53, .006), Y, .004); [e.pip('cartel', [(s * 2.6, -.6, 0), (s * 2.6, -4.6, 0)], .07, 'SRust') for s in (-1, 1)]
    for s in (-1, 1):
        for z in (-1.2, 1.2): e.pip('portico', [(s * 5.2, 0, z * 1.35), (s * 5.0, 6.2, z * .45)], .11, Y)
        e.pip('portico', [(s * 5.12, 2.4, -1.25), (s * 5.12, 2.4, 1.25)], .06, Y); e.blk('portico', (s * 5.2, .12, 0), (.18, .12, 1.95), DK, .02)
    e.blk('portico', (0, 6.35, -.35), (5.6, .22, .07), Y, .01); e.blk('portico', (0, 6.35, .35), (5.6, .22, .07), Y, .01); [e.blk('portico', (xx, 6.35, 0), (.04, .16, .30), Y, .005) for xx in np.arange(-5.2, 5.3, 1.3)]
    e.blk('iman_carro', (0, 6.70, 0), (.55, .16, .48), DK, .02); e.blk('iman_carro', (0, 6.95, 0), (.30, .12, .30), RD, .02); e.lat('iman', DK, [(0, 0), (0, .62), (.05, .66), (.22, .66), (.28, .50), (.34, .20), (.46, .10), (.46, 0)], (0, 0, 0), 'y', 36); [e.pip('iman', [(rx, .28, rz), (0, .85, 0)], .018, CR) for rx, rz in rng(3, .40)]
    e.blk('prensa', (0, .30, 0), (1.6, .30, 2.9), DK, .03); [e.blk('prensa', (s * 1.5, 1.5, z), (.14, 1.3, .22), RD, .02) for s in (-1, 1) for z in (-2.3, 2.3)]; e.blk('prensa', (0, 2.45, 0), (1.42, .16, 2.75), RD, .03); [e.blk('prensa', (0, 2.72, z), (1.62, .12, .22), RD, .02) for z in (-2.3, 2.3)]; [e.lat('prensa', CR, [(2.0, 0), (2.0, .07), (2.9, .07), (2.9, 0)], (s * 1.5, 0, z + .32), 'y', 16) for s in (-1, 1) for z in (-2.3, 1.7)]
    e.pip('farol', [(0, 0, 0), (0, 6.2, 0), (0, 6.6, -.5), (0, 6.62, -1.3)], .07, 'SGray', None, 24); e.blk('farol', (0, 6.60, -1.55), (.16, .06, .34), DK, .03); e.blk('farol', (0, 6.53, -1.55), (.12, .012, .28), 'SLight', .004)
    TY = [(-.10, .19), (-.105, .23), (-.11, .29), (-.095, .315), (-.06, .325), (.06, .325), (.095, .315), (.11, .29), (.105, .23), (.10, .19), (-.10, .19)]; r = np.random.default_rng(9)
    for k, (cx, cz, nn) in enumerate(((0, 0, 7), (.70, .10, 5), (.32, .62, 6), (-.62, .35, 4))): [e.lat('pila_rued', RU, TY, (cx + r.uniform(-.05, .05), .11 + .215 * q, cz + r.uniform(-.05, .05)), 'y', 26) for q in range(nn)]
    e.lat('pila_rued', RU, TY, (-.95, .325, -.35), 'x', 26, (rot('z', 12), np.zeros(3)))
    def chat(P):      # montón de chatarra
        h = 1.5 * np.exp(-(P[:, 0] ** 2 / 3.0 + P[:, 2] ** 2 / 2.0)) + .16 * np.sin(P[:, 0] * 5.1 + 1.3 * np.sin(P[:, 2] * 4)) * np.sin(P[:, 2] * 6.3) - .12; return P[:, 1] - h
    e.sol('chatarra', lambda P: np.maximum(chat(P), -P[:, 1] - .1), [-3, -.2, -2.5], [3, 1.9, 2.5], .11, 'SRust'); mats = ['SRust', DK, 'SSteel', RD, BL, 'SRust', Y]
    for q in range(150): xx, zz = r.normal(0, 1.1), r.normal(0, .9); y = 1.5 * np.exp(-(xx ** 2 / 3 + zz ** 2 / 2)); A = rot('y', r.uniform(0, 360)) @ rot('x', r.uniform(-50, 50)) @ rot('z', r.uniform(-50, 50)); e.blk('chatarra', (0, 0, 0), (r.uniform(.05, .5), r.uniform(.01, .06), r.uniform(.03, .30)), str(r.choice(mats)), .004, (A, np.array([xx, y, zz])))
    return e


def save(name, e):
    big = ('nave', 'fachada'); e.out.simplify(lambda k: 0 if k in big or k == 'valla' else .0012 if name == 'chasis' else .002); ao = {}
    if name == 'taller': return bake_room(e)
    for n in e.out.d: ao.update(ao_node(e.out, n, 40, .12 if name == 'chasis' else .6))
    write(name, e, ao)


def write(name, e, ao):
    piv, size = {}, {}
    for n, ms in e.out.d.items():
        P = np.concatenate([v[0] for l in ms.values() for v in l]); c = (P.min(0) + P.max(0)) / 2; h = P.max(0) - P.min(0); size[n] = [round(float(v), 3) for v in np.r_[c, h]]
        if name != 'chasis': c = c * 0
        piv[n] = c
        for m, l in ms.items(): ms[m] = [(V - c, N, U, T) for V, N, U, T in l]
    B = type('B', (), {}); B.pivots = piv; t, sz = parts.write_glb(R + '/assets/shop/%s.glb' % name, B, e.out, ao, {}); print(name, len(piv), 'nodos', t, 'triángulos', round(sz / 1e6, 2), 'MB', flush=True)
    if name == 'chasis':
        p = R + '/data/engines.json'; J = json.load(open(p)) if os.path.exists(p) else {}; J['chasis'] = {n: dict(d=e.dir.get(n, [0, 1, 0]), b=e.bolts.get(n, []), s=size[n]) for n in piv}; json.dump(J, open(p, 'w'), separators=(',', ':'))


# sitio de cada mueble en la nave: (nodo, x, y, z, giro)
ROOM = [('columna', 1.62, 0, .1, 0), ('columna', -1.62, 0, .1, 180), ('banco', 4.35, 0, 5.58, 180), ('tablero', 4.35, 1.75, 5.97, 180), ('carro_her', 2.55, 0, 2.2, -70), ('estanteria', 5.70, 0, 2.9, 90), ('estanteria', 5.70, 0, .6, 90), ('compresor', -4.7, 0, 5.4, 0), ('bidon', -4.95, 0, 4.0, 0), ('bidon', -4.95, 0, 3.35, 40), ('bidon', -4.35, 0, 4.25, 80), ('neumaticos', -4.85, 0, -5.7, 0), ('neumaticos', -4.15, 0, -5.8, 60), ('neumaticos', 5.4, 0, -4.4, 10), ('extintor', 2.35, .75, -6.28, 180), ('soporte', 3.9, 0, -1.6, 0)]
def bake_room(e):
    """La nave se cuece entera: la oclusión de cada mueble cae también en el suelo y las paredes"""
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    tri = []; g = lambda n: np.concatenate([e.out.get(n, m)[0][e.out.get(n, m)[3]] for m in e.out.d[n]]); tri.append(g('nave'))
    for n, x, y, z, a in ROOM: tri.append(g(n) @ rot('y', a).T + [x, y, z])
    sc = rs.EmbreeScene(); TriangleMesh(sc, np.concatenate(tri).astype(np.float32)); ao = {}; n = 96; i = np.arange(n) + .5; ph = np.arccos(np.sqrt(1 - i / n)); th = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.sin(ph) * np.cos(th), np.sin(ph) * np.sin(th), np.cos(ph)], 1)
    for m in e.out.d['nave']:
        V, N, _, _ = e.out.get('nave', m); t = np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); X = np.cross(t, N); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(N, X); acc = np.zeros(len(V))
        for d in D: r = d[0] * X + d[1] * Y + d[2] * N; h = sc.run((V + N * .01).astype(np.float32), r.astype(np.float32), dists=np.full(len(V), 1.6, np.float32), query='OCCLUDED'); acc += h < 0
        ao[('nave', m)] = .15 + .85 * acc / n
    for q in e.out.d:
        if q != 'nave': ao.update(ao_node(e.out, q, 32, .5))
    json.dump(ROOM, open(R + '/data/taller.json', 'w')); write('taller', e, ao)


if __name__ == '__main__':
    for n in sys.argv[1:] or ['chasis', 'taller', 'desguace']: save(n, {'chasis': chasis, 'taller': taller, 'desguace': desguace}[n]())
