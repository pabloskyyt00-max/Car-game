"""Motores que se venden sueltos y hueco de cada coche. Escribe data/motores.json. Uso: python tools/gen_swaps.py [-v]
Medidas en metros (largo según el cigüeñal, ancho y alto, con accesorios y sin la caja) y pesos en kilos.
El hueco sale de la carrocería: capó, vías, ejes y mamparo de cada modelo. Nunca es menor que el motor que lleva de serie."""
import glob, json, math, os, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CV = 735.5 * 60 / (2 * math.pi)


# --- Motores -----------------------------------------------------------------------------------------------------------------
# id, tipo de despiece, casa, nombre, descripción técnica, alimentación, litros, (CV, rpm), (Nm, rpm o (de, a) si es turbo), corte, ralentí,
# (largo, ancho, alto), kg, inercia, turbo (parte, retraso), marchas de su caja, tiempo de cambio, banco de sonido, tono, precio, año, para qué
E = [
	('i2_360', 'i2', 'Hoshiro', 'K2-S 360', '2 cilindros en línea · 0.36', 'Carburadores', .36, (38, 8600), (35, 6800), 9200, 1200, (.29, .42, .46), 42, .022, None, 4, .20, 'i2_clasico', 1.28, 850, 1969, 'El más pequeño que se fabricó en serie. Se levanta con dos manos y grita como uno grande.'),
	('i2_650', 'i2', 'Tarvos', 'Zanzara 650', '2 cilindros en línea · 0.65', 'Atmosférico', .65, (52, 7000), (59, 5200), 7600, 1000, (.36, .46, .52), 58, .035, None, 5, .20, 'i2_clasico', 1.06, 1100, 1992, 'Dos cilindros que caben en una mochila. Para quitar peso o para dar vida a un microcoche.'),
	('i3_t10', 'i3', 'Solenne', 'T3 1.0 Turbo', '3 cilindros en línea · 1.0', 'Turbo', 1.0, (118, 5500), (185, (1700, 4200)), 6500, 850, (.41, .54, .58), 84, .06, (.40, .30), 6, .18, 'i3_12', 1.0, 3200, 2019, 'Pequeño, moderno y con más empuje del que aparenta. Entra casi en cualquier sitio.'),
	('i3_kr', 'i3', 'Hoshiro', 'K3-R 0.66 Turbo', '3 cilindros en línea · 0.66', 'Turbo', .66, (104, 8000), (108, (3600, 6200)), 9200, 1000, (.37, .50, .54), 63, .042, (.46, .45), 5, .14, 'i3_kei', 1.10, 4600, 1998, 'El motor de los kei, llevado al límite: chilla hasta las nueve mil.'),
	('i4_16v', 'i4', 'Kessin', 'M18 16V', '4 cilindros en línea · 1.8', 'Atmosférico', 1.8, (142, 6300), (176, 4400), 6900, 850, (.52, .58, .62), 116, .10, None, 5, .20, 'i4_16v', .96, 4200, 1996, 'El motor sensato: suave, barato de mantener y con recambios en cada esquina.'),
	('i4_twin', 'i4', 'Brennard', 'Twin-Cam 1.6', '4 cilindros en línea · 1.6', 'Carburadores', 1.6, (128, 6500), (148, 5000), 7000, 950, (.53, .58, .63), 124, .10, None, 5, .24, 'i4_clasico', 1.05, 5200, 1968, 'Doble árbol y dos carburadores dobles. El corazón que todo clásico ligero querría.'),
	('i4_d20', 'i4', 'Kessin', 'D20 Turbodiésel', '4 cilindros en línea · 2.0 diésel', 'Turbodiésel', 2.0, (192, 4000), (420, (1750, 2800)), 4700, 780, (.55, .62, .66), 165, .19, (.52, .40), 6, .20, 'i4_diesel', 1.02, 6400, 2015, 'Empuja desde abajo como un tractor y a cuatro mil ya ha dicho todo lo que tenía que decir.'),
	('i4_h20r', 'i4', 'Hoshiro', 'H20-R', '4 cilindros en línea · 2.0', 'Atmosférico', 2.0, (242, 8300), (216, 7000), 8900, 950, (.54, .60, .63), 118, .085, None, 6, .14, 'i4_16v', 1.20, 12500, 2001, 'Ciento veinte caballos por litro sin turbo. Vive entre siete y nueve mil.'),
	('i4_b20t', 'i4', 'Norrland', 'B20 Turbo', '4 cilindros en línea · 2.0', 'Turbo', 2.0, (285, 5800), (400, (2300, 4700)), 6900, 850, (.54, .64, .64), 134, .12, (.46, .42), 6, .15, 'i4_turbo', 1.0, 13800, 2016, 'La receta moderna: dos litros, un turbo y par en toda la zona media.'),
	('i4_cumbre', 'i4', 'Arrizu', 'Cumbre 1.6', '4 cilindros en línea · 1.6', 'Atmosférico', 1.6, (272, 11200), (188, 9000), 12000, 2000, (.46, .52, .54), 82, .075, None, 6, .05, 'i4_carreras', 1.24, 27000, 2016, 'De carreras de montaña. Doce mil vueltas, ochenta y dos kilos y ningún par abajo.'),
	('i4_rally', 'i4', 'Edelhorn', 'Rallye 2.0', '4 cilindros en línea · 2.0', 'Turbo', 2.0, (390, 6400), (510, (3300, 5400)), 7500, 1300, (.54, .68, .64), 138, .11, (.58, .50), 6, .06, 'i4_rally', .98, 31000, 2008, 'Sale de un coche de rally: patada, petardeo y caja de cambio corto.'),
	('v4_17', 'v4', 'Norrland', 'V4 1.7', 'V4 · 1.7', 'Carburador', 1.7, (98, 5400), (148, 3000), 5900, 800, (.42, .58, .58), 112, .11, None, 4, .26, 'v4_clasico', 1.0, 3600, 1971, 'El V4 de los suecos: cortísimo, ronco y duro como una piedra.'),
	('v4_11r', 'v4', 'Hoshiro', 'V4-R 1.1', 'V4 · 1.1', 'Atmosférico', 1.1, (217, 13000), (124, 11000), 14200, 1500, (.36, .46, .50), 66, .045, None, 6, .04, 'v4_agudo', 1.0, 21000, 2021, 'De moto de carreras. Sesenta y seis kilos y catorce mil vueltas, con un sonido que no se parece a nada.'),
	('v4_20t', 'v4', 'Kessin', 'V4 2.0 Turbo', 'V4 · 2.0', 'Turbo', 2.0, (505, 8000), (495, (4300, 6600)), 8900, 1200, (.44, .62, .56), 118, .08, (.52, .38), 6, .05, 'v4_turbo', 1.0, 68000, 2015, 'Nació para correr veinticuatro horas. Quinientos caballos en el tamaño de una maleta.'),
	('i5_23', 'i5', 'Edelhorn', '2.3 20V', '5 cilindros en línea · 2.3', 'Atmosférico', 2.3, (172, 6000), (222, 4500), 6900, 800, (.63, .58, .63), 146, .13, None, 5, .20, 'i5_clasico', 1.0, 6800, 1989, 'Cinco cilindros: más suave que cuatro, más corto que seis y con acento propio.'),
	('i5_25t', 'i5', 'Norrland', 'B25 Turbo', '5 cilindros en línea · 2.5', 'Turbo', 2.5, (345, 5700), (490, (2100, 4800)), 7000, 850, (.64, .66, .65), 162, .14, (.48, .40), 6, .15, 'i5_turbo', 1.0, 19500, 2012, 'El gorgorito de los cinco cilindros con un turbo que no se acaba.'),
	('i6_32s', 'i6', 'Kessin', 'S32', '6 cilindros en línea · 3.2', 'Atmosférico', 3.2, (345, 7800), (366, 4900), 8200, 850, (.78, .62, .66), 192, .16, None, 6, .14, 'i6_30', 1.10, 24000, 2002, 'Seis en línea que suben a ocho mil como quien no quiere la cosa.'),
	('i6_30tt', 'i6', 'Hoshiro', 'J30 Biturbo', '6 cilindros en línea · 3.0', 'Biturbo secuencial', 3.0, (425, 6000), (590, (3000, 4900)), 7200, 800, (.80, .70, .68), 228, .19, (.50, .45), 6, .14, 'i6_biturbo', .96, 33000, 1997, 'Bloque de hierro, dos turbos y fama de no romperse nunca.'),
	('i6_30d', 'i6', 'Kessin', 'D30 Biturbo diésel', '6 cilindros en línea · 3.0 diésel', 'Turbodiésel', 3.0, (318, 4300), (650, (1700, 3000)), 5000, 700, (.82, .70, .70), 232, .28, (.55, .38), 8, .16, 'i6_diesel', 1.10, 18500, 2014, 'Seiscientos cincuenta newton metro desde mil setecientas. Mueve lo que le pongas.'),
	('v6_35', 'v6', 'Haneul', 'V6 3.5', 'V6 · 3.5', 'Atmosférico', 3.5, (298, 6500), (350, 4500), 6900, 700, (.53, .66, .66), 160, .15, None, 6, .18, 'v6_35', 1.03, 13500, 2014, 'Seis cilindros en el largo de tres: cabe atravesado donde un seis en línea ni se asoma.'),
	('v6_24c', 'v6', 'Tarvos', 'V6 2.4 de carburadores', 'V6 · 2.4', 'Carburadores', 2.4, (196, 7600), (226, 5500), 8000, 1000, (.50, .64, .64), 142, .10, None, 5, .22, 'v6_clasico', 1.0, 26000, 1972, 'Aluminio, tres carburadores dobles y un aullido que vale lo que cuesta.'),
	('v6_38tt', 'v6', 'Hoshiro', 'V6 3.8 Biturbo', 'V6 · 3.8', 'Biturbo', 3.8, (575, 6700), (640, (3200, 5800)), 7300, 750, (.60, .74, .68), 236, .19, (.44, .32), 6, .10, 'v6_biturbo', 1.0, 66000, 2013, 'Montado a mano por una sola persona, dicen. Quinientos setenta y cinco caballos sin pestañear.'),
	('h4_16a', 'h4', 'Kessin', 'Bóxer 1.6 de aire', '4 cilindros bóxer · 1.6', 'Carburadores', 1.6, (92, 5400), (128, 3800), 5900, 850, (.44, .78, .50), 104, .10, None, 4, .26, 'h4_clasico', 1.06, 3900, 1966, 'Sin radiador, sin complicaciones y con el tableteo de siempre.'),
	('h4_25t', 'h4', 'Hoshiro', 'Bóxer 2.5 Turbo', '4 cilindros bóxer · 2.5', 'Turbo', 2.5, (310, 6000), (407, (2900, 5000)), 7000, 800, (.50, .82, .54), 148, .13, (.48, .45), 6, .16, 'h4_turbo', .97, 16500, 2010, 'Bajo, ancho y con ese latido a destiempo. El centro de gravedad, por los suelos.'),
	('h6_40', 'h6', 'Kessin', 'Bóxer 4.0', '6 cilindros bóxer · 4.0', 'Atmosférico', 4.0, (512, 8400), (468, 6300), 9000, 900, (.62, .84, .56), 182, .12, None, 6, .08, 'h6_38', 1.04, 82000, 2021, 'Seis cilindros tumbados que giran a nueve mil. El más bajo de los grandes.'),
	('rot_13', 'rot', 'Hoshiro', 'Birrotor 1.3', 'Birrotor · 1.3', 'Biturbo secuencial', 1.3, (335, 7200), (360, (4200, 6200)), 8500, 950, (.48, .56, .52), 122, .075, (.50, .48), 5, .15, 'rotativo', 1.0, 19000, 1995, 'Sin pistones: dos rotores, casi nada de tamaño y una sed terrible.'),
	('v8_50c', 'v8', 'Dunmore', '5.0 de carburador', 'V8 · 5.0', 'Carburador', 5.0, (268, 4900), (418, 3100), 5600, 700, (.68, .62, .70), 248, .22, None, 4, .26, 'v8_clasico', 1.03, 8200, 1969, 'El V8 de toda la vida. Barato, pesado y con par para arrancar una valla.'),
	('v8_70c', 'v8', 'Dunmore', 'Siete Litros', 'V8 de cigüeñal cruzado · 7.0', 'Carburador', 7.0, (435, 5400), (640, 3400), 6000, 750, (.74, .70, .76), 312, .27, None, 4, .24, 'v8_cruzado', .98, 17500, 1970, 'Trescientos doce kilos de hierro fundido. No cabe casi en ningún lado, y por eso todos lo quieren.'),
	('v8_62', 'v8', 'Dunmore', '6.2 de aluminio', 'V8 · 6.2', 'Atmosférico', 6.2, (460, 6000), (622, 4500), 6600, 650, (.64, .66, .66), 208, .20, None, 6, .15, 'v8_americano', 1.0, 24000, 2015, 'El trasplante favorito de medio mundo: compacto, ligero para lo que es y casi irrompible.'),
	('v8_62k', 'v8', 'Dunmore', '6.2 Compresor', 'V8 · 6.2', 'Compresor', 6.2, (690, 6200), (885, 3900), 6600, 650, (.66, .70, .76), 252, .24, None, 6, .14, 'v8_compresor', 1.0, 56000, 2019, 'Con el compresor encima: silba, empuja desde cero y necesita un capó alto.'),
	('v8_40tt', 'v8', 'Kessin', 'V8 4.0 Biturbo', 'V8 · 4.0', 'Biturbo', 4.0, (630, 6000), (820, (2000, 4800)), 7000, 650, (.62, .74, .70), 222, .19, (.42, .28), 8, .10, 'v8_biturbo', 1.0, 72000, 2020, 'Los turbos, en medio de la uve. Par de camión y modales de berlina.'),
	('v8_45p', 'v8', 'Tarvos', 'V8 4.5 plano', 'V8 de cigüeñal plano · 4.5', 'Atmosférico', 4.5, (572, 9000), (540, 6000), 9400, 950, (.62, .68, .60), 186, .14, None, 7, .07, 'v8_flatplane', 1.0, 98000, 2012, 'Cigüeñal plano y nueve mil vueltas: de los que ponen la piel de gallina.'),
	('v10_80', 'v10', 'Dunmore', 'V10 8.0', 'V10 · 8.0', 'Atmosférico', 8.0, (505, 5200), (705, 3700), 6000, 650, (.84, .72, .72), 318, .30, None, 6, .18, 'v10_84', 1.0, 46000, 1998, 'Ocho litros y diez cilindros de origen camionero. Todo par.'),
	('v10_52', 'v10', 'Tarvos', 'V10 5.2', 'V10 · 5.2', 'Atmosférico', 5.2, (625, 8300), (566, 6500), 8800, 900, (.74, .72, .62), 226, .17, None, 7, .06, 'v10_52', 1.0, 110000, 2017, 'Diez cilindros que gritan como un coche de carreras de los de antes.'),
	('v12_30c', 'v12', 'Tarvos', 'V12 3.0 de carburadores', 'V12 · 3.0', 'Carburadores', 3.0, (302, 7500), (300, 5600), 7900, 900, (.76, .64, .66), 188, .13, None, 5, .22, 'v12_clasico', 1.0, 135000, 1962, 'Seis carburadores dobles en fila. Medio museo daría lo que fuera por uno.'),
	('v12_60tt', 'v12', 'Brennard', 'V12 6.0 Biturbo', 'V12 · 6.0', 'Biturbo', 6.0, (640, 5400), (960, (1700, 4800)), 6300, 600, (.86, .76, .72), 298, .30, (.38, .28), 8, .14, 'v12_biturbo', 1.05, 125000, 2018, 'El de las limusinas: no hace ruido, solo mueve montañas.'),
	('v12_65', 'v12', 'Tarvos', 'V12 6.5', 'V12 · 6.5', 'Atmosférico', 6.5, (790, 8700), (720, 6700), 9200, 900, (.84, .72, .64), 238, .20, None, 7, .06, 'v12_63', 1.0, 260000, 2019, 'Doce cilindros, casi ochocientos caballos y ni un turbo. El techo de la gama.'),
]


def curve(cv, rp, nm, rt, red, idle, turbo):
	"""Tabla de par que pasa por el par máximo y por la potencia máxima anunciados"""
	tp = cv * CV / rp; lim = red + 200
	if tp >= nm: raise SystemExit(f'par incoherente: {tp:.0f} Nm a {rp} rpm con un máximo de {nm}')
	if isinstance(rt, tuple):
		a, b = rt; c = [(idle, .34 * nm), (a * .62, .60 * nm), (a, nm), (b, .985 * nm)]
		if rp - b > 900: m = (b + rp) / 2; c.append((m, ((.985 * nm * b) * .35 + (tp * rp) * .65) / m * 1.015))
		c += [(rp, tp), (red, min(tp * rp / red * .93, tp * .97))]
	else:
		c = [(idle, .55 * nm), (max(idle + 300, rt * .42), .76 * nm), (rt * .72, .93 * nm), (rt, nm)]
		if rp - rt > 900: m = (rt + rp) / 2; c.append((m, (nm * rt * .32 + tp * rp * .68) / m * 1.01))
		c += [(rp, tp), (red, min(tp * rp / red * .95, tp * .97))]
	c.append((lim + 350, c[-1][1] * .72)); c = [[int(round(r / 10) * 10), int(round(t))] for r, t in c]
	assert all(c[i][0] < c[i + 1][0] for i in range(len(c) - 1)), c
	return c, lim


# --- Motores de serie ----------------------------------------------------------------------------------------------------------
def kind_of(t):
	e = t['engine']
	for k, v in (('Birrotor', 'rot'), ('6 cilindros bóxer', 'h6'), ('4 cilindros bóxer', 'h4'), ('H6', 'h6'), ('H4', 'h4'), ('W12', 'v12'), ('V12', 'v12'), ('V10', 'v10'), ('V8', 'v8'), ('V6', 'v6'), ('V4', 'v4'), ('8 cil', 'i8'), ('6 cil', 'i6'), ('5 cil', 'i5'), ('4 cil', 'i4'), ('3 cil', 'i3'), ('2 cil', 'i2')):
		if e.startswith(k): return v
	raise SystemExit('motor desconocido: ' + e)
CYL = dict(rot=2, h6=6, h4=4, v12=12, v10=10, v8=8, v6=6, v4=4, i8=8, i6=6, i5=5, i4=4, i3=3, i2=2)
def litres(t):
	q = t['engine'].split('·')[1].strip().split(' ')[0].replace(',', '.'); return float(q)
def stock(d):
	"""Medidas y peso aproximados del motor de fábrica, por arquitectura y cilindrada"""
	t = d['tech']; k = kind_of(t); n = CYL[k]; v = litres(t); a = t['aspiration']; tb = 'urbo' in a; di = 'iésel' in t['engine'] + a; carb = a.startswith('Carb'); comp = a == 'Compresor'; old = d['year'] < 1985
	s = 1.09 * (4 * v / 1000 / n / math.pi) ** (1 / 3)
	if k == 'rot': return [.48, .56, .52], 122
	if k[0] == 'i': L, W, H = n * s + .15, .52 + .05 * tb + .02 * v / n, .46 + 1.9 * s + .02 * di
	elif k[0] == 'v': L, W, H = n / 2 * s + .20, .50 + 1.6 * s + .06 * tb - .04 * (v / n > .6), .44 + 1.9 * s + .05 * carb + .08 * comp
	else: L, W, H = n / 2 * s + .25 + .03 * tb, .50 + 3.0 * s, .34 + 1.7 * s + .02 * tb
	kg = (38 + 14 * n + 14 * v + 12 * tb + 30 * comp) * (1.18 if old else 1) * (1.22 if di else 1) * (2.6 if v > 9 else 1)
	return [round(q, 3) for q in (L, W, H)], round(kg)


# --- Hueco -----------------------------------------------------------------------------------------------------------------------
def bay(d, p, st):
	v = d['visual']; ez = v['engine_z']; tr = d['track_half']; wb = d['wheelbase_rear_z'] - d['wheelbase_front_z']; belt = v['belt']; hy = p.get('hy') or belt - .22; pos = d['tech']['position']; zs = p['h'][1::2] if p.get('h') else None
	if ez < 0:
		z = (max(zs) - min(zs)) if zs else (v['glass_front'] - v['z_front']) - .22
		H = hy + .6 * (belt - hy) - .10
		if 'transversal' in pos: q = 'atravesado'; b = [2 * tr - .98, .62 * z + .08, H]
		elif d['drivetrain'] == 'FWD': q = 'delante'; b = [.50 * z + .05, 2 * tr - .66, H]
		else: q = 'delante'; b = [.72 * z - .10, 2 * tr - .66, H]
	elif pos == 'Trasero': q = 'detras'; b = [(p['bz'][1] - d['wheelbase_rear_z']) * .62, 2 * tr - .62, belt - .20]
	else: q = 'central'; b = [wb * .5 - .55, 2 * tr - .72, belt - .14]
	return q, [round(max(x, y * 1.06), 3) for x, y in zip(b, st)]


NO = {'Monoplaza': 'En un monoplaza el motor es parte del chasis: no admite otro', 'Monoplaza clásico': 'En un monoplaza el motor es parte del chasis: no admite otro',
	'Prototipo': 'En un prototipo el motor es parte del chasis: no admite otro', 'Camión de raid': 'Es un camión de nueve toneladas: ningún motor de coche puede con él'}


def main():
	cars = {}; P = json.load(open(R + '/data/panels.json'))
	for f in sorted(glob.glob(R + '/data/vehicles/*.json')):
		d = json.load(open(f)); i = d['id']
		if d['tech']['aspiration'] == 'Eléctrico': cars[i] = {'no': 'Es eléctrico: no tiene dónde poner la caja, el depósito ni el escape'}; continue
		st, kg = stock(d); q, b = bay(d, P.get(i, {}), st); cars[i] = dict(k=kind_of(d['tech']), size=st, kg=kg, at=q, bay=b)
		if d['category'] in NO: cars[i]['no'] = NO[d['category']]
	eng = {}
	for (i, k, maker, name, tech, asp, v, (cv, rp), (nm, rt), red, idle, size, kg, ie, tb, gears, shift, bank, tone, price, year, about) in E:
		c, lim = curve(cv, rp, nm, rt, red, idle, tb)
		assert os.path.exists(R + f'/assets/audio/{bank}.json'), bank
		eng[i] = dict(kind=k, maker=maker, name=name, tech=tech, asp=asp, litres=v, idle=idle, redline=red, limiter=lim, torque=c, inertia=ie, turbo=list(tb or (0, 0)), size=list(size), kg=kg, gears=gears, shift=shift, bank=bank, tone=tone, price=price, year=year, about=about)
	with open(R + '/data/motores.json', 'w') as f:
		f.write('{"engines":{\n' + ',\n'.join(json.dumps(i) + ':' + json.dumps(q, ensure_ascii=False, separators=(',', ':')) for i, q in eng.items()) + '\n},"cars":{\n' + ',\n'.join(json.dumps(i) + ':' + json.dumps(q, ensure_ascii=False, separators=(',', ':')) for i, q in cars.items()) + '\n}}\n')
	fit = {i: [e for e, q in eng.items() if 'no' not in c and all(a <= b + 1e-6 for a, b in zip(q['size'], c['bay']))] for i, c in cars.items()}
	near = {i: [e for e, q in eng.items() if 'no' not in c and e not in fit[i] and all(a <= b + .05 for a, b in zip(q['size'], c['bay']))] for i, c in cars.items()}
	print(len(eng), 'motores,', sum('no' not in c for c in cars.values()), 'coches que admiten cambio')
	for e in eng: print(f"{e:10} entra en {sum(e in q for q in fit.values()):3}, con obra en {sum(e in q for q in near.values()):3} más")
	if '-v' in sys.argv:
		for i, c in cars.items():
			if 'no' not in c: print(f"{i[:24]:24} {c['at'][:9]:9} {c['k']:4} {c['kg']:4} kg {c['size']} hueco {c['bay']}  {len(fit[i]):2}+{len(near[i]):2}  " + ' '.join(fit[i]) + ' | ' + ' '.join(near[i]))


if __name__ == '__main__': main()
