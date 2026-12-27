"""Tercera tanda del catálogo (tools/cars/m3_*.py): de 44 a 150 coches."""
import glob, os
import catalog2
from catalog2 import C, W2, PAINT2
import kit3
_here = os.path.dirname(os.path.abspath(__file__))
for _f in sorted(glob.glob(os.path.join(_here, 'm3_*.py'))): exec(compile(open(_f).read(), _f, 'exec'), dict(vars(kit3)))
