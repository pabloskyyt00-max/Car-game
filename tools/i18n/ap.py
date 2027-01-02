"""Catalán y gallego: del español directo con Apertium (GPL, solo como herramienta), que entre lenguas tan cercanas acierta más que pasar por el inglés.
Uso: python tools/i18n/ap.py ca gl"""
import re, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from common import load, save, problems, edges
HERE = Path(__file__).parent
PAIR = {"ca": "spa-cat", "gl": "es-gl"}
# lo que Apertium deja sin traducir o coge con otro sentido
POST = {"ca": [("Carrera", "Cursa"), ("carrera", "cursa"), ("Carreres", "Curses"), ("carreres", "curses"), ("Gana", "Guanya"), ("gana", "guanya"), ("Ganas", "Guanyes"), ("ganas", "guanyes"), ("derrape", "derrapatge"), ("Derrape", "Derrapatge"), ("per a", "per")],
	"gl": [("Gana", "Gaña"), ("gana", "gaña"), ("Ganas", "Gañas"), ("ganas", "gañas"), ("derrape", "derrapaxe"), ("Derrape", "Derrapaxe"), ("derrapes", "derrapaxes")]}
H = re.compile(r"%(?:[+0-9.]*[dsf]|%)|\{[a-z_]+\}|\n|VÉRTICE|PeerJS|Google|[A-Z][a-zé]+(?= (?:GT|RS|S|R)\b)")


def go(pair, src):
	hold, lines = [], []
	for s in src:
		got = []
		def rep(m):
			got.append(m.group()); return " QX%dQ " % len(got) if m.group() == "\n" else "QX%dQ" % len(got)
		lines.append(re.sub(r"\s+", " ", H.sub(rep, s.strip()))); hold.append(got)
	r = subprocess.run(["apertium", "-u", pair], input="\n\n".join(lines) + "\n", capture_output=True, text=True, check=True).stdout.strip("\n").split("\n\n")
	assert len(r) == len(src), (len(r), len(src))
	for s, t, got in zip(src, r, hold):
		for i, h in enumerate(got, 1): t = re.sub(r"\s*QX%dQ\s*" % i if h == "\n" else "QX%dQ" % i, lambda m: h, t, flags=re.I)
		a, b = edges(s); yield a + t.strip() + b


if __name__ == "__main__":
	en = load(HERE / "langs/en.json")
	for c in sys.argv[1:]:
		k = [s for s in en if re.search(r"[A-Za-zÀ-ÿ]{2}", s)]; out, bad = {s: s for s in en if s not in k}, []
		for s, t in zip(k, go(PAIR[c], k)):
			for x, y in POST[c]: t = re.sub(r"\b%s\b" % x, y, t)
			if problems(s, t): bad.append(s)
			else: out[s] = t
		out.update(load(HERE / ("langs/%s.fix.json" % c))); save(HERE / ("langs/%s.json" % c), out); print(c, len(out), "mal", len(bad), bad[:6])
