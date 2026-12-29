"""Doce canciones originales para las cuatro emisoras y el tema del menú. python canciones.py [nombres] -> assets/audio/radio/*.ogg"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from banda import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'audio', 'radio')
def rep(l, n): return [l[i % len(l)] for i in range(n)]

# ===== Neón 88: sintetizadores ==========================================================================================
def autopista(s=None):      # «Autopista de cristal», la menor, 104
    s = Song(104, 'i4 A8 B8 a4 C4 B8 o4'); ch = ['Am', 'F', 'C', 'G']; cb = ['F', 'G', 'Am', 'C', 'F', 'G', 'E', 'E7']
    hook = tune('C5 1.5, D5 .5, E5 2, D5 1.5, B4 .5, G4 2, A4 1, C5 1, E5 1.5, G5 .5, E5 3, - 1, C5 1.5, D5 .5, E5 1, A5 1, G5 1.5, E5 .5, D5 2, E5 1, D5 .5, C5 .5, B4 1, G#4 1, E5 3, - 1')
    verse = tune('E4 .5, A4 .5, B4 .5, C5 1, B4 .5, A4 1, - .5, A4 .5, C5 .5, F5 1, E5 .5, C5 1, - .5, G4 .5, C5 .5, E5 1, D5 .5, C5 1, B4 3, - 1')
    harm = {}
    for b, i, k in s.bars('iAaCo'): harm[b] = ch[i % 4]
    for b, i, k in s.bars('B'): harm[b] = cb[i]
    vo = voices([harm[b] for b in range(s.nb)], 62)
    for b in range(s.nb):
        for m in vo[b]: s.at('colchon', b * 4, pad(m, round(4 * s.b + .35, 3), 1500, 1500, .2, .45)); s.at('colchon', b * 4, pad(m - 12, round(4 * s.b + .35, 3), 700, 700, .2, .45), .6)
    for b, i, k in s.bars('iAaBo'):
        r = bassnote(harm[b], 33)
        for q in range(16 if True else 8): s.at('bajo', b * 4 + q * .25, bass_syn(r + (12 if q % 4 == 2 else 0), .125, 1100 if q % 4 == 0 else 700, 180, .07), 1. if q % 2 == 0 else .62)
    for b, i, k in s.bars('iAaBC'):
        a = vo[b] + [vo[b][0] + 12, vo[b][1] + 12]
        for q in range(16): s.at('arpegio', b * 4 + q * .25, pluck(a[[0, 1, 2, 3, 4, 3, 2, 1][q % 8]] + 12, .22, 1500 + 2600 * (b / s.nb), 400, .08, 'sq'), 1 - .3 * (q % 2), .55 if q % 4 < 2 else -.55)
    for b, i, k in s.bars('AaBo'):
        s.drums('bombo', b, 'X.......x.x.....' if i % 2 else 'X.......x.......', kick('synth')); s.drums('caja', b, '....X.......X...' if i % 8 != 7 else '....X.......X.xx', snare('gated')); s.drums('plato', b, 'x.o.x.o.x.o.x.oo', lambda q: hat(.05 if q % 8 != 4 else .03))
        if i % 2: s.drums('plato', b, '..............X.', hat(.22), .7)
    for b, i, k in s.bars('B'): s.drums('pandero', b, 'o.x.o.x.o.x.o.x.', shaker(), 1., .4)
    for b in s.firsts('ABaC'): s.at('crash', b * 4, crash(b % 3))
    for b in s.last('iAC'): s.at('subida', b * 4 - (4 if True else 0), sweep(round(8 * s.b, 3), 300, 8000))
    for b in s.last('aAB'): [s.at('toms', b * 4 + 2.5 + j * .25, tom([210, 210, 165, 165, 125, 98][j]), 1, .5 - j * .2) for j in range(6)]
    for b, i, k in s.bars('A'):
        if i % 4 == 0: s.play('voz', b, verse, lambda m, d: lead(m, d + .06, 2600, 1300, .005, 0, 'sq'))
    for b, i, k in s.bars('B'):
        if i == 0:
            s.play('solo', b, hook, lambda m, d: lead(m, d + .08, 6500, 2800, .007, 0))
            if k: s.play('solo', b, hook, lambda m, d: lead(m + 12, d + .08, 4500, 2200, .007, 0), .45)
    for b, i, k in s.bars('C'):
        s.at('colchon', b * 4, pad(bassnote(harm[b], 33), round(4 * s.b + .35, 3), 420, 420, .2, .45), 1.6); [s.at('colchon', b * 4, pad(m, round(4 * s.b + .35, 3), 1200 + 900 * i, 1200 + 900 * i, .2, .45), 1.1) for m in vo[b]]
        if i == 0: s.play('campana', b, tune('E5 1, G5 1, A5 2, C6 1, B5 1, A5 2, G5 1, E5 1, G5 2, D5 2, B4 2'), lambda m, d: bell(m, round(d + .8, 3)))
    s.duck(['bajo', 'colchon'], [b * 4 + q for b, i, k in s.bars('AaBo') for q in (0, 2)], .5)
    s.verb('caja', .9, .5); s.verb('solo', 2.2, .45); s.echo('solo', .75, .42, .32); s.echo('arpegio', .75, .4, .35); s.verb('colchon', 2.5, .4); s.echo('voz', 1., .4, .3); s.verb('voz', 1.6, .3); s.verb('campana', 2.8, .6); s.verb('toms', 1., .35)
    s.out(OUT + '/neon_autopista', dict(bombo=-1, caja=-3, plato=-15, pandero=-19, crash=-14, subida=-17, toms=-7, bajo=-2.5, colchon=-9, arpegio=-11.5, voz=-7.5, solo=-3.5, campana=-4), kbps=0)
def freno():      # «Luz de freno», fa menor, 122
    s = Song(122, 'i8 A8 B8 C8 B8 A4 o4'); ch = ['Fm9', 'DbM7', 'AbM7', 'Eb']; H = [ch[b % 4] for b in range(s.nb)]; vo = voices(H, 65, 4)
    riff = tune('F5 .75, Ab5 .75, C6 .5, Bb5 .75, Ab5 .75, Eb5 .5, F5 .75, Ab5 .75, C6 .5, Eb6 1, C6 1, C6 .75, Bb5 .75, Ab5 .5, Bb5 .75, C6 .75, Ab5 .5, G5 .75, Eb5 .75, G5 .5, Bb5 2')
    for b, i, k in s.bars('iABAo'):
        if not (b < 8 and i < 0): s.drums('bombo', b, 'X...X...X...X...', kick('house'))
    for b, i, k in s.bars('iABo'):
        if b >= 4: s.drums('plato', b, '..X...X...X...X.', hat(.10)); s.drums('plato2', b, 'x.oxx.oxx.oxx.ox', hat(.03), 1., .35)
    for b, i, k in s.bars('ABo'): s.drums('palmas', b, '....X.......X...', clap()); s.drums('palmas', b, '...............o' if i % 4 == 3 else '................', clap())
    for b, i, k in s.bars('ABo'):
        r = bassnote(H[b], 29)
        for q, u, d in ((.5, 0, .3), (1.5, 0, .3), (2.5, 12, .2), (3.25, 0, .2), (3.5, 7 if b % 4 != 3 else 10, .3)): s.at('bajo', b * 4 + q, bass_syn(r + u, d, 1500, 170, .10, 'saw', .9))
        s.at('bajo', b * 4, bass_syn(r, .2, 500, 120, .1, 'saw', 1.), .6)
    for b in range(s.nb):
        if b < 4: continue
        op = {'i': .25, 'A': .5, 'B': 1., 'C': .7, 'o': .4}[[l for l, n in s.parts for _ in range(n)][b]]
        for q in ((0, .75, 1.5, 2.75, 3.5) if b % 2 == 0 else (.25, 1., 1.75, 2.5, 3.25)):
            for m in vo[b]: s.at('acorde', b * 4 + q, pluck(m, .30, 900 + 4200 * op, 300, .10), 1 if q == int(q) else .8)
    for b, i, k in s.bars('BC'):
        if i % 4 == 0: s.play('riff', b, riff, lambda m, d: pluck(m, .32, 5200, 900, .12, 'sq'), 1. if i or k else .8)
    for b, i, k in s.bars('C'):
        for m in vo[b]: s.at('cuerdas', b * 4, pad(m, round(4 * s.b + .4, 3), 900 + 350 * i, 900 + 350 * i, .3, .5)); s.at('cuerdas', b * 4, pad(m + 12, round(4 * s.b + .4, 3), 700 + 400 * i, 700 + 400 * i, .3, .5), .5)
        s.at('cuerdas', b * 4, pad(bassnote(H[b], 41), round(4 * s.b + .3, 3), 400, 400, .1, .4), 1.1)
        if i >= 4: [s.at('caja', b * 4 + q * (.5 if i < 6 else .25), snare('pop'), .35 + .5 * ((i - 4) * 4 + q * .25) / 16) for q in range(8 if i < 6 else 16)]
    for b, i, k in s.bars('AB'):
        if i % 8 >= 4 or k: s.drums('conga', b, 'x..o..x...o.x.o.', lambda q: conga(230 if q % 8 else 170, q in (3, 10, 14)), 1., -.4)
    for b in s.firsts('ABC'): s.at('crash', b * 4, crash(b % 3))
    for b in s.last('iC'): s.at('subida', b * 4 - 8, sweep(round(12 * s.b, 3), 250, 9500))
    s.duck(['bajo', 'acorde', 'riff'], [b * 4 + q for b, i, k in s.bars('iABAo') for q in range(4)], .62, 10)
    s.verb('acorde', 1.6, .4); s.echo('acorde', .75, .45, .25); s.verb('riff', 1.9, .4); s.echo('riff', .75, .45, .35); s.verb('palmas', .8, .4); s.verb('cuerdas', 2.6, .5); s.verb('caja', 1.2, .4)
    s.out(OUT + '/neon_freno', dict(bombo=0, palmas=-7, plato=-13, plato2=-19, caja=-9, conga=-15, crash=-15, subida=-15, bajo=-2, acorde=-7, riff=-6, cuerdas=-5), kbps=0)
def kilometro():      # «Kilómetro cero», mi menor, 132
    s = Song(132, 'i8 A8 C8 D4 B16 o8'); ch = ['Em', 'C', 'G', 'D']; cb = ['C', 'D', 'Em', 'Em', 'C', 'D', 'G', 'B']; H = []
    for l, n in s.parts: H += [(cb if l in 'BD' else ch)[i % (8 if l in 'BD' else 4)] for i in range(n)]
    vo = voices(H, 64); K = lambda: [b * 4 + q for b, i, k in s.bars('iABo') for q in range(4)]
    top = tune('E5 .75, E5 .75, G5 .5, F#5 .75, D5 .75, A5 .5, B5 .75, B5 .75, G5 .5, E5 1, F#5 .5, G5 .5, E5 .75, E5 .75, G5 .5, A5 .75, F#5 .75, D5 .5, G5 .75, G5 .75, B5 .5, F#5 1, D#5 1')
    for b, i, k in s.bars('iABo'): s.drums('bombo', b, 'X...X...X...X...', kick('house')); s.drums('plato', b, '..X...X...X...X.', hat(.11)) if b >= 4 else None
    for b, i, k in s.bars('AB'): s.drums('palmas', b, '....X.......X...', clap()); s.drums('plato2', b, 'xoxoxoxoxoxoxoxo', hat(.025), 1., -.3)
    for b, i, k in s.bars('iABo'):
        r = bassnote(H[b], 33)
        for q in range(16):
            if q % 4: s.at('bajo', b * 4 + q * .25, bass_syn(r, .11, 900 + 500 * (q % 4 == 2), 170, .06, 'saw', .8), 1 if q % 4 == 2 else .8)
    for b, i, k in s.bars('B'):
        if i % 8 == 0:
            for t, m, d in top:
                v = [m] + [x for x in vo[b + int(t // 4)] if x < m][-2:] + [m - 12]
                for x in v: s.at('riff', b * 4 + t, pad(x, round(max(.2, d * s.b * .82), 3), 7500, 3200, .004, .05, 3, .010), 1. if x == m else .55)
    for b, i, k in s.bars('iA'):
        a = vo[b]; seq = [a[0], a[1], a[2], a[0] + 12, a[2], a[1], a[0] + 12, a[2]]
        for q in range(16): s.at('secuencia', b * 4 + q * .25, pluck(seq[(q * 3) % 8] + 12, .16, 700 + 380 * b, 350, .07, 'saw'), 1 if q % 4 == 0 else .75, .5 * (-1) ** q)
    for b, i, k in s.bars('CD'):
        for m in vo[b]: s.at('cuerdas', b * 4, pad(m, round(4 * s.b + .5, 3), 1300 + 300 * i, 1300 + 300 * i, .35, .6)); s.at('piano', b * 4, piano(m, 2.4, .7), .9)
        s.at('piano', b * 4, piano(bassnote(H[b], 40), 2.6, .8), 1.)
    mel = tune('B4 1.5, E5 1.5, G5 1, F#5 1, E5 1, C5 2, D5 1.5, G5 1.5, B5 1, A5 3, F#5 1, G5 1.5, F#5 1.5, E5 1, E5 1, D5 1, C5 2, B4 1.5, D5 1.5, G5 1, F#5 3, - 1')
    for b, i, k in s.bars('C'): s.play('piano', b, mel, lambda m, d: piano(m, round(d + 1., 3), .9), 1.5) if i == 0 else None
    for b, i, k in s.bars('A'): s.play('campana', b, tune('B5 1.5, G5 1.5, E5 1, G5 2, E5 2, D5 1.5, G5 1.5, B5 1, A5 4'), lambda m, d: bell(m, round(d + .5, 3), 2.)) if i % 4 == 0 and i else None
    for b, i, k in s.bars('D'): [s.at('caja', b * 4 + q * (.5 if i < 2 else .25), snare('pop'), .3 + .6 * (i * 4 + q * .25) / 16) for q in range(8 if i < 2 else 16) if not (i == 3 and q > 13)]
    for b in s.firsts('ABC') + [s.firsts('B')[0] + 8]: s.at('crash', b * 4, crash(b % 3))
    s.at('subida', (s.firsts('D')[0]) * 4, sweep(round(15.5 * s.b, 3), 250, 11000)); s.at('subida', 4 * 4, sweep(round(16 * s.b, 3), 250, 7000), .7)
    s.duck(['bajo', 'riff', 'secuencia'], K(), .68, 10); s.verb('riff', 2., .35); s.echo('riff', .75, .35, .2); s.verb('piano', 2.4, .35); s.verb('cuerdas', 2.6, .5); s.echo('secuencia', .75, .5, .4); s.verb('secuencia', 1.6, .3); s.verb('campana', 2.5, .5); s.verb('palmas', .8, .4); s.verb('caja', 1.4, .4)
    s.out(OUT + '/neon_kilometro', dict(bombo=0, palmas=-8, plato=-13, plato2=-20, caja=-8, crash=-15, subida=-14, bajo=-3, riff=-2.5, secuencia=-9, cuerdas=-8, piano=-5, campana=-9), kbps=0)

# ===== Gasolina FM: guitarras ===========================================================================================
def kit(s, letters, pats, vol=1.):
    """pats: letra -> (bombo, caja, plato, tipo de plato)"""
    for l in letters:
        for b, i, k in s.bars(l):
            bo, ca, pl, kind = pats[l]; bo = bo[i % len(bo)]; ca = ca[i % len(ca)]
            s.drums('bombo', b, bo, kick('rock')); s.drums('caja', b, ca, snare('rock')); f = {'hat': hat(.045), 'abierto': hat(.17), 'ride': ride()}[kind]; s.drums('plato', b, pl, f, 1., .35)
def fill(s, b, notes='xx.xx.xx'):
    for j, c in enumerate(notes):
        if c == 'x': s.at('toms', b * 4 + 2 + j * .25, tom([230, 230, 180, 180, 140, 140, 105, 105][j]), 1.1, -.5 + j * .14)
def polvo():      # «Polvo y válvulas», mi menor, 146
    s = Song(146, 'i4 A8 B8 A8 B8 S8 B8 o4', human=.003); vb = ['E2', 'E2', 'G2', 'A2']
    gr = {'A': ['E2', 'E2', 'G2', 'A2', 'E2', 'E2', 'D3', 'A2'], 'B': ['C3', 'G2', 'D3', 'E2', 'C3', 'G2', 'D3', 'D3'], 'S': ['E2', 'E2', 'C3', 'D3', 'E2', 'E2', 'C3', 'B2']}; gr['i'] = gr['A']; gr['o'] = ['E2', 'E2', 'G2', 'E2']
    kit(s, 'iABSo', {'i': (['X.......X.......'], ['................', '................', '................', '....x.x.x.xxxxxx'], 'x.x.x.x.x.x.x.x.', 'hat'), 'A': (['X.....x.X.x.....', 'X.....x.X...x...'], ['....X.......X...'], 'x.x.x.x.x.x.x.x.', 'hat'), 'B': (['X..x..x.X.x...x.'], ['....X.......X..o'], 'X...x...x...x...', 'abierto'), 'S': (['X.x...x.X.x.....'], ['....X.......X...'], 'X.x.x.x.x.x.x.x.', 'ride'), 'o': (['X.....x.X.x.....', 'X...............'], ['....X.......X...', '................'], 'x.x.x.x.x.x.x.x.', 'hat')})
    for l in 'iASo':
        for b, i, k in s.bars(l):
            if l == 'o' and i == 3: s.at('guitarra', b * 4, power(midi('E2'), 3., 9.)); s.at('bajo', b * 4, finger(28, 2.5, .3)); continue
            r = midi(gr[l][i % len(gr[l])])
            for q, d, mu, u in ((0, .5, 0, 0), (.5, .25, .8, 0), (.75, .25, .8, 0), (1, .25, .8, 0), (1.5, .5, 0, 3 if l != 'S' else 0), (2, .25, .8, 0), (2.25, .25, .8, 0), (2.5, .5, 0, 5 if l != 'S' else 0), (3, .5, 0, 3 if l != 'S' else 0), (3.5, .25, .8, 0)): s.at('guitarra', b * 4 + q, power(r + u, round(d * s.b * (.95 if not mu else .9), 3), 9., mu, int(q * 4) % 3))
            for q in range(8): s.at('bajo', b * 4 + q * .5, finger(r - 12 + (0 if q % 8 < 5 else 0), round(.5 * s.b * .92, 3), .35), 1 if q % 2 == 0 else .85)
    for b, i, k in s.bars('B'):
        r = midi(gr['B'][i])
        for q, d in ((0, 1.5), (1.5, 1.), (2.5, 1.5)): s.at('guitarra', b * 4 + q, power(r, round(d * s.b * .97, 3), 8., 0, 1, (0, 7, 12, 16) if gr['B'][i] in ('C3', 'G2') else (0, 7, 12)))
        for q in range(8): s.at('bajo', b * 4 + q * .5, finger(r - 12 if r > 40 else r - 12, round(.5 * s.b * .92, 3), .35), 1 if q % 2 == 0 else .85)
    cho = tune('E5 1.5, G5 .5, E5 1, D5 1, B4 2, - .5, A4 .5, B4 1, D5 1.5, E5 .5, D5 1, A4 1, B4 3, - 1, E5 1.5, G5 .5, A5 1, G5 1, B5 2, - .5, A5 .5, G5 1, A5 1.5, F#5 .5, D5 1, F#5 1, A5 3, - 1')
    for b, i, k in s.bars('B'): s.play('solista', b, cho, lambda m, d: solo_gtr(m, round(d + .05, 3), 10., 0, .008)) if i == 0 else None
    so = tune('E5 .5, G5 .5, A5 .5, B5 1, A5 .5, G5 .5, E5 .5, G5 .5, A5 .5, Bb5 .25, A5 .25, G5 .5, E5 1.5, D5 .5, E5 .5, G5 .5, C6 1, B5 .5, G5 .5, E5 .5, G5 .5, A5 1, F#5 .5, D5 .5, F#5 .5, A5 1.5, B5 .25, A5 .25, G5 .25, E5 .25, B5 .25, A5 .25, G5 .25, E5 .25, B5 1, D6 1, E6 2.5, D6 .5, B5 1, C6 .5, B5 .5, G5 .5, E5 .5, G5 1, C6 1, B5 1, D#5 .5, F#5 .5, B5 2')
    for b, i, k in s.bars('S'): [s.at('solista', b * 4 + t, solo_gtr(m, round(d * s.b + .04, 3), 16., 2. if d >= 1 else 0, .012), 1.05) for t, m, d in so] if i == 0 else None
    for b in s.firsts('ABSo') + [s.nb - 1]: s.at('crash', b * 4, crash(b % 3), 1., -.3)
    for b in s.last('ABS'): fill(s, b)
    s.verb('caja', .7, .3); s.verb('toms', .8, .3); s.verb('solista', 1.4, .3); s.echo('solista', .75, .3, .2); s.verb('guitarra', .5, .12); s.verb('plato', .5, .15); s.verb('bombo', .4, .10)
    s.out(OUT + '/gasolina_polvo', dict(bombo=-2, caja=-1.5, plato=-13, toms=-4, crash=-11, guitarra=-2, bajo=-3.5, solista=-3.5), kbps=0)
def segunda():      # «Segunda a fondo», la, 98
    s = Song(98, 'i4 A8 B8 A4 S8 B8 o2', .16, human=.004); pent = None
    riff = [(0, 45, .75, 0), (.75, 45, .25, .7), (1, 48, .5, 0), (1.5, 50, .5, 0), (2, 45, .5, .5), (2.5, 52, .5, 0), (3, 50, .5, 0), (3.5, 48, .5, 0)]; riff2 = [(0, 45, .75, 0), (.75, 45, .25, .7), (1, 48, .5, 0), (1.5, 50, .5, 0), (2, 51, .25, 0), (2.25, 50, .25, 0), (2.5, 48, .5, 0), (3, 43, 1., 0)]
    kit(s, 'iABSo', {'i': (['X.....x.x.......'], ['................', '................', '................', '........x.xxxxxx'], 'x...x...x...x...', 'hat'), 'A': (['X.....x.x.x.....', 'X.....x...xx....'], ['....X..o.o..X...', '....X..o.o..X..o'], 'x.x.x.x.x.x.x.x.', 'hat'), 'B': (['X..x....x.x...x.'], ['....X.......X...'], 'X...x...x...x...', 'abierto'), 'S': (['X.....x.x.x.....'], ['....X..o.o..X...'], 'X.x.x.x.x.x.x.x.', 'ride'), 'o': (['X.....x.x.x.....', 'X...............'], ['....X.......X...', '................'], 'x...x...x...x...', 'hat')})
    for b, i, k in s.bars('iASo'):
        if b == s.nb - 1: s.at('guitarra', b * 4, power(45, 3.4, 9.)); s.at('bajo', b * 4, finger(33, 3., .3)); continue
        up = 5 if b in [q for q, j, _ in s.bars('S') if j in (4, 5)] else 0
        for q, m, d, mu in (riff2 if i % 2 else riff): s.at('guitarra', b * 4 + q, power(m + up, round(d * s.b * .93, 3), 10., mu, int(q * 4) % 3)); s.at('bajo', b * 4 + q, finger(m - 12 + up, round(d * s.b * .95, 3), .3))
    cb = ['F', 'C', 'G', 'D', 'F', 'C', 'E', 'E']
    for b, i, k in s.bars('B'):
        r = bassnote(cb[i], 40)
        for q, d in ((0, 1.5), (1.5, .5), (2, 1), (3, 1)): s.at('guitarra', b * 4 + q, power(r, round(d * s.b * .95, 3), 7., 0, 1, (0, 7, 12, 16)))
        for q, u in ((0, 0), (.75, 0), (1.5, 0), (2, 0), (2.75, 12), (3, 7), (3.5, 5)): s.at('bajo', b * 4 + q, finger(r - 12 + u, .4, .25))
        for m in voices([cb[i]], 67)[0]: s.at('organo', b * 4, organ(m, round(4 * s.b, 3)))
    cho = tune('A4 .5, C5 .5, F5 1.5, E5 .5, C5 1, E5 1, G5 1.5, E5 .5, - 1, D5 .5, G5 1, B5 1, A5 .5, G5 1, F#5 1.5, A5 .5, D5 1, - 1, A4 .5, C5 .5, F5 1.5, G5 .5, A5 1, G5 1, E5 1.5, C5 .5, - 1, B4 .5, E5 1, G#5 1, B5 1.5, B5 2.5, G#5 .5, E5 1')
    for b, i, k in s.bars('B'): s.play('solista', b, cho, lambda m, d: solo_gtr(m, round(d + .04, 3), 8., 0, .009)) if i == 0 else None
    so = tune('A4 .5, C5 .5, D5 .5, E5 1.5, G5 .5, E5 .5, D5 .5, C5 .5, A4 1, - .5, C5 .5, D5 1, E5 .5, G5 .5, A5 2, G5 .5, A5 .5, C6 1, A5 .5, G5 .5, E5 1, D5 .5, C5 .5, D5 1, D5 .5, F5 .5, A5 1, C6 1, D6 2, C6 .5, A5 .5, G5 .5, F5 .5, E5 1, G5 .5, A5 .5, E5 .25, G5 .25, A5 .25, C6 .25, D6 .25, C6 .25, A5 .25, G5 .25, A5 2, G5 .5, E5 .5, D5 .5, C5 .5')
    for b, i, k in s.bars('S'): [s.at('solista', b * 4 + t, solo_gtr(m, round(d * s.b + .05, 3), 15., 2. if d >= 1 else 0, .013), 1.05) for t, m, d in so] if i == 0 else None
    for b, i, k in s.bars('AS'): s.drums('cencerro', b, 'x...x...x...x...', cowbell(), 1., -.4)
    for b in s.firsts('ABSo') + [s.nb - 1]: s.at('crash', b * 4, crash(b % 3), 1., -.3)
    for b in s.last('ABS'): fill(s, b, 'x.xxx.xx')
    s.verb('caja', .9, .35); s.verb('toms', .9, .3); s.verb('solista', 1.5, .3); s.echo('solista', .75, .3, .2); s.verb('guitarra', .6, .13); s.verb('organo', 1.4, .3); s.verb('plato', .5, .15); s.verb('bombo', .4, .10)
    s.out(OUT + '/gasolina_segunda', dict(bombo=-1.5, caja=-1, plato=-14, cencerro=-17, toms=-4, crash=-11, guitarra=-2, bajo=-2.5, solista=-3.5, organo=-11), kbps=0)
def sinfrenos():      # «Sin frenos», re menor, 172: playa y trémolo
    s = Song(172, 'i8 A16 B8 A8 C8 B8 A8 o4', human=.002); ca = ['Dm', 'Dm', 'Bb', 'C', 'Dm', 'Dm', 'A7', 'Dm']; cb = ['Gm', 'Gm', 'Dm', 'Dm', 'Gm', 'Gm', 'A7', 'A7']; cc = ['Bb', 'Bb', 'C', 'C', 'Dm', 'Dm', 'A7', 'A7']; H = []
    for l, n in s.parts: H += [{'B': cb, 'C': cc}.get(l, ca)[i % 8] if l not in 'io' else 'Dm' for i in range(n)]
    kit(s, 'iABCo', {'i': (['X...X...X...X...'], ['................'] * 4 + ['....X.......X...'] * 3 + ['X.X.X.X.XXXXXXXX'], 'x.x.x.x.x.x.x.x.', 'hat'), 'A': (['X.....x.X.....x.'], ['....X.X.....X...'], 'X.x.x.x.x.x.x.x.', 'ride'), 'B': (['X.....x.X.....x.'], ['....X.X.....X...'], 'X...x...x...x...', 'abierto'), 'C': (['X.......X.......'], ['........X.......'], 'X.x.x.x.x.x.x.x.', 'ride'), 'o': (['X.....x.X.....x.', 'X.....x.X.....x.', 'X.....x.X.....x.', 'X...............'], ['....X.X.....X...', '....X.X.....X...', '....X.X.....X...', '................'], 'X.x.x.x.x.x.x.x.', 'ride')})
    vo = voices(H, 62)
    for b in range(s.nb):
        r = bassnote(H[b], 33); f = [0, 0, 7, 7, 12, 12, 7, 7] if 'm' in H[b] or True else None
        if b == s.nb - 1: s.at('bajo', b * 4, finger(r, 2., .4)); [s.at('ritmica', b * 4 + j * .03, clean_gtr(m + 0, 2.6, j), 1.2) for j, m in enumerate(vo[b])]; continue
        for q in range(8): s.at('bajo', b * 4 + q * .5, finger(r + f[q] - (12 if r + f[q] > 50 else 0), round(.5 * s.b * .95, 3), .5))
        for q, d in ((.5, .22), (1.5, .22), (2.5, .22), (3.5, .22)) if b >= 4 else ((0, .5),):
            for j, m in enumerate(vo[b]): s.at('ritmica', b * 4 + q + j * .015, clean_gtr(m, d, j, .15 if d < .3 else 0), 1., .45)
    A = tune('D5 2, F5 1, E5 1, D5 1, A4 1, D5 2, F5 2, G5 1, F5 1, E5 1, G5 1, E5 1, C5 1, D5 2, F5 1, E5 1, D5 1, A4 1, F5 2, E5 1, C#5 1, A4 1, C#5 1, D5 4'); B = tune('G5 2, Bb5 1, A5 1, G5 4, F5 2, A5 1, G5 1, F5 4, G5 2, Bb5 1, A5 1, G5 1, F5 1, E5 1, D5 1, C#5 2, E5 2, A5 4'); C = tune('Bb5 4, F5 4, C6 4, G5 4, A5 3, G5 1, F5 2, D5 2, E5 4, C#5 4')
    def trem(tr, b, tn, up=0, k=1.):
        for t, m, d in tn:
            n = int(round(d * 4))
            for q in range(n): s.at(tr, b * 4 + t + q * .25, clean_gtr(m + up, .17 if q < n - 1 else .34, q % 2), k * (1.1 if q == 0 else .8 + .15 * (q % 2 == 0)), -.2)
    for b, i, k in s.bars('A'):
        if i % 8 == 0: trem('solista', b, A, 12 if i or k > 1 else 0)
    for b, i, k in s.bars('B'):
        if i == 0: trem('solista', b, B)
    for b, i, k in s.bars('C'):
        if i == 0: [s.at('trompeta', b * 4 + t, horn(m, round(d * s.b + .08, 3))) for t, m, d in C]; [s.at('trompeta', b * 4 + t, horn(m - {10: 3, 5: 3, 0: 3, 7: 3, 9: 4, 2: 5, 4: 3, 1: 4}[m % 12], round(d * s.b + .08, 3)), .55, .3) for t, m, d in C]
    for b in s.firsts('ABCo') + [s.nb - 1]: s.at('crash', b * 4, crash(b % 3), 1., -.3)
    for b in s.last('ABC'): fill(s, b, 'xxxxxxxx')
    [s.at('solista', 16 + q * .25, clean_gtr(62 - q // 3 if q < 45 else 45, .2, q % 2), .9) for q in range(0)]
    s.eq('solista', 0, 0, (2400, 4, 1.)); s.verb('solista', 2.0, .55, 500, 6500); s.verb('ritmica', 1.4, .35); s.verb('caja', 1., .35); s.verb('toms', 1., .35); s.verb('trompeta', 1.8, .4); s.verb('plato', .6, .2); s.verb('bombo', .4, .10)
    s.out(OUT + '/gasolina_sinfrenos', dict(bombo=-3, caja=-2.5, plato=-13, toms=-4, crash=-12, bajo=-3, ritmica=-8, solista=-1, trompeta=-3), kbps=0)

# ===== Costa Sur: funk, dembow y rumba ==================================================================================
def verano():      # «Verano en el arcén», re dórico, 112
    s = Song(112, 'i4 A8 B8 A4 C4 B8 o4', .10, human=.003); ch = ['Dm7', 'G9', 'CM7', 'Am7']; cb = ['FM7', 'Em7', 'Dm7', 'G13', 'FM7', 'Em7', 'A7b9', 'A7b9']; H = []
    for l, n in s.parts: H += [(cb if l == 'B' else ['Dm7', 'Dm7', 'G9', 'G9'] if l == 'C' else ch)[i % (8 if l == 'B' else 4)] for i in range(n)]
    vo = voices(H, 66, 4)
    for b, i, k in s.bars('iABCo'):
        if b >= 2: s.drums('bombo', b, 'X...x...X...x...', kick('synth')); s.drums('caja', b, '....X..o....X...' if i % 4 != 3 else '....X..o.o..X.xx', snare('pop')); s.drums('palmas', b, '....X.......X...', clap())
        s.drums('plato', b, 'xoXoxoXoxoXoxoXo', lambda q: hat(.10 if q % 4 == 2 else .035), 1., .3)
        s.drums('conga', b, 'x.o.x.xo..x.o.xx', lambda q: conga([215, 215, 165, 280][q % 4], q % 5 == 0), 1., -.45); s.drums('pandero', b, 'o.x.o.x.o.x.o.x.', shaker(1), 1., .5)
    lin = [(0, 0, .5, 0), (.75, 0, .25, 0), (1, 12, .25, 1), (1.5, 10, .25, 0), (1.75, 12, .25, 1), (2.25, 0, .5, 0), (2.75, 7, .25, 0), (3, 10, .5, 0), (3.5, 12, .25, 1), (3.75, 11, .25, 0)]; lin2 = [(0, 0, .75, 0), (1, 12, .25, 1), (1.5, 0, .5, 0), (2, 7, .5, 0), (2.5, 12, .25, 1), (3, 5, .5, 0), (3.5, 7, .5, 0)]
    for b, i, k in s.bars('iABCo'):
        r = bassnote(H[b], 31); mi = 'm' in H[b]
        for q, u, d, sl in (lin if [l for l, n in s.parts for _ in range(n)][b] != 'B' else lin2): s.at('bajo', b * 4 + q, finger(r + (u if u != 11 else (10 if i % 2 else 9)), round(d * s.b * .9, 3), .3 + .55 * sl))
    chic = 'x.xo.xx..xo.x.x.'
    for b, i, k in s.bars('iABo'):
        for q, c in enumerate(chic if b % 2 == 0 else '..x.xo.x..x.xxo.'):
            if c != '.':
                for j, m in enumerate(vo[b][-3:]): s.at('guitarra', b * 4 + q * .25 + j * .012, clean_gtr(m + (0 if m > 60 else 12), .13 if c == 'x' else .06, j, .1 if c == 'x' else 1.), 1 if c == 'x' else .5, -.5)
    for b, i, k in s.bars('ABC'):
        for m in vo[b]: s.at('piano', b * 4, ep(m, round(2.4 * s.b, 3))); s.at('piano', b * 4 + 2.5, ep(m, round(1.4 * s.b, 3)), .8)
    for b, i, k in s.bars('AB'):
        P = ((3.5, .25),) if i % 2 == 0 else ((1.5, .25), (2., .5))
        if [l for l, n in s.parts for _ in range(n)][b] == 'A' and i < 4 and k == 0: continue
        for q, d in P:
            nx = vo[min(s.nb - 1, b + (1 if q > 3 else 0))]
            for m in nx[-3:]: s.at('metales', b * 4 + q, brass(m + (12 if m < 66 else 0), round(d * s.b + .05, 3)))
    mel = tune('A5 .75, G5 .25, - .5, E5 .5, F5 .5, A5 1.5, G5 .75, E5 .25, - .5, D5 .5, E5 .5, G5 1.5, F5 .75, E5 .25, - .5, D5 .5, F5 .5, A5 1, C6 .5, B5 1.5, A5 .5, G5 2, A5 .75, G5 .25, - .5, E5 .5, F5 .5, A5 1.5, G5 .75, B5 .25, - .5, D6 .5, B5 .5, G5 1.5, A5 1, C#6 1, E6 1, C#6 1, Bb5 1, A5 1, G5 .5, E5 .5, C#5 1')
    for b, i, k in s.bars('B'): s.play('solo', b, mel, lambda m, d: lead(m, round(d + .05, 3), 4200, 1700, .008, 1. if d >= 1 else 0, 'sq')) if i == 0 else None
    for b, i, k in s.bars('C'): s.play('solo', b, tune('D5 .5, F5 .5, G5 .5, A5 .75, C6 .75, A5 1, G5 .5, F5 .5, D5 .5, F5 1.5, - 1, G5 .5, A5 .5, B5 .5, D6 .75, B5 .75, A5 1, G5 .25, A5 .25, B5 .25, D6 .25, F6 1, D6 2'), lambda m, d: horn(m, round(d + .05, 3))) if i == 0 else None
    for b in s.firsts('ABC'): s.at('crash', b * 4, crash(b % 3))
    for b in range(s.nb): s.at('cuerdas', b * 4, sum(pad(m + 12, round(4 * s.b + .25, 3), 2600, 2600, .25, .35) for m in vo[b][-2:])) if b in [q for q, _, _ in s.bars('B')] else None
    s.duck(['cuerdas', 'piano'], [b * 4 + q for b in range(2, s.nb) for q in range(4)], .35)
    s.verb('caja', .6, .25); s.verb('metales', 1., .3); s.verb('solo', 1.5, .3); s.echo('solo', .75, .35, .25); s.verb('piano', 1.2, .25); s.verb('guitarra', .7, .18); s.verb('cuerdas', 1.8, .4); s.verb('conga', .7, .25); s.verb('palmas', .6, .3)
    s.out(OUT + '/costa_verano', dict(bombo=-1, caja=-5, palmas=-9, plato=-15, conga=-12, pandero=-19, crash=-15, bajo=-1, guitarra=-8.5, piano=-10, metales=-6, solo=-4, cuerdas=-13), kbps=0)
def balcon():      # «Balcón al mar», si menor, 94: dembow
    s = Song(94, 'i4 A8 B8 A4 B8 o4'); ch = ['Bm', 'G', 'D', 'A']; H = [ch[b % 4] for b in range(s.nb)]; vo = voices(H, 64)
    for b, i, k in s.bars('ABo'):
        s.drums('bombo', b, 'X...X...X...X...', kick('synth')); s.drums('caja', b, '...x..x....x..x.', snare('pop')); s.drums('aro', b, '...x..x....x..x.', snare('rim'), 1., .3); s.drums('plato', b, 'x.x.x.x.x.x.x.x.' if i % 2 == 0 else 'x.x.x.x.x.x.xxxx', hat(.035), 1., -.3); s.drums('shaker', b, 'oxoxoxoxoxoxoxox', shaker(2), 1., .5)
    for b, i, k in s.bars('B'): s.drums('conga', b, 'x..x..x.o.xx..x.', lambda q: conga([240, 180, 300][q % 3], q % 7 == 0), 1., -.4)
    for b, i, k in s.bars('ABo'):
        r = bassnote(H[b], 33)
        for q, d in ((0, .7), (.75, .6), (1.5, .4), (2, .7), (2.75, .6), (3.5, .4)): s.at('bajo', b * 4 + q, bass_syn(r + (12 if q == 3.5 else 0), round(d * s.b, 3), 420, 120, .2, 'tri', 1.3))
    mar = [0, 2, 1, 3, 2, 1, 3, 2]
    for b, i, k in s.bars('iAo'):
        a = vo[b] + [vo[b][0] + 12]
        for q, n in zip((0, .75, 1.5, 2, 2.75, 3.5), (0, 2, 1, 3, 2, 1)): s.at('marimba', b * 4 + q, marimba(a[n] + 12), 1., .3 * (-1) ** n); s.at('marimba', b * 4 + q, marimba(a[n]), .5, -.2)
    for b, i, k in s.bars('AB'):
        for q in (.75, 1.5, 2.75, 3.5):
            for j, m in enumerate(vo[b]): s.at('guitarra', b * 4 + q + j * .012, nylon(m + 0, .35, j, .8), 1., -.45)
    ver = tune('F#4 .5, B4 .5, D5 .75, C#5 .25, B4 1, - 1, B4 .5, D5 .5, G5 .75, F#5 .25, D5 1, - 1, D5 .5, F#5 .5, A5 .75, F#5 .25, D5 1, E5 .5, F#5 .5, E5 2, - 2'); hook = tune('F#5 .75, F#5 .75, D5 .5, F#5 .75, B5 .75, A5 .5, G5 .75, G5 .75, F#5 .5, D5 1.5, - .5, F#5 .75, F#5 .75, E5 .5, F#5 .75, A5 .75, F#5 .5, E5 .75, C#5 .75, E5 .5, A5 1.5, - .5')
    for b, i, k in s.bars('A'):
        if i % 4 == 0 and (i or k): s.play('voz', b, ver, lambda m, d: horn(m, round(d + .05, 3), True))
    for b, i, k in s.bars('B'):
        if i % 4 == 0: s.play('gancho', b, hook, lambda m, d: lead(m, round(d + .06, 3), 5200, 1900, .007, 0, 'sq')); s.play('gancho', b, hook, lambda m, d: lead(m - 12, round(d + .06, 3), 3200, 1500, .007), .5) if k or i else None
        for m in vo[b]: s.at('colchon', b * 4, pad(m, round(4 * s.b + .3, 3), 1700, 1700, .15, .4))
    for b, i, k in s.bars('i'):
        for m in vo[b]: s.at('colchon', b * 4, pad(m, round(4 * s.b + .3, 3), 500 + 350 * i, 700 + 350 * i, .3, .4))
    for b in s.firsts('AB'): s.at('crash', b * 4, crash(b % 3))
    for b in s.last('iA'): s.at('subida', b * 4 - 4, sweep(round(8 * s.b, 3), 300, 8000))
    s.duck(['colchon', 'bajo'], [b * 4 + q for b, i, k in s.bars('ABo') for q in range(4)], .4)
    s.verb('caja', .7, .25); s.verb('marimba', 1.6, .3); s.echo('marimba', .75, .4, .3); s.verb('gancho', 1.6, .3); s.echo('gancho', .75, .4, .28); s.verb('voz', 1.8, .4); s.verb('guitarra', 1., .25); s.verb('colchon', 2., .4); s.verb('conga', .8, .3)
    s.out(OUT + '/costa_balcon', dict(bombo=0, caja=-5, aro=-12, plato=-17, shaker=-19, conga=-13, crash=-15, subida=-16, bajo=-1, marimba=-6, guitarra=-9, voz=-5, gancho=-3.5, colchon=-11), kbps=0)
def rumba():      # «Rumba del retrovisor», cadencia andaluza, 108
    s = Song(108, 'i4 A8 B8 S8 B8 o2', human=.004); ca = ['Am', 'G', 'F', 'E7']; cb = ['Dm', 'G7', 'C', 'F', 'Dm', 'Am', 'E7', 'Am']; H = []
    for l, n in s.parts: H += [(cb if l == 'B' else ca)[i % (8 if l == 'B' else 4)] if l != 'o' else ['E7', 'Am'][i] for i in range(n)]
    GT = {'Am': [45, 52, 57, 60, 64], 'G': [43, 50, 55, 59, 67], 'F': [41, 53, 57, 60, 65], 'E7': [40, 52, 56, 62, 64], 'Dm': [50, 57, 62, 65], 'G7': [43, 50, 55, 59, 65], 'C': [48, 52, 55, 60, 64]}
    for b in range(s.nb):
        g = GT[H[b]]
        if b == s.nb - 1: [s.at('rasgueo', b * 4 + j * .05, nylon(m, 3., j, .9), 1.) for j, m in enumerate(g)]; s.at('bajo', b * 4, finger(33, 2.6, .1)); s.at('cajon', b * 4, cajon(0)); break
        for q, up, v in ((0, 0, 1.1), (.75, 1, .7), (1, 0, .9), (1.5, 1, .8), (2, 0, .8), (2.5, 1, 1.05), (3, 0, .85), (3.5, 1, .75), (3.75, 0, .6)):
            for j, m in enumerate(g[::-1] if up else g): s.at('rasgueo', b * 4 + q + j * .014, nylon(m, .42 if q not in (2.5,) else .6, j + (3 if up else 0), .75), v, -.35)
        if b >= 2:
            s.drums('cajon', b, 'X..x..X...x.X...', lambda q: cajon(0)); s.drums('cajon2', b, '....X..o..o.X..o' if b % 4 != 3 else '....X..o..x.X.xx', cajon(1)); s.drums('palmas', b, '..x.x..x..x.x.x.', lambda q: palma(q % 4), 1., .4); s.drums('palmas', b, 'x...o.x...x...o.', lambda q: palma((q + 2) % 4), .7, -.5); s.drums('shaker', b, 'oxoxoxoxoxoxoxox', shaker(3), 1., .2)
        r = bassnote(H[b], 33)
        if b >= 4:
            for q, u, d in ((0, 0, 1.4), (1.5, 7, .9), (2.5, 12, .9), (3.5, 7, .45)): s.at('bajo', b * 4 + q, finger(r + u - (12 if r + u > 52 else 0), round(d * s.b, 3), .12))
    A = tune('E5 .5, E5 .5, F5 .25, E5 .25, D5 .5, C5 .5, D5 .5, E5 1, D5 .5, D5 .5, E5 .25, D5 .25, C5 .5, B4 .5, C5 .5, D5 1, C5 .5, C5 .5, D5 .25, C5 .25, Bb4 .5, A4 .5, C5 .5, F5 1, E5 1, F5 .25, E5 .25, D5 .25, C5 .25, B4 .5, G#4 .5, E4 1'); A2 = tune('A5 .5, A5 .5, B5 .25, A5 .25, G5 .5, E5 .5, G5 .5, A5 1, G5 .5, G5 .5, A5 .25, G5 .25, F5 .5, D5 .5, F5 .5, G5 1, F5 .5, F5 .5, G5 .25, F5 .25, E5 .5, C5 .5, E5 .5, F5 1, E5 .5, G#5 .5, B5 .5, A5 .25, G#5 .25, F5 .5, G#5 .5, E5 1')
    B = tune('D5 .5, F5 .5, A5 1.5, G5 .5, F5 .5, A5 .5, G5 1.5, F5 .5, D5 .5, B4 .5, D5 1, E5 .5, G5 .5, C6 1.5, B5 .5, G5 .5, E5 .5, A5 1.5, G5 .5, F5 .5, C5 .5, F5 1, D5 .5, F5 .5, A5 1, D6 1, C6 .5, A5 .5, C6 1.5, B5 .5, A5 .5, E5 .5, A5 1, G#5 .5, B5 .5, G#5 .5, E5 .5, F5 .5, D5 .5, B4 .5, G#4 .5, A4 1, C5 .5, E5 .5, A5 2')
    def gtr(tr, b, tn, up=0, k=1.): [s.at(tr, b * 4 + t, nylon(m + up, round(d * s.b + .25, 3), 5, .95), k, .15) for t, m, d in tn]
    for b, i, k in s.bars('A'): gtr('punteo', b, A if i == 0 else A2) if i % 4 == 0 else None
    for b, i, k in s.bars('B'):
        if i == 0: gtr('punteo', b, B); [s.play('trompeta', b, B, lambda m, d: horn(m, round(d + .05, 3)), .9)] if k else None
    P = [[69, 72, 76, 81, 76, 72], [67, 71, 74, 79, 74, 71], [65, 69, 72, 77, 72, 69], [64, 68, 71, 76, 77, 76]]
    for b, i, k in s.bars('S'):      # picado y arpegio rápidos
        if i < 4: [s.at('punteo', b * 4 + q / 6, nylon(P[i][q % 6], .4, q % 3, .8), .95 if q % 6 else 1.15, .15) for q in range(24)]
        else:
            run = [[81, 79, 77, 76, 74, 76, 77, 79, 81, 79, 77, 76, 74, 72, 71, 69], [79, 77, 76, 74, 72, 74, 76, 77, 79, 77, 76, 74, 72, 71, 69, 67], [77, 76, 74, 72, 70, 72, 74, 76, 77, 76, 74, 72, 70, 69, 67, 65], [76, 77, 76, 74, 72, 71, 72, 74, 71, 68, 71, 74, 77, 74, 71, 68]][i - 4]
            [s.at('punteo', b * 4 + q * .25, nylon(m, .3, q % 3, .95), 1 if q % 4 else 1.2, .15) for q, m in enumerate(run)]
        if i in (0, 4): s.at('jaleo', b * 4, sum(horn(m, 1.6) for m in (57, 64, 69)), .7)
    s.verb('punteo', 1.5, .3); s.verb('rasgueo', 1., .2); s.verb('palmas', .7, .3); s.verb('cajon2', .6, .2); s.verb('trompeta', 1.6, .35); s.verb('jaleo', 1.8, .4)
    s.out(OUT + '/costa_rumba', dict(rasgueo=-5, cajon=-3, cajon2=-7, palmas=-10, shaker=-20, bajo=-4, punteo=0, trompeta=-5, jaleo=-12), kbps=0)

# ===== Madrugada: calma =================================================================================================
def crackle(s):
    n = s.n; w = np.zeros(n); k = G.integers(0, n - 200, int(n / R * 9)); w[k] = G.uniform(.2, 1, len(k)) * G.choice([-1, 1], len(k)); w = filt(w, 900, 7000) * 6 + filt(noise(n), 300, 5000, 1) * .02; s.tr['vinilo'] = st(w, np.roll(w, 37))
def wobble(s, tr, depth=.0016, f=.55):      # cinta vieja: la afinación se mece
    n = s.n; t = np.arange(n); p = t + depth * R / (2 * np.pi * f) * (np.sin(2 * np.pi * f * t / R) + .4 * np.sin(2 * np.pi * f * 2.7 * t / R)); s.tr[tr] = np.stack([np.interp(p, t, s.tr[tr][:, c]) for c in (0, 1)], 1)
def farolas():      # «Farolas», 76
    s = Song(76, 'i2 A8 B8 A4 B4 o2', .22, human=.006); ca = ['Dm9', 'G13', 'CM9', 'A7b9']; cb = ['FM9', 'Em7', 'Am9', 'Am9', 'FM9', 'Em7', 'Dm9', 'G13']; H = []
    for l, n in s.parts: H += [(cb if l == 'B' else ca)[i % (8 if l == 'B' else 4)] for i in range(n)]
    H[-1] = 'CM9'; H[-2] = 'G13'; vo = voices(H, 63, 4)
    for b in range(s.nb):
        for q, d, v in ((0, 1.7, 1), (1.75, .7, .6), (2.5, 1.5, .8)) if b < s.nb - 1 else ((0, 4, 1),):
            for j, m in enumerate(vo[b]): s.at('piano', b * 4 + q + j * .02, ep(m, round(d * s.b + .3, 3), .8), v)
        r = bassnote(H[b], 33)
        if b >= 2:
            for q, u, d in ((0, 0, 1.3), (1.5, 0, .4), (2.5, 7, .7), (3.5, 10 if '7' in H[b] or 'm' in H[b] else 11, .4)) if b < s.nb - 1 else ((0, 0, 3.),): s.at('bajo', b * 4 + q, finger(r + u, round(d * s.b, 3), 0.))
    for b, i, k in s.bars('AB'): s.drums('bombo', b, 'X......xx.......' if i % 2 == 0 else 'X..x...xx.....o.', kick('lofi')); s.drums('caja', b, '....X.......X...' if i % 4 != 3 else '....X..o....X..o', snare('lofi')); s.drums('plato', b, 'x.o.x.oox.o.x.o.', hat(.03), 1., .25)
    A = tune('- 1, A4 .5, D5 .5, F5 1, E5 .5, D5 .5, E5 1.5, D5 .5, B4 2, - 1, G4 .5, B4 .5, D5 1, C5 .5, B4 .5, C#5 1, E5 1, Bb4 .5, A4 1.5'); B = tune('C5 1, E5 .5, A5 1.5, G5 .5, E5 .5, G5 1, D5 .5, B4 1.5, - 1, C5 .5, E5 .5, G5 1, B5 1, A5 1, - 1, E5 .5, D5 .5, C5 1, A4 1, A4 .5, C5 .5, E5 1, G5 1, A5 1, G5 1, D5 .5, E5 .5, B4 2, - 1, F5 .5, E5 .5, D5 1, A4 1, B4 1, E5 1, D5 2')
    for b, i, k in s.bars('A'): s.play('trompeta', b, A, lambda m, d: horn(m, round(d + .1, 3), True)) if i == (0 if k else 4) else None
    for b, i, k in s.bars('B'): [s.at('solo', b * 4 + t, bell(m, round(d * s.b + .8, 3), 1.), 1.) for t, m, d in B if t < 4 * dict(s.parts and [('B', 8 if not k else 4)])['B']] if i == 0 else None
    wobble(s, 'piano'); s.eq('piano', 90, 3800); crackle(s); s.duck(['piano'], [b * 4 + q for b, i, k in s.bars('AB') for q in (0, 2)], .3, 7)
    s.verb('piano', 1.4, .25); s.verb('trompeta', 2.2, .5); s.echo('trompeta', 1.5, .35, .2); s.verb('solo', 2.2, .4); s.echo('solo', .75, .4, .25); s.verb('caja', .7, .25); wobble(s, 'solo', .001)
    s.out(OUT + '/madrugada_farolas', dict(bombo=-1, caja=-5, plato=-18, bajo=-1.5, piano=-3, trompeta=-6, solo=-6, vinilo=-24), -17., [0, 1, 0, -3, -6.5, -11, -16, -22, -29], kbps=0)
def gasolinera():      # «Gasolinera 24 horas», do menor, 86
    s = Song(86, 'i4 A8 B8 A4 B4 o4', .12, human=.004); ca = ['Cm9', 'Cm9', 'AbM7', 'G7']; cb = ['Fm9', 'Bb9', 'EbM7', 'AbM7', 'Fm9', 'Bb9', 'G7sus', 'G7']; H = []
    for l, n in s.parts: H += [(cb if l == 'B' else ca)[i % (8 if l == 'B' else 4)] for i in range(n)]
    H[-1] = 'Cm9'; vo = voices(H, 62, 4)
    for b in range(s.nb):
        r = bassnote(H[b], 29)
        for q, u, d in ((0, 0, .9), (1.5, 0, .3), (1.75, 0, .5), (2.75, 10 if 'M' not in H[b] else 11, .4), (3.25, 12, .5)) if b < s.nb - 1 else ((0, 0, 3.),): s.at('bajo', b * 4 + q, bass_syn(r + u, round(d * s.b, 3), 360, 110, .25, 'tri', 1.4))
        if b >= 2:
            for m in vo[b]: s.at('organo', b * 4, organ(m, round(4 * s.b, 3), (.8, .3, .7, .15, 0, 0, 0, 0)))
        for q, n in ((.5, 2), (1.25, 1), (2.5, 3), (3.25, 2)): s.at('guitarra', b * 4 + q, clean_gtr(vo[b][n] + 12, .7, n), 1., .5 * (-1) ** n)
    for b, i, k in s.bars('ABo'):
        if b < s.nb - 1: s.drums('bombo', b, 'X.....x...x.....' if i % 2 == 0 else 'X.....x..xx...o.', kick('lofi')); s.drums('caja', b, '....X.......X...' if i % 4 != 3 else '....X..o.o..X.oo', snare('lofi')); s.drums('plato', b, 'x.xox.x.x.xox.xo', hat(.035), 1., .3); s.drums('aro', b, '..........x....o', snare('rim'), 1., -.4)
    A = tune('G5 1.5, F5 .5, Eb5 1, C5 1, D5 1, Eb5 .5, D5 .5, Bb4 2, C5 1.5, Eb5 .5, G5 1, Eb5 1, F5 1, D5 1, B4 2'); B = tune('C5 .5, Eb5 .5, G5 1, Ab5 1, G5 .5, Eb5 .5, F5 1.5, D5 .5, Bb4 1, C5 .5, D5 .5, Eb5 1.5, G5 .5, Bb5 1, G5 1, C6 1, Bb5 .5, G5 .5, Eb5 2, C5 .5, Eb5 .5, G5 1, Ab5 1, C6 1, D6 1.5, C6 .5, Bb5 1, F5 1, G5 2, F5 1, D5 1, B4 1, D5 1, G4 2')
    for b, i, k in s.bars('A'): s.play('voz', b, A, lambda m, d: lead(m, round(d + .1, 3), 1900, 1100, .008, .5, 'tri', .04)) if i == (0 if k else 4) else None
    for b, i, k in s.bars('B'): [s.at('voz', b * 4 + t, horn(m, round(d * s.b + .1, 3), True)) for t, m, d in B if k == 0 or t < 16] if i == 0 else None
    crackle(s); wobble(s, 'organo', .001); s.verb('voz', 2.4, .5); s.echo('voz', 1.5, .4, .28); s.echo('guitarra', .75, .5, .5); s.verb('guitarra', 2.2, .5); s.verb('organo', 1.6, .3); s.verb('caja', 1.1, .35); s.verb('aro', 1.8, .5)
    s.out(OUT + '/madrugada_gasolinera', dict(bombo=-1, caja=-4, plato=-18, aro=-16, bajo=-.5, organo=-9, guitarra=-8, voz=-4, vinilo=-25), -17., [1, 1, -1, -3, -6, -10, -15, -21, -28], kbps=0)
def despacio():      # «Volver despacio», mi bemol, 66: piano
    s = Song(66, 'i2 A8 B8 A4 o2', human=.008); ca = ['EbM7', 'Cm9', 'AbM9', 'Bbsus4']; cb = ['AbM7', 'Bb', 'Gm7', 'Cm9', 'AbM7', 'EbM7', 'Fm9', 'Bb7']; H = []
    for l, n in s.parts: H += [(cb if l == 'B' else ca)[i % (8 if l == 'B' else 4)] for i in range(n)]
    H[-2] = 'AbM9'; H[-1] = 'EbM7'; vo = voices(H, 60, 4)
    for b in range(s.nb):
        r = bassnote(H[b], 36); w = (vo[b] + [vo[b][0] + 12])[:4]; a = [r, r + 7, w[0] if w[0] > r + 7 else w[0] + 12, w[1], w[2], w[3], w[2], w[1]]
        if b == s.nb - 1: [s.at('piano', b * 4 + j * .12, piano(m, 5., .5), .9) for j, m in enumerate([r] + vo[b])]; break
        for q, m in enumerate(a): s.at('piano', b * 4 + q * .5, piano(m, 2.6, .45 + .1 * (q == 0)), 1. if q == 0 else .72)
    for b, i, k in s.bars('ABo'):
        for m in vo[b]: s.at('cuerdas', b * 4, pad(m, round(4 * s.b + 1., 3), 800 + (500 if b > 9 else 0), 800 + (500 if b > 9 else 0), .9, 1., 3, .005))
        s.at('contrabajo', b * 4, finger(bassnote(H[b], 27), round(3.4 * s.b, 3), 0.))
    A = tune('G5 1.5, F5 .5, Eb5 1, Bb4 1, D5 1.5, Eb5 .5, G4 2, C5 1.5, Eb5 .5, G5 1, F5 1, F5 1.5, Eb5 .5, Bb4 2, G5 1.5, Bb5 .5, D6 1, Bb5 1, Eb5 1.5, D5 .5, G5 2, C6 1.5, Bb5 .5, G5 1, Eb5 1, F5 3, - 1'); B = tune('C6 1, Bb5 .5, G5 .5, Eb5 1, G5 1, F5 1.5, D5 .5, Bb4 1, D5 1, F5 1, D5 .5, Bb4 .5, G5 2, Eb5 1, D5 .5, C5 .5, G5 2, C6 1, Bb5 .5, G5 .5, Eb6 1, C6 1, Bb5 1.5, G5 .5, D5 2, Ab5 1, G5 .5, F5 .5, C5 1, Eb5 1, D5 3, - 1')
    for b, i, k in s.bars('A'): [s.at('piano', b * 4 + t, piano(m, round(d * s.b + 1.4, 3), .85), 1.7) for t, m, d in A if k == 0 or t < 16] if i == 0 else None
    for b, i, k in s.bars('B'): [s.at('piano', b * 4 + t, piano(m, round(d * s.b + 1.4, 3), .9), 1.6) for t, m, d in B] + [s.at('violonchelo', b * 4 + t, pad(m - 12, round(d * s.b + .35, 3), 2000, 1500, .12, .3, 2, .003), 1.) for t, m, d in B] if i == 0 else None
    for b, i, k in s.bars('B'): s.drums('escobilla', b, 'o...x...o...x...', filt(hat(.10), 0, 9000), 1., .2); s.drums('bombo', b, 'x.........x.....', filt(kick('lofi'), 0, 400))
    s.verb('piano', 2.8, .35); s.verb('cuerdas', 3., .5); s.verb('violonchelo', 2.8, .4); s.verb('escobilla', 1.2, .4)
    s.out(OUT + '/madrugada_despacio', dict(piano=0, cuerdas=-10, contrabajo=-7, violonchelo=-8, escobilla=-22, bombo=-10), -17.5, [-3, 0, 1, -1, -5, -10, -16, -23, -31], kbps=0)

# ===== Menú ==============================================================================================================
def menu():      # «Vértice», re menor, 96: empalma consigo misma
    s = Song(96, 'A8 B8 C8 D8', loop=True); ca = ['Dm', 'Bb', 'F', 'C', 'Dm', 'Bb', 'Gm', 'A7']; cb = ['Bb', 'C', 'Dm', 'F', 'Gm', 'Bb', 'A7sus', 'A7']; H = []
    for l, n in s.parts: H += [(cb if l == 'C' else ca)[i % 8] for i in range(n)]
    vo = voices(H, 62)
    for b in range(s.nb):
        l = 'ABCD'[b // 8]; op = {'A': 0, 'B': .4, 'C': 1., 'D': .55}[l]
        for m in vo[b]: s.at('colchon', b * 4, pad(m, round(4 * s.b + .7, 3), 700 + 1500 * op, 700 + 1500 * op, .5, .8)); s.at('colchon', b * 4, pad(m + 12, round(4 * s.b + .7, 3), 900 + 1300 * op, 900 + 1300 * op, .5, .8), .35)
        r = bassnote(H[b], 29)
        for q in range(8): s.at('pulso', b * 4 + q * .5, bass_syn(r, .26, 260 + 900 * op, 120, .12, 'saw', .8), 1 if q % 4 == 0 else .7)
        a = vo[b] + [vo[b][0] + 12, vo[b][1] + 12]
        if l != 'A': [s.at('arpegio', b * 4 + q * .25, pluck(a[[0, 2, 4, 1, 3, 2, 4, 3][q % 8]] + 12, .2, 900 + 2600 * op, 350, .08, 'sq'), 1 if q % 4 == 0 else .6, .6 * (-1) ** (q // 2)) for q in range(16)]
        if l in 'BCD': s.drums('bombo', b, 'X.....x...x.....' if l == 'C' else 'X.........x.....', kick('synth'))
        if l in 'CD': s.drums('caja', b, '........X.......' if l == 'D' else '....X.......X...', snare('gated')); s.drums('plato', b, 'x.o.x.o.x.o.x.o.', hat(.045), 1., .3)
        if l == 'B': s.drums('plato', b, '....x.......x...', hat(.045), 1., .3)
    A = tune('D5 1, A4 1, F5 1.5, E5 .5, D5 3, - 1, C5 1, A4 1, A5 1.5, G5 .5, E5 3, - 1, D5 1, A4 1, F5 1.5, E5 .5, F5 2, D5 2, Bb4 1, D5 1, G5 1.5, F5 .5, E5 2, C#5 2'); C = tune('D5 1.5, F5 .5, Bb5 2, G5 1.5, E5 .5, C5 2, D5 1, F5 1, A5 1.5, C6 .5, A5 3, - 1, G5 1.5, Bb5 .5, D6 2, D6 1, C6 1, Bb5 1, F5 1, E5 1.5, D5 .5, A5 2, G5 1, E5 1, C#5 2')
    for b in (0, 8, 24): [s.at('piano', b * 4 + t, piano(m, round(d * s.b + 1.6, 3), .75)) for t, m, d in A]
    s.play('solo', 16, C, lambda m, d: lead(m, round(d + .1, 3), 4600, 2300, .006)); s.play('solo', 16, C, lambda m, d: lead(m - 12, round(d + .1, 3), 3000, 1500, .006), .6); [s.at('piano', 64 + t, piano(m, round(d * s.b + 1.2, 3), .9), .8) for t, m, d in C]
    for b in (8, 16): s.at('crash', b * 4, crash(b % 3)); s.at('subida', b * 4 - 8, sweep(round(8 * s.b, 3), 250, 8000))
    s.duck(['colchon', 'pulso'], [b * 4 for b in range(8, 32)], .4, 7)
    s.verb('piano', 2.8, .45); s.echo('piano', .75, .35, .2); s.verb('colchon', 2.6, .5); s.verb('solo', 2.4, .45); s.echo('solo', .75, .4, .3); s.echo('arpegio', .75, .45, .4); s.verb('caja', 1.8, .55)
    s.out(OUT + '/menu_vertice', dict(bombo=-2, caja=-5, plato=-19, crash=-16, subida=-18, pulso=-4, colchon=-7, arpegio=-13, piano=-3, solo=-4), -17., kbps=0)
ALL = [autopista, freno, kilometro, polvo, segunda, sinfrenos, verano, balcon, rumba, farolas, gasolinera, despacio, menu]
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); q = sys.argv[1:]
    for f in ALL:
        if not q or f.__name__ in q: f()
