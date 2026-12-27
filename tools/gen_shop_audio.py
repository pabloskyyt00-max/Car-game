#!/usr/bin/env python3
"""Sonidos del taller y del desguace, sintetizados. Uso: gen_shop_audio.py -> assets/audio/t_*.wav"""
import numpy as np, wave, os
R = 22050; OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio'); g = np.random.default_rng(5)
t = lambda d: np.arange(int(d * R)) / R
def save(n, a, peak=.8):
    a = np.asarray(a, float); a = a / max(1e-9, abs(a).max()) * peak; f = min(64, len(a) // 8); a[-f:] *= np.linspace(1, 0, f) if not n.endswith('_l') else 1
    with wave.open(f'{OUT}/t_{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((a * 32767).astype('<i2').tobytes())
def noise(d, lo, hi, loop=False):
    n = int(d * R); F = np.fft.rfftfreq(n, 1 / R); S = np.exp(2j * np.pi * g.random(len(F))) * np.exp(-np.maximum(0, np.log(np.maximum(F, 1) / hi)) * 3) * (1 / (1 + (lo / np.maximum(F, 1)) ** 4)); a = np.fft.irfft(S, n); return a / abs(a).max()
def ring(d, fs, dec, br=0.): x = t(d); return sum(np.sin(2 * np.pi * f * x + i) * np.exp(-x * dec * (1 + i * .35)) / (1 + i * .5) for i, f in enumerate(fs)) + br * noise(d, 800, 6000) * np.exp(-x * 60)
def put(a, b, at, k=1.): i = int(at * R); n = min(len(b), len(a) - i); a[i:i + n] += b[:n] * k
# carraca: chasquidos regulares; llave de impacto: golpes a 22 Hz con aire
a = np.zeros(int(.6 * R)); [put(a, ring(.05, [2900, 4300, 6100], 120, .8), i * .06, .7 + .3 * (i % 2)) for i in range(10)]; save('carraca_l', a, .5)
a = noise(.6, 500, 4000) * .25; [put(a, ring(.05, [900, 1730, 3100], 90, 1.), i / 20.) for i in range(12)]; save('impacto_l', a, .6)
save('tornillo', ring(.35, [3300, 5200, 7900], 16, .3), .4)
a = ring(.7, [410, 1130, 1870, 2950], 9, .9); save('pieza', a, .6); save('encaje', ring(.28, [220, 640, 1500], 24, 1.2), .7)
save('chapa', ring(.9, [150, 312, 540, 905, 1480], 6, 1.) , .7); save('martillo', ring(.35, [540, 1260, 2210, 3700], 18, 1.4), .7)
save('agua_l', noise(1.2, 900, 7000, True) * (1 + .15 * np.sin(2 * np.pi * 5 * t(1.2))), .5)
x = t(1.); save('lija_l', noise(1., 1500, 6000) * (.6 + .4 * np.sin(2 * np.pi * 90 * x)) + .25 * np.sin(2 * np.pi * 180 * x) + .12 * np.sin(2 * np.pi * 361 * x), .45)
save('pistola_l', noise(1., 2500, 9000), .35)
a = noise(1., 300, 5000) * (g.random(R // 1)[:int(1. * R)] > .4) * .5; a = a[:len(x)] + .4 * np.sign(np.sin(2 * np.pi * 100 * x)); save('soldar_l', a, .4)
save('elevador_l', .6 * np.sin(2 * np.pi * 50 * x) + .4 * np.sin(2 * np.pi * 100 * x + 1) + .22 * np.sin(2 * np.pi * 300 * x) + .25 * noise(1., 200, 1800), .4)
# persiana
a = np.zeros(int(2.4 * R)); [put(a, ring(.12, [300 + 40 * (i % 3), 820, 1700], 40, .9), i * .075, .6 + .4 * g.random()) for i in range(30)]; save('persiana', a, .5)
# grúa: diésel al ralentí
x = t(1.); f = 26.; a = sum(np.sin(2 * np.pi * f * k * x + k * k) / k ** .8 for k in range(1, 26)) + .5 * noise(1., 60, 900) * (1 + np.sin(2 * np.pi * f * x)); save('camion_l', a, .5)
a = np.zeros(int(1.2 * R)); [put(a, np.sin(2 * np.pi * 1150 * t(.42)) * np.minimum(1, t(.42) * 80), i * .6, .5) for i in range(2)]; save('marcha_atras_l', a, .22)
# prensa y chatarra
a = noise(2.6, 40, 700) * np.minimum(1, t(2.6) * 1.2); [put(a, ring(.6, [90 + 60 * g.random(), 260 + 200 * g.random(), 700 + 600 * g.random(), 1500], 9, 1.2), .3 + 2.0 * g.random(), .5 + g.random()) for i in range(26)]; save('prensa', a, .8)
# arranque: motor de arranque con compresiones y, si prende, subida a ralentí
def crank(d, f0=9.): x = t(d); e = .55 + .45 * np.sin(2 * np.pi * f0 * x); return (np.sin(2 * np.pi * 210 * x + 4 * np.sin(2 * np.pi * f0 * x)) * .5 + noise(d, 200, 2600) * .6) * e
def idle(d, f=30., up=1.8): x = t(d); fr = f * (1 + up * np.exp(-x * 2.2)); ph = 2 * np.pi * np.cumsum(fr) / R; return sum(np.sin(ph * k + 1.7 * k) / k ** .75 for k in range(1, 20)) * .35 + noise(d, 80, 1200) * .25
a = np.zeros(int(3.4 * R)); put(a, crank(.95), 0); put(a, idle(2.5) * np.exp(-np.maximum(0, t(2.5) - 1.6) * 3), .9, 1.1); save('arranque_ok', a, .75)
a = np.zeros(int(2.7 * R)); put(a, crank(2.3, 8.) * np.linspace(1, .7, int(2.3 * R)), 0); put(a, ring(.2, [180, 420], 20, .8), 2.32); save('arranque_falla', a, .6)
a = np.zeros(int(.9 * R)); [put(a, ring(.12, [700, 1900, 3300], 45, 1.), i * .23) for i in range(3)]; save('clac', a, .5)
x = t(1.5); save('arranque_ev', (np.sin(2 * np.pi * 523 * x) * (x < .5) + np.sin(2 * np.pi * 784 * x) * (x > .22)) * np.exp(-x * 2.6) + .1 * np.sin(2 * np.pi * (200 + 700 * x) * x), .4)
a = np.zeros(int(.9 * R)); [put(a, ring(.5, [f, f * 2.01], 7), i * .09) for i, f in enumerate([1318, 1760])]; save('caja', a, .4)
