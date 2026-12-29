"""Fichas técnicas de las motos: datos.py + medidas del modelo (assets/car/moto/*.json) + banco de pruebas (medidas.json) -> data/bikes/<id>.json"""
import json, math, os
from datos import W, TY, curve
import gen_lite_motos as gm; from kit import A
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); RIDER = 78; rd = lambda v, n=3: round(float(v), n)
import glob, struct
def mats(i):
    """Materiales que tiene su modelo: el menú solo ofrece cambiar lo que se ve"""
    p = f'{R}/assets/car/moto/{i}.glb'
    if not os.path.exists(p): return []
    b = open(p, 'rb').read(); return sorted(m['name'] for m in json.loads(b[20:20 + struct.unpack('<I', b[12:16])[0]])['materials'])
F = R + '/tools/motos/medidas.json'; M = json.load(open(F)) if os.path.exists(F) else {}
for f in glob.glob(R + '/tools/motos/medidas_*.json'): M.update(json.load(open(f))); os.remove(f)      # lo que dejan los procesos del banco
if M: json.dump(M, open(F, 'w'), indent=1, sort_keys=True)
os.makedirs(R + '/data/bikes', exist_ok=True)
rep = [i for i in W if os.path.exists(f'{R}/data/vehicles/{i}.json')]      # motos y coches comparten carpeta de versiones ligeras: un nombre repetido pisaría la del coche
if rep: raise SystemExit(f'Ya hay un coche con ese nombre: {rep}')
for i, q in W.items():
    wb, rf, rr, wf_, wr_, rake, hy = q['g']; t = TY[q['ty']]; m = q['m'] + RIDER; p = f'{R}/assets/car/moto/{i}.json'
    g = json.load(open(p)) if os.path.exists(p) else dict(size=[.8, 1.15, wb + rf + rr], zf=-wb / 2 - rf, zr=wb / 2 + rr, eye=[0, 1.42, .0], lamp=[0, hy, -wb / 2], tail=[0, .85, wb / 2 + .1], dash=[0, hy + .1, -wb / 2 + .3, 40, .12, .07], seat=[.80, .15], grip=[.33, hy + .05, -.35], peg=[.2, .35, .2], belt=.8, colors={})
    # centro de gravedad con el piloto encima (su masa, a unos 0,35 m por encima del asiento)
    seat_y = g['seat'][0]; cg = (q['cg'] * .86 * q['m'] + (seat_y + .22) * RIDER) / m; wf = (q['wf'] * q['m'] + (.44 if q['cat'] in ('Moto superdeportiva', 'Moto de carreras') else .36) * RIDER) / m
    lean = math.radians(q['lean']); top = q['vmax'] / 3.6; n = q['n']
    tot_n = q['lim'] * .985 * math.pi / 30 * rr / (top * 1.02); tot_1 = q['red'] * math.pi / 30 * rr / (q['v1'] / 3.6); k = [1.0]
    if n > 1:
        e = 1.28; fr = [(j / (n - 1)) ** (1 / e) for j in range(n)]; k = [tot_1 * (tot_n / tot_1) ** f for f in fr]
    else: k = [tot_n]
    fd = rd(k[-1] / 1.32 if n > 1 else k[0], 3); ratios = [rd(v / fd) for v in k]
    tq = curve(q); mx = max(a[1] for a in tq); pre = lambda f: 9.81 / (2 * math.pi * f) ** 2; size = g['size']
    s = dict(id=i, kind='moto', manufacturer=q['brand'], model=q['model'], year=q['year'], category=q['cat'], price=q['price'], measured=M.get(i, dict(t_0_100=0, t_0_200=0, v_max=0, brake=0, lat_g=0, lap=0, index=0)), description=q['d'],
        tech=dict(engine=q['layout'], aspiration=q['asp'], position='Entre las piernas' if q['cat'] != 'Scooter' else 'Bajo el asiento', gearbox=('Variador' if q['cat'] == 'Scooter' else '1 marcha directa') if n == 1 else f'{n} marchas', drive='Cardan' if q.get('shaft') else 'Correa' if q.get('belt') else 'Cadena'),
        scene=f'res://assets/car/moto/{i}.glb', sound_bank=q['snd'], tone=q['tone'], drivetrain='RWD', awd_front_split=0, mass=m, curb=q['m'], weight_front=rd(wf), cg_height=rd(cg), dimensions=[rd(v) for v in size],
        wheelbase_front_z=rd(-wb / 2), wheelbase_rear_z=rd(wb / 2), track_half=.0, wheel_radius=rr, radius_front=rf, tyre_front=wf_, tyre_rear=wr_, wheel_y=rr, wheel_inertia=rd(.36 * (rr / .32) ** 3 * (wr_ / .18), 3),
        engine=dict(idle=q['idle'], redline=q['red'], limiter=q['lim'], inertia=rd(.010 + mx * 1.45e-4 + (.05 if q['cat'] == 'Moto custom' else 0) + (.012 if n == 1 else 0), 4), friction_base=rd(mx * .040, 1), friction_rpm=rd(mx * 1.05e-5, 6), torque=tq, turbo_share=0, turbo_lag=0),
        gearbox=dict(ratios=ratios, reverse=rd(ratios[0] * (2.4 if n > 1 else 6)), final=fd, shift_time=q['shift'], efficiency=.93 if not q.get('shaft') else .90, clutch_torque=rd(mx * 1.9, 0)), differential=dict(preload=0, power_lock=0, coast_lock=0),
        suspension=dict(freq_front=q['ff'], freq_rear=q['fr'], damp_bump=.45, damp_rebound=.75, travel=rd(max(q['tr'], pre(min(q['ff'], q['fr'])) * 1.9 + .03)), arb_front=0, arb_rear=0),
        brakes=dict(torque=round(q['brk'] * m * 9.81 * rr, 0), bias=.74 if q['cat'] not in ('Moto custom', 'Scooter') else .62, handbrake=round(.55 * m * 9.81 * rr * .5, 0)), aero=dict(cda=q['cda'], cla_front=q['cl'][0], cla_rear=q['cl'][1]),
        tyres=dict(compound=t[0], mu_long=t[1], mu_lat=rd(min(t[2], math.tan(lean) * .99)), grip_front=1, grip_rear=1, load_sens=t[3], slip_ratio_peak=rd(.105 * t[4] / 6.4), slip_angle_peak_deg=t[4], relax_long=.13, relax_lat=rd(.24 * t[4] / 6.4), temp_opt=t[5], temp_width=65, wear_rate=t[6]),
        steering=dict(lock_deg=34, wheel_turns_deg=68), moto=dict(lean_max=q['lean'], lean_rate=q['rate'], turn_min=q['turn'], launch=.76 if q['snd'] == 'm_2t' else .62 if q['cat'] in ('Moto superdeportiva', 'Moto de carreras', 'Moto naked', 'Supermoto') else .5, cvt=2.6 if q['cat'] == 'Scooter' else 1, wheelie_deg=0 if q['cat'] in ('Scooter', 'Moto custom', 'Moto de turismo', 'Moto clásica') else 38 if q['cat'] in ('Moto de campo', 'Supermoto') else 30),
        cameras=dict(cockpit=[rd(v) for v in g['eye']], hood=[0, rd(g['lamp'][1] + .16), rd(g['lamp'][2] - .06)], chase_dist=rd(size[2] * .9 + 1.55, 2), chase_height=1.62),
        visual=dict(gen=True, moto=True, mats=mats(i), hub_scale=1, lamp=[rd(v) for v in g['lamp']], tail=[rd(v) for v in g['tail']], column=[0, .42, .91], dash=[rd(v) for v in g['dash']], dash_type=g.get('dash_type', 'moto'), z_front=rd(g['zf']), z_rear=rd(g['zr']), belt=g['belt'], glass_front=-.45, glass_rear=.45, open=True, engine_z=0.0, colors=g.get('colors', {}),
            **{k_: g[k_] for k_ in ('piv', 'grip', 'peg', 'seat', 'mir', 'dash_node', 'rake', 'lean', 'knee', 'stand') if k_ in g}))
    s['visual']['helmet'] = 'cross' if q['cat'] in ('Moto de campo', 'Moto trail', 'Supermoto') else 'jet' if q['cat'] in ('Scooter', 'Moto custom', 'Moto clásica', 'Moto de media cilindrada') else 'integral'
    hb, hq = gm.rider(g); s['visual']['eye_head'] = [rd(v) for v in hb['Head'] + hq['Head'] @ A(0, .16, -.012)]; s['cameras']['cockpit'] = [rd(v) for v in hb['Head'] + hq['Head'] @ A(0, .135, -.10)]
    s['paint'] = g.get('paint', 0); json.dump(s, open(f'{R}/data/bikes/{i}.json', 'w'), ensure_ascii=False, indent=1)
print(len(W), 'motos')
