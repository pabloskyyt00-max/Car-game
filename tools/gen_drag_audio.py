#!/usr/bin/env python3
"""Sonidos de la pista de aceleración, sintetizados. Uso: gen_drag_audio.py -> assets/audio/{nitro,motor_roto,purga}.wav"""
import numpy as np, wave, os
R = 32000; OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio'); g = np.random.default_rng(17)
t = lambda d: np.arange(int(d * R)) / R
def save(n, a, peak):
    a = np.asarray(a, float); a = a / max(1e-9, abs(a).max()) * peak
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((a * 32767).astype('<i2').tobytes())
def noise(d, lo, hi):      # ruido en banda, periódico: sirve de bucle
    n = int(d * R); F = np.fft.rfftfreq(n, 1 / R); m = 1 / (1 + (lo / np.maximum(F, 1)) ** 4) / (1 + (F / hi) ** 4)
    return np.fft.irfft(m * np.exp(2j * np.pi * g.random(len(F))), n) * n ** .5
def ring(d, fs, dec): x = t(d); return sum(np.sin(2 * np.pi * f * x + i * 1.7) * np.exp(-x * dec * (1 + i * .3)) / (1 + i * .4) for i, f in enumerate(fs))
def put(a, b, at, k=1.): i = int(at * R); n = min(len(b), len(a) - i); a[i:i + n] += b[:n] * k
x = t(1.); u = lambda a: a / a.std()
save('nitro', u(noise(1., 2200, 8200)) * (1 + .12 * np.sin(2 * np.pi * 31 * x)) + .55 * u(noise(1., 160, 520)) * (1 + .4 * np.sin(2 * np.pi * 62 * x)), .75)
y = t(.7); save('purga', u(noise(.7, 2600, 9000)) * np.minimum(1, y * 90) * np.exp(-y * 6.5), .7)
# explosión sorda, chatarra dando tumbos en el cárter y vapor
d = 2.4; z = t(d); a = np.tanh(3 * (u(noise(d, 40, 900)) * np.exp(-z * 16) + 1.6 * np.sin(2 * np.pi * (62 * z - 14 * z * z)) * np.exp(-z * 11)))
for i in range(16): put(a, ring(.4, [380 + 500 * g.random(), 900 + 900 * g.random(), 2300 + 1500 * g.random()], 22), .06 + i * .085 + .03 * g.random(), .85 * np.exp(-i * .16))
save('motor_roto', a + .16 * u(noise(d, 1800, 7000)) * np.minimum(1, z * 3) * np.exp(-z * 1.1), .92)
