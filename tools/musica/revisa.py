"""Revisión de la partitura sin sintetizar: qué notas de la melodía chocan con el acorde que suena debajo."""
import numpy as np, banda, canciones as C
last = [0]; log = []; harm = []
MEL = {'solo', 'voz', 'campana', 'riff', 'solista', 'trompeta', 'punteo', 'gancho', 'piano', 'violonchelo', 'marimba', 'jaleo', 'arpegio', 'secuencia', 'metales', 'guitarra', 'ritmica'}
def wrap(n):
    def f(m, d=.5, *a, **k): last[0] = m; return np.zeros(max(2, int(d * 100)))
    return f
for n in 'pluck pad lead ep bell marimba piano organ brass horn power solo_gtr clean_gtr nylon finger bass_syn'.split(): setattr(C, n, wrap(n))
for n in ('sweep', 'crash', 'crackle', 'wobble'): setattr(C, n, lambda *a, **k: np.zeros(4))
C.crackle = lambda s: s.tr.__setitem__('vinilo', 1)
v0 = banda.voices
def voices(names, *a, **k):
    if len(names) > len(harm): harm[:] = names
    return v0(names, *a, **k)
C.voices = voices
class S(banda.Song):
    def __init__(s, *a, **k): super().__init__(*a, **k); s.n = 10; harm.clear(); log.clear()
    def at(s, tr, beat, w, k=1., pan=0.): log.append((tr, beat, last[0], len(w) / 100 / s.b)); s.tr[tr] = 1
    def out(s, path, gains, *a, **k):
        import os
        assert set(s.tr) == set(gains), set(s.tr) ^ set(gains)
        H = harm if len(harm) == s.nb else s.H; bad = {}; tot = 0; rng = {}
        for tr, t, m, d in log:
            if tr not in MEL: continue
            rng.setdefault(tr, []).append(m); tot += 1; b = min(s.nb - 1, int((t + .13) // 4)); r, p = banda.chord(H[b]); q = m % 12
            if q in p: continue
            on = abs(t - round(t)) < .05; hard = (q - 1) % 12 in p and q not in p; root = [x for x in p if (q - x) % 12 == 1]
            if hard and (d >= .95 or (on and d >= .45)): bad.setdefault((tr, b, H[b]), []).append('%s@%.2f(%.1f)' % ('C C# D D# E F F# G G# A A# B'.split()[q], t % 4, d))
        print('==', os.path.basename(path), s.nb, 'compases', {k: (min(v), max(v)) for k, v in rng.items()})
        for (tr, b, h), v in bad.items(): print('   %s compás %d (%s): %s' % (tr, b, h, ' '.join(v)))
    def verb(s, *a, **k): pass
    echo = eq = duck = fade = verb
C.Song = S
t0 = banda.tune
def tune(x):
    n = sum(float(q.split()[1]) for q in x.replace('|', ',').split(','))
    if abs(n / 4 - round(n / 4)) > 1e-6 or round(n / 4) not in (1, 2, 4, 8): print('   MELODÍA de %.2f tiempos: %s…' % (n, x[:40]))
    return t0(x)
C.tune = tune
def H_of(s, d): return [d[l][i % len(d[l])] for l, n in s.parts for i in range(n)]
_p = S.out
def out(s, path, g, *a, **k):
    if 'polvo' in path: s.H = H_of(s, {'i': ['E5', 'E5', 'G5', 'A5'], 'o': ['E5'] * 4, 'A': ['E5', 'E5', 'G5', 'A5', 'E5', 'E5', 'D5', 'A5'], 'B': ['C', 'G', 'D', 'Em', 'C', 'G', 'D', 'D'], 'S': ['Em', 'Em', 'C', 'D', 'Em', 'Em', 'C', 'B']})
    if 'segunda' in path: s.H = H_of(s, {'i': ['A5'], 'A': ['A5'], 'o': ['A5'], 'B': ['F', 'C', 'G', 'D', 'F', 'C', 'E', 'E'], 'S': ['A5'] * 4 + ['D5'] * 2 + ['A5'] * 2})
    if 'rumba' in path: s.H = H_of(s, {'i': ['Am', 'G', 'F', 'E7'], 'A': ['Am', 'G', 'F', 'E7'], 'S': ['Am', 'G', 'F', 'E7'], 'o': ['E7', 'Am'], 'B': ['Dm', 'G7', 'C', 'F', 'Dm', 'Am', 'E7', 'Am']})
    _p(s, path, g)
S.out = out
for f in C.ALL: f()
