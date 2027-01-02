"""Las cinco casas que se pueden comprar: edificio, interior amueblado, garaje, choques y luz cocida.
Uso: python tools/gen_home.py [molino poniente acantilado nave faro extras]. Escribe assets/homes/<casa>.glb y data/homes.json."""
import time
from home_furniture import *
F = FN


def molino():      # casita de campo: garaje para dos y una sola estancia
    s = Casa('molino', 'Casita del Molino', 48000, 11.6, 8.8, .16); D = 8.8; x0, x1, xm = -5.8, 5.8, 1.1; H = 2.75; W = ('HOutA', 'HWallG'); L = ('HOutA', 'HWallL'); o, i = ('out', 'in'), ('in', 'out')
    s.base(x0, x1, 0, D, 'HStoneW'); s.drive(-5.4, .4)
    s.wall('x', 0, x0, xm, 0, H, W, .3, [(-5.0, .2, 0, 2.3, 'gate')], nodes=o); s.wall('x', 0, xm, x1, 0, H, L, .3, [(1.7, 2.65, 0, 2.1, 'front'), (3.5, 4.9, .95, 2.1, 'win')], nodes=o)
    s.wall('x', D, x0, xm, 0, H, ('HWallG', 'HOutA'), .3, [(-3.4, -1.6, 1.5, 2.2, 'win')], nodes=i); s.wall('x', D, xm, x1, 0, H, ('HWallL', 'HOutA'), .3, [(2.2, 4.4, .95, 2.1, 'win')], nodes=i)
    s.wall('z', x0, 0, D, 0, H, ('HOutA', 'HWallG'), .3, [(3.0, 4.8, 1.5, 2.2, 'win')], nodes=o); s.wall('z', x1, 0, D, 0, H, ('HWallL', 'HOutA'), .3, [(2.0, 3.3, .95, 2.1, 'win')], nodes=i); s.wall('z', xm, .15, D - .15, 0, H, ('HWallG', 'HWallL'), .14, [(4.75, 5.6, 0, 2.05, 'inner')])
    s.slab(x0 + .15, xm, .15, D - .15, 0, 'HFloorG'); s.slab(xm, x1 - .15, .15, D - .15, 0, 'HFloorL'); s.slab(x0 + .15, x1 - .15, .15, D - .15, H, 'HCeil', False); s.solid((x0, H, 0), (x1, H + .2, D)); s.gable(x0 - .15, x1 + .15, -.15, D + .15, H, 2.5, 'HTeja')
    [s.e.blk('in', (x, H - .08, D / 2), (.06, .08, D / 2 - .16), 'HWood2', .006) for x in np.linspace(xm + .8, x1 - .8, 4)]; s.box('out', 'HStoneW', (3.9, H + .8, 6.0), (4.7, H + 3.0, 6.7)); s.box('out', 'HConcrete', (3.8, H + 3.0, 5.9), (4.8, H + 3.12, 6.8))
    for q in (-1, 1): s.box('out', 'HWoodOut', (4.2 + q * 1.0 - .28, .95, -.20), (4.2 + q * 1.0 + .28, 2.1, -.155))
    s.box('out', 'HWoodOut', (-5.2, 2.3, -.19), (.4, 2.5, -.14)); s.bays = [[-4.15, 0, 4.25, 0], [-.95, 0, 4.25, 0]]
    [s.lamp((x, H, z), .16, 'tubo', 1.5) for x in (-4.2, -1.0) for z in (2.6, 6.2)]; s.lamp((3.4, H - .02, 2.6), .9, 'campana', .95); s.lamp((3.4, H, 6.4), .16, 'plafon', .9); s.lamp((5.2, 0, 4.6), 0, 'pie', .5)
    s.place(F['cama'], 4.75, 7.45, 0, col='HCloth'); s.place(F['mesilla'], 3.55, 8.35); s.place(F['armario'], 1.52, 7.55, -90, w=.9); s.place(F['sofa'], 5.05, 4.85, 90, w=.85, col='HCloth2'); s.place(F['alfombra'], 3.55, 4.85, 0, w=.75, d=1.0, hit=False); s.place(F['mesita'], 3.75, 4.85, r=.36); s.place(F['tele'], 1.45, 3.75, -90, w=.50)
    s.place(F['cocina'], 5.27, 1.62, 90, w=.9); s.place(F['nevera'], 5.27, 2.93, 90) if 0 else None; s.place(F['mesa'], 3.4, 2.6, w=.5, d=.4); s.place(F['silla'], 2.6, 2.6, -90); s.place(F['silla'], 4.15, 2.65, 90); s.place(F['vitrina'], 1.45, 6.0, -90, w=.38) if 0 else None
    s.place(F['cuadro'], 1.19, 1.35, -90, w=.36, h=.26, mat='HArt0', hit=False); s.place(F['planta'], 5.35, .55, h=1.1, seed=2) if 0 else None; s.place(F['buzon'], 3.0, -4.6); s.place(F['macetero'], 4.2, -.55, w=.7)
    s.spots = dict(cama=[4.75, 0, 6.05], armario=[2.3, 0, 7.55], sofa=[5.0, .0, 4.85, 90], tele=[2.2, 0, 3.75], radio=None, trofeos=[-5.35, 0, 7.6, -90], mesa=[1.6, 0, 1.5], pantalla=[1.46, .88, 3.75, -90, .50])
    s.furn = []; s.place(F['vitrina'], -5.38, 7.75, -90, w=.7); s.spots['copas'] = [-5.38, 7.75, -90, .7]; s.place(F['equipo'], 1.42, 2.25, -90) if 0 else None; s.extras = dict(banco=[-1.9, 0, 8.25, 0], ruedas=[-4.9, 0, .0, 0], rotulo=[-2.4, 2.12, 8.62, 0], recreativa=[2.05, 0, .55, 180], planta=[5.4, 0, .5, 0], radio=[3.15, 0, .48, 180]); s.extras.pop('ruedas')
    s.rooms = [['garaje', x0, xm, 0, D, 0, H], ['casa', xm, x1, 0, D, 0, H]]; return s


def poniente():      # chalé de dos plantas: garaje para cuatro abajo, vivienda arriba
    s = Casa('poniente', 'Chalé de Poniente', 145000, 15.6, 9.0, .62); D = 9.0; x0, x1, xm = -7.8, 7.8, 3.6; H = 2.7; U = H + .32; T = U + 2.6; o, i = ('out', 'in'), ('in', 'out')
    s.base(x0, x1, 0, D); s.drive(-7.3, 3.2)
    s.wall('x', 0, x0, xm, 0, U, ('HOutA', 'HWallG'), .3, [(-7.2, -2.4, 0, 2.3, 'gate'), (-1.6, 3.2, 0, 2.3, 'gate')], nodes=o); s.wall('x', 0, xm, x1, 0, U, ('HOutB', 'HWallL'), .3, [(4.5, 5.5, 0, 2.15, 'front'), (6.0, 7.3, .3, 2.15, 'win')], nodes=o)
    s.wall('x', D, x0, xm, 0, U, ('HWallG', 'HOutA'), .3, [(-6.4, -4.2, 1.7, 2.3, 'win'), (-1.2, 1.0, 1.7, 2.3, 'win')], nodes=i); s.wall('x', D, xm, x1, 0, U, ('HWallL', 'HOutA'), .3, nodes=i); s.wall('z', x0, 0, D, 0, U, ('HOutA', 'HWallG'), .3, nodes=o); s.wall('z', x1, 0, D, 0, U, ('HWallL', 'HOutA'), .3, [(1.0, 2.2, .3, 2.15, 'win')], nodes=i)
    s.wall('z', xm, .15, D - .15, 0, H, ('HWallG', 'HWallL'), .16, [(1.1, 2.0, 0, 2.05, 'inner')]); s.slab(x0 + .15, xm, .15, D - .15, 0, 'HFloorG'); s.slab(xm, x1 - .15, .15, D - .15, 0, 'HFloorL')
    hole = [(6.35, 7.65, 3.4, 8.0)]; s.deck(x0 + .15, x1 - .15, .15, D - .15, U, .32, 'HFloorL', 'HCeil', hole); s.stairs(6.35, 7.6, 3.4, 8.0, 0, U, n=17); s.rail([(6.35, 3.4), (6.35, 8.0)], U); s.rail([(6.35, 3.4), (7.65, 3.4)], U)
    s.wall('z', 5.35, 5.4, D - .15, 0, H, ('HWallL', 'HWallL'), .1); s.wall('x', 5.4, xm, 5.4, 0, H, ('HWallL', 'HTile'), .1, [(4.1, 4.85, 0, 2.05, 'inner')]); s.place(F['vater'], 4.0, 8.35, 0) if 0 else s.place(F['vater'], 4.35, 8.5); s.place(F['lavabo'], 4.02, 6.6, -90); s.place(F['ducha'], 4.85, 7.55, 90) if 0 else None
    # planta alta: balcón corrido delante, salón a la izquierda y dormitorio a la derecha
    s.wall('x', 0, x0, x1, U, T, ('HOutA', 'HWallL'), .3, [(-6.6, -3.0, U + .05, U + 2.25, 'glass'), (-1.9, .6, U + .75, U + 2.2, 'win'), (4.6, 7.0, U + .75, U + 2.2, 'win')], nodes=o); s.wall('x', D, x0, x1, U, T, ('HWallL', 'HOutA'), .3, [(-6.8, -4.4, U + 1.15, U + 2.1, 'win'), (-.6, 1.6, U + .8, U + 2.2, 'win')], nodes=i)
    s.wall('z', x0, 0, D, U, T, ('HOutA', 'HWallL'), .3, [(3.6, 6.2, U + .5, U + 2.2, 'win')], nodes=o); s.wall('z', x1, 0, D, U, T, ('HWallL', 'HOutA'), .3, [(.9, 2.5, U + .8, U + 2.2, 'win')], nodes=i); s.wall('z', 3.0, .15, D - .15, U, T, ('HWallL', 'HWallL'), .12, [(6.9, 7.8, U, U + 2.05, 'inner')])
    s.slab(x0 + .15, x1 - .15, .15, D - .15, T, 'HCeil', False); s.solid((x0, T, 0), (x1, T + .2, D)); s.gable(x0 - .15, x1 + .15, -.15, D + .15, T, 2.0, 'HPizarra', .6); s.box('out', 'HOutB', (x0 - .15, U - .34, -1.25), (3.6, U - .04, -.15)); s.rail([(x0 - .1, -1.2), (3.55, -1.2)], U - .04, node='out'); s.box('out', 'HOutB', (-1.0, U + 3.6, 5.6), (-.2, T + 2.7, 6.3)) ; s.box('out', 'HOutB', (3.7, 2.45, -1.2), (x1 + .1, 2.62, -.15))
    s.bays = [[-6.15, 0, 4.6, 0], [-3.4, 0, 4.6, 0], [-.65, 0, 4.6, 0], [2.05, 0, 4.6, 0]]; [s.lamp((x, H, z), .16, 'tubo', 1.45) for x in (-6.1, -3.4, -.65, 2.1) for z in (2.4, 6.6)]
    s.lamp((5.0, H, 1.7), .15, 'plafon', .7); s.lamp((4.5, H, 7.2), .12, 'plafon', .5, real=False); s.lamp((-5.6, T, 4.6), .18, 'plafon', .9); s.lamp((-1.0, T, 2.4), .9, 'campana', .9); s.lamp((-.2, T, 6.6), .15, 'plafon', .7, real=False); s.lamp((4.7, T, 2.6), .16, 'plafon', .8); s.lamp((-7.2, U, 7.9), 0, 'pie', .5)
    s.place(F['sofa'], -5.6, 7.75, 0, U, w=1.45, chaise=True); s.place(F['alfombra'], -5.5, 5.6, 0, U, w=1.5, d=1.1, hit=False); s.place(F['mesita'], -5.8, 5.75, 0, U, r=.45); s.place(F['tele'], -5.6, 2.35, 180, U, w=.78) if 0 else s.place(F['tele'], -7.32, 5.0, -90, U, w=.70) if 0 else None
    s.place(F['cocina'], .45, 8.5, 0, U, w=1.5) if 0 else s.place(F['cocina'], 1.1, 8.48, 0, U, w=1.2, hood=False); s.place(F['nevera'], 2.62, 8.45, 0, U) if 0 else None; s.place(F['mesa'], -1.0, 2.4, 0, U, w=.85, d=.45); [s.place(F['silla'], -1.0 + a, 2.4 + b, 180 if b < 0 else 0, U) for a in (-.4, .4) for b in (-.62, .62)]
    s.place(F['cama'], 5.0, 7.0, 0, U, w=.8) if 0 else s.place(F['cama'], 4.55, 7.55, 0, U, w=.8) if 0 else s.place(F['cama'], 4.20, 1.75, 90, U, w=.8) if 0 else s.place(F['cama'], 6.55, 1.55, 90, U, w=.8); s.place(F['mesilla'], 7.35, 2.75, 90, U); s.place(F['armario'], 3.36, 2.0, -90, U, w=1.35); s.place(F['libreria'], -3.0, 8.62, 0, U, w=.75); s.place(F['tele'], -5.6, 3.35, 180, U, w=.72) if 0 else None
    s.place(F['tele'], -7.38, 5.6, -90, U, w=.66); s.place(F['cuadro'], 2.93, 4.0, 90, U, w=.55, h=.38, mat='HArt1', hit=False); s.place(F['cuadro'], 3.69, 3.6, -90, 0, w=.38, h=.50, mat='HArt0', hit=False); s.place(F['planta'], -3.05, .55, 0, U, h=1.35); s.place(F['vitrina'], -7.38, 7.9, -90, 0, w=.8); s.place(F['buzon'], 7.2, -5.2); s.place(F['macetero'], 6.65, -.6, w=.75)
    s.spots = dict(cama=[5.2, U, 2.6], armario=[4.1, U, 2.0], sofa=[-5.2, U, 7.6, 0], tele=[-6.5, U, 5.6], trofeos=[-6.6, 0, 7.9], copas=[-7.38, 7.9, -90, .8], mesa=[4.4, 0, 1.0], pantalla=[-7.33, U + .98, 5.6, -90, .66])
    s.extras = dict(banco=[1.6, 0, 8.45, 0], ruedas=[-1.4, 0, 8.55, 0], rotulo=[-2.9, 2.28, 8.82, 0], recreativa=[6.9, 0, .75, 180], planta=[3.95, 0, .6, 0], radio=[-1.0, U, 6.3, 180], billar=[0, 0, 0, 0]); s.extras.pop('billar'); s.extras['radio'] = [2.63, U, 5.2, 90]; s.rooms = [['garaje', x0, xm, 0, D, 0, H], ['casa', x0, x1, 0, D, -.1, T + .1]]; return s


def acantilado():      # casa moderna de una planta abierta al mar
    s = Casa('acantilado', 'Casa del Acantilado', 390000, 24., 15.6, .12); x0, x1 = -12., 12.; D = 15.6; Zm = 7.4; xm = 4.7; H = 2.8; HH = 3.3; o, i = ('out', 'in'), ('in', 'out')
    s.base(x0, x1, 0, D); s.drive(-11.4, 4.2)
    gates = [(-11.4, -6.6, 0, 2.35, 'gate'), (-6.0, -1.2, 0, 2.35, 'gate'), (-.6, 4.2, 0, 2.35, 'gate')]; s.wall('x', 0, x0, xm, 0, H + .1, ('HOutB', 'HWallG'), .25, gates, nodes=o); s.wall('x', 0, xm, x1, 0, HH, ('HOutA', 'HWallL'), .25, [(5.3, 6.4, 0, 2.4, 'front'), (6.4, 7.1, 0, 2.4, 'glass'), (8.6, 11.2, 1.3, 2.4, 'win')], nodes=o)
    s.wall('z', x0, 0, Zm, 0, H + .1, ('HOutB', 'HWallG'), .25, nodes=o); s.wall('z', x0, Zm, D, 0, HH, ('HOutA', 'HWallL'), .25, [(9.0, 14.6, .05, 2.75, 'glass')], nodes=o); s.wall('z', x1, 0, D, 0, HH, ('HWallL', 'HOutA'), .25, [(1.6, 5.4, .4, 2.6, 'win'), (12.0, 15.0, .05, 2.75, 'glass')], nodes=i)
    s.wall('x', D, x0, x1, 0, HH, ('HWallL', 'HOutA'), .25, [(-11.2, -4.4, .05, 2.75, 'glass'), (-3.8, 3.0, .05, 2.75, 'glass', (4, 1)), (3.6, 4.6, .05, 2.4, 'front'), (5.2, 11.2, .05, 2.75, 'glass')], nodes=i)
    s.wall('x', Zm, x0, xm, 0, HH, ('HWallG', 'HWallL'), .2, [(-9.6, -2.0, .35, 2.45, 'glass', (4, 1)), (2.6, 3.6, 0, 2.1, 'inner')]); s.wall('z', xm, .12, Zm, 0, HH, ('HWallG', 'HWallL'), .16, [(3.2, 4.1, 0, 2.1, 'inner')]); s.wall('z', 7.5, .12, Zm, 0, HH, ('HWallL', 'HWallL'), .12, [(5.7, 6.7, 0, 2.1, 'inner')]); s.wall('x', Zm, 7.5, x1 - .12, 0, HH, ('HWallL', 'HWallL'), .12)
    s.slab(x0 + .12, xm, .12, Zm, 0, 'HFloorG'); s.slab(x0 + .12, x1 - .12, Zm, D - .12, 0, 'HFloorL'); s.slab(xm, x1 - .12, .12, Zm, 0, 'HFloorL'); s.slab(x0 + .12, xm, .12, Zm, H, 'HCeil', False); s.slab(x0 + .12, x1 - .12, Zm, D - .12, HH, 'HCeil', False); s.slab(xm, x1 - .12, .12, Zm, HH, 'HCeil', False); s.solid((x0, HH, 0), (x1, HH + .2, D))
    s.flat(x0 - .12, xm, -.12, Zm, H + .1, h=.32, edge='HOutB'); s.flat(x0 - .12, x1 + .12, Zm, D + .12, HH + .05, h=.30, edge='HOutA', over=.0); s.flat(xm, x1 + .12, -.12, Zm + .1, HH + .05, h=.30, edge='HOutA'); s.box('out', 'HOutA', (x0 - .12, HH - .12, D + .12), (x1 + .12, HH + .34, D + 1.9)); s.slab(x0 - .12, x1 + .12, D + .12, D + 1.9, HH - .125, 'HWoodOut', False, node='out')
    # terraza con piscina que mira al mar
    s.slab(x0, x1, D + .12, D + 7.4, -.02, 'HDeck', True, [(-6.0, 5.0, D + 2.9, D + 6.4)], 6., 'out'); s.solid((x0, -.5, D + .1), (x1, -.02, D + 2.9)); s.solid((x0, -.5, D + 6.4), (x1, -.02, D + 7.4)); s.solid((x0, -.5, D + 2.9), (-6.0, -.02, D + 6.4)); s.solid((5.0, -.5, D + 2.9), (x1, -.02, D + 6.4)); s.solid((-6.0, -1.3, D + 2.9), (5.0, -.30, D + 6.4)); s.slab(-6, 5, D + 2.9, D + 6.4, -.12, 'HWater', True, (), 4., 'out')
    for (a, c), (b, d), n in (((x0, D), (x0, D + 7.4), -X), ((x1, D), (x1, D + 7.4), X), ((x0, D + 7.4), (x1, D + 7.4), Z)): s.skirt([(a, -.02, c), (b, -.02, d)], n, 'HConcrete')
    s.rail([(x0 + .1, D + .3), (x0 + .1, D + 7.3), (x1 - .1, D + 7.3), (x1 - .1, D + .3)], -.02, node='out'); [s.place(F['hamaca'], x, D + 1.9, 180, -.02) for x in (6.4, 7.6, 8.8)]; s.place(F['barbacoa'], 10.9, D + 1.2, 0, -.02); s.place(F['mesa'], -9.2, D + 4.6, 0, -.02, w=.8, d=.45); [s.place(F['silla'], -9.2 + a, D + 4.6 + b, 180 if b < 0 else 0, -.02) for a in (-.4, .4) for b in (-.65, .65)]
    s.bays = [[-10.5 + 2.72 * k + (.0 if k < 2 else .0), 0, 3.75, 0] for k in range(6)]; [s.lamp((x, H, z), .16, 'tubo', 1.4) for x in (-10.4, -7.6, -4.9, -2.2, .5, 3.2) for z in (2.1, 5.4)]
    [s.lamp((x, HH, z), .07, 'foco', .55, real=False) for x in (-10.4, -8.2, -6., -3.8, -1.6, .6, 6.4, 8.6, 10.8) for z in (9.0, 13.4)]; s.lamp((3.6, HH, 11.6), 1.0, 'campana', .8); s.lamp((2.4, HH, 11.6), 1.0, 'campana', .8, real=False); s.lamp((6.1, HH, 2.6), .16, 'plafon', .8); s.lamp((9.7, HH, 3.6), .18, 'plafon', .9); s.lights += [[-7.5, 2.9, 11.2, 1.2], [8.6, 2.9, 11.2, 1.0]]
    s.place(F['sofa'], -7.4, 10.1, 180, w=1.7, col='HCloth'); s.place(F['sofa'], -10.4, 12.1, -90, w=1.0, col='HCloth'); s.place(F['alfombra'], -7.4, 12.0, 0, w=1.9, d=1.3, hit=False); s.place(F['mesita'], -7.4, 12.0, r=.55); s.place(F['sillon'], -5.1, 13.2, 35); s.place(F['tele'], -7.4, 14.6, 0, w=.95) if 0 else None
    s.place(F['cocina'], 1.6, 8.05 + .0, 180, w=1.5, hood=False) if 0 else s.place(F['cocina'], 9.6, 7.86, 180, w=1.8); s.place(F['nevera'], 11.45, 7.9, 180) if 0 else None; s.place(F['cocina'], 9.4, 10.6, 180, w=1.2, isla=True); s.place(F['mesa'], 3.0, 11.6, 0, w=1.2, d=.5); [s.place(F['silla'], 3.0 + a, 11.6 + b, 180 if b < 0 else 0) for a in (-.75, 0, .75) for b in (-.7, .7)]
    s.place(F['cama'], 10.7, 3.9, 90, w=.9); [s.place(F['mesilla'], 11.6, z, 90) for z in (2.6, 5.2)]; s.place(F['armario'], 9.6, .55, 180, w=1.7) if 0 else s.place(F['armario'], 7.95, 2.6, -90, w=1.6); s.place(F['cuadro'], 11.82, 6.4, 90, w=.35, h=.45, mat='HArt2', hit=False); s.place(F['alfombra'], 9.6, 3.9, 0, w=1.2, d=1.3, hit=False); s.place(F['planta'], -11.3, 14.9, h=1.6); s.place(F['planta'], 11.3, 11.4, h=1.4, seed=5)
    s.place(F['libreria'], -11.62, 8.5, -90, w=.85) if 0 else s.place(F['libreria'], .4, 7.76, 180, w=1.1); s.place(F['vitrina'], -1.9 + .0, 7.76, 180, w=.7) if 0 else s.place(F['vitrina'], 7.1, 5.0, 90, w=.0001) if 0 else None; s.place(F['vitrina'], 7.18, 2.3, 90, w=.9); s.place(F['cuadro'], 4.85, 5.8, -90, w=.7, h=.45, mat='HArt1', hit=False); s.place(F['macetero'], 8.6, -.6, w=1.2); s.place(F['buzon'], 7.6, -5.2); s.place(F['tele'], -11.62, 9.0 - .75, -90, w=.0001) if 0 else None
    s.place(F['tele'], -7.4, 14.95, 0, w=.85); s.spots = dict(cama=[9.5, 0, 5.3], armario=[8.75, 0, 2.6], sofa=[-7.4, 0, 10.15, 180], tele=[-7.4, 0, 14.1], trofeos=[6.4, 0, 2.3], copas=[7.18, 2.3, 90, .9], mesa=[6.0, 0, 1.2], pantalla=[-7.4, 1.06, 15.0, 0, .85])
    s.extras = dict(banco=[-10.6, 0, 6.95, 0], ruedas=[4.33, 0, 1.6, 90], rotulo=[-5.8, 2.55, 7.27, 0], recreativa=[4.95, 0, 14.9, 0] if 0 else [6.6, 0, 6.85, 0], planta=[5.1, 0, 6.9, 0], radio=[-11.45, 0, 14.0 - 5.7, -90], billar=[-.8, 0, 12.0, 0]); s.rooms = [['garaje', x0, xm, 0, Zm, 0, H], ['casa', x0, x1, 0, D, 0, HH]]; return s


def nave():      # nave de ladrillo rehabilitada: diez plazas a doble altura y un altillo
    s = Casa('nave', 'Loft de los Talleres', 790000, 27., 17.4, .10); x0, x1 = -13.5, 13.5; D = 17.4; xm = 7.6; T = 6.2; U = 3.0; o, i = ('out', 'in'), ('in', 'out'); B = 'HBrick'
    s.base(x0, x1, 0, D); s.drive(1.2, 6.8); g = lambda a, b, y0, y1, n, m: (a, b, y0, y1, 'win', (n, m), 'HBlack')
    s.wall('x', 0, x0, x1, 0, T, (B, 'HWallG'), .35, [(1.4, 6.6, 0, 3.4, 'gate'), (9.2, 10.3, 0, 2.3, 'front')] + [g(x, x + 3.0, 1.6, 5.2, 5, 5) for x in (-12.6, -9.0, -5.4, -1.8)] + [g(8.4, 12.6, 3.7, 5.4, 6, 3)], nodes=o)
    s.wall('x', D, x0, x1, 0, T, ('HWallG', B), .35, [g(x, x + 3.0, 1.6, 5.2, 5, 5) for x in (-12.6, -9.0, -5.4, -1.8, 1.8)] + [g(8.4, 12.6, 3.7, 5.4, 6, 3), g(9.0, 12.0, 1.1, 2.3, 4, 2)], nodes=i); s.wall('z', x0, 0, D, 0, T, (B, 'HWallG'), .35, [g(z, z + 3.0, 2.8, 5.2, 5, 3) for z in (2.0, 7.2, 12.4)], nodes=o); s.wall('z', x1, 0, D, 0, T, ('HWallL', B), .35, [g(z, z + 2.6, 3.8, 5.4, 4, 3) for z in (2.0, 7.4, 12.8)] + [g(5.0, 8.0, .9, 2.3, 4, 2)], nodes=i)
    s.slab(x0 + .17, xm, .17, D - .17, 0, 'HFloorG', step=.55); s.slab(xm, x1 - .17, .17, D - .17, 0, 'HFloorL'); s.deck(xm, x1 - .17, .17, D - .17, U, .24, 'HFloorL', 'HWood2'); s.box('in', 'HBlack', (xm - .10, U - .30, .17), (xm, U + .02, D - .17), .8); s.wall('z', xm, .17, 5.6, 0, U - .24, ('HWallG', 'HWallL'), .16, [(3.6, 4.6, 0, 2.1, 'inner')]); s.wall('z', xm, 5.6, 12.6, 0, U - .24, ('HWallG', 'HWallL'), .16, [(6.2, 12.0, .5, 2.4, 'glass', (5, 1), 'HBlack')])
    s.wall('z', xm, 12.6, D - .17, 0, U - .24, ('HWallG', 'HWallL'), .16); s.stairs(6.45, 7.45, 9.2, 13.8, 0, U, 'HGray', closed=False, up=1); s.rail([(xm - .02, .2), (xm - .02, 13.75)], U, glass=False); s.rail([(6.47, 13.8, U + .02), (6.47, 9.2, .02)], 0, glass=False); s.rail([(6.45, 14.9), (xm, 14.9)], U, glass=False); s.rail([(6.45, 13.8), (6.45, 14.9)], U, glass=False); s.deck(6.45, xm, 13.8, 14.9, U, .1, 'HGray', 'HBlack')
    # cubierta a dos aguas sobre cerchas de acero, con lucernarios
    zm = D / 2; h = 1.9
    for sg in (-1, 1):
        z = 0 if sg < 0 else D; A = np.array([x0 + .17, T + h, zm]); u, v = X * (x1 - x0 - .34), np.array([0, -h, z - zm]); u, v = (u, v) if np.cross(u, v)[1] < 0 else (v, u); s.quad('in', 'HCeil', A, u, v, .9)
        for x in (-10.8, -5.4, 0, 5.4): p = lambda k, w: np.array([x + w, T + h * (1 - k) + .16, zm + (z - zm) * k + .0]); s.e.blk('mob', (0, 0, 0), (.5, .01, 1.2), 'HLampDay', .002, (rot('x', np.degrees(np.arctan2(h, zm)) * (1 if sg > 0 else -1)), p(.45, 0) - Y * .20))
    for x in np.linspace(x0 + 2.7, x1 - 2.7, 9): s.e.pip('mob', [(x, T - .05, .2), (x, T - .05, D - .2)], .045, 'HBlack'); [s.e.pip('mob', [(x, T - .02, .2 if q < 0 else D - .2), (x, T + h - .10, zm)], .05, 'HBlack') for q in (-1, 1)]; [s.e.pip('mob', [(x, T - .05, zm + a * zm * .95), (x, T + h * (1 - abs(b)) - .06, zm + b * zm * .95)], .028, 'HBlack') for a, b in ((0, 0), (0, .33), (0, -.33), (.5, .33), (-.5, -.33), (.5, .66), (-.5, -.66))]
    s.gable(x0 - .17, x1 + .17, -.17, D + .17, T, h, 'HChapa', .35, wall=B); s.solid((x0, T, 0), (x1, T + .3, D)); s.box('out', 'HConcrete', (x0 - .22, T - .28, -.24), (x1 + .22, T - .04, -.12)); [s.box('out', B, (x - .3, 0, -.30), (x + .3, T - .28, -.17)) for x in (-13.35, -9.3 + .0, -5.7, -2.1, .8, 7.4, 13.35)]
    s.bays = [[x, 0, 4.0, 180] for x in (-12.0, -9.2, -6.4, -3.6, -.8)] + [[x, 0, 13.9, 0] for x in (-12.0, -9.2, -6.4, -3.6, -.8)]; [s.lamp((x, T - .1, z), 1.4, 'campana', 3.2) for x in (-10.4, -5.4, -.4, 4.4) for z in (4.4, 13.0)]
    s.lamp((10.6, U - .24, 3.0), .15, 'plafon', .7); [s.lamp((10.6, U - .24, z), .7, 'campana', .7) for z in (8.6,)]; s.lamp((10.6, U - .24, 14.2), .15, 'plafon', .8); s.lamp((10.6, T - .1, 3.4), 1.6, 'campana', 1.3); s.lamp((10.6, T - .1, 9.0), 1.6, 'campana', 1.2); s.lamp((10.6, T - .1, 14.4), 1.6, 'campana', 1.2); s.lamp((12.8, U, 11.6), 0, 'pie', .5)
    s.place(F['cocina'], 12.95 - .0, 10.4, 90, w=1.5, hood=True); s.place(F['nevera'], 12.9, 12.35, 90); s.place(F['mesa'], 10.2, 8.6, 90, w=1.1, d=.48); [s.place(F['silla'], 10.2 + a, 8.6 + b, -90 if a < 0 else 90) for a in (-.7, .7) for b in (-.6, .6)]; s.wall('x', 13.4, xm, x1 - .17, 0, U - .24, ('HWallL', 'HTile'), .1, [(8.4, 9.3, 0, 2.05, 'inner')]); s.place(F['vater'], 12.4, 16.8); s.place(F['lavabo'], 10.6, 16.9); s.place(F['ducha'], 8.35, 16.7)
    s.place(F['sofa'], 12.4, 9.2, 90, U, w=1.35, col='HCuero'); s.place(F['sillon'], 11.0, 11.3, 0, U, col='HCuero'); s.place(F['alfombra'], 10.7, 9.2, 0, U, w=1.0, d=1.6, hit=False); s.place(F['mesita'], 10.9, 9.2, 0, U); s.place(F['tele'], 8.05, 9.2, -90, U, w=.80); s.place(F['cama'], 12.1, 3.0, 90, U, w=.9); [s.place(F['mesilla'], 13.0, z, 90, U) for z in (1.75, 4.3)]; s.place(F['alfombra'], 10.8, 3.0, 0, U, w=1.0, d=1.4, hit=False); s.place(F['armario'], 10.6, 16.85, 0, U, w=1.8); s.place(F['libreria'], 12.95 + .15, 14.6, 90, U, w=1.0)
    s.place(F['escritorio'], 9.0, .72, 180, U); s.place(F['butaca'], 9.0, 1.55, 0, U); s.place(F['vitrina'], 12.95, 2.2, 90, w=1.0); s.place(F['cuadro'], 13.3, 4.0, 90, 0, w=.35, h=.45, mat='HArt0', hit=False); s.place(F['planta'], 8.2, 6.4, h=1.6); s.place(F['planta'], 12.9, 6.0, 0, U, h=1.4, seed=4); s.place(F['macetero'], 11.9, -.7, w=.9); s.place(F['buzon'], 8.6, -4.5)
    s.spots = dict(cama=[10.9, U, 4.6], armario=[10.6, U, 16.0], sofa=[12.35, U, 9.2, 90], tele=[8.9, U, 9.2], trofeos=[12.1, 0, 2.2], copas=[12.95, 2.2, 90, 1.0], mesa=[9.6, U, 2.0], pantalla=[8.10, U + 1.03, 9.2, -90, .80])
    s.extras = dict(banco=[-13.0, 0, 9.0, -90], ruedas=[4.6, 0, 16.75, 0], rotulo=[-6.4, 5.5, 17.2, 0], recreativa=[8.2, 0, 1.0, 180], planta=[8.2, U, 13.2, 0], radio=[8.1, U, 6.3, -90], billar=[4.2, 0, 13.4, 90] if 0 else [3.4, 0, 9.0, 0]); s.rooms = [['garaje', x0, xm, 0, D, 0, T], ['casa', xm - 1.2, x1, 0, D, 0, T]]; s.extras.pop('billar'); return s


def faro():      # villa sobre el acantilado: salón de exposición para catorce coches, vivienda encima y piscina en la azotea
    s = Casa('faro', 'Villa del Faro', 2400000, 30., 17., .14); x0, x1 = -15., 15.; D = 17.; xm = 7.8; H = 3.3; U = H + .4; T = U + 3.0; o, i = ('out', 'in'), ('in', 'out'); xt = -4.6
    s.base(x0, x1, 0, D); s.drive(1.2, 7.0); big = [(a, a + 4.6, .05, 2.9, 'glass', (3, 1)) for a in (-14.6, -9.7, -4.8)]
    s.wall('x', 0, x0, xm, 0, U, ('HOutA', 'HWallG'), .3, big[:3] + [(1.4, 6.8, 0, 2.9, 'gate')], nodes=o); s.wall('x', 0, xm, x1, 0, U, ('HOutB', 'HWallL'), .3, [(8.6, 9.9, 0, 2.7, 'glass', (1, 1)), (9.9, 11.2, 0, 2.7, 'front'), (11.2, 14.4, 0, 2.7, 'glass', (3, 1))], nodes=o); s.wall('x', D, x0, xm, 0, U, ('HWallG', 'HOutA'), .3, [(-14.4, -8.2, .05, 2.9, 'glass', (4, 1)), (-7.4, -1.2, .05, 2.9, 'glass', (4, 1))], nodes=i); s.wall('x', D, xm, x1, 0, U, ('HWallL', 'HOutB'), .3, [(8.6, 14.4, .05, 2.9, 'glass', (4, 1))], nodes=i)
    s.wall('z', x0, 0, D, 0, U, ('HOutA', 'HWallG'), .3, [(1.6, 7.6, .05, 2.9, 'glass', (4, 1)), (9.4, 15.4, .05, 2.9, 'glass', (4, 1))], nodes=o); s.wall('z', x1, 0, D, 0, U, ('HWallL', 'HOutB'), .3, [(9.0, 15.6, .05, 2.9, 'glass', (4, 1))], nodes=i); s.wall('z', xm, .15, D - .15, 0, H, ('HWallG', 'HWallL'), .2, [(1.6, 2.6, 0, 2.2, 'inner'), (6.0, 12.4, .3, 2.6, 'glass', (4, 1))])
    s.slab(x0 + .15, xm, .15, D - .15, 0, 'HFloorG', step=.55); s.slab(xm, x1 - .15, .15, D - .15, 0, 'HFloorL'); hole = [(13.2, 14.8, 2.6, 8.0)]; s.deck(x0 + .15, x1 - .15, .15, D - .15, U, .4, 'HFloorL', 'HCeil', hole + [(x0, xt, 0, D)]); s.slab(x0 + .15, xt, .15, D - .15, H, 'HCeil', False); s.stairs(13.3, 14.75, 2.6, 8.0, 0, U, n=20); s.rail([(13.2, 2.6), (13.2, 8.0)], U); s.rail([(13.2, 2.6), (14.8, 2.6)], U)
    [s.e.blk('mob', (x, H / 2, 8.5), (.16, H / 2, .16), 'HConcrete', .01) or s.solid((x - .16, 0, 8.34), (x + .16, H, 8.66)) for x in (-8.0, 1.0)]
    # azotea sobre el garaje: tarima, piscina y tumbonas
    s.solid((x0, H, 0), (xt, U, D)); s.slab(x0 - .15, xt, -.15, D + .15, U, 'HDeck', True, [(-13.6, -8.6, 3.2, 13.6)], 6., 'out'); s.slab(-13.6, -8.6, 3.2, 13.6, U - .06, 'HWater', True, (), 4., 'out'); s.rail([(xt - .2, -.05), (x0 - .05, -.05), (x0 - .05, D + .05), (xt - .2, D + .05)], U, node='out'); s.solid((-13.6, U, 3.2), (-8.6, U + .25, 13.6)); [s.box('out', 'HStoneW', a, b) for a, b in (((-13.75, U, 3.05), (-13.6, U + .26, 13.75)), ((-8.6, U, 3.05), (-8.45, U + .26, 13.75)), ((-13.6, U, 3.05), (-8.6, U + .26, 3.2)), ((-13.6, U, 13.6), (-8.6, U + .26, 13.75)))]; s.slab(-13.6, -8.6, 3.2, 13.6, U + .20, 'HWater', True, (), 4., 'out'); [s.place(F['hamaca'], -7.0, z, 90, U) for z in (4.6, 5.9, 7.2)]; s.place(F['barbacoa'], -6.0, 15.6, 0, U); [s.place(F['macetero'], -6.6, z, 90, U, w=.9, seed=int(z)) for z in (1.2,)]
    # planta noble
    s.wall('x', 0, xt, x1, U, T, ('HOutA', 'HWallL'), .3, [(-3.6, 5.6, U + .05, U + 2.7, 'glass', (6, 1)), (8.8, 12.4, U + .5, U + 2.6, 'win', (3, 1))], nodes=o); s.wall('x', D, xt, x1, U, T, ('HWallL', 'HOutA'), .3, [(-3.9, 6.4, U + .05, U + 2.7, 'glass', (7, 1)), (8.8, 14.0, U + .05, U + 2.7, 'glass', (3, 1))], nodes=i); s.wall('z', xt, 0, D, U, T, ('HOutA', 'HWallL'), .3, [(3.0, 8.2, U + .05, U + 2.7, 'glass', (3, 1)), (8.6, 9.8, U, U + 2.3, 'front'), (10.2, 15.4, U + .05, U + 2.7, 'glass', (3, 1))], nodes=o); s.wall('z', x1, 0, D, U, T, ('HWallL', 'HOutA'), .3, [(10.0, 15.6, U + .05, U + 2.7, 'glass', (3, 1))], nodes=i)
    s.wall('x', 9.2, xm, x1 - .15, U, T, ('HWallL', 'HWallL'), .14, [(8.6, 9.6, U, U + 2.1, 'inner')]); s.slab(xt + .15, x1 - .15, .15, D - .15, T, 'HCeil', False); s.solid((xt, T, 0), (x1, T + .2, D)); s.flat(xt, x1, 0, D, T, h=.38, over=1.1, edge='HOutB', under='HWoodOut', t=.15); s.wall('z', xm, 9.2, D - .15, U, T, ('HWallL', 'HWallL'), .14)
    s.bays = [[-13.2 + 2.86 * k, 0, 13.5, 0] for k in range(7)] + [[-13.2 + 2.86 * k, 0, 3.7, 180] for k in range(5)] + [[-9.9, 0, 8.55, -90], [-4.0, 0, 8.55, -90]]; [s.lamp((x, H, z), .16, 'tubo', 1.9) for x in (-12.8, -9.2, -5.6, -2.0, 1.6, 5.2) for z in (3.2, 8.5, 13.8)]
    s.lamp((11.2, H, 2.6), .2, 'plafon', .9); s.lamp((10.6, H, 7.0), .2, 'plafon', .9); s.lamp((11.2, H, 13.0), .2, 'plafon', 1.1); [s.lamp((x, T, z), .07, 'foco', .6, real=False) for x in (-3.0, -.8, 1.4, 3.6, 5.8) for z in (2.2, 6.6, 10.8, 14.8)]; s.lights += [[-1, U + 2.7, 5, 1.2], [3, U + 2.7, 12.5, 1.2]]; [s.lamp((x, T, 5.4), .9, 'campana', .7, real=False) for x in (3.2, 4.4)]; s.lamp((10.8, T, 5.2), .18, 'plafon', .8); s.lamp((11.4, T, 13.0), .18, 'plafon', 1.0)
    s.place(F['sofa'], -.6, 10.4, 180, U, w=1.9); s.place(F['sofa'], -3.7, 13.0, -90, U, w=1.25) if 0 else s.place(F['sofa'], 2.4, 13.0, 90, U, w=1.1); s.place(F['alfombra'], -.6, 12.7, 0, U, w=2.2, d=1.5, hit=False); s.place(F['mesita'], -.6, 12.6, 0, U, r=.6); s.place(F['sillon'], -3.3, 13.4, -60, U); s.place(F['tele'], -.6, 16.3, 0, U, w=1.0); s.place(F['mesa'], 3.8, 5.4, 0, U, w=1.3, d=.52); [s.place(F['silla'], 3.8 + a, 5.4 + b, 180 if b < 0 else 0, U) for a in (-.8, 0, .8) for b in (-.72, .72)]
    s.place(F['cocina'], 7.3 + .0, 13.6 - 1.0, 90, U, w=1.8); s.place(F['nevera'], 7.35, 14.85, 90, U); s.place(F['cocina'], 5.1, 12.6, 90, U, w=1.2, isla=True); s.place(F['cama'], 13.75, 12.8, 90, U, w=1.0) if 0 else s.place(F['cama'], 11.4, 10.45, 180, U, w=1.0); [s.place(F['mesilla'], x, 9.65, 180, U) for x in (10.0, 12.8)]; s.place(F['alfombra'], 11.4, 11.6, 0, U, w=1.9, d=1.2, hit=False); s.place(F['armario'], 8.24, 13.6, -90, U, w=1.8); s.place(F['sillon'], 13.8, 15.2, 40, U); s.place(F['libreria'], 9.8, 9.0, 0, U, w=1.0) if 0 else None
    s.place(F['escritorio'], 9.4, .75, 180, U); s.place(F['butaca'], 9.4, 1.6, 0, U); s.place(F['libreria'], 11.4, 8.95, 0, U, w=1.3); s.place(F['vitrina'], 11.2, 16.55 - 7.2, 0, w=1.2) if 0 else s.place(F['vitrina'], 14.55, 11.0 - 1.9 - 0.0, 90, w=.0001) if 0 else None; s.wall('x', 9.6, 10.4, x1 - .15, 0, H, ('HWallL', 'HWallL'), .14); s.place(F['vitrina'], 11.9, 9.3, 0, w=1.2); s.place(F['sofa'], 12.0, 15.6, 0, w=1.3, col='HCuero'); s.place(F['cuadro'], 12.6, 9.68, 180, w=.9, h=.55, mat='HArt1', hit=False); s.place(F['cuadro'], 14.84, 1.4, 90, w=.35, h=.5, mat='HArt2', hit=False)
    s.place(F['planta'], 8.4, .7, h=1.8); s.place(F['planta'], 14.2, 16.2, h=1.7, seed=6); s.place(F['planta'], -3.9, 1.0, 0, U, h=1.7, seed=7); s.place(F['planta'], 14.2, 9.95, 0, U, h=1.4, seed=8); s.place(F['macetero'], -12.3, -.7, w=1.6); s.place(F['macetero'], -7.4, -.7, w=1.6, seed=4); s.place(F['buzon'], 8.0, -6.2)
    s.spots = dict(cama=[11.4, U, 12.0], armario=[9.1, U, 13.6], sofa=[-.6, U, 10.45, 180], tele=[-.6, U, 15.4], trofeos=[11.9, 0, 8.5], copas=[11.9, 9.3, 0, 1.2], mesa=[10.3, U, 1.5], pantalla=[-.6, U + 1.14, 16.35, 0, 1.0])
    s.extras = dict(banco=[4.4, 0, 16.45, 0] if 0 else [7.25, 0, 14.6, 90], ruedas=[7.35, 0, 4.4, 90], rotulo=[-3.0, 2.9, 16.75, 0], recreativa=[14.4, 0, 1.1, 90] if 0 else [8.6, 0, 15.9, -45], planta=[8.4, 0, 9.2, 0], radio=[-4.0, U, 7.0, -90] if 0 else [5.9, U, .55, 180], billar=[11.4, 0, 12.6, 0]); s.rooms = [['garaje', x0, xm, 0, D, 0, H], ['casa', xt if 0 else x0, x1, 0, D, 0, T]]; return s


EXTRA = {'banco': bancotrabajo, 'ruedas': ruedas, 'recreativa': recreativa, 'billar': billar, 'planta': lambda e, n: planta(e, n, 1.55, 11), 'radio': equipo}
def copa_(e, n):
    e.lat(n, 'HCup', [(0, 0), (0, .034), (.006, .036), (.012, .03), (.02, .012), (.055, .009), (.065, .014), (.075, .012), (.085, .020), (.10, .036), (.135, .046), (.175, .048), (.176, .045), (.14, .042), (.11, .03), (.10, 0)], (0, .035, 0), 'y', 26); e.blk(n, (0, .018, 0), (.038, .018, .038), 'HBlack', .004); [e.pip(n, [(s * .044, .19, 0), (s * .072, .185, 0), (s * .072, .15, 0), (s * .036, .132, 0)], .0045, 'HCup', None, 14) for s in (-1, 1)]; e.blk(n, (0, .02, -.039), (.026, .009, .001), 'HGold', .0004)


def extras():
    e = Eng()
    for k, f in EXTRA.items(): f(e, k)
    copa_(e, 'copa'); e.blk('hoja', (.5, .5, 0), (.5, .5, .022), 'HDoor', .008); [e.lat('hoja', 'HChrome', [(s * .022, 0), (s * .022, .018), (s * .05, .010), (s * .055, .010)], (.90, .47, 0), 'z', 14) for s in (-1, 1)]
    e.blk('cartel', (0, 1.15, 0), (.025, 1.15, .025), 'HWood2', .004); e.blk('cartel', (0, 1.75, -.03), (.62, .42, .012), 'HRed', .004); e.blk('cartel', (0, 1.75, -.0425), (.59, .39, .001), 'HWhite', .0004)
    e.out.simplify(lambda k: .0015); ao = {}
    from gen_engines import ao_node
    for n in e.out.d: ao.update({k: np.repeat(v[:, None], 3, 1) for k, v in ao_node(e.out, n, 40, .5).items()})
    write('extras', e, ao); B = {}
    for n in EXTRA: P = np.concatenate([v[0] for l in e.out.d[n].values() for v in l]); B[n] = [[round(float(x), 3) for x in P.min(0)], [round(float(x), 3) for x in P.max(0)]]
    return B


def write(name, e, ao):
    B = type('B', (), {}); B.pivots = {}; os.makedirs(R + '/assets/homes', exist_ok=True); put = parts.write_glb; cl = np.clip
    rgb = {k: np.zeros(len(v)) for k, v in ao.items()}; t, sz = glb(R + '/assets/homes/%s.glb' % name, e.out, ao); print(name, len(e.out.d), 'nodos', t, 'triángulos', round(sz / 1e6, 2), 'MB', flush=True)


def glb(path, out, col):
    import struct
    buf = bytearray(); views, acc, mats, meshes, ns = [], [], [], [], []; tris = 0
    def put(a, comp, typ, target, mm=False, norm=False):
        while len(buf) % 4: buf.append(0)
        views.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=target)); buf.extend(a.tobytes()); d = dict(bufferView=len(views) - 1, componentType=comp, count=len(a), type=typ)
        if norm: d['normalized'] = True
        if mm: d['min'] = [float(v) for v in a.min(0)]; d['max'] = [float(v) for v in a.max(0)]
        acc.append(d); return len(acc) - 1
    for node, ms in out.d.items():
        pr = []
        for mt in ms:
            V, N, U, T = out.get(node, mt); N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); c = col[(node, mt)]; q = np.round(np.c_[V * 2000, N * 100, U * 500, c * 255]).astype(np.int64); _, i, inv = np.unique(q, axis=0, return_index=True, return_inverse=True); V, N, U, c, T = V[i], N[i], U[i], c[i], inv.ravel()[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]; tris += len(T)
            K = np.full((len(V), 4), 255, np.uint8); K[:, :3] = np.round(np.clip(c, 0, 1) * 255); mats += [mt] if mt not in mats else []
            pr.append(dict(attributes=dict(POSITION=put(V.astype('<f4'), 5126, 'VEC3', 34962, True), NORMAL=put(N.astype('<f4'), 5126, 'VEC3', 34962), TEXCOORD_0=put(U.astype('<f4'), 5126, 'VEC2', 34962), COLOR_0=put(K, 5121, 'VEC4', 34962, norm=True)), indices=put(T.astype('<u4').ravel(), 5125, 'SCALAR', 34963), material=mats.index(mt)))
        meshes.append(dict(name=node, primitives=pr)); ns.append(dict(name=node, mesh=len(meshes) - 1))
    g = dict(asset=dict(version='2.0', generator='vertice'), scene=0, scenes=[dict(nodes=list(range(len(ns))))], nodes=ns, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[dict(name=m) for m in mats])
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); B = bytes(buf) + b'\0' * (-len(buf) % 4)
    with open(path, 'wb') as f: f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + B)
    return tris, len(B)


ORDER = ['molino', 'poniente', 'acantilado', 'nave', 'faro']
if __name__ == '__main__':
    p = R + '/data/homes.json'; J = json.load(open(p)) if os.path.exists(p) else {'casas': {}, 'extras': {}}
    for n in sys.argv[1:] or ORDER + ['extras']:
        t0 = time.time()
        if n == 'extras': J['extras'] = extras(); continue
        s = globals()[n](); s.e.out.simplify(lambda k: .0035 if k == 'mob' else 0); ao = s.bake(); write(n, s.e, ao); L = s.lot; y = L['pos'][1] + s.dy
        J['casas'][n] = dict(id=n, name=s.name, price=s.price, road=L['road'], pos=[L['pos'][0], round(y, 3), L['pos'][2]], yaw=L['yaw'], w=s.W, d=s.D, clear=[-s.W / 2 - 1.5, s.W / 2 + 1.5, -L['set'] - .5, s.D + (8.2 if n == 'acantilado' else 1.5)], bays=[[round(float(v), 3) for v in b] for b in s.bays], col=s.col, lights=s.lights, doors=s.doors, gates=s.gates, spots=s.spots, extras=s.extras, rooms=s.rooms, exit=s.exit)
        print('  %d choques, %d plazas, %d puertas, %.1f s' % (len(s.col), len(s.bays), len(s.doors), time.time() - t0), flush=True)
    J['casas'] = {k: J['casas'][k] for k in ORDER if k in J['casas']}; json.dump(J, open(p, 'w'), separators=(',', ':'), ensure_ascii=False)
