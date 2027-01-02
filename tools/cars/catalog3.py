"""Tercera tanda del catálogo (tools/cars/m3_*.py): de 44 a 150 coches."""
import glob, os
import catalog2
from catalog2 import C, W2, PAINT2
import kit3
_here = os.path.dirname(os.path.abspath(__file__))
for _f in sorted(glob.glob(os.path.join(_here, 'm3_*.py'))): exec(compile(open(_f).read(), _f, 'exec'), dict(vars(kit3)))


# Coches de capó bajo: la chapa sube lo justo sobre las ruedas de cada eje (delante, detrás) para que el hueco no la corte por arriba.
from catalog import C
_f, _b = (.035, None), (.035, .03)
for cid, m in dict(tarvos_vento=_f, brennard_wisp=_f, tarvos_barchetta=_b, dunmore_gt7=_f, tarvos_corvo=_f, brennard_m12=_f, brennard_dunlin=_f, dunmore_cottonmouth=_f, brennard_hackney=_f, hoshiro_genbu=_f,
                   tarvos_fiocina=_f, tarvos_lmh=_f, baiyan_dou=_f, hoshiro_kumo=_f, norrland_storm=_f, tarvos_passero=_f, brennard_osprey=_b, hoshiro_koi=_b, kessin_k55=_b, tarvos_conchiglia=_b, arrizu_zafiro=_b,
                   arrizu_barqueta=_f, brennard_kestrel=_f, solenne_brise=_f, tarvos_rasoio=_f, tarvos_serrano=_f, hoshiro_akatsuki=_f, edelhorn_lawine=_f, haneul_beonge=_f, kessin_340tw=_f, dunmore_mesa=_f, hoshiro_kogarasu=_f, hoshiro_oni=_f, kessin_k86=_f, moravik_130=_f, norrland_valkyr=_f, solenne_midi_turbo2=_f, rourke_dingo=_b).items(): C[cid]['dome'] = m
for cid in ('brennard_osprey', 'tarvos_barchetta'): C[cid]['domex'] = .034
