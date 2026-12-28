"""Escribe nube/trazados.js con la salida de tests/world_table.tscn: tools/gen_trazados.py <salidas…>
Un tiempo que baje del 90 % de lo que haría el mejor coche de la clase no es de verdad."""
import os, sys
low, way = {}, {}
for f in sys.argv[1:]:
    for l in open(f, encoding="utf-8", errors="replace"):
        q = l.split()
        if q[:1] == ["BAJO"]: low.setdefault(q[1], {})[q[2]] = min(low.get(q[1], {}).get(q[2], 1e9), float(q[3]))
        elif q[:1] == ["TRAZADO"]: way[q[1]] = [int(x) for x in q[2:]]
o = ["// Lo escribe tools/gen_trazados.py. Largo en metros, si es cerrado, dónde está la salida y segundos mínimos por clase", "export const TRACKS = {"]
for t, (n, loop, x, z) in way.items():
    ks = ["R4", "R3", "R2", "R1"] if t.startswith("tramo_") else ["D", "C", "B", "A", "S", "R"]
    best, r = 1e9, {}
    for k in ks:      # una clase sin coches en la muestra hereda el de la anterior; y una más alta nunca puede ser más lenta
        best = min(best, low[t].get(k, best)); r[k] = round(best * 0.9, 1)
    o.append("  %s: { len: %d, loop: %s, x: %d, z: %d, low: { %s } }," % (t, n, "true" if loop else "false", x, z, ", ".join("%s: %s" % kv for kv in r.items())))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "nube", "trazados.js"), "w", encoding="utf-8").write("\n".join(o) + "\n};\n")
print(len(way), "trazados")
