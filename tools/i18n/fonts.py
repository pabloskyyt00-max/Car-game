"""Letras de apoyo para japonés, coreano, chino, árabe, hindi y tailandés: de las Noto (Google Fonts, licencia OFL) solo los signos que el juego usa.
Uso: python tools/i18n/fonts.py <carpeta con jp.ttf kr.ttf sc.ttf tc.ttf ar.ttf hi.ttf th.ttf OFL.txt> [idiomas]"""
import io, re, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.subset import Subsetter, Options
from fontTools.varLib.instancer import instantiateVariableFont
sys.path.insert(0, str(Path(__file__).parent))
from common import load
HERE, ROOT = Path(__file__).parent, Path(__file__).parents[2]
OUT = ROOT / "assets/fonts/idiomas"
SRC = {"ja": "jp", "ko": "kr", "zh": "sc", "zh_hant": "tc", "ar": "ar", "hi": "hi", "th": "th"}
# lo que puede escribir una persona (su nombre, el de una sala) aunque el juego no lo use: los alfabetos enteros, que son pequeños
ALSO = {"ja": [(0x3041, 0x30FF)], "ar": [(0x600, 0x6FF)], "hi": [(0x900, 0x97F)], "th": [(0xE01, 0xE5B)], "ko": [], "zh": [], "zh_hant": []}


def cut(src, text, wght=500):
	f = TTFont(src)
	if "fvar" in f: f = instantiateVariableFont(f, {a.axisTag: (wght if a.axisTag == "wght" else a.defaultValue) for a in f["fvar"].axes})
	o = Options(); o.layout_features = ["*"] if len(text) < 800 else ["ccmp", "kern", "locl", "mark", "mkmk", "liga"]; o.hinting = False; o.name_IDs = [0, 1, 2, 13, 14]; o.notdef_outline = True
	s = Subsetter(o); s.populate(text=text); s.subset(f); return f


if __name__ == "__main__":
	W = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
	names = dict(re.findall(r'\["(\w+)", "([^"]+)", "[^"]*", "\w+"\]', (ROOT / "core/loc.gd").read_text(encoding="utf-8")))
	for c in sys.argv[2:] or SRC:
		p = HERE / ("langs/%s.json" % c)
		if not p.exists(): print(c, "sin traducir todavía"); continue
		t = set("".join(load(p).values())) | {chr(x) for a, b in ALSO[c] for x in range(a, b + 1)} | set(names[c]) | set(" 0123456789.,·-–—…%()/:!?")
		f = cut(W / (SRC[c] + ".ttf"), "".join(sorted(t))); f.save(OUT / (c + ".ttf")); print(c, len(t), "signos", (OUT / (c + ".ttf")).stat().st_size // 1024, "KB")
	# la lista de idiomas enseña todos los nombres a la vez: una letra pequeñita por escritura
	for c, n in names.items():
		f = cut(W / (SRC[c] + ".ttf"), n); f.save(OUT / ("n_%s.ttf" % c))
	(OUT / "LICENCIA_Noto.txt").write_text((W / "OFL.txt").read_text(encoding="utf-8"), encoding="utf-8")
	print("nombres", sum(p.stat().st_size for p in OUT.glob("n_*.ttf")) // 1024, "KB")
