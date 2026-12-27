"""Subasta: voz del subastador (SVOX Pico es-ES, licencia Apache 2.0), números por piezas, martillo, aplauso y murmullo de sala.
/opt/bl/bin/python tools/gen_auction.py → assets/auction/{v_*.ogg, martillo.wav, murmullo.ogg, aplauso.ogg}"""
import os, subprocess, tempfile
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, resample_poly, fftconvolve
O = 'assets/auction'; os.makedirs(O, exist_ok=True); SR = 32000
R = np.random.default_rng(5)
def say(t, speed=112, pitch=92):
    f = tempfile.mktemp(suffix='.wav')
    subprocess.run(['pico2wave', '-l', 'es-ES', '-w', f, f'<speed level="{speed}"><pitch level="{pitch}">{t}</pitch></speed>'], check=True, stdin=subprocess.DEVNULL)
    sr, a = wavfile.read(f); os.remove(f); a = a.astype(float) / 32768
    e = np.convolve(np.abs(a), np.ones(160) / 160, 'same'); i = np.where(e > .008)[0]; a = a[max(0, i[0] - 120):i[-1] + 420]
    a[-160:] *= np.linspace(1, 0, 160); return resample_poly(a, 2, 1)
t = np.arange(int(.62 * SR)) / SR      # sala mediana, con moqueta
ROOM = R.normal(0, 1, len(t)) * np.exp(-t / .13); ROOM[:int(.011 * SR)] = 0; ROOM = sosfilt(butter(2, 3800, 'low', fs=SR, output='sos'), ROOM); ROOM /= np.sqrt((ROOM ** 2).sum())
def hall(a, wet): b = np.concatenate([a, np.zeros(len(t))]); return b + fftconvolve(b, ROOM)[:len(b)] * wet
def mic(a):      # megafonía de la sala
    a = sosfilt(butter(2, [150, 7000], 'band', fs=SR, output='sos'), a); a = np.tanh(a / np.abs(a).max() * 1.7); return a
def ogg(a, k, q=3, g=.82):
    f = tempfile.mktemp(suffix='.wav'); wavfile.write(f, SR, (a / np.abs(a).max() * g * 32767).astype(np.int16))
    subprocess.run(['ffmpeg', '-nostdin', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', str(q), f'{O}/{k}.ogg'], check=True); os.remove(f)
U = 'uno dos tres cuatro cinco seis siete ocho nueve diez once doce trece catorce quince dieciséis diecisiete dieciocho diecinueve veinte veintiuno veintidós veintitrés veinticuatro veinticinco veintiséis veintisiete veintiocho veintinueve'.split()
N = {str(i + 1): w for i, w in enumerate(U)}
N |= {'un': 'un', '21m': 'veintiún', 'y': 'y', 'cien': 'cien', 'ciento': 'ciento', 'mil': 'mil', 'millon': 'millón', 'millones': 'millones'}
N |= {str(k * 10): w for k, w in zip(range(3, 10), 'treinta cuarenta cincuenta sesenta setenta ochenta noventa'.split())}
N |= {str(k * 100): w for k, w in zip(range(2, 10), 'doscientos trescientos cuatrocientos quinientos seiscientos setecientos ochocientos novecientos'.split())}
F = {'abre': 'abrimos la puja en', 'quien': '¿quién da más?', 'mas': '¿alguien da más?', 'una': '¡a la una!', 'dos': '¡a las dos!', 'vendido': '¡y a las tres! ¡vendido!', 'retirado': 'no llega a la reserva. se retira', 'nadie': 'nadie puja. se retira',
     'telefono': 'por teléfono', 'suyo': '¡para usted!', 'sala': 'en la sala', 'animo': '¡no me lo dejen escapar!', 'buenas': 'buenas tardes, bienvenidos a la subasta', 'fondo': 'al fondo', 'ultima': 'es la última oportunidad'}
tot = 0
for k, w in N.items(): ogg(hall(mic(say(w, 128, 96)), .10), 'n_' + k)      # sin cola larga: van pegados
for k, w in F.items(): ogg(hall(mic(say(w, 116, 100 if '!' in w else 92)), .22), 'v_' + k)
# martillo: dos golpes secos de madera sobre la peana
def knock(f, d): x = np.arange(int(d * SR)) / SR; return (np.sin(2 * np.pi * f * x) + .6 * np.sin(2 * np.pi * f * 2.42 * x) + .35 * np.sin(2 * np.pi * f * 4.1 * x)) * np.exp(-x / .022) + R.normal(0, .8, len(x)) * np.exp(-x / .0035)
a = np.zeros(int(.9 * SR)); k1 = knock(410, .3); a[:len(k1)] += k1; ogg(hall(a, .5), 'martillo', 4, .9)
# aplauso: unas treinta personas
a = np.zeros(int(4.2 * SR))
for p in range(34):
    x = R.uniform(0, .5); w = R.uniform(2.0, 3.6); per = R.uniform(.17, .27); fc = R.uniform(900, 2300); g = R.uniform(.3, 1)
    while x < w:
        n = int(.028 * SR); c = R.normal(0, 1, n) * np.exp(-np.arange(n) / SR / .005); c = sosfilt(butter(2, [fc * .6, fc * 1.7], 'band', fs=SR, output='sos'), c); i = int(x * SR); a[i:i + n] += c * g; x += per * R.uniform(.9, 1.1)
ogg(hall(a, .6), 'aplauso', 3)
# murmullo: muchas conversaciones a la vez, lejos; el bucle cierra consigo mismo
L = 12 * SR; a = np.zeros(L); T = ['pues a mí me gusta más el otro, la verdad', 'eso no vale ni la mitad de lo que piden', 'mira qué llantas lleva, son de la época', '¿tú vas a pujar por este o esperas al siguiente?', 'mi padre tenía uno igual y lo vendió', 'dicen que viene gente de fuera a por él', 'ya verás cómo sube en cuanto salga', 'yo hasta ahí llego, ni un crédito más', 'está muy bien conservado para los años que tiene', 'no sé, no sé, me da que esconde algo']
for i in range(46):
    s = say(T[i % 10], int(R.uniform(88, 118)), int(R.uniform(62, 150))); s = sosfilt(butter(2, [200, R.uniform(900, 1900)], 'band', fs=SR, output='sos'), s); p = R.integers(0, L); ix = (p + np.arange(len(s))) % L; a[ix] += s / np.abs(s).max() * R.uniform(.25, 1)
w = fftconvolve(np.concatenate([a, a]), ROOM)[L:2 * L]; ogg(a * .3 + w, 'murmullo', 3, .5)
fs = os.listdir(O); print(len(fs), 'archivos', sum(os.path.getsize(f'{O}/{f}') for f in fs if f.endswith('.ogg')) // 1024, 'kB')
