"""Pasa por el traductor los textos que se montan en el código: "a %s" % x -> Loc.f("a %s", x) y "a" + x -> Loc.t("a") + x.
Uso: python tools/i18n/wrap.py [--ver] ficheros.gd   (es seguro repetirlo: lo ya convertido no se toca)"""
import re, sys
STR = re.compile(r'"(?:[^"\\\n]|\\.)*"')


def visible(s):
    """¿Lo lee una persona? Fuera rutas, claves y nombres internos"""
    if s.startswith(('res://', 'user://', 'http', '#', 'shader_', '/', 'vertice-')): return False
    if re.search(r'\||VTX|^\(\(|&id=|\?sala=|\?api=|Authorization|Occlusion|^Pantalla%d|^PMA |^%s %s %s %s$', s): return False      # claves guardadas, direcciones y guiones
    k = re.sub(r'%[-+0-9.]*[a-z%]', '', s)
    if re.fullmatch(r'[\s%]*', k) and k == '': return False
    if re.fullmatch(r'[a-z0-9_./:,%@{}\-]*', k) and ' ' not in s: return False
    return True


def tokens(src):
    """Cadenas y comentarios del fichero: [(inicio, fin, 's'|'c')]"""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == '#': j = src.find('\n', i); j = n if j < 0 else j; out.append((i, j, 'c')); i = j
        elif src.startswith('"""', i): j = src.index('"""', i + 3) + 3; out.append((i, j, 'c')); i = j
        elif c == '"': m = STR.match(src, i); assert m, src[i:i + 60]; out.append((i, m.end(), 's')); i = m.end()
        elif c == "'": j = src.index("'", i + 1) + 1; out.append((i, j, 'c')); i = j
        else: i += 1
    return out


def skip_ws(src, i):
    while i < len(src) and src[i] in ' \t\n\\': i += 1
    return i


def close(src, i, at):
    """Posición tras el paréntesis o corchete que se abre en i"""
    d = 0
    while i < len(src):
        if i in at: i = at[i]; continue
        if src[i] in '([{': d += 1
        elif src[i] in ')]}':
            d -= 1
            if d == 0: return i + 1
        i += 1
    raise ValueError


def operand(src, i, at):
    """Fin del operando que empieza en i: signo, nombre, llamada, índices y atributos"""
    while src[i] in '-+!~': i += 1
    if src[i] in '([{': i = close(src, i, at)
    elif i in at: i = at[i]
    else:
        m = re.compile(r'[A-Za-z_$&^%][\w]*|[\d.]+').match(src, i); assert m, src[i - 40:i + 40]; i = m.end()
    while i < len(src):
        if src[i] in '([': i = close(src, i, at)
        elif src[i] == '.' and re.match(r'[A-Za-z_]', src[i + 1]): i = re.compile(r'\.\w+').match(src, i).end()
        else: break
    return i


def consts(src):
    """Tramos de declaraciones const y de anotaciones: ahí no se puede llamar a nada"""
    out = []; at = {a: b for a, b, _ in tokens(src)}
    for m in re.finditer(r'^[ \t]*(?:const\b|@export|extends\b|class_name\b)', src, re.M):
        i, d = m.start(), 0
        while i < len(src):
            if i in at: i = at[i]; continue
            if src[i] in '([{': d += 1
            elif src[i] in ')]}': d -= 1
            elif src[i] == '\n' and d == 0: break
            i += 1
        out.append((m.start(), i))
    return out


def opens(src, j, toks):
    """Paréntesis que se cierra justo antes de j"""
    inside = {b: a for a, b, _ in toks}; d = 0; i = j - 1
    while i >= 0:
        if i + 1 in inside: i = inside[i + 1] - 1; continue
        if src[i] in ')]}': d += 1
        elif src[i] in '([{':
            d -= 1
            if d == 0: return i
        i -= 1
    return -1


def convert(src):
    n = 0
    while True:      # de una en una: cada cambio mueve todo lo demás
        toks = tokens(src); at = {a: b for a, b, _ in toks}; banned = consts(src); hit = None
        for a, b, k in toks:
            if k != 's' or any(x <= a < y for x, y in banned): continue
            if a and src[a - 1] in '&^$': continue
            s = src[a + 1:b - 1]; j = skip_ws(src, b); before = src[:a].rstrip(' \t')
            if re.search(r'(hash\(|push_(warning|error)\(|print\()[^\n]*$', src[:a][src[:a].rfind('\n') + 1:]) and not re.search(r'(hash|push_\w+|print)\(.*\).*$', src[:a][src[:a].rfind('\n') + 1:]): continue
            if src[j:j + 1] == '%' and src[j:j + 2] != '%=' and visible(s):
                e = operand(src, skip_ws(src, j + 1), at); hit = (a, e, f'Loc.f({src[a:b]}, {src[skip_ws(src, j + 1):e]})'); break
            if re.search(r'[A-Za-zÀ-ÿ]{2}', re.sub(r'%[-+0-9.]*[a-z]', '', s)) and visible(s) and not before.endswith('Loc.t('):
                plus = src[j:j + 1] == '+' and src[j:j + 2] != '+=' or before.endswith('+') or before.endswith('+=')
                if plus: hit = (a, b, f'Loc.t({src[a:b]})'); break
        if not hit:      # ("a %s" if x else "b %s") % y
            for m in re.finditer(r'\)\s*%(?!=)', src):
                if any(a <= m.start() < b for a, b, _ in toks) or any(x <= m.start() < y for x, y in banned): continue
                o = opens(src, m.start() + 1, toks)
                if o < 0 or re.match(r'[\w.]', src[o - 1]): continue
                inner = src[o + 1:m.start()]; l = [x for x in STR.findall(inner) if visible(x[1:-1]) and '%' in x]
                if not l or not re.search(r'\bif\b', inner): continue
                e = operand(src, skip_ws(src, m.end()), at); hit = (o, e, f'Loc.f({inner}, {src[skip_ws(src, m.end()):e]})'); break
        if not hit:      # + ("a" if x else "b")
            for m in re.finditer(r'\+\s*\((?!\()', src):
                o = m.end() - 1
                if any(a <= o < b for a, b, _ in toks) or any(x <= o < y for x, y in banned): continue
                e = close(src, o, at); inner = src[o + 1:e - 1]
                if re.match(r'\s*[.\[%*/]', src[e:e + 3]) or not re.search(r'\bif\b', inner): continue
                if any(visible(x[1:-1]) and re.search(r'[A-Za-zÀ-ÿ]{2}', x) for x in STR.findall(re.sub(r'Loc\.[tf]\("(?:[^"\\]|\\.)*"', '', inner))): hit = (o, e, f'Loc.t({inner})'); break
        if not hit: return src, n
        a, e, new = hit; src = src[:a] + new + src[e:]; n += 1


if __name__ == '__main__':
    see = '--ver' in sys.argv; total = 0
    for p in [x for x in sys.argv[1:] if x != '--ver']:
        s = open(p, encoding='utf-8').read(); r, n = convert(s); total += n
        if n and not see: open(p, 'w', encoding='utf-8').write(r)
        if n: print(n, p)
    print('cambios:', total)
