#!/usr/bin/env python3
"""Música de las quedadas, compuesta y sintetizada aquí mismo: cuatro bucles que empalman sin corte.
Uso: gen_meet_music.py [casa neon rock soul] -> assets/shop/musica_<nombre>.ogg"""
import numpy as np, subprocess, sys, os
R = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'shop'); g = np.random.default_rng(8)
hz = lambda m: 440. * 2 ** ((m - 69) / 12)
T = lambda d: np.arange(int(d * R)) / R
def filt(x, lo=0, hi=1e9, o=2):
    """Paso banda suave en frecuencia"""
    n = len(x) * 2; X = np.fft.rfft(x, n); f = np.fft.rfftfreq(n, 1 / R); H = 1 / np.sqrt(1 + (f / hi) ** (2 * o))
    if lo: H = H / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * o))
    return np.fft.irfft(X * H, n)[:len(x)]
def saw(f, d, det=0., ph=None):      # diente de sierra de banda limitada
    x = T(d); k = int(min(60, R * .45 / f)); p = 2 * np.pi * f * (1 + det) * x + (g.random() * 6.28 if ph is None else ph); return sum(np.sin(p * i) / i for i in range(1, k + 1)) * .6
def sq(f, d): x = T(d); k = int(min(40, R * .45 / f)); return sum(np.sin(2 * np.pi * f * i * x) / i for i in range(1, k + 1, 2)) * .8
def env(n, a=.004, r=.05, dec=0., sus=1.):
    x = np.arange(n) / R; e = np.minimum(1, x / a) * (sus + (1 - sus) * np.exp(-x * dec)) if dec else np.minimum(1, x / a); k = min(n, int(r * R)); e[-k:] *= np.linspace(1, 0, k); return e
def kick(p=1.): x = T(.34); return np.sin(2 * np.pi * (48 * x + 110 / 32 * (1 - np.exp(-x * 32)) * p)) * np.exp(-x * 9) + .25 * np.exp(-x * 400) * g.standard_normal(len(x))
def snare(d=.22, tone=190): x = T(d); return (filt(g.standard_normal(len(x)), 1100, 8500) * np.exp(-x * 17) + .7 * np.sin(2 * np.pi * tone * x) * np.exp(-x * 26)) * .8
def clap(): x = T(.26); n = filt(g.standard_normal(len(x)), 900, 6000); return n * (sum(np.exp(-np.maximum(0, x - k) * 160) * (x >= k) for k in (0, .011, .022)) * .6 + np.exp(-x * 17) * .7)
def hat(d=.05): x = T(max(d, .02) + .03); return filt(g.standard_normal(len(x)), 7500, 15000, 3) * np.exp(-x / d * 2.2) * .8
def brush(): x = T(.18); return filt(g.standard_normal(len(x)), 1800, 7000) * np.sin(np.pi * np.minimum(1, x / .18)) ** 1.5 * .5
def ks(f, d, bright=.5, dec=.996):      # cuerda pulsada
    n = int(R / f); b = filt(g.uniform(-1, 1, n), 0, 1500 + 6000 * bright); o = np.zeros(int(d * R)); m = len(o); o[:min(n, m)] = b[:min(n, m)]
    for i in range(n, m, n - 1 if n > 2 else 1):      # por bloques de un periodo
        k = min(n - 1, m - i); a = o[i - n:i - n + k]; b2 = o[i - n + 1:i - n + 1 + k]; o[i:i + k] = dec * .5 * (a + b2)
    return o
def epiano(f, d): x = T(d); return (np.sin(2 * np.pi * f * x + 1.1 * np.exp(-x * 5) * np.sin(2 * np.pi * f * x)) + .22 * np.sin(2 * np.pi * f * x + 2.2 * np.exp(-x * 14) * np.sin(2 * np.pi * f * 14 * x))) * np.exp(-x * 1.5)
class Mix:
    def __init__(s, bpm, bars, swing=0.): s.b = 60. / bpm; s.n = int(round(bars * 4 * s.b * R)); s.tr = {}; s.sw = swing
    def at(s, name, beat, w, k=1.):      # lo que se sale por el final entra por el principio: el bucle no se nota
        q = beat % 1.; beat = beat + (s.sw * .5 if abs(q - .5) < 1e-6 else 0); i = int(beat * s.b * R) % s.n; t = s.tr.setdefault(name, np.zeros(s.n)); w = w * k
        while len(w): m = min(len(w), s.n - i); t[i:i + m] += w[:m]; w = w[m:]; i = 0
    def duck(s, names, beats, depth=.7):      # la música respira con el bombo
        e = np.ones(s.n); x = T(.30)
        for b in beats: i = int(b * s.b * R) % s.n; m = min(len(x), s.n - i); e[i:i + m] = np.minimum(e[i:i + m], 1 - depth * np.exp(-x[:m] * 11))
        for n in names: s.tr[n] = s.tr[n] * e
    def wet(s, name, sec, k, lo=200, hi=6000):
        x = T(sec); ir = filt(g.standard_normal(len(x)), lo, hi) * np.exp(-x * 6.5 / sec); ir /= np.sqrt((ir ** 2).sum()); n = s.n
        w = np.fft.irfft(np.fft.rfft(s.tr[name]) * np.fft.rfft(np.pad(ir, (0, max(0, n - len(ir))))[:n]), n); s.tr[name] = s.tr[name] + k * w
    def out(s, name, gains):
        m = sum(s.tr[k] / max(1e-9, np.sqrt((s.tr[k] ** 2).mean())) * v for k, v in gains.items()); m = np.tanh(m / np.percentile(np.abs(m), 99.5) * .95) * .84
        w = os.path.join(OUT, 'musica_%s.wav' % name); o = w[:-4] + '.ogg'; import wave
        with wave.open(w, 'wb') as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((m * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', '3', o], check=True); os.remove(w)
        S = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(len(m), 1 / R); b = [S[(f >= a) & (f < z)].sum() / S.sum() for a, z in ((20, 120), (120, 500), (500, 2500), (2500, 16000))]
        print(name, '%.1f s' % (s.n / R), os.path.getsize(o) // 1024, 'KB; graves/medios-bajos/medios/agudos', np.round(b, 2), 'salto en el empalme %.3f' % abs(m[0] - m[-1]), 'media %.2f' % np.sqrt((m ** 2).mean()))
def casa():      # house, 124
    m = Mix(124, 16); ch = [[57, 60, 64, 67], [53, 57, 60, 64], [48, 55, 60, 64], [55, 59, 62, 65]]
    for b in range(64):
        m.at('bombo', b, kick()); m.at('plato', b + .5, hat(.09)); [m.at('plato2', b + q, hat(.03), .5 + .3 * (q == .75)) for q in (.25, .75)]
        if b % 2: m.at('palmas', b, clap())
    for bar in range(16):
        c = ch[bar % 4]; root = c[0] - 12 if c[0] > 52 else c[0]
        for q, k in ((0, 0), (.75, 0), (1.5, 12), (2.25, 0), (2.75, 7), (3.5, 12)): w = saw(hz(root - 12 + k), .36, 0, 0) + .5 * sq(hz(root - 12 + k), .36); m.at('bajo', bar * 4 + q, filt(w, 30, 420 + 90 * (bar % 8)) * env(len(w), .003, .06, 5, .5))
        for q in (0, 1.5, 2.5) if bar % 2 == 0 else (.5, 1.5, 3.):
            for n in c: w = saw(hz(n + 12), .42, .004) + saw(hz(n + 12), .42, -.004); m.at('acorde', bar * 4 + q, filt(w, 250, 1500 + 1500 * np.sin(np.pi * bar / 16)) * env(len(w), .004, .12, 7, .25))
        if bar >= 8:
            for i, n in enumerate([c[2], c[3], c[1] + 12, c[3], c[2], c[0] + 12, c[1] + 12, c[3]]): w = epiano(hz(n + 12), .4); m.at('melodia', bar * 4 + i * .5, w * env(len(w)))
    m.duck(['bajo', 'acorde', 'melodia'], range(64), .75); m.wet('acorde', 1.8, .5); m.wet('melodia', 2.2, .6); m.wet('palmas', .7, .3)
    m.out('casa', dict(bombo=1., bajo=.72, palmas=.34, plato=.22, plato2=.12, acorde=.46, melodia=.34))
def neon():      # sintetizadores de los ochenta, 100
    m = Mix(100, 16); ch = [[52, 59, 64, 67], [48, 55, 60, 64], [55, 59, 62, 67], [50, 57, 62, 66]]; mel = [(0, 71, 1.5), (1.5, 74, .5), (2, 76, 2), (4, 79, 1.5), (5.5, 76, .5), (6, 74, 2), (8, 74, 1.5), (9.5, 71, .5), (10, 67, 2), (12, 69, 1), (13, 71, 1), (14, 66, 2)]
    for b in range(64):
        if b % 4 in (0, 2): m.at('bombo', b, kick(1.2))
        if b % 4 == 2 and (b // 4) % 2: m.at('bombo', b + .5, kick(1.2), .8)
        if b % 2: x = snare(.42, 170); m.at('caja', b, x)
        [m.at('plato', b + q, hat(.05), 1 - .4 * (q in (.25, .75))) for q in (0, .25, .5, .75)]
    for bar in range(16):
        c = ch[bar % 4]
        for i in range(8): w = saw(hz(c[0] - 12), .30, 0, 0) + saw(hz(c[0] - 12), .30, .006, 1.); m.at('bajo', bar * 4 + i * .5, filt(w, 30, 700) * env(len(w), .003, .04, 6, .4))
        d = 4 * m.b + .3
        for n in c: w = saw(hz(n + 12), d, .005) + saw(hz(n + 12), d, -.005) + saw(hz(n), d, .002); m.at('colchon', bar * 4, filt(w, 180, 1500) * env(len(w), .25, .4))
        for i in range(16): n = (c + [c[1] + 12, c[2] + 12])[[0, 2, 3, 4, 5, 4, 3, 2][i % 8]] + 12; w = sq(hz(n), .16); m.at('arpegio', bar * 4 + i * .25, filt(w, 300, 2600) * env(len(w), .003, .05, 14, .15))
    for r in (16, 48):
        for q, n, l in mel:
            x = T(l * m.b + .1); v = np.cumsum(2 * np.pi * hz(n) * (1 + .006 * np.sin(2 * np.pi * 5.2 * x) * np.minimum(1, x * 2))) / R; w = sum(np.sin(v * k) / k for k in range(1, 14)); m.at('solo', r + q, filt(w, 250, 3200) * env(len(w), .02, .10))
    m.duck(['bajo', 'colchon'], [b for b in range(64) if b % 2 == 0], .45); m.wet('caja', 1.1, .8); m.wet('solo', 2.4, .7); m.wet('arpegio', 1.6, .5); m.wet('colchon', 2.0, .4)
    m.out('neon', dict(bombo=.85, caja=.45, plato=.12, bajo=.66, colchon=.36, arpegio=.26, solo=.40))
def rock():      # doce compases con guitarra sucia, 118
    m = Mix(118, 12, .30); ch = [40, 40, 40, 40, 45, 45, 40, 40, 47, 45, 40, 47]; amp = lambda w, d: filt(np.tanh(filt(w, 90, 4500) * d), 110, 3600)
    for b in range(48):
        if b % 2 == 0 or b % 8 == 5: m.at('bombo', b, kick(.8))
        if b % 4 == 2: m.at('bombo', b + .5, kick(.8), .7)
        if b % 2: m.at('caja', b, snare(.24, 205))
        m.at('plato', b, hat(.10)); m.at('plato', b + .5, hat(.06), .7)
    for q in (44.5, 45, 45.5, 46.5, 47, 47.5): x = T(.3); m.at('caja', q, np.sin(2 * np.pi * (140 - 20 * (q - 44)) * x) * np.exp(-x * 12), .8)
    for bar, r in enumerate(ch):
        for i in range(8):
            k = [7, 7, 9, 9, 7, 7, 10, 9][i] if bar % 4 != 3 else [7, 7, 9, 9, 10, 9, 7, 5][i]
            w = ks(hz(r), .36, .7) + ks(hz(r + k), .36, .7) + .5 * ks(hz(r + 12), .36, .7); m.at('ritmica', bar * 4 + i * .5, amp(w, 3.2) * env(len(w), .002, .05, 3, .6))
        for q, k in enumerate((0, 4, 7, 9) if bar % 2 == 0 else (12, 9, 7, 4)): w = ks(hz(r - 12 + k), .5, .25, .998); m.at('bajo', bar * 4 + q, filt(w, 35, 900) * env(len(w), .002, .06))
    lick = [(0, 64, .5), (.5, 67, .5), (1, 69, .5), (1.5, 70, .5), (2, 71, 1), (3, 74, .5), (3.5, 71, .5), (4, 69, .5), (4.5, 67, .5), (5, 64, 1.5), (6.5, 62, .5), (7, 64, 1)]
    for r in (0, 16, 32):
        for q, n, l in lick:
            if r == 32 and q > 6: continue
            w = ks(hz(n + 12), l * m.b + .12, .9, .9985); v = 1 + .12 * np.sin(2 * np.pi * 5.5 * np.arange(len(w)) / R); m.at('solo', r + q, amp(w * v, 7.) * env(len(w), .002, .08))
    m.wet('ritmica', .6, .25); m.wet('solo', 1.3, .5); m.wet('caja', .7, .35)
    m.out('rock', dict(bombo=.72, caja=.46, plato=.16, bajo=.66, ritmica=.52, solo=.42))
def soul():      # piano eléctrico, bajo que camina y escobillas, 86
    m = Mix(86, 8, .32); ch = [[50, 53, 57, 60, 64], [43, 53, 59, 62, 64], [48, 52, 59, 62, 67], [45, 49, 55, 59, 64]]; walk = [[38, 41, 45, 42], [43, 47, 50, 49], [48, 47, 45, 46], [45, 49, 52, 39]]
    for b in range(32):
        if b % 4 in (0, 2): m.at('bombo', b, filt(kick(.6), 0, 900))
        if b % 4 == 2: m.at('bombo', b + 1.5 - 1, filt(kick(.6), 0, 900), .5)
        if b % 2: m.at('caja', b, filt(snare(.2, 180), 0, 3800), 1.)
        m.at('escobilla', b, brush()); m.at('escobilla', b + .5, brush(), .6)
    for bar in range(8):
        c = ch[bar % 4]
        for q, l, k in ((0, 1.4, 1.), (1.5, .4, .6), (2.5, 1.3, .8)):
            for n in c[1:]: w = epiano(hz(n), l * m.b + .25); x = np.arange(len(w)) / R; m.at('piano', bar * 4 + q, w * (1 + .22 * np.sin(2 * np.pi * 4.6 * x)) * env(len(w), .004, .20), k)
        for q, n in enumerate(walk[bar % 4]): w = ks(hz(n), .72, .12, .9985); m.at('bajo', bar * 4 + q, filt(w, 30, 650) * env(len(w), .004, .08))
    for q, n, l in [(0, 69, 1), (1, 72, .5), (1.5, 74, 1.5), (3, 76, 1), (4, 74, .5), (4.5, 71, 1.5), (6, 67, 2), (8, 67, .5), (8.5, 71, .5), (9, 72, 1), (10, 74, 1.5), (11.5, 71, .5), (12, 73, 1), (13, 76, 1), (14, 69, 2)]:
        x = T(l * m.b + .1); f = hz(n) * (1 + .008 * np.sin(2 * np.pi * 5 * x) * np.minimum(1, x * 3)) * (1 - .03 * np.exp(-x * 30)); p = np.cumsum(2 * np.pi * f) / R; w = np.sin(p) + .5 * np.sin(2 * p) + .32 * np.sin(3 * p) + .12 * np.sin(4 * p) + .06 * filt(g.standard_normal(len(x)), 1500, 5000); m.at('trompeta', 16 + q, filt(w, 150, 3000) * env(len(w), .03, .09))
    m.wet('piano', 1.2, .35); m.wet('trompeta', 1.8, .6); m.wet('caja', .5, .3)
    m.out('soul', dict(bombo=.58, caja=.26, escobilla=.12, bajo=.70, piano=.62, trompeta=.34))
for n in sys.argv[1:] or ['casa', 'neon', 'rock', 'soul']: globals()[n]()
