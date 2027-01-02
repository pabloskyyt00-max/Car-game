"""Traducción automática inglés → idioma con los modelos libres de Firefox Translations (MPL 2.0), sin mandar nada fuera.
Uso: python tools/i18n/mt.py <carpeta de trabajo con run.mjs> de fr pl …
Las frases que escribe una persona (langs/<idioma>.fix.json) mandan sobre la máquina. Lo que no cuadra se queda en inglés."""
import json, re, subprocess, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from common import load, save, problems, holes, edges

HERE = Path(__file__).parent
SEP = re.compile(r"(\n|\s+·\s+|\s{2,})")
NUM = re.compile(r"%[+0-9.]*[df]")
GROUP = re.compile(r"(?:P?%[+0-9.]*[dsf])(?:[:/.\-–]?%[+0-9.]*[dsf])*")
# El inglés del juego es británico y corto; al modelo se le da un inglés más llano, sin palabras de doble sentido
PLAIN = [(r"\btyre", "tire"), (r"\bbonnet", "car hood"), (r"\bthe boot\b", "the car trunk"), (r"\bboot\b(?! up)", "car trunk"), (r"\bsaloon", "sedan"),
	(r"\bestate\b(?! )", "station wagon"), (r"\blorry", "truck"), (r"\blorries", "trucks"), (r"\bspanner", "wrench"), (r"\bwindscreen", "windshield"), (r"\bpetrol\b", "gasoline"),
	(r"\bgearbox", "transmission"), (r"\bcolour", "color"), (r"\bcentre", "center"), (r"\btarmac\b", "asphalt"), (r"\bmotorway", "highway"), (r"\bpavement", "sidewalk"),
	(r"\bkerb", "curb"), (r"\bnumber plate", "license plate"), (r"(?<!license )\bplate\b", "license plate"), (r"(?<!license )\bplates\b", "license plates"), (r"\blicence", "license"),
	(r"\bMOT\b", "vehicle inspection"), (r"\bupgrades\b", "improvements"), (r"\bupgrade\b", "improvement"),
	(r"\byou are (\S+) short\b", r"you still need \1"), (r"\bsign out\b", "log out"), (r"\bsign in\b", "log in"), (r"\b(your|the|this|that|another|cloud|good|previous|a) save\b", r"\1 saved game"), (r"\bsaves\b(?= ·|$)", "saved games"),
	(r"\bshift up\b", "change to a higher gear"), (r"\bshift down\b", "change to a lower gear"), (r"\bshifting\b", "gear changes"), (r"\bflat out\b", "at full speed"), (r"\blift off\b", "release the gas pedal"),
	(r"\bstages\b", "rally stages"), (r"\bstage\b(?! \d)", "rally stage"), (r"\brally rally\b", "rally"), (r"\bdyno\b", "dynamometer"), (r"\bhatchback", "compact car"),
	(r"\brear wing", "rear spoiler"), (r"\bknocks\b", "collisions"), (r"\bknock\b", "collision"), (r"\bcar meet\b", "car fan meeting"), (r"\bcar meets\b", "car fan meetings"), (r"\bbillboard", "advertising sign"),
	(r"\bscrapyard", "car junkyard"), (r"\bdealership", "car dealer"), (r"\bhead to toe", "whole body"), (r"\bloan car", "borrowed car"), (r"\bon loan\b", "borrowed"), (r"\bhandbrake", "parking brake"),
	(r"\bsupermini", "small car"), (r"\bcoupé", "coupe"), (r"\bcounty\b", "region"), (r"\bcup holders\b", "drink holders"), (r"\bcups\b", "tournaments"), (r"\bcup\b", "tournament"),
	(r"\bsprings\b", "coil springs"), (r"\b(damper and|rear|front) spring\b", r"\1 coil spring"), (r"\bhairpins?\b", "hairpin curves"), (r"\bcorners\b(?! of)", "curves"), (r"\bcorner\b(?! of)", "curve"),
	(r"\bbikes\b", "motorcycles"), (r"\bbike\b", "motorcycle"), (r"\bmotorbike", "motorcycle"), (r"\brev limit\b", "engine speed limit"), (r"\brevs\b(?! )", "rpm"), (r"(?<=\d )revs\b", "rpm"), (r"\bthrottle\b", "gas pedal"),
	(r"\bgrips\b", "has traction"), (r"\bgrip\b", "traction"), (r"\bat the lights\b", "at the traffic lights"), (r"\binline-(\d+)\b", r"\1 cylinders in line"), (r"\binline-(six|four)\b", r"straight-\1 engine"), (r"\bflat-(\d)\b", r"\1-cylinder boxer"),
	(r"\bon track\b", "on the racetrack"), (r"\btracks?\b(?= \w*ing)", "racetrack"), (r"\bghost\b", "ghost car"), (r"(?<!starting )\bgrid\b", "starting grid"), (r"\blimited-slip\b(?! d)", "limited-slip differential"),
	(r"\bdampers\b", "shock absorbers"), (r"\bdamper\b", "shock absorber"), (r"\bconrods\b", "connecting rods"), (r"\bconrod\b", "connecting rod"), (r"(?<=and )drag\b(?! r)", "air resistance"), (r"\bdrag strip", "drag racing track"),
	(r"\bbays\b", "parking spaces"), (r"\bbay\b", "parking space"), (r"\bengine parking space\b", "engine compartment"), (r"\blistings\b", "advertisements"), (r"\blisting\b", "advertisement"), (r"\bstake\b", "bet"),
	(r"\bthe pot\b", "the prize money"), (r"\bdrift\b(?!ing| zone| event| assist)", "drifting"), (r"\bdrifts\b", "drifts"), (r"\bshake off\b", "escape from"), (r"\bvinyls\b", "car stickers"), (r"\bvinyl\b", "car sticker"),
	(r"\bsetups\b", "car settings"), (r"\bsetup\b", "car settings"), (r"\bwheelspin\b", "spinning wheels"), (r"\bhorsepower\b", "horsepower"), (r"\btowards\b", "toward"), (r"\bseafront\b", "beach promenade"),
	(r"\bunderglow\b", "under-car neon lights"), (r"\bdowntown\b", "city center"), (r"\bfootpegs\b", "foot rests"), (r"\bhandlebars\b", "handlebar"), (r"\bcrank\b", "crankshaft"), (r"\bsump\b", "oil pan"), (r"\bdistinction\b", "excellent"),
	(r"\bmerit\b", "very good")]
PLAIN = [(re.compile(a, re.I), b) for a, b in PLAIN]


def plain(s: str) -> str:
	for a, b in PLAIN:
		def rep(m):
			t = m.expand(b)
			return t[0].upper() + t[1:] if m.group()[0].isupper() else t
		s = a.sub(rep, s)
	return s


def mask(s: str, numbers: bool) -> tuple[str, list]:
	"""Cambia los huecos por algo que el modelo copia: un número de tres cifras o un nombre sin sentido."""
	got = []
	s = s.replace("%%", "%")
	def rep(m):
		h = m.group()
		if numbers and NUM.fullmatch(h): t = str(375 + len(got))
		else: t = "QX%d" % (len(got) + 1)
		got.append((t, h)); return t
	return re.sub(r"\{[a-z_]+\}", lambda m: rep(m), GROUP.sub(rep, s)), got


DIG = {ord(c): str(i % 10) for i, c in enumerate("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩०१२३४५६७८९๐๑๒๓๔๕๖๗๘๙")}


def unmask(t: str, got: list, first: int) -> str | None:
	t = t.translate(DIG).replace("٪", "%").replace("％", "%")
	for k, h in got:
		n = len(re.findall(r"(?<![0-9A-Za-z])%s(?![0-9])" % k, t, re.I))
		if n != 1: return None
	if got: t = t.replace("%", "%%")
	n = first
	for k, h in got:      # cada hueco lleva su número; al final se quita si el orden no cambia
		def num(m):
			nonlocal n
			n += 1; return "%%%d$%s" % (n, m.group()[1:])
		h = re.sub(r"%[+0-9.]*[dsf]", num, h)
		t = re.sub(r"(?<![0-9A-Za-z])%s(?![0-9])" % k, lambda m: h, t, count=1, flags=re.I)
	return t


def settle(s: str) -> str:
	n = [int(x) for x in re.findall(r"%(\d)\$", s)]
	return re.sub(r"%\d\$", "%", s) if n == sorted(n) else s


class Lang:
	def __init__(self, work: Path, code: str):
		self.work, self.code, self.path = work, code, work / "cache" / (code + ".json")
		self.cache = load(self.path) if self.path.exists() else {}
		self.miss = []

	def ask(self, s: str) -> str | None:
		if s not in self.cache: self.miss.append(s); return None
		return self.cache[s]

	def run(self):
		todo = sorted(set(self.miss)); self.miss = []
		if not todo: return False
		a, b = self.work / ("in_%s.json" % self.code), self.work / ("out_%s.json" % self.code)
		for i in range(0, len(todo), 1500):
			part = todo[i:i + 1500]; a.write_text(json.dumps(part, ensure_ascii=False))
			print(subprocess.check_output(["node", str(self.work / "run.mjs"), self.code, str(a), str(b), "4"], text=True, stdin=subprocess.DEVNULL).strip()[-200:], flush=True)
			self.cache.update(zip(part, json.loads(b.read_text())))
			save(self.path, self.cache); a.unlink(); b.unlink()
		return True


def piece(L: Lang, s: str, first: int) -> str | None:
	"""Un trozo sin separadores; «first» huecos van antes. None: falta pedirlo; "": no cuadra."""
	core = s.strip()
	def keep():
		n = first
		def num(m):
			nonlocal n
			n += 1; return "%%%d$%s" % (n, m.group()[1:])
		return re.sub(r"%[+0-9.]*[dsf]", num, s)
	if not re.search(r"[A-Za-z]{2}", GROUP.sub("", core)): return keep()
	a, b = edges(s)
	up = core.upper() == core and len(re.sub(r"[^A-Z]", "", GROUP.sub("", core))) > 3
	src = plain(core)
	glue = re.search(r"(?:(?<=[A-Za-z.])(?:%s)+)?$", src).group(); src = src[:len(src) - len(glue)]      # «%d votos%s»: lo pegado al final no se traduce
	tail = re.search(r"[:…]*$", src).group(); src = src[:len(src) - len(tail)]
	if up: src = GROUP.sub(lambda m: m.group().replace("S", "s"), src.capitalize())
	bad = False
	for numbers in (True, False):
		m, got = mask(src, numbers)
		if numbers is False and not any(NUM.fullmatch(h) for _, h in got): break
		t = L.ask(m)
		if t is None: return None
		t = unmask(t.strip(), got, first) if got else t.strip()
		if t:
			if up: t = re.sub(r"%(?:\d\$)?[+0-9.]*[DSF]", lambda x: x.group().lower(), t.upper())
			if glue:
				n = first + len(re.findall(r"%[+0-9.]*[dsf]", src))
				glue = "".join("%%%d$s" % (n + 1 + i) for i in range(len(glue) // 2))
			return a + t.rstrip(":：… ") + tail + glue + b
		bad = True
	return "" if bad else None


def build(L: Lang, en: dict, fix: dict, hint: dict) -> tuple[dict, list]:
	out, bad = {}, []
	for es, src in en.items():
		if es in fix: out[es] = fix[es]; continue
		parts = SEP.split(hint.get(src, src)); got = []; n = 0
		for i, p in enumerate(parts):
			got.append(p if i % 2 or not p else piece(L, p, n)); n += len(re.findall(r"%[+0-9.]*[dsf]", p))
		if None in got: continue
		t = settle("".join(got))
		if "" in [g for g, p in zip(got, parts) if p] or problems(src, t): bad.append(src); continue
		out[es] = t
	return out, bad


if __name__ == "__main__":
	work = Path(sys.argv[1]).resolve(); en = load(HERE / "langs/en.json")
	hint = load(HERE / "mt_hint.json") if (HERE / "mt_hint.json").exists() else {}
	for code in sys.argv[2:]:
		L = Lang(work, code); fp = HERE / ("langs/%s.fix.json" % code); fix = load(fp) if fp.exists() else {}
		for _ in range(3):
			out, bad = build(L, en, fix, hint)
			if not L.run(): break
		save(HERE / ("langs/%s.json" % code), out)
		print(code, len(out), "frases;", len(bad), "no cuadran y se quedan en inglés", bad[:3], flush=True)
