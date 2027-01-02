"""Monta la versión web: tools/web_pack.py <carpeta exportada> <carpeta de salida>
El juego base va troceado y comprimido; los coches y circuitos completos, en paquetes sueltos que se descargan al elegirlos."""
import base64, gzip, io, json, os, re, shutil, sys
src, out = sys.argv[1:3]
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.makedirs(os.path.join(out, "datos"), exist_ok=True)
shutil.rmtree(os.path.join(out, "datos")); shutil.copytree(os.path.join(src, "paquetes"), os.path.join(out, "datos"))
read = lambda *p: open(os.path.join(*p), "rb").read()
b64 = lambda b: base64.b64encode(b).decode()
blobs = {}
def cut(name, tag, size):
    b = read(src, name); l = []
    for i in range(0, len(b), size):
        z = gzip.compress(b[i:i + size], 6, mtime=0); k = "%s%02d" % (tag, len(l))
        open(os.path.join(out, "datos", k + ".bin"), "wb").write(z); blobs[k] = z; l.append((k, len(z)))
    return l
def font(w):      # Inter Display (licencia OFL) reducida a los caracteres de la portada
    from fontTools import subset
    o = subset.Options(); o.flavor = "woff"; o.layout_features = ["kern"]
    f = subset.load_font(os.path.join(R, "assets", "fonts", "InterDisplay-%s.otf" % w), o)
    s = subset.Subsetter(o); s.populate(unicodes=[*range(32, 127), *map(ord, "ÁÉÍÓÚÑÜáéíóúñü¿¡…·%«»")]); s.subset(f)
    b = io.BytesIO(); subset.save_font(f, b, o); return b64(b.getvalue())
import glob, subprocess      # la música, en MP3: la reproduce la página y ese lo entienden todos los navegadores
os.makedirs(os.path.join(out, "datos", "radio"), exist_ok=True)
for f in glob.glob(os.path.join(R, "assets", "audio", "radio", "*.ogg")) + glob.glob(os.path.join(R, "assets", "shop", "musica_*.ogg")):
    n = os.path.basename(f)[:-4]; n = "bucle_" + n[7:] if n.startswith("musica_") else n
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f, "-c:a", "libmp3lame", "-q:a", "6", os.path.join(out, "datos", "radio", n + ".mp3")], check=True)
a, w = cut("index.pck", "p", 12 << 20), cut("index.wasm", "w", 16 << 20)
css = "".join("@font-face{font-family:Inter;font-weight:%d;src:url(data:font/woff;base64,%s)}" % (n, font(k)) for n, k in ((500, "Medium"), (700, "Bold"), (900, "Black")))
page = read(R, "web", "index.html").decode().replace("/*LETRA*/", css)
lists = lambda key, val, inside: "const DENTRO = %s;\n" % inside + "\n".join("const %s = %s;" % (n, json.dumps([{key: val % k, "n": s} for k, s in l])) for n, l in (("PACK", a), ("WASM", w)))
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page.replace("<!--MOTOR-->", '<script src="index.js"></script>').replace("/*PIEZAS*/", lists("u", "datos/%s.bin", "false")))
for f in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"): shutil.copy(os.path.join(src, f), out)
shutil.copy(os.path.join(R, "web", "portada.jpg"), out)
shutil.copy(os.path.join(R, "web", "google.js"), out)
# los textos de las páginas, de las mismas traducciones que el juego
sys.path.insert(0, os.path.join(R, "tools", "i18n")); from common import load
keys = [l for l in open(os.path.join(R, "tools", "i18n", "pagina.txt"), encoding="utf-8").read().splitlines() if l]; en = load(os.path.join(R, "tools/i18n/langs/en.json")); tx = {}
for p in sorted(glob.glob(os.path.join(R, "tools/i18n/langs/*.json"))):
    if p.endswith(".fix.json"): continue
    d = load(p); fx = p[:-5] + ".fix.json"; d.update(load(fx) if os.path.exists(fx) else {}); tx[os.path.basename(p)[:-5]] = [d.get(k, en[k]) for k in keys]
J = lambda o: json.dumps(o, ensure_ascii=False, separators=(",", ":")); idx = json.load(open("data/packs.json", encoding="utf-8")) if os.path.exists("data/packs.json") else {}      # se llama desde la carpeta de trabajo
js = read(R, "web", "idioma.js").decode().replace("/*CLAVES*/[]", J(keys)).replace("/*TEXTOS*/{}", J(tx)).replace("/*HUELLAS*/{}", J({k[8:]: v[1] for k, v in idx.items() if k.startswith("idiomas/")}))
open(os.path.join(out, "idioma.js"), "w", encoding="utf-8").write(js)
const = lambda f, n: re.search(r'const %s := "([^"]+)"' % n, read(R, *f).decode()).group(1)      # lo que las páginas sueltas comparten con el juego
for f in ("entrar.html", "privacidad.html", "normas.html", "borrar.html"):
    t = read(R, "web", f).decode().replace("/*LETRA*/", css).replace("/*ABECEDARIO*/", const(("core", "net.gd"), "ABC")).replace("/*NUBE*/", const(("core", "cloud.gd"), "SERVER"))
    open(os.path.join(out, f), "w", encoding="utf-8").write(t)
print("piezas", len(blobs), "· base", round(sum(map(len, blobs.values())) / 1048576, 1), "MB · carpeta completa", round(sum(os.path.getsize(os.path.join(d, f)) for d, _, l in os.walk(out) for f in l) / 1048576, 1), "MB")
