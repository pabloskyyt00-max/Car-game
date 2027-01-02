"""Ficha de Google Play: compone la cabecera de 1024×500 y deja las capturas en tienda/imagenes.

  python tools/store_art.py <foto limpia 2048x1000.png> [<captura 1> … <captura 8>]

La foto y las capturas salen del juego (tests/store_shot.tscn; la foto, con cam=… para quitar el marcador).
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "tienda", "imagenes")
K = 2      # se dibuja al doble y se reduce
W, H = 1024 * K, 500 * K
font = lambda n, s: ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "InterDisplay-%s.otf" % n), s * K)


def header(photo: str) -> None:
    im = Image.open(photo).convert("RGB")
    k = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - W) // 2, (im.height - H) // 2
    im = im.crop((x, y, x + W, y + H))
    # la izquierda se oscurece poco a poco para que se lea el nombre
    veil = Image.new("L", (W, 1))
    veil.putdata([round(225 * max(0.0, 1.0 - i / (W * 0.62)) ** 1.15) for i in range(W)])
    im.paste(Image.new("RGB", (W, H), (9, 11, 15)), (0, 0), veil.resize((W, H)))
    d = ImageDraw.Draw(im)
    s, ox, oy = 0.52 * K, 20 * K, 76 * K      # la V del icono, en sus mismas coordenadas
    pt = lambda l: [(ox + a * s, oy + b * s) for a, b in l]
    d.polygon(pt([(131, 125), (210, 125), (265, 300), (250, 350), (264, 395), (234, 395)]), fill=(244, 245, 248))
    d.polygon(pt([(320, 125), (381, 125), (294, 395), (264, 395), (250, 350)]), fill=(255, 108, 28))
    d.text((84 * K, 300 * K), "VÉRTICE", font=font("Black", 82), fill=(244, 245, 248))
    d.text((89 * K, 400 * K), "Simulación de conducción", font=font("Bold", 27), fill=(255, 122, 48))
    im.resize((1024, 500), Image.LANCZOS).save(os.path.join(OUT, "cabecera-1024x500.png"), optimize=True)


header(sys.argv[1])
for i, p in enumerate(sys.argv[2:], 1):
    im = Image.open(p).convert("RGB")
    assert im.size == (1920, 1080), p
    im.save(os.path.join(OUT, "captura-%d.png" % i), optimize=True)
print("cabecera y %d capturas en %s" % (len(sys.argv) - 2, OUT))
