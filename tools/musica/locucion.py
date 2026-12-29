"""Locuciones de la radio: sintonía de cada emisora y boletín de la comarca. Textos en data/radio.json; voz SVOX Pico (es-ES, Apache 2.0)
con distinto tono por emisora, y detrás un golpe de música hecho con los mismos instrumentos que las canciones."""
import json, os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from banda import *
from scipy.io import wavfile
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); OUT = P + '/assets/audio/radio'; D = json.load(open(P + '/data/radio.json', encoding='utf-8'))
VOZ = {'neon': (92, 104, 1.02), 'gasolina': (76, 112, .90), 'costa': (112, 108, 1.03), 'madrugada': (84, 90, .94), 'news': (100, 110, .97)}      # tono, velocidad y tamaño de la voz
def voz(t, k):
    p, v, size = VOZ[k]; f = tempfile.mktemp(suffix='.wav'); subprocess.run(['pico2wave', '-l', 'es-ES', '-w', f, f'<speed level="{int(v / size)}"><pitch level="{p}">{t}</pitch></speed>'], check=True); sr, a = wavfile.read(f); os.remove(f); a = a / 32768
    n = int(len(a) * R / sr / size); a = np.interp(np.arange(n) * sr * size / R, np.arange(len(a)), a); e = np.convolve(np.abs(a), np.ones(400) / 400, 'same'); i = np.where(e > .006)[0]; a = a[max(0, i[0] - 600):i[-1] + 3000]
    a = peak(peak(filt(a, 95, 7200), 180, 3, 1.), 3000, 5, .8); lv = np.sqrt(np.maximum(lfilter([.0015], [1, -.9985], a ** 2), 1e-7)); a = a / np.maximum(lv, .03) ** .6; a = np.tanh(a / np.abs(a).max() * 2.2) / np.tanh(2.2); return a * env(len(a), .004, .03)
def golpe(k, d):
    s = Song(100, 'A%d' % max(1, int(np.ceil(d / 2.4))), human=0.)
    if k == 'neon':
        for m in (57, 60, 64, 69): s.at('a', 0, pad(m, d, 4200, 500, .01, .8))
        for q, m in enumerate((69, 72, 76, 81, 84, 88)): s.at('b', q * .25, pluck(m, .3, 5200, 600, .09, 'sq'))
        s.at('c', 0, kick('synth')); s.echo('b', .5, .5, .5)
    elif k == 'gasolina': s.at('a', 0, power(40, 1.2, 9.)); s.at('a', 2, power(43, .5, 9.)); s.at('a', 3, power(45, max(.6, d - 1.9), 9.)); s.at('c', 0, kick('rock')); s.at('c', 0, crash()); s.at('b', 3, snare('rock')); s.at('b', 2, snare('rock'))
    elif k == 'costa':
        for q, m in enumerate((62, 66, 69, 74, 78, 81, 78, 74)): s.at('a', q * .25, marimba(m)); s.at('b', q * .25, nylon(m - 12, .5, q))
        s.at('c', 0, conga(180)); s.at('c', .75, conga(240, 1)); s.at('c', 1.5, conga(180)); s.verb('a', 1.5, .5)
    elif k == 'madrugada':
        for j, m in enumerate((53, 57, 60, 64, 67)): s.at('a', j * .06, ep(m, d, .7))
        s.at('b', 1.5, horn(72, .7, True)); s.at('b', 2.5, horn(76, 1.1, True)); s.at('c', 0, filt(hat(.2), 0, 8000)); s.verb('b', 2., .6)
    else:
        for q in (0, .5, .75, 1.5): s.at('a', q, bell(76 if q != 1.5 else 81, .4, 2.))
        s.at('b', 0, pad(57, d, 900, 700, .3, .6)); s.at('b', 0, pad(64, d, 900, 700, .3, .6)); s.at('c', 0, hat())
    m = sum(s.tr[q] / (np.abs(s.tr[q]).max() + 1e-9) * v for q, v in dict(a=.8, b=.5, c=.45).items()).mean(1); return m[:int(d * R)]
def hacer(nm, t, k):
    a = voz(t, k); pre = .55 if k == 'news' else .75; d = pre + len(a) / R + .7; g = golpe(k, d); g = g / np.sqrt((g ** 2).mean()); w = np.zeros(int(d * R) + 10); i = int(pre * R); w[i:i + len(a)] = a; sube = np.convolve((np.abs(w) > .01).astype(float), np.ones(6000) / 6000, 'same')
    o = w / np.sqrt((a ** 2).mean()) * .20; o[:len(g)] += g * (.13 - .10 * np.clip(sube[:len(g)] * 2, 0, 1)); o *= env(len(o), .003, .45); o = np.tanh(o * 1.1) * .82; f = tempfile.mktemp(suffix='.wav'); wavfile.write(f, R, (np.clip(o, -1, 1) * 32767).astype(np.int16)); q = f'{OUT}/{nm}.ogg'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-ar', '24000', '-c:a', 'libvorbis', '-q:a', '1', q], check=True); os.remove(f); return len(o) / R, os.path.getsize(q)
r = [hacer(f'id_{k}_{i}', t, k) for k, l in D['ids'].items() for i, t in enumerate(l)] + [hacer('n_' + k, t, 'news') for k, t in D['news'].items()]
print(len(r), 'locuciones,', round(sum(x[0] for x in r)), 's,', sum(x[1] for x in r) // 1024, 'KB; la más larga', round(max(x[0] for x in r), 1), 's')
