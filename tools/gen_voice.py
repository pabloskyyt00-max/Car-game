"""Voz del copiloto. Las palabras se sintetizan con SVOX Pico (es-ES, licencia Apache 2.0) y aquí se recortan, se aceleran
un poco y se pasan por el intercomunicador del casco. python tools/gen_voice.py  →  assets/audio/copiloto/*.ogg"""
import subprocess, os, tempfile, sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt
OUT = 'assets/audio/copiloto'
N = ['', 'uno', 'dos', 'tres', 'cuatro', 'cinco', 'seis']
W = {'y': 'y', 'cierra': 'cierra', 'abre': 'abre', 'larga': 'larga', 'corta': 'corta', 'cuidado': '¡cuidado!', 'nocortes': 'no cortes',
     'salto': 'salto', 'salto_largo': 'salto largo', 'rasante': 'rasante', 'a_tierra': 'a tierra', 'a_asfalto': 'a asfalto', 'meta': 'y meta',
     'horquilla_izquierda': 'horquilla izquierda', 'horquilla_derecha': 'horquilla derecha', 'ya': '¡ya!', 'bien': 'muy bien, vamos primeros', 'mal': 'hay que apretar',
     'fuera': '¡nos hemos salido!', 'final': 'buen tramo'}
for i in range(1, 7):
    W[f'izquierda_{i}'] = 'izquierda ' + N[i]; W[f'derecha_{i}'] = 'derecha ' + N[i]
for i in range(1, 6): W[f'n{i}'] = N[i]
for d, t in {30: 'treinta', 40: 'cuarenta', 50: 'cincuenta', 60: 'sesenta', 70: 'setenta', 80: 'ochenta', 100: 'cien', 120: 'ciento veinte', 150: 'ciento cincuenta', 200: 'doscientos', 250: 'doscientos cincuenta', 300: 'trescientos', 400: 'cuatrocientos'}.items(): W[f'd{d}'] = t
os.makedirs(OUT, exist_ok=True); tot = 0
for k, t in W.items():
    f = tempfile.mktemp(suffix='.wav'); subprocess.run(['pico2wave', '-l', 'es-ES', '-w', f, f'<speed level="116"><pitch level="88">{t}</pitch></speed>'], check=True)
    sr, a = wavfile.read(f); a = a.astype(float) / 32768; e = np.convolve(np.abs(a), np.ones(160) / 160, 'same'); i = np.where(e > .006)[0]
    a = a[max(0, i[0] - 300):i[-1] + 1100]
    a = sosfilt(butter(2, [260, 4200], 'band', fs=sr, output='sos'), a); a /= np.abs(a).max() + 1e-9
    a = np.tanh(a * 2.6) / np.tanh(2.6); a += np.random.default_rng(1).normal(0, .0035, len(a)); a[-300:] *= np.linspace(1, 0, 300); a[:80] *= np.linspace(0, 1, 80)
    wavfile.write(f, sr, (a * .82 * 32767).astype(np.int16)); o = f'{OUT}/{k}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', '3', o], check=True); os.remove(f); tot += os.path.getsize(o); print(f'{k}:{len(a)/sr:.2f}', end=' ')
print(f'\n{len(W)} grabaciones, {tot//1024} kB')
