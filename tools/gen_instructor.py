"""Voz de la instructora de la autoescuela. Los textos salen de data/instructor.json; se sintetizan con SVOX Pico (es-ES, licencia
Apache 2.0) y se pasan por el intercomunicador, con más cuerpo que el copiloto. python tools/gen_instructor.py → assets/audio/instructor/*.ogg"""
import json, os, subprocess, tempfile
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, lfilter
OUT = 'assets/audio/instructor'
W = json.load(open('data/instructor.json', encoding='utf-8'))
os.makedirs(OUT, exist_ok=True)
tot = 0; secs = 0
for k, t in W.items():
    f = tempfile.mktemp(suffix='.wav')
    fast = 118 if len(t) < 60 else 108
    subprocess.run(['pico2wave', '-l', 'es-ES', '-w', f, f'<speed level="{fast}"><pitch level="96">{t}</pitch></speed>'], check=True)
    sr, a = wavfile.read(f); a = a.astype(float) / 32768
    e = np.convolve(np.abs(a), np.ones(160) / 160, 'same'); i = np.where(e > .006)[0]
    a = a[max(0, i[0] - 300):i[-1] + 1500]
    a = sosfilt(butter(2, [130, 6200], 'band', fs=sr, output='sos'), a)
    a = a + 0.35 * sosfilt(butter(2, [1800, 4200], 'band', fs=sr, output='sos'), a)      # presencia, para que se entienda sobre el motor
    a /= np.abs(a).max() + 1e-9
    a = np.tanh(a * 1.9) / np.tanh(1.9)
    d = int(sr * .011); w = a.copy(); w[d:] += .16 * a[:-d]; d = int(sr * .019); w[d:] += .10 * a[:-d]; a = w / np.abs(w).max()      # habitáculo
    a[-500:] *= np.linspace(1, 0, 500); a[:80] *= np.linspace(0, 1, 80)
    wavfile.write(f, sr, (a * .84 * 32767).astype(np.int16)); o = f'{OUT}/{k}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', '2', o], check=True); os.remove(f)
    tot += os.path.getsize(o); secs += len(a) / sr
print(f'{len(W)} frases, {secs:.0f} s, {tot//1024} kB')
