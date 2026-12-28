#!/usr/bin/env python3
"""Salidas de escape de cada modelo, para las llamas del nitro. Uso: gen_exhausts.py -> data/escapes.json"""
import sys, os, json
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(R, 'tools', 'cars'))
import catalog3; from catalog import C
o = {}
for f in sorted(os.listdir(R + '/data/vehicles')):
    i = f[:-5]
    if i not in C: continue
    l = []
    for (x, y, r, *q) in C[i].get('exhaust', []):
        l.append([round(float(x), 3), round(float(y), 3), round(float(r), 3)])
        if x > .01: l.append([round(-float(x), 3), round(float(y), 3), round(float(r), 3)])
    if l: o[i] = l
json.dump(o, open(R + '/data/escapes.json', 'w'), separators=(',', ':'))
print(len(o), 'modelos con escape de', len(os.listdir(R + '/data/vehicles')))
