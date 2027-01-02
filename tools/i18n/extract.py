"""Reúne todas las frases que el juego enseña: las del código y las de los datos. Uso: python tools/i18n/extract.py > frases.json"""
import json, os, re, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wrap
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TECH = re.compile(r'(push_warning|push_error|print|printerr|preload|load|eval|get_node|find_child|has_node|add_theme_\w+|set_shader_parameter|hash|is_action\w*|get_theme\w*|set_bus\w*|get_bus_index|has_method|emit_signal|has_signal|get_class|is_class|create_timer|add_to_group|String\.chr)\(\s*$')
NO = {'m', 'mats', 'dash_node', 'manufacturer', 'maker', 'model', 'corners_doc', 'drivetrain'}      # datos internos y nombres propios


SKIP = set(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'skip.txt'), encoding='utf-8').read().split())
JUNK = re.compile(r'\(\(?\)?=>|VTX\.|VTX&|https?:|wss?://|navigator\.|prompt\(|rendering_method|^\w+=|void (fragment|vertex)|uniform |shader_type|varying |vec[234]\b|ALBEDO|^(?!Copa|Clase)[A-Z][a-z]+ \d+ [A-Z]|Mechanical|/root/|\.tscn|%s#|^[0-9A-Z]{20,}$|Content-Type|^[A-Za-z-]+: [a-z]+/')
NAMES = ('data/world/aldamar.json', 'data/world/sitios.json', 'data/world/solares.json', 'data/homes.json')      # calles y sitios: nombres propios


def letters(s): return re.search(r'[A-Za-zÀ-ÿ]{2}', re.sub(r'%[-+0-9.]*[a-z]', '', s))


def code():
    for f in subprocess.check_output(['git', 'ls-files', '*.gd'], text=True, cwd=R).split():
        if f.startswith(('tests/', 'tools/', 'addons/')) or f == 'core/loc.gd': continue
        src = open(f'{R}/{f}', encoding='utf-8').read()
        for a, b, k in wrap.tokens(src):
            if k != 's' or src[a - 1] in '&^$' and a: continue
            s = src[a + 1:b - 1].replace('\\n', '\n').replace('\\"', '"').replace('\\t', '\t').replace('\\\\', '\\')
            line = src[src.rfind('\n', 0, a) + 1:a]
            if not letters(s) or not wrap.visible(src[a + 1:b - 1]) or TECH.search(line) or re.search(r'push_(warning|error)\(', line): continue
            yield s, f
        for m in re.finditer(r'n_of\([^"\n]*"([^"]+)", *"([^"]+)"', src): yield m[1], f; yield m[2], f      # lo que se cuenta: una palabra suelta en minúsculas


def server():      # lo que contesta la nube cuando dice que no
    for f in subprocess.check_output(['git', 'ls-files', 'nube/*.js'], text=True, cwd=R).split():
        for line in open(f'{R}/{f}', encoding='utf-8'):
            if re.search(r'\bno\(\d+,', line): yield from ((s, f) for s in re.findall(r"'([A-ZÁÉÍÓÚÑ][^']{5,}[.…])'", line))


def data():
    for f in subprocess.check_output(['git', 'ls-files', 'data/*.json'], text=True, cwd=R).split():
        if 'i18n' in f or f in ('data/zones.json', 'data/radio.json') or '.def.' in f: continue
        def walk(o, k):
            if isinstance(o, dict):
                for a, v in o.items(): yield from walk(v, a)
            elif isinstance(o, list):
                for v in o: yield from walk(v, k)
            elif isinstance(o, str) and k not in NO and letters(o) and not re.fullmatch(r'[a-z0-9_./:#@-]+', o): yield o, k
        for s, k in walk(json.load(open(f'{R}/{f}', encoding='utf-8')), ''): yield s, f'{f}:{k}'


def all_():
    out = {}
    loose = [(w, 'sueltas') for w in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sueltas.txt'), encoding='utf-8').read().split()] + [(w, 'pagina') for w in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pagina.txt'), encoding='utf-8').read().splitlines()]      # palabras en minúsculas que rellenan huecos
    for s, f in [*code(), *server(), *data(), *loose]:
        if s in SKIP or JUNK.search(s) or f.startswith(NAMES): continue
        out.setdefault(s, []).append(f) if f not in out.get(s, []) else None
    return out


if __name__ == '__main__': json.dump(all_(), sys.stdout, ensure_ascii=False, indent=0)
