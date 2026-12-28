"""Sonidos de los golpes: un cristal que se rompe y una pieza de plástico que cae y rebota. Todo sintetizado."""
import os, wave, numpy as np
SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
def save(n, x):
    x = x / np.abs(x).max() * 0.92
    x[-400:] *= np.linspace(1, 0, 400)
    with wave.open(os.path.join(OUT, n), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def cristal():
    r = np.random.default_rng(7); n = int(SR * 1.15); t = np.arange(n) / SR; x = np.zeros(n)
    b = r.standard_normal(n); b = np.diff(b, prepend=0)          # chasquido inicial
    x += b * np.exp(-t * 55) * 0.8
    for k in range(120):      # trocitos que tintinean, cada vez más espaciados
        at = 0.012 + 0.75 * r.random() ** 2.0; i = int(at * SR); m = n - i; q = np.arange(m) / SR
        f = r.uniform(2600, 9800); a = r.uniform(0.05, 0.30) * np.exp(-at * 2.2)
        x[i:] += a * np.sin(2 * np.pi * f * q + r.random() * 6) * np.exp(-q * r.uniform(28, 90))
        x[i:] += a * 0.5 * np.sin(2 * np.pi * f * 1.51 * q) * np.exp(-q * 110)
    save('cristal.wav', x)
def pieza():
    r = np.random.default_rng(11); n = int(SR * 1.3); x = np.zeros(n); at = 0.0; g = 1.0
    for k in range(7):      # rebotes cada vez más seguidos
        i = int(at * SR); m = n - i
        if m < 100: break
        q = np.arange(m) / SR
        for f, a, d in ((150, 1.0, 26), (337, .7, 34), (690, .45, 48), (1240, .30, 60), (2250, .16, 85)):
            x[i:] += g * a * np.sin(2 * np.pi * f * r.uniform(.94, 1.06) * q + r.random()) * np.exp(-q * d)
        z = r.standard_normal(m); z = np.convolve(z, np.ones(5) / 5, 'same')
        x[i:] += g * 0.55 * z * np.exp(-q * 70)
        at += 0.30 * 0.72 ** k * r.uniform(.8, 1.2); g *= 0.66
    q = np.arange(n) / SR      # y se arrastra un poco
    x += 0.05 * np.convolve(r.standard_normal(n), np.ones(9) / 9, 'same') * np.clip(q * 3, 0, 1) * np.exp(-q * 3.2)
    save('pieza.wav', x)
cristal(); pieza()
