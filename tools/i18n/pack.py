"""Junta las traducciones (tools/i18n/langs) en los archivos que lee el juego (data/i18n/*.bin). Lo que falte en un idioma va en inglés."""
import gzip, json, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from common import load, DATA
HERE = Path(__file__).parent
esc = lambda s: s.replace("\\", "\\\\").replace("\n", "\\n").replace("\t", "\\t").replace('"', '\\"')


def put(name, lines):
	DATA.mkdir(parents=True, exist_ok=True)
	b = gzip.compress("\n".join(map(esc, lines)).encode(), 9, mtime=0)
	(DATA / (name + ".bin")).write_bytes(b); return len(b)


if __name__ == "__main__":
	en = load(HERE / "langs/en.json"); forms = sorted({k for p in (HERE / "langs").glob("*.fix.json") for k in load(p) if k.endswith("#2")})
	keys = sorted(en) + forms; tot = put("claves", keys)
	for p in sorted((HERE / "langs").glob("*.json")):
		if p.stem.endswith(".fix"): continue
		d = load(p); fp = p.with_suffix(".fix.json")
		if p.stem != "en" and fp.exists(): d.update(load(fp))
		out = [d.get(k, en.get(k, "")) for k in keys]      # las formas de contar que un idioma no usa van vacías
		# los controles traducen solos lo que enseñan: una traducción igual a otra frase española se traduciría dos veces. Un espacio detrás lo evita
		now = dict(zip(keys, out)); out = [v + " " if v in now and v != k and now[v] != v else v for k, v in zip(keys, out)]
		tot += put(p.stem, out); print(p.stem, sum(k in d for k in en), "de", len(en))
	print("total", tot // 1024, "KB")
