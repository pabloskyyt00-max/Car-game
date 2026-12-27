"""Biblioteca de llantas para el taller, a tamaño normalizado (radio .25, ancho .23). El juego las escala a cada coche."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cars'))
import numpy as np, parts
from shape import Out
Z = dict(r=.25, w=.23, mat='Rim1')
RIMS = dict(
    r_cinco=dict(n=5, style='plain', w0=.070, w1=.044, dish=.050, hub=.070, round=.014),
    r_diez=dict(n=10, style='plain', w0=.026, w1=.016, dish=.030, hub=.060),
    r_doble5=dict(n=5, style='double', w0=.022, w1=.018, gap=.026, gap1=.080, dish=.028, hub=.066),
    r_ye=dict(n=7, style='y', w0=.034, w1=.013, gap1=.062, fork=.38, dish=.034, hub=.062),
    r_malla=dict(n=16, style='mesh', cross=.36, w0=.0075, w1=.0065, dish=.040, hub=.058, bolts=0, capr=.040, bevel=.003, round=.004, deep=.018),
    r_turbina=dict(n=14, style='plain', twist=.55, w0=.022, w1=.020, dish=.018, hub=.074),
    r_seis=dict(n=6, style='plain', w0=.034, w1=.026, dish=.016, hub=.070, lipw=.022),
    r_disco=dict(n=12, style='holes', w0=.02, w1=.02, rhole=.172, hole=.024, hasp=1.0, dish=.012, hub=.055, deep=.012),
    r_hoja=dict(n=9, style='y', twist=.30, w0=.030, w1=.011, gap1=.050, fork=.30, dish=.040, hub=.064),
    r_tuercacentral=dict(n=5, style='y', w0=.050, w1=.020, gap1=.120, fork=.20, dish=.055, hub=.066, bolts=0, capr=.044, cap=.034),
    r_radios=dict(n=20, style='plain', w0=.010, w1=.008, dish=.026, hub=.060, bevel=.003, round=.004),
    r_labio=dict(n=8, style='plain', w0=.036, w1=.024, dish=.012, hub=.060, inset=.045, lipw=.030),
)


class B: pivots = {}
def main():
    out = Out()
    for k, q in RIMS.items():
        o = Out(); b = B(); b.c = dict(r=.33, rim={**Z, **q}); parts.wheels(b, o, {}); out.d[k] = {}
        for m, l in o.d['Rim'].items():      # la cara lleva el color; tornillos y buje van aparte
            for t in l: out.d[k].setdefault(m, []).append(t)
    out.simplify(lambda k: .0006); ao = {}
    for k, ms in out.d.items():
        for m in ms: V = out.get(k, m)[0]; r = np.hypot(V[:, 1], V[:, 2]); ao[(k, m)] = np.clip(.30 + (V[:, 0] + .02) / .085, .22, 1) if m != 'Hardware' else np.ones(len(V))
    p = os.path.join(parts.ROOT, 'assets/car/rims.glb'); b = B(); print('triángulos', parts.write_glb(p, b, out, ao, {})[0], {k: sum(len(out.get(k, m)[3]) for m in v) for k, v in out.d.items()}, os.path.getsize(p) // 1024, 'KB')


if __name__ == '__main__': main()
