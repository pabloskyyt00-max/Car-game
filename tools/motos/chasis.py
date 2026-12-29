"""Lo que comparten todas las motos: geometría de dirección, horquilla, basculante, manillares, motores, escapes, luces."""
from kit import *; from kit import _n


class B:
    def __init__(s, id, wb, rf, rr, wf, wr, rake, hy, off=.055, lo=.030, fx=.100, piv=(.42, .15), **k):
        s.id = id; s.o = Out(); s.k = k; s.wb = wb; s.fz, s.rz = -wb / 2, wb / 2; s.rf, s.rr, s.wf, s.wr = rf, rr, wf, wr; s.fx = fx; a = np.radians(rake); s.a = a; s.hy = hy
        s.dd = A(0, -np.cos(a), -np.sin(a)); s.pf = A(0, np.sin(a), -np.cos(a)); s.F = A(0, rf, s.fz); s.R = A(0, rr, s.rz); s.A0 = s.F - off * s.pf; s.lo = lo; s.H = s.ax(hy); s.SP = A(0, *piv)
        s.piv = {'Fork': s.H, 'ForkLow': s.F, 'Swing': s.SP}; s.meta = dict(colors={}); s.uv2 = {}; s.grip = None; s.lamp = (0, hy, s.fz); s.tail = (0, .9, s.rz)
    def ax(s, y): return s.A0 - s.dd * ((y - s.A0[1]) / np.cos(s.a))      # punto del eje de dirección a esa altura
    def leg(s, y, x=None): return s.ax(y) + s.pf * s.lo + [s.fx if x is None else x, 0, 0]

    # --- Delante
    def fork(s, kind='usd', top=.09, split=.26, r1=.0275, r2=.0215, up=GOLD, low=BL, inner=CH, clamp=BL, gaiter=False, radial=True, cal=BRK, disc=.160, both=True, wave=0, guard=False):
        o = s.o; T = s.hy + top; ys = s.rf + split; e = s.leg(s.rf + .02); foot = A(s.fx, s.rf, s.fz)
        if kind == 'usd':
            rod(o, s.leg(ys), s.leg(T), r1, up, 'Fork', m=20); turn(o, [(0, r1 + .003), (.018, r1 + .003), (.022, r2 + .002)], s.leg(ys), s.dd, BL, 'Fork', 20, True); rod(o, s.leg(s.rf + .05), s.leg(ys + .05), r2, inner, 'ForkLow', m=18)
            sweep(o, [s.leg(s.rf + .10), s.leg(s.rf + .045), foot + [-.004, .0, .0]], [.024, .027, .025], [.024, .030, .034], low, 'ForkLow', n=14, up=(0, 0, 1))
        else:
            rod(o, s.leg(ys - .06), s.leg(T), r2, inner, 'Fork', m=18); sweep(o, [s.leg(ys), s.leg(s.rf + .12), foot + [0, .03, .0], foot], [r1, r1 * 1.02, r1, r1 * .9], [r1, r1 * 1.05, r1 * 1.15, r1 * 1.15], low, 'ForkLow', n=18, up=(0, 0, 1)); turn(o, [(-.006, r1 + .001), (.004, r1 + .004), (.016, r1 + .003), (.018, r2)], s.leg(ys), -s.dd, BL, 'ForkLow', 20, True)
            if gaiter:
                n = 9; p = [(0, r1 + .002)] + [(i * .017 + .008, r1 + (.012 if i % 2 else .003)) for i in range(n)] + [(n * .017 + .01, r2 + .004)]; turn(o, p, s.leg(ys), -s.dd, BL, 'ForkLow', 22, True, .2)
        turn(o, [(0, r1 * .5), (.006, r1 * .5), (.006, r1 * .95), (-.004, r1 * .98)][::-1], s.leg(T), -s.dd, GOLD if kind == 'usd' else CH, 'Fork', 18, True); rod(o, (-s.fx - .03, s.rf, s.fz), (s.fx + .03, s.rf, s.fz), .012, HW, 'ForkLow', False)
        for y, h in ((T - .030, .012), (s.hy - .11, .017)):      # tijas
            c = s.leg(y); q = s.ax(y); w = s.fx; m = np.stack([A(1, 0, 0), -s.dd, -s.pf]); oo = Out(); solid(oo, 'Body', lambda P: smax(smin(np.hypot(np.abs(P[:, 0]) - w, P[:, 2] + s.lo) - r1 - .013, smax(np.abs(P[:, 0]) - w, np.abs(P[:, 2] + s.lo * .4) - .030, .01), .02), np.abs(P[:, 1]) - h, .004), [-w - .06, -h - .01, -.09], [w + .06, h + .01, .06], .0085, clamp, relax=1)
            for mt in oo.d['Body']: V, N, U, TT_ = oo.get('Body', mt); o.add('Fork', mt, V @ m + q, N @ m, TT_)
        rod(o, s.ax(s.hy - .12), s.ax(T), .020, HW, 'Fork', False); turn(o, [(0, .017), (.008, .017), (.012, .010), (.012, 0)], s.ax(T - .02), -s.dd, HW, 'Fork', 18)
        s.disc_f(disc, both, wave, cal, radial)
    def disc_f(s, r, both, wave, cal, radial): 
        xd = s.fx - .032; brake(s.o, 'DiscF', r, xd, wave=wave, both=both, carrier=s.k.get('carrier', BL)); s.xd = xd; o = Out(); caliper(o, 'k', (0, 0, 0), 0, 0, mat=cal)
        a = 118 if radial else 150      # detrás de la barra
        for x in ((1, -1) if both else (1,)):
            for m in o.d['k']:
                V, N, U, T = o.get('k', m); 
                if len(V) == 0: continue
                k = V[:, 0] > -9; V, N, T = V[:len(V) // 2], N[:len(N) // 2], T[:len(T) // 2]; q = np.radians(a - 0); M = np.array([[1, 0, 0], [0, np.cos(q), np.sin(q)], [0, -np.sin(q), np.cos(q)]]); W = (V - [0, .128, 0] + [0, r * .86, 0]) @ M
                s.o.add('ForkLow', m, W * [x, 1, 1] + s.F + [x * xd, 0, 0], N @ M * [x, 1, 1], T)
    def fender_f(s, mat=PT, a0=-28, a1=118, gap=.016, w=1.22, tail=.05, node='ForkLow', t=.004, drop=.034, high=None, nv=11):
        """Guardabarros pegado a la rueda (o alto, de campo, colgado de la tija)."""
        n = 26; an = np.radians(np.linspace(a0, a1, n)); v = np.linspace(-1, 1, nv); W = s.wf / 2 * w; P = np.zeros((n, nv, 3)); tp = np.minimum(1, .62 + 1.6 * np.minimum(np.linspace(0, 1, n), 1 - np.linspace(0, 1, n) + .05))
        for i, q in enumerate(an): r = s.rf + gap - drop * np.abs(v) ** 2.6; P[i, :, 0] = W * v * tp[i]; P[i, :, 1] = r * np.cos(q); P[i, :, 2] = -r * np.sin(-q) if False else r * np.sin(q)
        V = P + s.F; N = _nn(P, up=P * [0, 1, 1]); _shell(s.o, node, V, N, mat, t); x = W * .8
        rod(s.o, (x, s.rf + s.rf * .80, s.fz + .10), s.leg(s.rf + .16) + [-.01, 0, 0], .008, BL, node)
    def fender_high(s, mat=PT, l=.62, w=.075, up=.10, z0=None, tip=.03):
        c = s.ax(s.hy - .15); z = c[2] - .02; pts = [(0, c[1] + .012 + up * .0, z + .20), (0, c[1] + .02, z), (0, c[1] + .005, z - l * .45), (0, c[1] - .07 + tip, z - l * .82), (0, c[1] - .125 + tip, z - l)]; p = spl(np.array(pts), np.linspace(0, 1, 24)); v = np.linspace(-1, 1, 11); ww = np.interp(np.linspace(0, 1, 24), [0, .2, .6, .9, 1], [w * .6, w, w * 1.05, w * .7, w * .3]); P = p[:, None] + np.stack([v[None] * ww[:, None], -.030 * np.abs(v)[None] ** 2.2 * np.ones((24, 1)), np.zeros((24, 11))], -1); _shell(s.o, 'Fork', P, _nn(P, up=np.tile([0, 1., 0], (24, 11, 1))), mat, .004)
    def wheel_f(s, f): f(s.o, 'RimF', s.rf - s.k.get('hf', s.wf * .62), s.wf); tyre(s.o, 'TyreF', s.rf, s.wf, s.rf - s.k.get('hf', s.wf * .62), s.k.get('knob', 0), s.k.get('crown', .62))
    def wheel_r(s, f): f(s.o, 'RimR', s.rr - s.k.get('hr', s.wr * .50), s.wr); tyre(s.o, 'TyreR', s.rr, s.wr, s.rr - s.k.get('hr', s.wr * .50), int(s.k.get('knob', 0) * .92), s.k.get('crown', .62))

    # --- Detrás
    def swing(s, kind='double', w=None, h=.030, mat=BL, brace=0, shock='mono', disc=.110, chain=True, belt=False, shaft=False, cal=BRK, spring=BRK):
        o = s.o; x = w or s.wr / 2 + .035; R = s.R; S = s.SP; mid = (S + R) / 2; rod(o, S - [x, 0, 0], S + [x, 0, 0], .028, mat, 'Swing', False)
        if kind == 'double':
            sweep(o, [S + [x * .72, .0, 0], mid + [x, .012 + brace * .3, 0], R + [x, .0, -.02], R + [x, 0, .045]], [.018, .017, .016, .012], [h, h * 1.15, h * .95, h * .7], mat, 'Swing', n=26); block(o, R + [x, 0, 0], (.017, .024, .036), .006, HW, 0, 'Swing', True)
            if brace: rod(o, S + [x * .8, .035, .07], mid + [x, brace, .03], .013, mat, 'Swing'); rod(o, mid + [x, brace, .03], R + [x, .02, -.05], .013, mat, 'Swing')
            block(o, S + [0, .0, .075], (x * .85, h * .8, .02), .01, mat, 0, 'Swing')
        elif kind == 'single':
            sweep(o, [S + [-x * .5, .0, 0], S + [-x * .95, .02, .13], mid + [-x * 1.02, .025, .05], R + [-x * .92, .01, -.06], R + [-x * .80, 0, .02]], [.045, .030, .026, .034, .040], [h * 1.3, h * 1.7, h * 1.5, h * 1.7, h * 1.6], mat, 'Swing', False, n=30); turn(o, [(-.03, .062), (.03, .062), (.04, .05), (.04, 0)], R + [-x * .75, 0, 0], (-1, 0, 0), mat, 'Swing', 30); block(o, S + [0, .0, .06], (x * .7, h, .025), .012, mat, 0, 'Swing')
        if shaft: sweep(o, [S + [-x, 0, -.02], mid + [-x, 0, 0], R + [-x * .95, 0, 0]], [.040, .036, .045], [.040, .038, .06], mat, 'Swing', False); turn(o, [(-.045, .075), (.02, .082), (.045, .055), (.05, 0)], R + [-x * .72, 0, 0], (-1, 0, 0), mat, 'Swing', 30)
        if shock == 'mono':
            a = S + [0, .035, .11]; b = a + [0, .23, -.075]; rod(o, a, b, .012, HW, 'Body', False); spring_(o, a + (b - a) * .15, a + (b - a) * .82, .032, .0062, 6, spring); turn(o, [(0, .024), (.05, .024), (.05, .012)], b, a - b, BL, 'Body', 16)
        elif shock == 'twin':
            a = R + [x + .032, .035, -.045]; b = A(x + .032, s.k.get('shock_y', .70), s.rz - s.k.get('shock_dz', .16)); rod(o, a, b, .010, HW, 'Body'); spring_(o, a + (b - a) * .12, a + (b - a) * .80, .026, .0050, 9, spring, True); turn(o, [(0, .020), (.06, .020), (.06, .010)], b, a - b, CH, 'Body', 16, True)
        s.disc_r(disc, x, cal)
        if chain or belt:
            q = -x * .82; t0 = S + [q, .02, -.09]; rs, rf_ = (.108 if chain else .125), .034; d = R + [q, 0, 0] - t0; u = _n(d); nrm = A(0, -u[2], u[1]); nrm = nrm if nrm[1] > 0 else -nrm
            for g in (1, -1): sweep(o, [t0 + nrm * rf_ * g, R + [q, 0, 0] + nrm * rs * g], .008 if chain else .012, .0075 if chain else .003, HW if chain else BL, 'Swing', False, n=2, e=6, m=8)
            if chain: chain_links(o, t0 + nrm * rf_, R + [q, 0, 0] + nrm * rs); chain_links(o, t0 - nrm * rf_, R + [q, 0, 0] - nrm * rs)
            cut(o, 'RimR', GOLD if chain else BL, .045, rs + .004, [lambda y, z: -(np.hypot(y, z) - rs - .003 * np.sign(np.sin(42 * np.arctan2(z, y)))), lambda y, z: np.where(np.hypot(y, z) > rs * .84, 1., np.where(np.hypot(y, z) < .055, 1., np.abs((np.arctan2(z, y) % (np.pi / 3)) - np.pi / 6) * -np.hypot(y, z) + .013 + .0))] if False else [lambda y, z: -(np.hypot(y, z) - rs - .003 * np.sin(42 * np.arctan2(z, y)))], q, .006, n=252, nr=6)
            sweep(o, [t0 + nrm * (rf_ + .022) + u * .05, t0 + nrm * (rf_ + .030) + u * .22, R + [q, 0, 0] + nrm * (rs + .022) - u * .10, R + [q, 0, 0] + nrm * (rs + .012)], .014, .003, BL, 'Swing', False, n=16, e=5)
    def disc_r(s, r, x, cal):
        if not r: return
        xd = x * .62; brake(s.o, 'DiscR', r, xd, both=False, holes=24, carrier=s.k.get('carrier', BL)); o = Out(); block(o, (0, 0, 0), (.022, .022, .040), .008, cal); q = np.radians(-62); M = np.array([[1, 0, 0], [0, np.cos(q), np.sin(q)], [0, -np.sin(q), np.cos(q)]])
        for m in o.d['Body']: V, N, U, T = o.get('Body', m); s.o.add('Swing', m, (V + [xd, r * .92, 0]) @ M + s.R, N @ M, T)
    def hugger(s, mat=BL, a0=-75, a1=35, gap=.014, w=1.1):
        n = 20; an = np.radians(np.linspace(a0, a1, n)); v = np.linspace(-1, 1, 11); W = s.wr / 2 * w; r = s.rr + gap - .030 * np.abs(v) ** 2.6; P = np.stack([np.tile(W * v, (n, 1)), np.cos(an)[:, None] * r, np.sin(an)[:, None] * r], -1); _shell(s.o, 'Swing', P + s.R, _nn(P, up=P * [0, 1, 1]), mat, .004)
    def fender_r(s, mat=PT, a0=-70, a1=92, gap=.050, w=1.18, node='Body', drop=.055, flare=0):
        n = 34; an = np.radians(np.linspace(a0, a1, n)); v = np.linspace(-1, 1, 15); W = s.wr / 2 * w; P = np.zeros((n, 15, 3)); tp = np.minimum(1, .75 + np.minimum(np.linspace(0, 1, n), 1 - np.linspace(0, 1, n)) * 2.2)
        for i, q in enumerate(an): r = s.rr + gap + flare * np.linspace(0, 1, n)[i] ** 2 - drop * np.abs(v) ** 2.6; P[i] = np.stack([W * v * tp[i], np.cos(q) * r, np.sin(q) * r], -1)
        _shell(s.o, node, P + s.R, _nn(P, up=P * [0, 1, 1]), mat, .005)

    # --- Mandos
    def bars(s, kind='clip', w=.32, rise=.0, back=.06, drop=.02, y=None, r=.011, mat=BL, mirrors='bar', lever=True, bigr=False, guards=None):
        o = s.o; T = s.ax(s.hy + .09); n = 'Fork'
        if kind == 'clip':
            a = s.leg(y or s.hy + .05); g0 = a + [.022, 0, -.0]; g1 = A(w, g0[1] - drop, g0[2] + back); rod(o, a, g1, r, mat, n); turn(o, [(-.014, .034), (.014, .034), (.016, .030)], a, s.dd, mat, n, 20, True); G0 = g0 + (g1 - g0) * .42; G1 = g1
        else:
            c = T + s.pf * (-.01); y1 = c[1] + rise; p = [(0, c[1] + .012, c[2]), (.075, c[1] + .014, c[2]), (.13, c[1] + .014 + (rise - .014) * .55, c[2] - .003), (.20, y1, c[2] + back * .15), (w - .10, y1 - drop * .5, c[2] + back * .62), (w, y1 - drop, c[2] + back)]
            q = tube(o, p, r, mat, n, n=40); G0 = A(w - .125, y1 - drop * .45, c[2] + back * .55); G1 = A(*p[-1])
            for x in (.035,): block(o, (x, c[1] + .010, c[2]), (.013, .026, .018), .006, HW, 0, n, True)
            if bigr: rod(o, p[2], (0, p[2][1] + .0, p[2][2]), .007, mat, n)
        d = _n(G1 - G0); G0 = G1 - d * .118; turn(o, [(0, .012), (0, .019), (.004, .019), (.006, .0155), (.104, .0155), (.106, .0175), (.112, .0175), (.114, .012), (.114, 0)], G0, d, BL, n, 16, True); turn(o, [(0, .011), (.012, .013), (.026, .012), (.028, 0)], G1, d, HW, n, 14, True)
        for i in range(7): turn(o, [(0, .0155), (.002, .0166), (.005, .0166), (.007, .0155)], G0 + d * (.016 + .0125 * i), d, BL, n, 14, True)
        block(o, G0 - d * .022, (.022, .017, .018), .007, BL, 0, n, True); s.grip = G0 + d * .055; f = A(0, -.35, -1); f = _n(f - d * (f @ d))
        if lever: tube(o, [G0 - d * .02 + f * .030, G0 + d * .02 + f * .062, G1 + f * .058 - d * .012], .0055, HW if not s.k.get('blacklev') else BL, n, n=14, m=8); block(o, G0 - d * .024 + f * .024, (.020, .012, .022), .006, BL, 0, n, True); turn(o, [(0, .018), (.026, .018), (.029, .014), (.029, 0)], G0 - d * .032 + f * .012 + [0, .018, 0], (0, 1, 0), BL, n, 16, True)
        if mirrors == 'bar': b = G0 - d * .02; m = b + [.075, .150, .02]; tube(o, [b, b + [.02, .08, -.005], m], .005, BL, n, n=12, m=8); s.mirror(m, n)
        elif mirrors == 'round': b = G0 - d * .02; m = b + [.07, .165, .01]; tube(o, [b, b + [.02, .09, -.005], m], .005, CH, n, n=12, m=8); s.mirror(m, n, True)
        elif mirrors == 'end': m = G1 + d * .02 + [.01, .055, .0]; tube(o, [G1, m], .006, BL, n, n=6); s.mirror(m + [.0, .012, 0], n, True, .038)
        if guards: 
            c = G0 + d * .05 + f * .085; q = [[c + [-.09, .045, .055], c + [.02, .055, -.004], c + [.085, .040, .055]], [c + [-.095, 0, .050], c + [.02, 0, -.018], c + [.095, 0, .055]], [c + [-.08, -.045, .055], c + [.02, -.050, -.002], c + [.08, -.04, .06]]]; panel(o, q, guards, 8, 16, .005, n, out_dir=(0, 0, -1)); rod(o, G1, G1 + f * .055 + [.02, 0, .0], .006, BL, n)
    def mirror(s, m, node='Fork', rnd=False, r=.048, sx=.072, sy=.040):
        o = s.o; m = A(*m)
        if rnd: turn(o, [(-.016, 0), (-.016, r * .7), (-.004, r), (.004, r)], m, (0, 0, 1), CH if r > .04 else BL, node, 24, True); turn(o, [(.004, 0), (.004, r * .94)], m, (0, 0, 1), MIR, node, 24, True)
        else: block(o, m, (sx, sy, .013), .012, BL, -8, node, True); block(o, m + [0, .001, .0128], (sx * .92, sy * .88, .002), .0018, MIR, -8, node, True)
        s.meta.setdefault('mir', [float(v) for v in m])
    def dash(s, c, w=.075, h=.045, rx=-38, node='Fork', kind='tft'):
        o = s.o; c = A(*c); q = np.radians(rx); nrm = A(0, np.cos(q), -np.sin(q)) if False else A(0, np.sin(-q), np.cos(q)); 
        if kind == 'tft': block(o, c, (w, h, .012), .009, BL, rx, node); block(o, c + nrm * .0125, (w * .9, h * .84, .0015), .0012, DSH, rx, node)
        else:
            for x in ((-w * .62, w * .62) if kind == 'duo' else (0,)): r = h; turn(o, [(-.055, r * .55), (-.04, r * .95), (.004, r), (.008, r * .97), (.006, r * .88)], c + [x, 0, 0], nrm, CH, node, 26); turn(o, [(.002, 0), (.002, r * .9)], c + [x, 0, 0], nrm, DSH, node, 26)
        s.meta['dash'] = [float(v) for v in c + nrm * .016] + [float(90 + rx) if False else float(-rx), float(w * 1.7), float(h * 1.6)]; s.meta['dash_node'] = node; s.meta['dash_kind'] = dict(tft='moto', uno='moto1', duo='moto2')[kind]
    def lamp_round(s, c, r=.085, mat=CH, node='Fork', d=.10, ring=CH):
        o = s.o; c = A(*c); turn(o, [(-d, 0), (-d * .95, r * .35), (-d * .7, r * .74), (-d * .3, r * .96), (0, r)], c, (0, 0, -1), mat, node, 34); turn(o, [(0, r), (.010, r * 1.02), (.014, r * .97), (.010, r * .92)], c, (0, 0, -1), ring, node, 34, crease=.2); turn(o, [(-.004, r * .92), (-.020, r * .6), (-.03, r * .22), (-.03, 0)], c, (0, 0, -1), CH, node, 30); turn(o, [(-.012, r * .30), (.0, r * .28), (.006, 0)], c, (0, 0, -1), HL, node, 20); turn(o, [(.010, r * .93), (.022, r * .55), (.026, 0)], c, (0, 0, -1), 'Lens', node, 30); s.lamp = c
    def blinkers(s, f, r, node='Fork', rnd=False, x=.03):
        for c, nd, sg in ((f, node, -1), (r, 'Body', 1)):
            c = A(*c); rod(s.o, c - [x + .05, 0, 0], c, .006, BL, nd)
            if rnd: turn(s.o, [(-.03, 0), (-.026, .016), (-.004, .026), (.004, .026)], c, (0, 0, sg), CH, nd, 18, True); turn(s.o, [(.004, .025), (.012, .016), (.014, 0)], c, (0, 0, sg), SG, nd, 18, True)
            else: sweep(s.o, [c - [.012, 0, 0], c + [.028, .002, sg * .004], c + [.055, .004, sg * .012]], [.012, .012, .006], [.009, .009, .005], SG, nd, n=8, e=3)
    def plate(s, c, rx=22, hw=.10, hh=.065, bracket=None):
        c = A(*c); q = np.radians(rx); u = A(0, np.cos(q), np.sin(q) * -1); n = A(0, np.sin(q), np.cos(q)); V = [c + [sx * hw, 0, 0] + u * sy * hh for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; s.o.add('Body', PL, np.array(V), np.tile(n, (4, 1)), [[0, 1, 2], [0, 2, 3]], [[0, 1], [1, 1], [1, 0], [0, 0]]); s.o.add('Body', BL, np.array(V) - n * .003, np.tile(-n, (4, 1)), [[0, 1, 2], [0, 2, 3]])
        if bracket: a, b = bracket; panel(s.o, [[A(.0, 0, 0) + a, A(.045, -.004, 0) + a], [A(0, 0, 0) + (A(*a) + b) / 2, A(.05, -.004, 0) + (A(*a) + b) / 2], [A(0, 0, 0) + c + u * hh * .95 - n * .012, A(.06, 0, 0) + c + u * hh * .95 - n * .012], [A(0, 0, 0) + c + u * hh * .2 - n * .014, A(.05, 0, 0) + c + u * hh * .2 - n * .014]], BL, 14, 5, .006, out_dir=(0, .6, .8))
    def pegs(s, p, w=.115, x0=None, mat=BL, plate=True, rear=None, rh=.32):
        p = A(*p); x0 = x0 or p[0] - .07; tube(s.o, [(x0, p[1], p[2]), (p[0] + .035, p[1], p[2])], .0115, HW, n=6); [turn(s.o, [(0, .0115), (.002, .014), (.006, .014), (.008, .0115)], (x0 + .025 + i * .013, p[1], p[2]), (1, 0, 0), mat, n=10, mirror=True) for i in range(6)]
        if plate: panel(s.o, [[(x0 - .006, p[1] + .13, p[2] - .035), (x0 - .006, p[1] + .13, p[2] + .02)], [(x0, p[1] + .05, p[2] - .03), (x0, p[1] + .05, p[2] + .035)], [(x0, p[1] - .03, p[2] - .02), (x0, p[1] - .03, p[2] + .025)]], mat, 8, 5, .007); tube(s.o, [(x0 + .012, p[1] - .005, p[2] - .01), (x0 + .02, p[1] - .012, p[2] - .10), (x0 + .025, p[1] - .010, p[2] - .155)], .006, HW, n=10, m=8); rod(s.o, (x0 + .02, p[1] - .010, p[2] - .152), (x0 + .062, p[1] - .010, p[2] - .152), .0085, BL)
        s.peg = [float(p[0]), float(p[1]), float(p[2])]
        if rear is not None: r = A(*rear); rod(s.o, r - [.05, 0, 0], r + [.035, 0, 0], .010, BL); [tube(s.o, [r + [-.052, .0, 0], r + [-.075, .10, dz * .5], A(.085, r[1] + rh, r[2] + dz)], .0075, mat, n=8) for dz in (-.13, .05)]; turn(s.o, [(-.008, .016), (.008, .016), (.008, 0)], r + [-.052, 0, 0], (1, 0, 0), mat, n=12, mirror=True)
    def radiator(s, y0, y1, z, w=.15, rake=8, curved=True, mat=BL):
        c = A(0, (y0 + y1) / 2, z); h = (y1 - y0) / 2; block(s.o, c, (w, h, .016), .008, mat, rake); block(s.o, c + [0, 0, -.006], (w * .90, h * .93, .013), .003, 'Interior 2', rake)
        for x in (1,): block(s.o, c + [w - .006, 0, 0], (.012, h * 1.02, .024), .008, HW, rake, 'Body', True)
    def stand(s, z=.12, y=.34, x=-.10):      # pata de cabra: va aparte, solo se ve con la moto aparcada
        tube(s.o, [(x, y, z), (x - .06, y - .13, z + .05), (x - .10, y - .24, z + .12)], .011, BL, 'Stand', mirror=False, n=10); block(s.o, (x - .105, y - .25, z + .125), (.026, .006, .020), .004, BL, 0, 'Stand'); s.meta['stand'] = -.12
    def paddock(s):      # caballete de carreras, bajo el basculante
        x = s.wr / 2 + .10; R = s.R; tube(s.o, [R + [x - .035, -.02, 0], R + [x + .02, -.05, .02], A(x + .05, .06, s.rz + .10), A(x + .03, .045, s.rz + .42), A(0, .045, s.rz + .47)], .014, PT, 'Stand', n=30); rod(s.o, (-x - .05, .06, s.rz + .10), (x + .05, .06, s.rz + .10), .013, PT, 'Stand', False); tube(s.o, [A(0, .045, s.rz + .47), A(0, .30, s.rz + .86)], .014, PT, 'Stand', False, n=4); turn(s.o, [(-.016, .046), (.016, .046), (.018, .02), (.018, 0)], (x + .072, .047, s.rz + .10), (1, 0, 0), BL, 'Stand', 20, True); s.meta['stand'] = 0.0


def _nn(P, up): d = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); N = _n(d); s = np.sign((N * up).sum(-1, keepdims=True)); return N * np.where(s == 0, 1, s)
def _shell(o, node, P, N, mat, t, inner=BL):
    V, W = P.reshape(-1, 3), N.reshape(-1, 3); T = grid_mesh(P); Q = V - W * t; o.add(node, mat, V, W, T); o.add(node, inner, Q, -W, T); walls(o, node, V, Q, boundary(T, None), mat, False)
def spring_(o, a, b, R, r, n, mat, mirror=False):
    a, b = A(*a), A(*b); d = _n(b - a); X = _n(np.cross(d, A(1, 0, 0))); Y = np.cross(d, X); t = np.linspace(0, 1, n * 14); q = 2 * np.pi * n * t; p = a + (b - a) * t[:, None] + R * (np.cos(q)[:, None] * X + np.sin(q)[:, None] * Y); sweep(o, p, r, r, mat, 'Body', mirror, d, n * 14, 2., 8, raw=True)
def chain_links(o, a, b, pitch=.0165):
    d = b - a; L = np.linalg.norm(d); u = d / L; n = int(L / pitch); 
    for i in range(0, n, 2): c = a + u * (i + .5) * pitch; sweep(o, [c - u * pitch * .5, c + u * pitch * .5], .0095, .0088, HW, 'Swing', False, n=2, e=4, m=8)


# --- Motores ---------------------------------------------------------------------------------------------------------------------
def case(o, E, w, prof, mat=MEC, node='Body', h=.013, r=.022, taper=.0):
    """Cárter: contorno de perfil (z, y) con medio ancho w, cantos redondeados."""
    f = poly_sdf([(z, y) for z, y in prof], .03); p = np.array(prof); F = lambda P: smax(f(P[:, 2] - E[2], P[:, 1] - E[1]), np.abs(P[:, 0]) - w + taper * np.abs(P[:, 1] - E[1]), r); solid(o, node, F, [-w - .03, E[1] + p[:, 1].min() - .03, E[2] + p[:, 0].min() - .03], [w + .03, E[1] + p[:, 1].max() + .03, E[2] + p[:, 0].max() + .03], h, mat, relax=2)
def cover(o, c, r, x, mat=MEC, th=.03, bolts=8, ring=HW, side=1, inner=None):
    c = A(x * side, c[0], c[1]); d = (side, 0, 0); turn(o, [(-.02, r), (th * .55, r), (th * .9, r * .90), (th, r * .72), (th * 1.05, 0)], c, d, mat, n=34, crease=.75)
    if inner: turn(o, [(th * .9, r * .5), (th * 1.35, r * .46), (th * 1.38, 0)], c, d, inner, n=28)
    for i in range(bolts): a = 2 * np.pi * i / bolts; bolt(o, c + [side * th * .55, np.cos(a) * r * .97, np.sin(a) * r * .97], d, .0055, .006, ring, mirror=False)
def cyl(o, base, d, L, hw, hl, mat=MEC, fins=0, head=.055, headmat=None, node='Body', x=0., finmat=None, mirror=False, cover_r=.012):
    """Cilindro (o bloque) que sale de base en la dirección d (en el plano YZ): camisa, aletas, culata y tapa."""
    d = _n(A(0, d[0], d[1])); q = np.degrees(np.arctan2(d[2], d[1])); at = lambda t: A(x, base[0], base[1]) + d * t
    block(o, at(L / 2), (hw * (.86 if fins else 1), L / 2, hl * (.86 if fins else 1)), .012, mat, q, node, mirror)
    for i in range(fins): block(o, at(L * (i + .5) / fins), (hw * 1.06, .0020, hl * 1.06), .0018, finmat or mat, q, node, mirror)
    block(o, at(L + head / 2), (hw * 1.02, head / 2, hl * 1.02), .012, headmat or mat, q, node, mirror); block(o, at(L + head + .012), (hw * .92, .020, hl * .82), cover_r, headmat or mat, q, node, mirror); return at(L + head * .5), d
def headers(o, starts, d0, via, end, r=.019, mat=EXH, mirror=False, n=26):
    """Colectores: de cada culata bajan por 'via' y se juntan en 'end'."""
    for s in starts: s = A(*s); tube(o, [s, s + A(*d0) * .06] + [A(s[0] * (1 - .30 * i), *v) for i, v in enumerate(via)] + [A(end[0] + s[0] * .22, end[1], end[2])], r, mat, mirror=mirror, n=n)
def muffler(o, a, b, r=.055, mat=EXH, tip=BL, oval=1.0, cap=CB, n=26, cone=.12, mirror=False, slash=False):
    a, b = A(*a), A(*b); L = np.linalg.norm(b - a); u = (b - a) / L; sweep(o, [a - u * cone, a - u * cone * .5, a], [r * .45, r * .75, r * .98], [r * .45 * oval, r * .75 * oval, r * .98 * oval], mat, mirror=mirror, n=10, e=2.2); sweep(o, [a, (a + b) / 2, b], r, r * oval, mat, mirror=mirror, n=8, e=2.3, m=28)
    sweep(o, [b - u * .005, b + u * .035, b + u * .05], [r * 1.02, r * 1.0, r * .80], [r * 1.02 * oval, r * oval, r * .8 * oval], cap, mirror=mirror, n=8, e=2.3, m=28); sweep(o, [b + u * .045, b + u * .0515], r * .52, r * .52 * oval, BL, mirror=mirror, n=2, e=2., m=20); sweep(o, [a + u * .02, a + u * .045], r * 1.03, r * 1.03 * oval, HW, mirror=mirror, n=2, e=2.3, m=28)
