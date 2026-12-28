"""Árbol sin hojas para el invierno, visto de lejos: assets/tex/imp_tree_bare.png (mismo encuadre que imp_tree_broad)."""
import math, random, sys
from PIL import Image, ImageDraw
S, K = 512, 4
def tree(seed=7):
    rnd = random.Random(seed); im = Image.new('RGBA', (S * K, S * K), (74, 62, 52, 0)); d = ImageDraw.Draw(im); segs = []
    def grow(x, y, a, ln, w, depth):
        n = 4
        for _ in range(n):                                        # cada rama se tuerce un poco y busca la luz
            a += rnd.uniform(-.16, .16) + (math.pi / 2 - a) * .05
            x2, y2 = x + math.cos(a) * ln / n, y - math.sin(a) * ln / n; w2 = w * .93
            segs.append((x, y, x2, y2, (w + w2) / 2, a)); x, y, w = x2, y2, w2
            if depth > 1 and rnd.random() < .45: grow(x, y, a + rnd.choice((-1, 1)) * rnd.uniform(.5, .95), ln * rnd.uniform(.45, .62), w * .5, depth - 2)
        if depth <= 0: return
        for sd in (-1, 1): grow(x, y, a + sd * rnd.uniform(.22, .52), ln * rnd.uniform(.72, .88), w * rnd.uniform(.62, .72), depth - 1)
    x, y = 256., 511.
    for i in range(6): x2, y2 = x - 1.2, y - 22; segs.append((x, y, x2, y2, 14 - i * .9, math.pi / 2)); x, y = x2, y2
    for a, ln, w in ((2.35, 52, 6.4), (1.85, 59, 7.4), (1.35, 61, 7.4), (.80, 62, 6.6), (.42, 49, 4.6)): grow(x + rnd.uniform(-3, 3), y + rnd.uniform(-4, 14), a, ln, w, 6)
    for x, y, x2, y2, w, a in sorted(segs, key=lambda q: q[4]):
        w = max(w, 1.15); g = rnd.uniform(.85, 1.12); c = (int(74 * g), int(62 * g), int(52 * g), 255)
        d.line((x * K, y * K, x2 * K, y2 * K), fill=c, width=round(w * K))
        if w > 2: d.ellipse(((x2 - w / 2) * K, (y2 - w / 2) * K, (x2 + w / 2) * K, (y2 + w / 2) * K), fill=c)
        if abs(math.cos(a)) > .3 and w > 1.4:                     # nieve posada en las ramas tumbadas
            o = w * .34; d.line((x * K, (y - o) * K, x2 * K, (y2 - o) * K), fill=(196, 206, 220, 255), width=max(2, round(w * .36 * K)))
    return im.resize((S, S), Image.LANCZOS), segs
im, segs = tree(); im.save(sys.argv[1] if len(sys.argv) > 1 else 'assets/tex/imp_tree_bare.png', optimize=True)
print(len(segs), 'ramas; copa x', round(min(min(s[0], s[2]) for s in segs)), round(max(max(s[0], s[2]) for s in segs)), 'y', round(min(s[3] for s in segs)))
