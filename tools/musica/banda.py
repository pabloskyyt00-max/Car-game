"""Instrumentos, compás, mezcla y masterización de la música del juego. Todo se sintetiza aquí: no hay muestras de nadie."""
import numpy as np, subprocess, os, re
from functools import lru_cache
from scipy.signal import butter, sosfilt, lfilter, fftconvolve
R = 44100
G = np.random.default_rng(88)
NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
KIND = {'': [0, 4, 7], 'm': [0, 3, 7], '5': [0, 7, 12], '7': [0, 4, 7, 10], 'm7': [0, 3, 7, 10], 'M7': [0, 4, 7, 11], 'm9': [0, 3, 7, 10, 14], 'M9': [0, 4, 7, 11, 14], '9': [0, 4, 7, 10, 14],
        '13': [0, 4, 10, 14, 21], 'sus4': [0, 5, 7], 'sus2': [0, 2, 7], 'add9': [0, 4, 7, 14], 'madd9': [0, 3, 7, 14], '6': [0, 4, 7, 9], 'm6': [0, 3, 7, 9], '7b9': [0, 4, 7, 10, 13], '7sus': [0, 5, 7, 10]}
def pc(s): return (NOTE[s[0]] + (s[1:2] == '#') - (s[1:2] == 'b')) % 12
def midi(s): m = re.match(r'([A-G])([#b]?)(-?\d)', s); return NOTE[m[1]] + (m[2] == '#') - (m[2] == 'b') + 12 * (int(m[3]) + 1)
def hz(m): return 440. * 2 ** ((m - 69) / 12)
def chord(s): m = re.match(r'([A-G][#b]?)(.*)', s); return pc(m[1]), [(pc(m[1]) + k) % 12 for k in KIND[m[2]]]
def bassnote(s, lo=28): r = chord(s)[0]; return lo + (r - lo) % 12
def tune(s):
    """«C5 1.5, - .5, E5 2» -> [(inicio, nota, duración)]"""
    o = []; t = 0.
    for q in s.replace('|', ',').split(','):
        if not q.strip(): continue
        n, d = q.split(); d = float(d)
        if n != '-': o.append((t, midi(n), d))
        t += d
    return o
def voices(names, center=62, size=0):
    """Acordes enlazados: cada uno en la inversión que menos se mueve respecto al anterior"""
    o = []; prev = None
    for n in names:
        p = list(dict.fromkeys(chord(n)[1])); p = p[:size] if size else p; best = None
        for inv in range(len(p)):
            for lo in range(center - 12, center + 3):
                if lo % 12 != p[inv]: continue
                v = [lo]
                for k in range(1, len(p)): q = p[(inv + k) % len(p)]; v.append(v[-1] + ((q - v[-1]) % 12 or 12))
                c = abs(np.mean(v) - center) * 1.5 + (0 if prev is None else np.mean([min(abs(a - b) for b in prev) for a in v]) * 2) + max(0, v[-1] - v[0] - 15) * 2 + sum(3 for a, b in zip(v, v[1:]) if b - a == 1 and a < 55)
                if best is None or c < best[0]: best = (c, v)
        o.append(best[1]); prev = best[1]
    return o

# --- Filtros y envolventes -----------------------------------------------------------------------------------------------
@lru_cache(None)
def _sos(lo, hi, o): return butter(o, [lo, hi], 'band', fs=R, output='sos') if lo and hi else butter(o, lo or hi, 'high' if lo else 'low', fs=R, output='sos')
def filt(x, lo=0, hi=0, o=2): return sosfilt(_sos(lo, min(hi, 20000), o), x, axis=0) if lo or hi else x
def peak(x, f, db, q=1.):
    A = 10 ** (db / 40); w = 2 * np.pi * f / R; al = np.sin(w) / (2 * q); b = [1 + al * A, -2 * np.cos(w), 1 - al * A]; a = [1 + al / A, -2 * np.cos(w), 1 - al / A]; return lfilter(np.array(b) / a[0], np.array(a) / a[0], x, axis=0)
def T(d): return np.arange(int(d * R)) / R
def env(n, a=.004, r=.05, dec=0., sus=1.):
    x = np.arange(n) / R; e = np.minimum(1, x / max(a, 1e-4)); e = e * (sus + (1 - sus) * np.exp(-x * dec)) if dec else e; k = max(1, min(n, int(r * R))); e[-k:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, k)); return e
def st(l, r): return np.stack([l, r], 1)
def noise(n): return G.standard_normal(n)

# --- Sintetizadores ------------------------------------------------------------------------------------------------------
def osc(f, d, cut, end, tau, shape='saw', reso=0., ph=None, vib=0., glide=0., top=15000.):
    """Aditivo con filtro de 24 dB que se cierra de cut a end en tau segundos"""
    x = T(d); n = len(x); K = int(max(1, min(90, top / f))); ff = np.full(n, f, np.float64)
    if vib: ff = ff * (1 + vib * np.sin(2 * np.pi * 5.3 * x) * np.clip((x - .15) * 4, 0, 1))
    if glide: ff = ff * 2 ** (glide / 12 * np.exp(-x * 28))
    p = 2 * np.pi * np.cumsum(ff) / R; c = np.exp(np.log(end) + (np.log(cut) - np.log(end)) * np.exp(-x / tau)); o = np.zeros(n)
    for k in range(1, K + 1):
        if shape == 'sq' and k % 2 == 0: continue
        if shape == 'pulse': a = np.sin(np.pi * k * .22) / k * 1.6
        elif shape == 'tri': a = (0 if k % 2 == 0 else (-1) ** (k // 2) / k ** 2)
        else: a = 1. / k
        if abs(a) < 1e-4: continue
        q = f * k / c
        if q.min() > 6: break
        g = 1 / np.sqrt(1 + q ** 8)
        if reso: g = g + reso * np.exp(-((q - 1) * 3.2) ** 2)
        o += a * g * np.sin(k * p + (0 if ph is None else ph * k + G.random() * 6.28))
    return o * .6
@lru_cache(4000)
def bass_syn(m, d, cut=900, end=160, tau=.12, shape='saw', sub=.6): f = hz(m); w = osc(f, d, cut, end, tau, shape, .5) + sub * np.sin(2 * np.pi * f * T(d)); return w * env(len(w), .003, .03)
@lru_cache(4000)
def pluck(m, d, cut=4200, end=300, tau=.09, shape='saw', det=.004): l = osc(hz(m) * (1 + det), d, cut, end, tau, shape, .25); r = osc(hz(m) * (1 - det), d, cut, end, tau, shape, .25); return st(l, r) * env(len(l), .002, .06, 5, .25)[:, None]
@lru_cache(2000)
def pad(m, d, cut=1400, end=1400, a=.35, r=.6, n=3, det=.006, shape='saw'):
    o = np.zeros((int(d * R), 2))
    for i in range(n):
        for s in (0, 1): o[:, s] += osc(hz(m) * (1 + det * ((i - (n - 1) / 2) / max(1, (n - 1) / 2) + (.13 if s else -.13))), d, cut, end, d, shape, 0, .7)
    return o / n ** .5 * env(len(o), a, r)[:, None]
@lru_cache(2000)
def lead(m, d, cut=5200, end=2400, vib=.006, glide=0., shape='saw', a=.012): l = osc(hz(m) * 1.003, d, cut, end, .25, shape, .15, None, vib, glide); r = osc(hz(m) * .997, d, cut, end, .25, shape, .15, None, vib, glide); return st(l, r) * env(len(l), a, .07)[:, None]
@lru_cache(2000)
def ep(m, d, bite=1.): x = T(d); f = hz(m); w = np.sin(2 * np.pi * f * x + bite * 1.3 * np.exp(-x * 5) * np.sin(2 * np.pi * f * x)) + .18 * bite * np.sin(2 * np.pi * f * x + 2.2 * np.exp(-x * 16) * np.sin(2 * np.pi * f * 14 * x)); t = .5 + .5 * np.sin(2 * np.pi * 4.4 * x); return st(w * (.78 + .22 * t), w * (1 - .22 * t)) * (np.exp(-x * (1.2 + (m - 60) * .02)) * env(len(x), .003, .12))[:, None]
@lru_cache(2000)
def bell(m, d, ratio=3.5): x = T(d); f = hz(m); return (np.sin(2 * np.pi * f * x + 2.4 * np.exp(-x * 6) * np.sin(2 * np.pi * f * ratio * x)) * np.exp(-x * 3.2) + .4 * np.sin(4 * np.pi * f * x) * np.exp(-x * 5)) * env(len(x), .002, .08)
@lru_cache(2000)
def marimba(m, d=.6): x = T(d); f = hz(m); return (np.sin(2 * np.pi * f * x) * np.exp(-x * (5 + f * .006)) + .38 * np.sin(2 * np.pi * f * 3.93 * x) * np.exp(-x * 19) + .14 * np.sin(2 * np.pi * f * 9.2 * x) * np.exp(-x * 45) + .1 * filt(noise(len(x)), 300, 3000) * np.exp(-x * 120)) * env(len(x), .001, .05)
@lru_cache(2000)
def piano(m, d, v=.8):
    x = T(d); f = hz(m); B = .00032 * 2 ** ((m - 60) / 14); L = np.zeros(len(x)); Q = np.zeros(len(x)); dec = .55 * 2 ** ((m - 60) / 17)
    for k in range(1, int(min(26, 11000 / f)) + 1):
        fk = f * k * np.sqrt(1 + B * k * k); a = k ** (-1.15 - (1 - v) * .9) * (1 if k % 8 else .25) * np.exp(-fk / (2600 + 4200 * v)); e = .62 * np.exp(-x * dec * (1 + .55 * k)) + .38 * np.exp(-x * dec * (.28 + .16 * k)); p = G.random() * 6.28
        L += a * e * np.sin(2 * np.pi * fk * 1.0004 * x + p); Q += a * e * np.sin(2 * np.pi * fk * .9996 * x + p + .5)
    h = filt(noise(len(x)), 200, 2400) * np.exp(-x * 70) * .05 * v; w = min(.5, max(-.5, (m - 62) / 50)); return st((L + h) * (1 - w * .5), (Q + h) * (1 + w * .5)) * env(len(x), .002, .16)[:, None]
@lru_cache(2000)
def organ(m, d, bars=(1., .8, .6, .35, 0, .25, 0, .15)):
    x = T(d); f = hz(m); H = (.5, 1.5, 1, 2, 3, 4, 5, 6); lesl = 5.8; l = np.zeros(len(x)); r = l.copy()
    for a, h in zip(bars, H): l += a * np.sin(2 * np.pi * f * h * x + .10 * np.sin(2 * np.pi * lesl * x)); r += a * np.sin(2 * np.pi * f * h * x + .10 * np.sin(2 * np.pi * lesl * x + 1.6))
    t = .16 * np.sin(2 * np.pi * lesl * x); return st(np.tanh(l * (1 + t) * .5), np.tanh(r * (1 - t) * .5)) * env(len(x), .006, .05)[:, None]
@lru_cache(2000)
def brass(m, d, v=1.):
    o = np.zeros((int(d * R), 2)); x = T(d); c = 700 + 3600 * v * np.clip(x / .05, 0, 1) * np.exp(-x * 1.6) + 500
    for i, q in enumerate((-.006, 0., .005)):
        f = hz(m) * (1 + q); ph = 2 * np.pi * np.cumsum(f * (1 - .02 * np.exp(-x * 45)) * (1 + .004 * np.sin(2 * np.pi * 5.1 * x) * np.clip(x * 3 - .5, 0, 1))) / R; w = np.zeros(len(x))
        for k in range(1, int(min(40, 12000 / f)) + 1): w += np.sin(k * ph + i) / k ** .85 / np.sqrt(1 + (f * k / c) ** 6)
        o[:, 0] += w * (1.2 - .5 * i); o[:, 1] += w * (.2 + .5 * i)
    return o * .4 * env(len(o), .014, .05)[:, None]
@lru_cache(2000)
def horn(m, d, mute=False):      # trompeta con sordina o saxo suave
    x = T(d); f = hz(m) * (1 + .006 * np.sin(2 * np.pi * 5 * x) * np.clip(x * 3 - .4, 0, 1)) * (1 - .03 * np.exp(-x * 26)); p = np.cumsum(2 * np.pi * f) / R; H = (1, .55, .75, .5, .32, .22, .12, .07) if mute else (1, .62, .36, .2, .1, .05)
    w = sum(a * np.sin((i + 1) * p) for i, a in enumerate(H)) + .05 * filt(noise(len(x)), 1500, 6000); w = peak(w, 1700, 7, 1.6) if mute else w; return w * env(len(x), .035, .10, 3, .75) * .5
@lru_cache(4000)
def string(m, d, bright=.6, dec=.997, pick=.18, seed=0, mute=0.):
    """Cuerda pulsada: lazo de retardo con filtro (Karplus-Strong), afinación fina por remuestreo"""
    f = hz(m); N = max(2, int(R / f - .5)); n = int(d * R * 1.01) + 8; g = np.random.default_rng(int(m * 7 + seed)); b = g.uniform(-1, 1, N); b = filt(np.tile(b, 3), 0, 900 + 9000 * bright, 1)[N:2 * N]; k = max(1, int(N * pick)); b = b - np.roll(b, k); b -= b.mean()
    e = np.zeros(n); e[:N] = b; s = .5 - .25 * mute; w = lfilter([1.], np.concatenate([[1.], np.zeros(N - 1), [-dec * (1 - s)], [-dec * s]]), e)
    real = R / (N + s); y = np.interp(np.arange(int(d * R)) * f / real, np.arange(n), w); y = y * np.exp(-T(d)[:len(y)] * mute * 22); return y * env(len(y), .0008, .03) / (np.abs(y).max() + 1e-9)
def cab(x): return filt(peak(peak(filt(x, 85, 4700, 3), 2600, 6, 1.1), 420, -4, 1.), 0, 5600, 2)
@lru_cache(1000)
def power(m, d, drive=9., mute=0., seed=0, notes=(0, 7, 12)):      # quinta con distorsión, una toma por lado
    o = []
    for s in (0, 1): w = sum(string(m + k, d, .75, .9985, .13, seed + 31 * s + k, mute) * (1 if k < 12 else .7) for k in notes); w = filt(w, 110, 0, 1); o.append(cab(np.tanh(w * drive + .12) - np.tanh(.12)))
    return st(*o) * env(len(o[0]), .001, .025)[:, None]
@lru_cache(1000)
def solo_gtr(m, d, drive=14., bend=0., vib=.010):
    x = T(d); f = hz(m) * 2 ** (-bend / 12 * np.exp(-x * 14)) * (1 + vib * np.sin(2 * np.pi * 5.6 * x) * np.clip((x - .18) * 4, 0, 1)); p = np.cumsum(2 * np.pi * f) / R; w = sum(np.sin(k * p) * np.exp(-x * .25 * k) / k ** .8 for k in range(1, 18)); w = np.tanh(w * drive * .4 * (np.exp(-x * .5))); return cab(w) * env(len(x), .003, .05)
@lru_cache(1000)
def clean_gtr(m, d, seed=0, mute=0.): return peak(filt(string(m, d, .85, .996, .10, seed, mute), 180, 7500), 3200, 4, .9)
@lru_cache(1000)
def nylon(m, d, seed=0, v=.6): w = string(m, d, .22 + .4 * v, .9965 - (m - 50) * .00006, .27, seed); return peak(peak(filt(w, 75, 5200), 210, 3, 1.2), 1100, 2, 1.) + 0
@lru_cache(1000)
def finger(m, d, slap=0.): w = string(m, d, .16 + .6 * slap, .9988, .22 - .12 * slap, 3); w = filt(w, 34, 700 + 3600 * slap) + .5 * np.sin(2 * np.pi * hz(m) * T(d)) * np.exp(-T(d) * 3); return np.tanh(w * 1.6) * env(len(w), .002, .035)

# --- Batería -------------------------------------------------------------------------------------------------------------
@lru_cache(None)
def kick(kind='house', v=0):
    x = T(.42)
    if kind == 'house': w = np.sin(2 * np.pi * (47 * x + 130 / 34 * (1 - np.exp(-x * 34)))) * np.exp(-x * 7.5) + .22 * filt(noise(len(x)), 1500, 9000) * np.exp(-x * 260)
    elif kind == 'rock': w = np.sin(2 * np.pi * (58 * x + 60 / 30 * (1 - np.exp(-x * 30)))) * np.exp(-x * 12) + .32 * peak(filt(noise(len(x)), 1800, 7500), 3600, 6) * np.exp(-x * 130) + .3 * np.sin(2 * np.pi * 118 * x) * np.exp(-x * 28)
    elif kind == 'lofi': w = filt(np.tanh(2 * np.sin(2 * np.pi * (52 * x + 50 / 22 * (1 - np.exp(-x * 22)))) * np.exp(-x * 11)), 0, 1600)
    else: w = np.sin(2 * np.pi * (50 * x + 90 / 26 * (1 - np.exp(-x * 26)))) * np.exp(-x * 6.) + .10 * filt(noise(len(x)), 1000, 6000) * np.exp(-x * 160)
    return w * env(len(w), .0005, .05)
@lru_cache(None)
def snare(kind='rock', v=0):
    x = T(.36 if kind != 'gated' else .30); n = noise(len(x))
    if kind == 'rock': w = .9 * filt(n, 1300, 9500) * np.exp(-x * 18) + (np.sin(2 * np.pi * (192 * x + 1.2 * (1 - np.exp(-x * 60)))) + .5 * np.sin(2 * np.pi * 331 * x)) * np.exp(-x * 24)
    elif kind == 'gated': w = (filt(n, 700, 9000) * .9 + .8 * np.sin(2 * np.pi * 175 * x) * np.exp(-x * 18)) * np.where(x < .20, 1, np.exp(-(x - .20) * 90)) * (.55 + .45 * np.exp(-x * 26))
    elif kind == 'lofi': w = filt(.8 * filt(n, 900, 5200) * np.exp(-x * 22) + .8 * np.sin(2 * np.pi * 182 * x) * np.exp(-x * 27), 0, 4200)
    elif kind == 'rim': w = (np.sin(2 * np.pi * 1720 * x) + .7 * np.sin(2 * np.pi * 455 * x)) * np.exp(-x * 75) + .2 * filt(n, 2000, 8000) * np.exp(-x * 200)
    else: w = filt(n, 1800, 11000) * np.exp(-x * 24) + .5 * np.sin(2 * np.pi * 205 * x) * np.exp(-x * 34)
    return w * env(len(w), .0005, .03) * .8
@lru_cache(None)
def clap(v=0): x = T(.30); n = noise(len(x)); return peak(filt(n, 750, 8000), 1300, 5) * (sum(np.exp(-np.maximum(0, x - k) * 190) * (x >= k) for k in (0, .010, .021)) * .6 + .7 * np.exp(-x * 17)) * .5
@lru_cache(None)
def palma(v=0): x = T(.12); f = [1150, 1420, 980, 1650][v % 4]; return peak(filt(np.random.default_rng(v).standard_normal(len(x)), 600, 7000), f, 10, 1.6) * np.exp(-x * (62 + 9 * (v % 3))) * .4
@lru_cache(None)
def hat(d=.05, v=0):
    x = T(d * 3 + .03); w = sum(np.sign(np.sin(2 * np.pi * f * (1 + .01 * v) * x + i)) for i, f in enumerate((3170., 4220., 5380., 6310., 7990., 9240.))) / 6; return filt(.75 * w + .7 * noise(len(x)), 6800, 15500, 3) * np.exp(-x / d * 1.7) * env(len(x), .0006, .01)
@lru_cache(None)
def crash(v=0): x = T(1.9); g = np.random.default_rng(v + 5); w = sum(np.sin(2 * np.pi * f * x + p) for f, p in zip(g.uniform(2400, 11000, 60), g.uniform(0, 6, 60))) / 9 + .9 * g.standard_normal(len(x)); l = filt(w, 2600, 14500) * (np.exp(-x * 2.6) + .5 * np.exp(-x * 14)); return st(l, np.roll(l, 190)) * env(len(x), .001, .3)[:, None] * .5
@lru_cache(None)
def ride(v=0): x = T(.8); g = np.random.default_rng(9); w = sum(np.sin(2 * np.pi * f * x) for f in g.uniform(3000, 9500, 26)) / 9; return (filt(w, 2500, 12000) * np.exp(-x * 5) + .5 * np.sin(2 * np.pi * 5100 * x) * np.exp(-x * 30)) * .5
@lru_cache(None)
def tom(f=120, v=0): x = T(.5); return (np.sin(2 * np.pi * (f * x + f * .5 / 20 * (1 - np.exp(-x * 20)))) * np.exp(-x * 8.5) + .15 * filt(noise(len(x)), 500, 4000) * np.exp(-x * 45)) * env(len(x), .001, .05)
@lru_cache(None)
def shaker(v=0): x = T(.10); return filt(noise(len(x)), 5200, 13000) * np.sin(np.pi * np.minimum(1, x / .085)) ** 2 * .5
@lru_cache(None)
def conga(f=210, slap=0): x = T(.36); return (np.sin(2 * np.pi * (f * x + 3 * (1 - np.exp(-x * 60)) * .3)) * np.exp(-x * (11 + 16 * slap)) + (.12 + .5 * slap) * filt(noise(len(x)), 900, 6000) * np.exp(-x * 80)) * env(len(x), .0008, .04)
@lru_cache(None)
def cajon(v=0): x = T(.24); n = noise(len(x)); return (np.sin(2 * np.pi * (78 * x + 1.0 * (1 - np.exp(-x * 40)))) * np.exp(-x * 17) + .2 * filt(n, 400, 3000) * np.exp(-x * 70)) if v == 0 else (.7 * peak(filt(n, 900, 9000), 2600, 5) * np.exp(-x * 38) + .4 * np.sin(2 * np.pi * 260 * x) * np.exp(-x * 40))
@lru_cache(None)
def cowbell(v=0): x = T(.3); return filt(np.sign(np.sin(2 * np.pi * 562 * x)) + np.sign(np.sin(2 * np.pi * 845 * x)), 500, 7000) * np.exp(-x * 14) * .4
def sweep(d, lo=250, hi=9000, up=True):
    n = int(d * R); w = noise(n + 4096); o = np.zeros(n + 4096); H = 1024; win = np.hanning(2048)
    for i in range(0, n, H): k = i / n if up else 1 - i / n; c = lo * (hi / lo) ** k; X = np.fft.rfft(w[i:i + 2048] * win); f = np.fft.rfftfreq(2048, 1 / R); o[i:i + 2048] += np.fft.irfft(X * np.exp(-((np.log2(np.maximum(f, 20) / c)) * 1.3) ** 2)) * (k ** 1.6 + .03)
    return np.stack([o[:n], np.roll(o, 300)[:n]], 1) * env(n, .02, .02)[:, None]

# --- Canción -------------------------------------------------------------------------------------------------------------
def kweight(x): return peak(filt(x, 60, 0, 2), 3200, 4, .5)
class Song:
    def __init__(s, bpm, form, swing=0., grid=.25, loop=False, human=0.):
        """form: «i4 A8 B8»: una letra por parte y sus compases"""
        s.b = 60. / bpm; s.parts = [(q[0], int(q[1:])) for q in form.split()]; s.nb = sum(n for _, n in s.parts); s.sw = swing; s.grid = grid; s.loop = loop; s.hu = human
        s.len = int(s.nb * 4 * s.b * R); s.n = s.len if loop else s.len + int(3.2 * R); s.tr = {}; s.hits = []
    def bars(s, which):      # compás global, compás dentro de la parte, número de vez que sale esa parte
        o = []; b = 0; seen = {}
        for l, n in s.parts:
            if l in which: o += [(b + i, i, seen.get(l, 0)) for i in range(n)]
            seen[l] = seen.get(l, 0) + 1; b += n
        return o
    def last(s, which): b = 0; o = []; [(o.append(b + n - 1) if l in which else None, b := b + n) for l, n in s.parts]; return o
    def firsts(s, which): b = 0; o = []; [(o.append(b) if l in which else None, b := b + n) for l, n in s.parts]; return o
    def at(s, tr, beat, w, k=1., pan=0.):
        q = beat / s.grid; beat = beat + (s.sw * s.grid if abs(q - round(q)) < 1e-6 and round(q) % 2 else 0); i = int(beat * s.b * R + (G.normal() * s.hu * R if s.hu else 0)); i = max(0, i); k = k * (1 + G.normal() * .05) if s.hu else k
        if w.ndim == 1: a = (pan + 1) * np.pi / 4; w = st(w * np.cos(a) * 1.414, w * np.sin(a) * 1.414)
        t = s.tr.setdefault(tr, np.zeros((s.n, 2)))
        if s.loop:
            i %= s.n
            while len(w): m = min(len(w), s.n - i); t[i:i + m] += w[:m] * k; w = w[m:]; i = 0
        elif i < s.n: m = min(len(w), s.n - i); t[i:i + m] += w[:m] * k
    def drums(s, tr, bar, pat, fn, k=1., pan=0.):
        """patrón de 16: X acento, x normal, o flojo"""
        for i, c in enumerate(pat.replace(' ', '')):
            if c in 'Xxo': s.at(tr, bar * 4 + i * 4 / len(pat.replace(' ', '')), fn(i) if callable(fn) else fn, k * {'X': 1.2, 'x': 1., 'o': .45}[c], pan)
    def play(s, tr, bar, tune_, fn, k=1., pan=0., gap=.0):
        for t, m, d in tune_: s.at(tr, bar * 4 + t, fn(m, round(max(.08, d * s.b - gap), 3)), k, pan)
    def duck(s, names, beats, depth=.7, rate=9.):
        e = np.ones(s.n); x = T(.42)
        for b in beats: i = int(b * s.b * R); m = min(len(x), s.n - i); e[i:i + m] = np.minimum(e[i:i + m], 1 - depth * np.exp(-x[:m] * rate) * np.minimum(1, x[:m] * 400 + .0)) if m > 0 else 0
        for q in names: s.tr[q] = s.tr[q] * e[:, None]
    def fade(s, tr, bar0, bar1, a, b): i, j = int(bar0 * 4 * s.b * R), int(bar1 * 4 * s.b * R); s.tr[tr][i:j] *= np.linspace(a, b, j - i)[:, None]
    def verb(s, tr, sec, k, lo=220, hi=7000, pre=.012):
        n = int(sec * R); x = np.arange(n) / R; o = []
        for c in (0, 1): ir = filt(noise(n), lo, hi, 1) * np.exp(-x * 6.9 / sec); ir[:int(.004 * R)] *= 0; ir = np.concatenate([np.zeros(int(pre * R)), ir]); o.append(ir / np.sqrt((ir ** 2).sum()))
        d = s.tr[tr]; w = np.stack([s._conv(d[:, c] * .8 + d[:, 1 - c] * .2, o[c]) for c in (0, 1)], 1); s.tr[tr] = d + k * w
    def _conv(s, a, ir):
        w = fftconvolve(a, ir)
        if s.loop:
            o = w[:s.n].copy(); r = w[s.n:]
            while len(r): m = min(len(r), s.n); o[:m] += r[:m]; r = r[m:]
            return o
        return w[:s.n]
    def echo(s, tr, beats, fb, k, hi=3800):
        d = int(beats * s.b * R); w = filt(s.tr[tr], 250, hi, 1); o = np.zeros_like(w); g = k
        for i in range(1, 7):
            q = np.roll(w, d * i, 0)
            if not s.loop: q[:d * i] = 0
            o += (q if i % 2 else q[:, ::-1]) * g * (np.array([1.25, .75]) if i % 2 else np.array([.75, 1.25])); g *= fb
        s.tr[tr] = s.tr[tr] + o
    def eq(s, tr, lo=0, hi=0, *peaks):
        w = filt(s.tr[tr], lo, hi) if lo or hi else s.tr[tr]
        for f, db, q in peaks: w = peak(w, f, db, q)
        s.tr[tr] = w
    def loud(s, x):      # sonoridad de lo que suena cuando suena: percentil 90 de tramos de 0,4 s
        w = (kweight(x) ** 2).sum(1); B = int(.2 * R); q = w[:len(w) // B * B].reshape(-1, B).mean(1); q = q[q > q.max() * 1e-4]; return 10 * np.log10(np.percentile(q, 85) + 1e-12)
    def out(s, path, gains, target=-15.5, tilt=None, kbps=1.0, fadeout=0.):
        """gains en dB de sonoridad. Después, corrección suave del balance, compresor, limitador y volumen final"""
        falta = set(s.tr) ^ set(gains); assert not falta, falta
        m = sum(s.tr[k] * 10 ** ((g - s.loud(s.tr[k])) / 20) for k, g in gains.items())
        if s.loop: m = np.concatenate([m[-R:], m])      # para que los filtros lleguen asentados al empalme
        # Balance: octavas de 40 Hz a 14 kHz contra una caída típica de mezcla; se corrige el 60 % y como mucho 5 dB
        ref = np.array(tilt or [-1, 0, 0, -2, -4.5, -7, -10.5, -14.5, -20.]); fc = 40. * 2 ** np.arange(9)
        def octs(y): S = (np.abs(np.fft.rfft(y, axis=0)) ** 2).sum(1); f = np.fft.rfftfreq(len(y), 1 / R); return np.array([10 * np.log10(S[(f >= a / 2 ** .5) & (f < a * 2 ** .5)].sum() + 1e-9) for a in fc])
        for _ in range(2):
            e = octs(m) - ref; e -= np.average(e, weights=[.5, 1, 1, 1, 1, 1, 1, 1, .5]); X = np.fft.rfft(m, axis=0); f = np.fft.rfftfreq(len(m), 1 / R); m = np.fft.irfft(X * (10 ** (np.interp(np.log2(np.maximum(f, 20)), np.log2(fc), np.clip(-e * .6, -5, 5)) / 20))[:, None], len(m), axis=0)
        m = filt(m, 28, 0, 2); mid, side = m.mean(1), (m[:, 0] - m[:, 1]) / 2; side = filt(side, 140, 0, 1); m = st(mid + side, mid - side)      # graves en el centro
        m /= np.sqrt((m ** 2).mean()) / .13
        lv = np.sqrt(np.maximum(lfilter([1 - np.exp(-1 / (.05 * R))], [1, -np.exp(-1 / (.05 * R))], (m ** 2).mean(1)), 1e-9)); m = m * (np.maximum(1, lv / .16) ** -.45)[:, None]      # compresor de grupo, 1,8:1
        for _ in range(3):      # volumen final con limitador suave
            w = kweight(m); L = 10 * np.log10(np.percentile((w ** 2).sum(1)[:len(w) // 17640 * 17640].reshape(-1, 17640).mean(1), 70)) - .7; m = m * 10 ** ((target - L) / 20); a = np.abs(m); m = np.where(a > .6, np.sign(m) * (.6 + .36 * np.tanh((a - .6) / .36)), m)
        if s.loop: m = m[R:]
        else:
            if fadeout: k = int(fadeout * R); m[s.len - k:s.len] *= np.linspace(1, 0, k)[:, None] ** 1.5; m[s.len:] = 0; m = m[:s.len]
            q = np.where(np.abs(m).max(1) > .003)[0]; m = m[:q[-1] + 1]; k = int(.05 * R); m[-k:] *= np.linspace(1, 0, k)[:, None]
        import wave
        w = os.path.join(os.environ.get('WAV', '/tmp'), os.path.basename(path) + '.wav')
        with wave.open(w, 'wb') as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((np.clip(m, -1, 1) * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-ar', '32000', '-c:a', 'libvorbis', '-q:a', str(kbps), path + '.ogg'], check=True)
        o = octs(m); o -= o.max(); print('%-26s %5.1f s %4d KB (%d kbps)  pico %.2f  correlación %.2f  octavas %s' % (os.path.basename(path), len(m) / R, os.path.getsize(path + '.ogg') // 1024, os.path.getsize(path + '.ogg') * 8 / 1000 / (len(m) / R), np.abs(m).max(), np.corrcoef(m[:, 0], m[:, 1])[0, 1], np.round(o).astype(int)), flush=True)
        return m
