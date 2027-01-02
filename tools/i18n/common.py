"""Lo que comparten las herramientas de traducción: leer listas y comprobar que una frase cuadra."""
import json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "i18n"
# %s, %d, %.1f, %02d, %+d, %%…  (el «%» suelto de «5 % más» no es un hueco)
# «%2$s» coge el segundo hueco: sirve para los idiomas que dicen las cosas en otro orden (lo entiende Loc.f)
HOLE = re.compile(r"%(?:\d\$)?(?:[+0-9.]*[dsf]|%)|\{[a-z_]+\}")


def holes(s: str) -> list[str]:
    """Los huecos en el orden en el que los rellena el juego; los que llevan nombre, aparte y ordenados."""
    l = HOLE.findall(s); p = [h for h in l if h[0] == "%"]
    if any("$" in h for h in p):
        at = [(int(h[1]) if "$" in h else 0, re.sub(r"\d\$", "", h)) for h in p if h != "%%"]
        p = [h for _, h in sorted(at)] + ["%%"] * p.count("%%") if [i for i, _ in sorted(at)] == list(range(1, len(at) + 1)) else ["mal"]
    else: p = [h for h in p if h != "%%"] + ["%%"] * p.count("%%")
    return p + sorted(h for h in l if h[0] == "{")


def edges(s: str) -> tuple[str, str]:
    """Espacios y saltos del principio y del final: pegan la frase con lo que lleva al lado."""
    a = re.match(r"\s*", s).group()
    b = re.search(r"\s*$", s).group() if s.strip() else ""
    return a, b


def problems(src: str, out: str) -> list[str]:
    bad = []
    if holes(src) != holes(out):
        bad.append("huecos %s ≠ %s" % (holes(src), holes(out)))
    if edges(src) != edges(out):
        bad.append("espacios de los bordes")
    if src.count("\n") != out.count("\n"):
        bad.append("saltos de línea")
    if src.strip() and not out.strip():
        bad.append("vacía")
    return bad


def load(path) -> dict:
    return json.loads(Path(path).read_text(encoding="utf-8"))


def save(path, d: dict) -> None:
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps(d, ensure_ascii=False, indent=0, sort_keys=True) + "\n", encoding="utf-8")
