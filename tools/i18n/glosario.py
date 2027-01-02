"""Los textos cortos escritos a mano (glosario/<idioma>.txt, con las mismas líneas que claves.txt) pasan a langs/<idioma>.fix.json.
Las líneas que sobran al final son la forma de contar «dos, tres, cuatro» de los idiomas que la tienen."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from common import load, save, problems
HERE = Path(__file__).parent; G = HERE / "glosario"
KEYS = [l.split("|") for l in (G / "claves.txt").read_text(encoding="utf-8").split("\n") if l]
FEW = ["carreras|coches|coches acabados|vueltas|victorias|días|horas|cosas|salidas|saltos".split("|"), "entregas|rescates|equipos|atajos|horquillas|ruedas cambiadas|rivales|rallies|tramos corridos|votos".split("|")]

if __name__ == "__main__":
	en = load(HERE / "langs/en.json")
	for p in sorted(G.glob("*.txt")):
		if p.stem == "claves": continue
		L = [l.split("|") for l in p.read_text(encoding="utf-8").split("\n") if l and l[0] != "#"]; bad = []
		want = KEYS + ([[k + "#2" for k in r] for r in FEW] if len(L) > len(KEYS) else [])
		if len(L) != len(want): bad.append("%d líneas de %d" % (len(L), len(want)))
		d = {}
		for i, (k, v) in enumerate(zip(want, L), 1):
			if len(k) != len(v): bad.append("línea %d: %d de %d «%s»" % (i, len(v), len(k), v[0])); continue
			for a, b in zip(k, v):
				if not b: continue
				if problems(a.removesuffix("#2"), b): bad.append("%s → %s: %s" % (a, b, problems(a, b)))
				d[a] = b
		e = G / (p.stem + ".json")      # frases sueltas que hubo que escribir enteras
		if e.exists(): d.update(load(e))
		if bad: print(p.stem, "MAL", bad)
		else: save(HERE / ("langs/%s.fix.json" % p.stem), d); print(p.stem, len(d), end="; ")
	print()
