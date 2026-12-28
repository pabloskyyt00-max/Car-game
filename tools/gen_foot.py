"""Pasos sobre asfalto, hierba y grava, y la puerta del coche al abrir y al cerrar. Uso: python tools/gen_foot.py"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt
R = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'audio'); SR = 32000; G = np.random.default_rng(7)


def band(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def env(n, a, d): t = np.arange(n) / SR; return np.minimum(t / a, 1) * np.exp(-t / d)
def save(name, x, peak=.8):
    x = x / np.max(np.abs(x)) * peak; x[-200:] *= np.linspace(1, 0, 200)
    with wave.open(f'{R}/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())


def at(x, y, s): i = int(s * SR); x[i:i + len(y)] += y[:len(x) - i]; return x


def step(hard, grit, length):
    """Talón, apoyo y punta: un golpe sordo, el roce de la suela y otro golpe más flojo"""
    n = int(SR * length); x = np.zeros(n); m = int(SR * .09)
    at(x, band(G.standard_normal(m), 70, 260) * env(m, .001, .016) * 2.6 * hard, 0); at(x, band(G.standard_normal(m), 900, 4200) * env(m, .0006, .007) * .8 * hard, 0)
    at(x, band(G.standard_normal(m), 90, 330) * env(m, .001, .014) * 1.3 * hard, .085); at(x, band(G.standard_normal(m), 1100, 5200) * env(m, .001, .012) * .5 * hard, .085)
    r = band(G.standard_normal(n), 1400, 7500) * np.clip(np.sin(np.linspace(0, np.pi, n)), 0, 1) ** 1.5
    if grit > .5:      # piedrecillas: muchos chasquidos sueltos
        r *= 0
        for _ in range(int(150 * grit)): q = int(SR * G.uniform(.002, .009)); at(r, band(G.standard_normal(q + 40), 1500, 9000)[:q] * env(q, .0003, G.uniform(.0008, .003)) * G.uniform(.2, 1.4), G.uniform(0, length * .8))
    return x + r * grit * .55


def door(close):
    n = int(SR * (.55 if close else .45)); x = np.zeros(n); m = int(SR * .3)
    clac = lambda k: band(G.standard_normal(m), 1200, 6500) * env(m, .0004, .006) * k
    if close:
        t = np.arange(m) / SR; thud = sum(np.sin(2 * np.pi * f * t * (1 - .25 * t)) * np.exp(-t / d) * a for f, d, a in ((62, .10, 1.0), (97, .07, .8), (148, .045, .5), (231, .03, .3)))
        at(x, np.convolve(G.standard_normal(m), np.ones(24) / 24, 'same') * np.linspace(0, .25, m) ** 2, 0); at(x, thud * 1.5 + band(G.standard_normal(m), 120, 700) * env(m, .001, .03) * 1.2, .17); at(x, clac(.9), .165); at(x, clac(.5), .19)
    else:
        at(x, clac(1.0), .0); at(x, clac(.7), .045); at(x, band(G.standard_normal(m), 200, 900) * env(m, .002, .03) * .8, .05); at(x, band(G.standard_normal(m), 300, 1500) * env(m, .08, .09) * .25, .09)
    return x


for i in range(2): save(f'paso_duro{i + 1}', step(1.0, .22, .20), .7); save(f'paso_hierba{i + 1}', step(.45, .5, .24), .5); save(f'paso_grava{i + 1}', step(.5, 1.0, .24), .7)
save('puerta_abre', door(False), .7); save('puerta_cierra', door(True), .9)
