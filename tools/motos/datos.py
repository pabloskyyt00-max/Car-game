"""Las motos del juego: marca inventada, medidas del chasis (las usa el modelador) y física."""
import math
# neumáticos: nombre, mu largo, mu lateral, sens. carga, ángulo óptimo, temperatura, desgaste (iguales que en VehicleSpec.BIKE_TYRES)
TY = dict(calle=('Moto calle', 1.12, 1.10, .11, 6.4, 65, .8), sport=('Moto deportiva', 1.26, 1.26, .10, 5.8, 78, 1.0), slick=('Moto slick', 1.52, 1.56, .09, 5.2, 90, 1.7),
          mixto=('Moto mixta', 1.04, 1.00, .12, 7.4, 62, .8), tacos=('Moto tacos', .92, .86, .13, 9.0, 58, 1.2), custom=('Moto custom', 1.06, 1.00, .13, 7.0, 62, .6))
W = {}
def moto(i, **k): W[i] = k
# g: wb, radio del., radio tras., ancho del., ancho tras., lanzamiento, altura de tija; lean: grados; rate: rad/s; cv@, nm@; curva: forma
moto('hoshiro_ikazuchi', brand='Hoshiro', model='Ikazuchi 1000', year=2023, cat='Moto superdeportiva', price=19800, layout='4 cilindros en línea · 1.0', asp='Atmosférico', snd='m_i4', tone=1.0, m=201, wf=.52, cg=.60, idle=1300, red=14000, lim=14400, cv=(207, 13200), nm=(113, 11000), low=.60, v1=158, vmax=299, n=6, shift=.05,
     g=(1.42, .300, .322, .122, .196, 23.5, .86), lean=58, rate=2.9, ff=2.35, fr=2.45, tr=.125, brk=1.36, cda=.30, cl=(.03, .02), ty='sport', turn=3.4, chain=True,
     d='Cuatro cilindros que gritan hasta 14.000 vueltas y una parte ciclo de carreras con matrícula. Muy rápida para quien sabe esperar con el gas; implacable con quien no.')
moto('tarvos_folgore', brand='Tarvos', model='Folgore V4', year=2024, cat='Moto superdeportiva', price=27500, layout='V4 a 90° · 1.1', asp='Atmosférico', snd='m_v4', tone=1.0, m=197, wf=.53, cg=.61, idle=1250, red=14200, lim=14600, cv=(216, 13500), nm=(124, 10000), low=.66, v1=160, vmax=305, n=6, shift=.045,
     g=(1.46, .300, .328, .122, .204, 24.0, .87), lean=59, rate=2.7, ff=2.5, fr=2.6, tr=.12, brk=1.40, cda=.31, cl=(.09, .03), ty='sport', turn=3.6,
     d='Basculante monobrazo, alerones en el carenado y un V4 que empuja como si la recta fuese cuesta abajo. Bellísima, cara y nada paciente.')
moto('kessin_pfad', brand='Kessin', model='Pfad B12', year=2022, cat='Moto trail', price=18900, layout='2 cilindros bóxer · 1.25', asp='Atmosférico', snd='m_boxer', tone=1.0, m=249, wf=.50, cg=.66, idle=1050, red=9000, lim=9200, cv=(136, 7750), nm=(143, 6250), low=.80, v1=92, vmax=222, n=6, shift=.10,
     g=(1.525, .330, .330, .118, .168, 25.7, 1.02), lean=47, rate=2.1, ff=1.75, fr=1.8, tr=.20, brk=1.24, cda=.46, cl=(0, 0), ty='mixto', turn=3.2, shaft=True,
     d='Maletas, cardan y dos cilindros asomando a los lados. Cruza medio mapa sin cansarse y, cuando el asfalto se acaba, sigue.')
moto('dunmore_nomad', brand='Dunmore', model='Nomad 1870', year=2021, cat='Moto custom', price=22400, layout='V2 a 45° · 1.87', asp='Atmosférico', snd='m_v45', tone=1.0, m=318, wf=.47, cg=.52, idle=850, red=5500, lim=5800, cv=(94, 4900), nm=(158, 3000), low=.90, v1=78, vmax=184, n=6, shift=.20,
     g=(1.68, .330, .325, .132, .184, 30.0, .84), lean=36, rate=1.35, ff=1.75, fr=1.85, tr=.115, brk=1.00, cda=.56, cl=(0, 0), ty='custom', turn=3.8, belt=True,
     d='Un V2 enorme que late a ritmo de paseo. Larga, baja y pesada: roza las estriberas pronto y te recuerda que has venido a mirar el paisaje.')
moto('dunmore_ranchero', brand='Dunmore', model='Ranchero Bobber', year=2019, cat='Moto custom', price=14200, layout='V2 a 60° · 1.2', asp='Atmosférico', snd='m_v45', tone=1.18, m=252, wf=.48, cg=.50, idle=900, red=7000, lim=7300, cv=(82, 6100), nm=(108, 4300), low=.86, v1=82, vmax=182, n=5, shift=.18,
     g=(1.56, .335, .335, .130, .150, 28.0, .80), lean=39, rate=1.65, ff=1.8, fr=1.9, tr=.11, brk=1.02, cda=.50, cl=(0, 0), ty='custom', turn=3.5, belt=True,
     d='Un asiento, dos ruedas gordas y nada que sobre. Guardabarros recortados, manillar bajo y un par motor que sale desde el primer milímetro de puño.')
moto('brennard_merlin', brand='Brennard', model='Merlin 900', year=2022, cat='Moto naked', price=10900, layout='3 cilindros en línea · 0.9', asp='Atmosférico', snd='m_i3', tone=1.0, m=192, wf=.49, cg=.62, idle=1200, red=11000, lim=11400, cv=(119, 10000), nm=(93, 7000), low=.76, v1=108, vmax=234, n=6, shift=.08,
     g=(1.43, .300, .318, .120, .180, 24.5, .90), lean=53, rate=2.9, ff=2.1, fr=2.2, tr=.13, brk=1.30, cda=.42, cl=(0, 0), ty='sport', turn=2.9, chain=True,
     d='Tres cilindros con bajos de bicilíndrica y alta de tetracilíndrica. Manillar ancho, poco peso y un gusto por levantar la rueda delantera que hay que vigilar.')
moto('brennard_vanguard', brand='Brennard', model='Vanguard 650', year=1967, cat='Moto clásica', price=16500, layout='2 cilindros paralelos · 0.65', asp='Carburadores', snd='m_p2', tone=1.0, m=183, wf=.48, cg=.58, idle=950, red=7000, lim=7300, cv=(47, 6700), nm=(54, 5200), low=.72, v1=68, vmax=176, n=4, shift=.24,
     g=(1.40, .335, .325, .095, .108, 27.0, .86), lean=43, rate=2.1, ff=1.9, fr=2.2, tr=.10, brk=.86, cda=.44, cl=(0, 0), ty='calle', turn=2.9, chain=True,
     d='Cromados, depósito en gota y tambor delante. Vibra, gotea un poco de aceite y se conduce anticipando las frenadas: así se corría en los sesenta.')
moto('solenne_mouette', brand='Solenne', model='Mouette 125', year=2020, cat='Scooter', price=3400, layout='1 cilindro · 0.125', asp='Atmosférico', snd='m_scooter', tone=1.0, m=112, wf=.40, cg=.56, idle=1600, red=9000, lim=9300, cv=(12, 8000), nm=(11.4, 6000), low=.80, v1=106, vmax=106, n=1, shift=.3,
     g=(1.30, .225, .225, .100, .105, 25.5, .86), lean=40, rate=2.5, ff=2.1, fr=2.3, tr=.085, brk=1.00, cda=.44, cl=(0, 0), ty='calle', turn=2.0,
     d='El escúter de ir a por el pan: chapa redonda, ruedas pequeñas y variador. No corre nada, aparca en cualquier hueco y le cae bien a todo el mundo.')
moto('haneul_jebi', brand='Haneul', model='Jebi 550', year=2023, cat='Scooter', price=11800, layout='2 cilindros paralelos · 0.55', asp='Atmosférico', snd='m_p2', tone=1.22, m=214, wf=.47, cg=.55, idle=1300, red=8000, lim=8300, cv=(48, 7500), nm=(56, 5250), low=.84, v1=168, vmax=168, n=1, shift=.2,
     g=(1.575, .280, .275, .120, .160, 26.0, .90), lean=45, rate=2.1, ff=1.9, fr=2.0, tr=.115, brk=1.18, cda=.45, cl=(0, 0), ty='calle', turn=2.8, belt=True,
     d='Megaescúter afilado como un avión de papel. Caben dos cascos bajo el asiento, protege del viento y en ciudad sale de los semáforos por delante de casi todos.')
moto('norrland_vild', brand='Norrland', model='Vild 450', year=2024, cat='Moto de campo', price=9900, layout='1 cilindro · 0.45', asp='Atmosférico', snd='m_mono', tone=1.0, m=111, wf=.48, cg=.70, idle=1800, red=11200, lim=11600, cv=(57, 9500), nm=(48, 7500), low=.74, v1=62, vmax=146, n=5, shift=.09,
     g=(1.48, .345, .325, .090, .122, 26.5, 1.06), lean=48, rate=3.0, ff=1.45, fr=1.5, tr=.30, brk=1.10, cda=.44, cl=(0, 0), ty='tacos', turn=2.4, chain=True,
     d='Treinta centímetros de suspensión, tacos y poco más de cien kilos. En tierra vuela; en asfalto las ruedas cantan y pide paciencia.')
moto('arrizu_chispa', brand='Arrizu', model='Chispa 690', year=2022, cat='Supermoto', price=11600, layout='1 cilindro · 0.69', asp='Atmosférico', snd='m_mono', tone=.84, m=151, wf=.48, cg=.68, idle=1600, red=9000, lim=9400, cv=(75, 8000), nm=(74, 6500), low=.80, v1=84, vmax=194, n=6, shift=.08,
     g=(1.47, .300, .312, .120, .160, 26.2, 1.00), lean=52, rate=3.4, ff=1.7, fr=1.8, tr=.23, brk=1.28, cda=.44, cl=(0, 0), ty='sport', turn=2.4, chain=True,
     d='Una moto de campo con ruedas de calle: altísima, ligera y descarada. En una carretera de curvas cerradas humilla a máquinas con el triple de potencia.')
moto('baiyan_shandian', brand='Baiyan', model='Shandian E', year=2024, cat='Moto eléctrica', price=21900, layout='Motor eléctrico · 21 kWh', asp='Eléctrico', snd='electrico_agudo', tone=1.0, m=231, wf=.50, cg=.56, idle=300, red=12000, lim=12400, cv=(150, 6500), nm=(205, 1000), low=1.0, v1=214, vmax=214, n=1, shift=.05,
     g=(1.45, .300, .322, .122, .186, 24.5, .90), lean=52, rate=2.4, ff=2.2, fr=2.3, tr=.125, brk=1.30, cda=.41, cl=(0, 0), ty='sport', turn=3.0, belt=True,
     d='Sin embrague, sin marchas y sin ruido: solo un zumbido y los brazos estirándose. Todo el par está ahí desde parado, así que el puño se trata con respeto.')
moto('moravik_zavod', brand='Moravik', model='Závod 250', year=1989, cat='Moto de carreras', price=38000, layout='V2 de dos tiempos · 0.25', asp='Carburadores', snd='m_2t', tone=1.0, m=102, wf=.52, cg=.57, idle=2200, red=13000, lim=13400, cv=(90, 12400), nm=(52, 11800), low=.34, v1=118, vmax=258, n=6, shift=.06,
     g=(1.34, .298, .308, .115, .165, 22.5, .80), lean=60, rate=3.6, ff=2.5, fr=2.6, tr=.115, brk=1.40, cda=.26, cl=(0, 0), ty='slick', turn=3.4, chain=True,
     d='Dos tiempos de Gran Premio de finales de los ochenta: por debajo de 9.000 vueltas no hay nadie y por encima todo ocurre a la vez. Cien kilos de nervio.')
moto('tarvos_gp27', brand='Tarvos', model='GP-27', year=2027, cat='Moto de carreras', price=240000, layout='V4 a 90° · 1.0', asp='Atmosférico', snd='m_v4', tone=1.16, m=158, wf=.53, cg=.60, idle=2500, red=17500, lim=18000, cv=(285, 17000), nm=(126, 13500), low=.58, v1=170, vmax=352, n=6, shift=.02,
     g=(1.44, .300, .334, .130, .210, 23.0, .86), lean=63, rate=3.1, ff=2.8, fr=2.9, tr=.12, brk=1.52, cda=.27, cl=(.22, .10), ty='slick', turn=4.2, chain=True,
     d='Prototipo puro: carbono, alerones por todas partes, caja sin interrupción y casi dos caballos por kilo. Lo más rápido que hay sobre dos ruedas.')
moto('kessin_reise', brand='Kessin', model='Reise 1700', year=2023, cat='Moto de turismo', price=28900, layout='6 cilindros en línea · 1.65', asp='Atmosférico', snd='m_i6', tone=1.0, m=343, wf=.50, cg=.57, idle=900, red=8300, lim=8600, cv=(160, 6750), nm=(180, 5250), low=.84, v1=96, vmax=228, n=6, shift=.10,
     g=(1.66, .300, .325, .122, .190, 27.8, .96), lean=44, rate=1.6, ff=1.75, fr=1.85, tr=.13, brk=1.20, cda=.50, cl=(0, 0), ty='calle', turn=3.6, shaft=True,
     d='Seis cilindros, dos maletas, baúl, pantalla y asiento de sofá. Pesa como dos motos normales y aun así, lanzada, traza con una dulzura que nadie espera.')
moto('edelhorn_zorn', brand='Edelhorn', model='Zorn 1300', year=2023, cat='Moto naked', price=19200, layout='V2 a 75° · 1.3', asp='Atmosférico', snd='m_v75', tone=1.0, m=194, wf=.50, cg=.62, idle=1300, red=10300, lim=10700, cv=(182, 9600), nm=(141, 8000), low=.72, v1=112, vmax=272, n=6, shift=.06,
     g=(1.495, .300, .325, .122, .198, 25.0, .93), lean=55, rate=2.7, ff=2.3, fr=2.4, tr=.13, brk=1.36, cda=.41, cl=(0, 0), ty='sport', turn=3.2, chain=True,
     d='Una superdeportiva a la que le han arrancado el carenado y los modales. Dos pistones como cubos, un manillar ancho y muy mal genio.')


def curve(q):
    """Curva de par en rpm: sube desde ralentí (low = fracción del máximo a un tercio de vueltas), pasa por el par máximo y cae hasta dar la potencia pedida."""
    cv, rp = q['cv']; nm, rt = q['nm']; tp = cv * 735.5 / (rp * math.pi / 30)
    if q['asp'] == 'Eléctrico':      # par constante y luego potencia constante
        k = cv * 735.5 / (math.pi / 30); r0 = k / nm; return [[300, nm], [r0 * .6, nm], [r0, nm * .985]] + [[r, k / r * f] for r, f in ((r0 * 1.3, 1), (r0 * 1.7, 1), (r0 * 2.1, .97), (q['red'], .90), (q['lim'] + 200, .70)) if r > r0]
    L = q['low']; r1 = q['red'] * .34; P = [[q['idle'] * .9, nm * L * .72], [r1, nm * L]]
    if r1 * 1.45 < rt: P.append([(r1 + rt) / 2, nm * (L + (1 - L) * (.62 if L > .4 else .40))])
    P += [[rt, nm], [(rt + rp) / 2, max(tp, (nm + tp) / 2 * 1.01)], [rp, tp]]
    if q['red'] > rp * 1.01: P.append([q['red'], tp * rp / q['red'] * .965])
    P.append([q['lim'] + 250, tp * .80]); return [[round(a), round(b, 1)] for a, b in P]
