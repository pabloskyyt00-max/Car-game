import { up } from './local.mjs'; import crypto from 'crypto';
import fs from 'fs'; fs.copyFileSync('/home/user/vertice/nube/src.js', './_src.mjs'); const { plan, weekOf, rude } = await import('./_src.mjs');
let bad = 0; const ok = (c, t) => { if (!c) bad++; console.log(c ? 'bien' : 'MAL ', t); };
const { mf, db, url } = await up(0, false);
const call = async (m, p, k, b) => { const r = await fetch(url + p, { method: m, headers: k ? { authorization: 'Bearer ' + k } : {}, body: b === undefined ? undefined : typeof b === 'string' ? b : JSON.stringify(b) }); return [r.status, await r.json().catch(() => null)]; };
const op = () => crypto.randomBytes(8).toString('hex'), acc = async () => (await call('POST', '/cuenta'))[1].clave, go = (k, que, x = {}) => call('POST', '/equipo', k, { que, ...x });
const K = []; for (let i = 0; i < 8; i++) K.push(await acc());
let c, j; [c, j] = await call('GET', '/equipo', K[0]); ok(c === 200 && j.equipo === null && j.semana.tramos.length === 3 && j.semana.tabla.length === 0, 'sin equipo: ve el rally de la semana ' + JSON.stringify(j.semana.tramos.map(x => x.id)) + ' con ' + j.semana.coche);
[c] = await call('GET', '/equipo'); ok(c === 401, 'sin clave no entra');
for (const [n, t] of [['ab', 'corto'], ['!!!', 'solo signos'], ['Los P u t o s', 'espaciado'], ['M13rda Team', 'con números'], ['Hitler Racing', 'odio']]) { [c, j] = await go(K[0], 'fundar', { op: op(), nombre: n, c1: 1, c2: 2 }); ok(c === 422, 'nombre ' + t + ': ' + j.error); }
ok(!['Vergara Racing', 'Escudería Montaña', 'Cockpit Team', 'Los Zorros', 'Dakota', 'Diputados', 'Computadora', 'Penélope', 'Analistas', 'Raperos', 'Scunthorpe'].some(rude), 'nombres normales pasan');
const o1 = op(); [c, j] = await go(K[0], 'fundar', { op: o1, nombre: '  Escudería   Ámbar<b> ', c1: 6, c2: 1, apodo: 'Marta' }); const code = j.equipo.codigo;
ok(c === 200 && j.equipo.nombre === 'Escudería Ámbarb' && j.equipo.caja === 150000 && j.equipo.jefe && /^[2-9A-HJKMNP-TV-Z]{8}$/.test(code) && j.equipo.pilotos[0].apodo === 'Marta', 'funda el equipo, con código ' + code);
[c, j] = await go(K[0], 'fundar', { op: o1, nombre: 'Otro nombre' }); ok(c === 200 && j.equipo.codigo === code, 'repetir la misma operación no funda otro');
[c] = await go(K[0], 'fundar', { op: op(), nombre: 'Segundo' }); ok(c === 409, 'no se pueden tener dos');
[c, j] = await go(K[1], 'fundar', { op: op(), nombre: 'ESCUDERIA AMBARB' }); ok(c === 409, 'nombre cogido, aunque cambien tildes y mayúsculas: ' + j.error);
[c] = await go(K[1], 'entrar', { codigo: 'ZZZZZZZZ' }); ok(c === 404, 'código que no existe');
const inn = await Promise.all([1, 2, 3, 4, 5].map(i => go(K[i], 'entrar', { codigo: ' ' + code.toLowerCase().slice(0, 4) + '-' + code.slice(4), apodo: 'P' + i })));
ok(inn.filter(x => x[0] === 200).length === 3 && inn.filter(x => x[0] === 409).length === 2, 'cinco a la vez: entran tres (cuatro en total) y dos se quedan fuera');
const inside = [1, 2, 3, 4, 5].filter((_, i) => inn[i][0] === 200), out_ = [1, 2, 3, 4, 5].filter((_, i) => inn[i][0] !== 200);
[c, j] = await call('GET', '/equipo', K[0]); ok(j.equipo.pilotos.map(p => p.hueco).join() === '0,1,2,3' && j.equipo.pilotos.filter(p => p.jefe).length === 1, 'cada uno con su hueco');
const A = inside[0], o2 = op(); const two = await Promise.all([1, 2, 3, 4].map(() => go(K[A], 'aportar', { op: o2, cantidad: 200000 }))); [c, j] = await call('GET', '/equipo', K[A]);
ok(two.every(x => x[0] === 200) && j.equipo.caja === 350000 && j.equipo.pilotos[j.equipo.yo].aportado === 200000, 'la misma aportación cuatro veces a la vez se apunta una');
for (const n of [-5, 999, 1.5, '5000', 1e9, null]) { [c] = await go(K[A], 'aportar', { op: op(), cantidad: n }); ok(c === 400, 'aportar ' + n + ': no'); }
[c, j] = await go(K[A], 'mejorar', { cual: 'service', nivel: 1 }); ok(c === 200 && j.equipo.mejoras.service === 1 && j.equipo.caja === 170000, 'mejora la asistencia por 180.000');
[c, j] = await go(K[A], 'mejorar', { cual: 'service', nivel: 1 }); ok(c === 200 && j.equipo.caja === 170000, 'pedir otra vez el mismo nivel no cobra');
[c, j] = await go(K[A], 'mejorar', { cual: 'entry', nivel: 1 }); ok(c === 409, 'sin dinero no hay mejora: ' + j.error);
[c] = await go(K[A], 'mejorar', { cual: 'cash', nivel: 1 }); ok(c === 400, 'mejora inventada');
[c] = await go(K[A], 'editar', { nombre: 'Robado', c1: 0, c2: 0 }); ok(c === 403, 'el nombre solo lo cambia el jefe');
[c, j] = await go(K[0], 'editar', { nombre: 'Escudería Ámbar', c1: 7, c2: 99 }); ok(c === 200 && j.equipo.nombre === 'Escudería Ámbar' && j.equipo.c1 === 7 && j.equipo.c2 === 0, 'el jefe cambia nombre y colores');
[c, j] = await go(K[0], 'apodo', { apodo: 'Marta R.' }); ok(c === 200 && j.equipo.pilotos[0].apodo === 'Marta R.', 'apodo');
// rally de la semana
const w = j.semana.n, T = (k, i, ms, x = {}) => call('PUT', '/equipo/tiempo', k, { semana: w, tramo: i, ms, p1: Math.round(ms * 0.3), p2: Math.round(ms * 0.7), ...x });
ok(w === weekOf(Date.now() / 1000) && new Date(j.semana.fin * 1000).getUTCDay() === 1, 'la semana acaba un lunes a las 0:00 UTC');
[c, j] = await T(K[0], 0, 60000); ok(c === 422, 'un tiempo imposible se rechaza: ' + j.error);
[c] = await T(K[0], 0, 400000, { semana: w - 1 }); ok(c === 410, 'semana pasada: no'); [c] = await T(K[0], 3, 400000); ok(c === 400, 'tramo que no existe'); [c] = await T(K[0], 0, 400000, { p1: 500000 }); ok(c === 400, 'parciales sin sentido');
[c] = await T(K[out_[0]], 0, 400000); ok(c === 409, 'sin equipo no se apunta');
await T(K[0], 0, 400000); await T(K[A], 0, 390000); [c, j] = await T(K[0], 0, 420000); ok(j.semana.tiempos.length === 2 && j.semana.tiempos[0].ms === 390000 && j.semana.tiempos[1].ms === 400000 && j.semana.tabla[0].tramos === 1 && j.semana.tabla[0].ms === 390000, 'queda el mejor de cada piloto y cuenta el mejor del equipo');
await T(K[0], 1, 380000); [c, j] = await T(K[A], 2, 370000); ok(j.semana.tabla[0].tramos === 3 && j.semana.tabla[0].ms === 1140000 && j.semana.tabla[0].tuyo, 'los tres tramos repartidos entre pilotos: ' + j.semana.tabla[0].ms);
await go(K[out_[0]], 'fundar', { op: op(), nombre: 'Rivales', c1: 3, c2: 4 }); for (const i of [0, 1, 2]) [c, j] = await T(K[out_[0]], i, 350000); ok(j.semana.tabla[0].nombre === 'Rivales' && j.semana.tabla[1].nombre === 'Escudería Ámbar' && j.semana.total === 2 && !JSON.stringify(j).includes(code), 'clasificación entre equipos, sin enseñar códigos ajenos');
// fin de semana: se adelanta el calendario moviendo los tiempos a la anterior
await db.prepare('UPDATE team_time SET week = week - 1').run(); await db.prepare('UPDATE team SET paid = paid - 1').run();
const all = await Promise.all([0, A, inside[1], 0, A].map(i => call('GET', '/equipo', K[i]))); [c, j] = await call('GET', '/equipo', K[0]);
ok(j.equipo.caja === 170000 + 60000 && j.equipo.anterior.puesto === 2 && j.equipo.anterior.total === 2, 'segundo de dos: 60.000 a la caja, una sola vez aunque miren cinco a la vez'); [c, j] = await call('GET', '/equipo', K[out_[0]]); ok(j.equipo.caja === 150000 + 80000 && j.equipo.anterior.puesto === 1, 'el ganador, 80.000: ' + j.equipo.caja);
ok(j.semana.tabla.length === 0, 'semana nueva, tabla vacía');
// echar, salir y borrar
await T(K[A], 0, 390000); [c, j] = await call('GET', '/equipo', K[A]); const slot = j.equipo.yo; [c] = await go(K[A], 'echar', { hueco: 0 }); ok(c === 403, 'solo echa el jefe'); [c, j] = await go(K[0], 'echar', { hueco: slot }); ok(c === 200 && j.equipo.pilotos.length === 3 && j.equipo.codigo !== code && j.semana.tabla.length === 0, 'echar: fuera él y sus tiempos, y el código cambia'); const code2 = j.equipo.codigo;
[c] = await go(K[A], 'entrar', { codigo: code }); ok(c === 404, 'con el código viejo no vuelve'); [c, j] = await go(K[A], 'entrar', { codigo: code2 }); ok(c === 200 && j.equipo.yo === slot && j.equipo.pilotos[slot].aportado === 0, 'con el nuevo sí, en el hueco libre');
[c, j] = await go(K[0], 'salir'); ok(c === 200 && j.equipo === null, 'el jefe se va'); [c, j] = await call('GET', '/equipo', K[inside[0]]); const j2 = (await call('GET', '/equipo', K[inside[1]]))[1]; ok(j.equipo.pilotos.length === 3 && j.equipo.pilotos.filter(p => p.jefe).length === 1 && [j, j2].some(x => x.equipo.jefe) || j.equipo.pilotos.some(p => p.jefe), 'y manda otro');
await call('DELETE', '/cuenta', K[inside[0]]); [c, j] = await call('GET', '/equipo', K[inside[1]]); ok(j.equipo.pilotos.length === 2, 'borrar la cuenta deja libre el hueco');
await go(K[inside[1]], 'salir'); await go(K[inside[2]], 'salir'); ok(await db.prepare("SELECT COUNT(*) n FROM team WHERE name LIKE 'Escu%'").first('n') === 0 && await db.prepare('SELECT COUNT(*) n FROM team_time').first('n') === 3, 'al irse el último, el equipo desaparece');
for (const [b, t] of [['{', 'roto'], ['[]', 'lista'], ['null', 'nulo'], [{ que: '__proto__' }, 'raro'], [{ que: 'x', y: 'z'.repeat(3000) }, 'enorme']]) { [c] = await call('POST', '/equipo', K[out_[0]], b); ok(c === 400, 'petición ' + t + ': 400'); }
const seen = new Set(); let good = true; for (let n = w; n < w + 60; n++) { const p = plan(n); good &&= new Set(p.tramos.map(x => x.id)).size === 3; seen.add(p.tramos.map(x => x.id).join()); } ok(good && seen.size > 55, 'en 60 semanas no se repite el rally: ' + seen.size);
await mf.dispose(); console.log('fallos', bad); process.exit(bad ? 1 : 0);
