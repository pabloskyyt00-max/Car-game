"""Policía de Aldamar (inventada): rótulos de los coches, sirenas y emisora. Las voces son de SVOX Pico (es-ES, licencia Apache 2.0).
/opt/bl/bin/python tools/gen_police.py → assets/police/{rotulos.png, sirena_*.wav, r_*.ogg}"""
import os, subprocess, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.io import wavfile
from scipy.signal import butter, sosfilt
O = 'assets/police'; os.makedirs(O, exist_ok=True)
W, H, S = 512, 192, 3; F = 'assets/fonts/InterDisplay-%s.otf'; BLUE = '#0d3b8c'
A = Image.new('RGBA', (W * 4, H * 4), (0, 0, 0, 0))
def shield(d, x, y, r, a, b):
    P = lambda *q: [(x + u * r, y + v * r) for u, v in q]
    d.polygon(P((-.82, -.8), (0, -1), (.82, -.8), (.78, .1), (.45, .68), (0, 1), (-.45, .68), (-.78, .1)), fill=a)
    d.polygon(P((-.66, -.66), (0, -.83), (.66, -.66), (.63, .06), (.36, .55), (0, .81), (-.36, .55), (-.63, .06)), fill=b)
    d.polygon(P((-.5, .28), (-.14, -.42), (.05, -.05), (.2, -.28), (.5, .28)), fill=a); d.line(P((-.42, .42), (.42, .42)), fill=a, width=int(r * .09))
def cell(n, draw, bg=(255, 255, 255, 0)):
    im = Image.new('RGBA', (W * S, H * S), bg); draw(ImageDraw.Draw(im)); A.paste(im.resize((W, H), Image.LANCZOS), (n % 4 * W, n // 4 * H))
def word(t, col, z, y=96, x=256):
    return lambda d: d.text((x * S, y * S), t, font=ImageFont.truetype(F % 'Black', z * S), fill=col, anchor='mm')
cell(0, word('POLICÍA', '#ffffff', 124), (13, 59, 140, 0))                       # puertas, sobre la banda azul
cell(1, lambda d: (shield(d, 96 * S, 98 * S, 78 * S, BLUE, '#ffffff'), word('ALDAMAR', BLUE, 58, 100, 330)(d)))
cell(2, word('POLICÍA', BLUE, 124)); 
for i in range(6): cell(4 + i, word(f'A-{(i + 1) * 13 + 4}', BLUE, 130))         # número de la unidad, en el techo
for i in range(3): cell(12 + i, lambda d: shield(d, 256 * S, 98 * S, 84 * S, '#ffffff', BLUE), (13, 59, 140, 0))
A.save(f'{O}/rotulos.png', optimize=True)

SR = 32000
def horn(f):      # sirena electrónica: onda rica en armónicos impares pasada por la bocina del techo
    ph = 2 * np.pi * np.cumsum(f) / SR
    a = sum(np.sin(ph * k) / k * (.6 if k % 2 == 0 else 1) for k in range(1, 9))
    a = np.concatenate([a, a]); a = sosfilt(butter(2, [520, 5200], 'band', fs=SR, output='sos'), np.tanh(a * 1.4))[len(f):]
    return a / np.abs(a).max() * .72
def loop(name, period, f):      # el bucle cierra en fase: un número entero de vueltas
    t = np.arange(int(period * SR)) / SR; q = f(t / period); q *= round(q.sum() / SR) / (q.sum() / SR)
    wavfile.write(f'{O}/{name}.wav', SR, (horn(q) * 32767).astype(np.int16))
loop('sirena_larga', 4.2, lambda u: 640 + 760 * np.where(u < .42, np.sin(u / .42 * np.pi / 2), np.cos((u - .42) / .58 * np.pi / 2) ** 1.0))
loop('sirena_corta', .34 * 4, lambda u: 700 + 700 * np.sin((u * 4 % 1) * np.pi))
loop('sirena_bitono', 1.24, lambda u: np.where(u < .5, 585., 735.))

V = {'alto': 'conductor, deténgase a la derecha', 'inicio': 'aquí patrulla siete, vehículo a la fuga, iniciamos persecución', 'inicio2': 'central, no se detiene, vamos detrás',
     'refuerzos': 'solicitamos refuerzos', 'refuerzos2': 'central a todas las unidades, acudan a la zona', 'control': 'control montado, viene hacia vosotros', 'pinchos': 'cadena de pinchos en la calzada',
     'perdido': 'lo hemos perdido de vista', 'busca': 'peinad la zona, no puede andar lejos', 'visto': 'lo tenemos otra vez', 'fuga': 'se ha escapado, volvemos a la base',
     'detenido': 'vehículo detenido, buen trabajo', 'golpe': 'nos ha golpeado, nos ha golpeado', 'rapido': 'va muy deprisa, no le alcanzamos', 'intervencion': 'enviamos a la unidad de intervención'}
tot = 0
for k, t in V.items():
    f = tempfile.mktemp(suffix='.wav'); r = np.random.default_rng(len(k) * 7 + len(t))
    subprocess.run(['pico2wave', '-l', 'es-ES', '-w', f, f'<speed level="{112 + len(k) % 3 * 6}"><pitch level="{76 + len(t) % 4 * 9}">{t}</pitch></speed>'], check=True)
    sr, a = wavfile.read(f); a = a.astype(float) / 32768; e = np.convolve(np.abs(a), np.ones(160) / 160, 'same'); i = np.where(e > .006)[0]; a = a[max(0, i[0] - 200):i[-1] + 600]
    a = sosfilt(butter(3, [420, 2900], 'band', fs=sr, output='sos'), a); a = np.tanh(a / np.abs(a).max() * 3.2)
    n = lambda s, g: r.normal(0, g, int(s * sr)) * np.linspace(1, .25, int(s * sr))
    a = np.concatenate([n(.07, .5), a + r.normal(0, .03, len(a)), n(.13, .42)]); a = sosfilt(butter(1, [350, 3400], 'band', fs=sr, output='sos'), a)
    wavfile.write(f, sr, (a / np.abs(a).max() * .8 * 32767).astype(np.int16)); o = f'{O}/r_{k}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-c:a', 'libvorbis', '-q:a', '3', o], check=True); os.remove(f); tot += os.path.getsize(o); print(f'{k}:{len(a)/sr:.1f}', end=' ')
print(f'\n{len(V)} frases, {tot // 1024} kB')
