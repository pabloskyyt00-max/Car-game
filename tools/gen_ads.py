"""Pegatinas de los patrocinadores. Todas las marcas son inventadas para el juego.
python tools/gen_ads.py → assets/tex/ads.png (4×4 pegatinas de 512×192)"""
from PIL import Image, ImageDraw, ImageFont
import math
B = [  # nombre, lema, fondo, tinta, detalle, dibujo
    ('NUMARIL', 'ACEITES DE MOTOR', '#0b2f6b', '#ffffff', '#ffc21a', 'gota'), ('ZUMBRA', 'BEBIDA CON CHISPA', '#101010', '#c8ff1f', '#c8ff1f', 'rayo'),
    ('VULKRONA', 'NEUMÁTICOS', '#f4b400', '#111111', '#111111', 'rueda'), ('PANDRELO', 'PIZZA EN 20 MINUTOS', '#c4161c', '#fff4dc', '#ffcf3f', 'pizza'),
    ('OSKUNA', 'HERRAMIENTAS', '#e85d04', '#ffffff', '#1c1c1c', 'llave'), ('OCULUMBRE', 'FAROS Y LÁMPARAS', '#f7f7f2', '#1a2a4a', '#f2b705', 'foco'),
    ('KRUMASA', 'GALLETAS', '#7a3e12', '#ffe9c7', '#e8a24c', 'galleta'), ('NEXARTO', 'TELEFONÍA', '#5b1fa6', '#ffffff', '#38e1d0', 'ondas'),
    ('GLADORUM', 'HELADOS', '#19a7ce', '#ffffff', '#ffd6e8', 'cono'), ('TORVENTA', 'GRÚAS Y MÁQUINAS', '#ffd400', '#161616', '#d62222', 'grua'),
    ('MIRLUNADA', 'COLCHONES', '#1c2340', '#f3f0ff', '#f6d365', 'luna'), ('SOLVIGRA', 'ENERGÍA SOLAR', '#ffffff', '#0a7d4f', '#ffb000', 'sol'),
    ('CARDUNIA', 'ESTACIONES DE SERVICIO', '#0a7d4f', '#ffffff', '#ff5a1f', 'cardo'), ('HIPOLANA', 'ROPA DE MONTAÑA', '#203a2c', '#f2efe4', '#e0452f', 'monte'),
    ('BRAVOLTA', 'BATERÍAS', '#d10a3c', '#ffffff', '#ffe600', 'pila'), ('QUINDRAL', 'RELOJES', '#0d0d0f', '#d9b56a', '#d9b56a', 'reloj')]
W, H, S = 512, 192, 3; F = 'assets/fonts/InterDisplay-%s.otf'
def icon(d, k, x, y, r, c, ink, bg):
    P = lambda *q: [(x + a * r, y + b * r) for a, b in q]; E = lambda a, b, R, **kw: d.ellipse([x + (a - R) * r, y + (b - R) * r, x + (a + R) * r, y + (b + R) * r], **kw); w = int(r * .16)
    if k == 'gota': d.polygon(P((0, -1), (.62, .2), (-.62, .2)), fill=c); E(0, .3, .66, fill=c); E(-.2, .42, .2, fill=bg)
    if k == 'rayo': d.polygon(P((.25, -1), (-.65, .15), (-.08, .15), (-.3, 1), (.65, -.25), (.08, -.25)), fill=c)
    if k == 'rueda':
        E(0, 0, .95, fill=c); E(0, 0, .58, fill=bg); E(0, 0, .2, fill=c)
        for a in range(5): d.line(P((0, 0), (.6 * math.cos(a * 1.2566), .6 * math.sin(a * 1.2566))), fill=c, width=w)
    if k == 'pizza': d.polygon(P((-.85, -.6), (.85, -.6), (0, 1)), fill=c); d.rounded_rectangle([x - .95 * r, y - .85 * r, x + .95 * r, y - .5 * r], int(.15 * r), fill=ink); [E(a, b, .15, fill='#a01010') for a, b in ((-.3, -.2), (.3, -.25), (0, .3))]
    if k == 'llave': d.line(P((-.6, .7), (.35, -.3)), fill=c, width=int(r * .36)); E(.45, -.42, .5, fill=c); d.polygon(P((.45, -.42), (1.1, -.75), (.8, -1.1)), fill=bg); E(-.6, .7, .22, fill=c)
    if k == 'foco':
        E(-.25, 0, .62, fill=c); d.rectangle([x - .9 * r, y - .3 * r, x - .55 * r, y + .3 * r], fill=ink)
        for a in (-.5, 0, .5): d.line(P((.5, a), (1.05, a * 1.6)), fill=c, width=w)
    if k == 'galleta': E(0, 0, .9, fill=c); E(.75, -.6, .35, fill=bg); [E(a, b, .13, fill='#4a2207') for a, b in ((-.4, -.3), (.1, -.05), (-.2, .45), (.45, .4), (0, -.6))]
    if k == 'ondas': [d.arc([x - R * r - .5 * r, y - R * r, x + R * r - .5 * r, y + R * r], -55, 55, fill=c, width=w) for R in (.5, .85, 1.2)]; E(-.5, 0, .18, fill=c)
    if k == 'cono': d.polygon(P((-.5, 0), (.5, 0), (0, 1)), fill='#e8a24c'); E(0, -.3, .55, fill=c)
    if k == 'grua': d.line(P((-.5, 1), (-.5, -.8), (.9, -.8)), fill=c, width=int(r * .22)); d.line(P((-.5, -.2), (.1, -.8)), fill=c, width=w); d.line(P((.7, -.8), (.7, 0)), fill=ink, width=w); d.rectangle([x + .45 * r, y, x + .95 * r, y + .45 * r], fill=ink)
    if k == 'luna': E(0, 0, .85, fill=c); E(.35, -.2, .72, fill=bg)
    if k == 'sol':
        E(0, 0, .45, fill=c)
        for a in range(8): d.line(P((.6 * math.cos(a * .7854), .6 * math.sin(a * .7854)), (.98 * math.cos(a * .7854), .98 * math.sin(a * .7854))), fill=c, width=w)
    if k == 'cardo': [d.line(P((0, .1), (.8 * math.sin(a), -.95 * math.cos(a))), fill=c, width=w) for a in (-.9, -.45, 0, .45, .9)]; E(0, .15, .36, fill=ink); d.line(P((0, .4), (0, 1)), fill=ink, width=w)
    if k == 'monte': d.polygon(P((-1, .75), (-.25, -.7), (.15, .05), (.4, -.35), (1, .75)), fill=c); d.polygon(P((-.25, -.7), (-.47, -.27), (-.25, -.12), (-.03, -.28)), fill=ink)
    if k == 'pila': d.rounded_rectangle([x - .5 * r, y - .75 * r, x + .5 * r, y + .95 * r], int(.12 * r), fill=c); d.rectangle([x - .2 * r, y - r, x + .2 * r, y - .7 * r], fill=c); d.polygon(P((.12, -.5), (-.28, .2), (0, .2), (-.12, .7), (.28, 0), (0, 0)), fill=bg)
    if k == 'reloj': E(0, 0, .92, outline=c, width=w); d.line(P((0, 0), (0, -.6)), fill=c, width=w); d.line(P((0, 0), (.42, .2)), fill=c, width=w)
A = Image.new('RGBA', (W * 4, H * 4), (0, 0, 0, 0))
for n, (name, tag, bg, ink, c, k) in enumerate(B):
    im = Image.new('RGBA', (W * S, H * S), tuple(int(bg[i:i + 2], 16) for i in (1, 3, 5)) + (0,)); d = ImageDraw.Draw(im); m = 8 * S
    d.rounded_rectangle([m, m, W * S - m, H * S - m], 16 * S, fill=bg); d.rounded_rectangle([m + 5 * S, m + 5 * S, W * S - m - 5 * S, H * S - m - 5 * S], 12 * S, outline=ink, width=2 * S)
    icon(d, k, 82 * S, 96 * S, 48 * S, c, ink, bg); x0, w = 146 * S, 340 * S; z = 100 * S; f = ImageFont.truetype(F % 'Black', z)
    while d.textlength(name, font=f) > w: z -= 2; f = ImageFont.truetype(F % 'Black', z)
    d.text((x0 + w / 2, 84 * S), name, font=f, fill=ink, anchor='mm'); z = 27 * S; g = ImageFont.truetype(F % 'Bold', z)
    while d.textlength(tag, font=g) > w: z -= 1; g = ImageFont.truetype(F % 'Bold', z)
    d.text((x0 + w / 2, 142 * S), tag, font=g, fill=c if k not in ('rueda', 'grua') else ink, anchor='mm'); A.paste(im.resize((W, H), Image.LANCZOS), (n % 4 * W, n // 4 * H))
A.save('assets/tex/ads.png', optimize=True)
