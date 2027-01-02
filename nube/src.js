// VÉRTICE · guardado en la nube. Un Worker de Cloudflare con una base D1. También lleva los equipos de rally.
// La cuenta es una clave aleatoria de 78 bits que genera el servidor: no se pide nombre, correo ni contraseña, y solo se guarda su huella.
//   POST   /cuenta            → crea una cuenta: {clave}
//   GET    /                  → {version, google}: el identificador de cliente de Google, o vacío si no se puede entrar con él
//   GET    /estado            → {rev, fecha, equipo, bytes, google}
//   GET    /partida           → lo mismo más {datos, suma}
//   PUT    /partida           ← {base, datos, suma, equipo}; 409 si otro equipo ha guardado después de «base»
//   DELETE /cuenta            → borra la cuenta, su partida y su sitio en un equipo
//   /google                   → entrar con Google, en google.js
//   /tiempos                  → tabla mundial con fantasmas, en tiempos.js
//   /mercado                  → coches a la venta entre jugadores, en mercado.js
//   /equipo                   → equipos de rally, más abajo
//   /salas                    → tablón de salas públicas, en salas.js
//   POST   /denuncia          → avisar de un nombre o de alguien de una sala, en denuncias.js
// Todo menos crear lleva «Authorization: Bearer <clave>».
import { HEAD, out, sha, clean, newKey, who, limited, body, no, strip, plain, rude } from './base.js';
import * as google from './google.js';
import * as tiempos from './tiempos.js';
import * as mercado from './mercado.js';
import * as denuncias from './denuncias.js';
import * as salas from './salas.js';

const MAX = 1_400_000;                                        // letras de base64: algo más de 1 MB comprimido
const PER_DAY = 1500;                                  // cuentas nuevas al día entre todos: el espacio es limitado
const row = r => ({ rev: r.rev, fecha: r.saved, equipo: r.device, bytes: r.size });

async function full(env) {
  const now = Math.floor(Date.now() / 1000);
  return await env.DB.prepare('SELECT COUNT(*) AS n FROM account WHERE made >= ?').bind(now - now % 86400).first('n') >= PER_DAY;
}

async function create(req, env) {
  if (await limited(req, env, 'NEW')) return out(429, { error: 'Demasiadas cuentas seguidas desde esta conexión. Espera un minuto.' });
  if (await full(env)) return out(503, { error: 'Hoy no se pueden crear más cuentas. Prueba mañana.' });
  const now = Math.floor(Date.now() / 1000), k = newKey();
  await env.DB.prepare('INSERT INTO account (id, made, rev, saved, device, size) VALUES (?, ?, 0, 0, \'\', 0)').bind(await sha('vertice:' + k), now).run();
  return out(201, { clave: k });
}

async function save(req, env, me) {
  if (Number(req.headers.get('content-length') || 0) > MAX + 2000) return out(413, { error: 'La partida ocupa demasiado.' });
  const text = await req.text();
  if (text.length > MAX + 2000) return out(413, { error: 'La partida ocupa demasiado.' });
  let d;
  try { d = JSON.parse(text); } catch { return out(400, { error: 'Petición ilegible.' }); }
  if (!d || typeof d.datos !== 'string' || d.datos.length < 20 || !/^[A-Za-z0-9+/]+={0,2}$/.test(d.datos) || !/^[0-9a-f]{64}$/.test(d.suma) || !Number.isInteger(d.base) || d.base < 0) return out(400, { error: 'Petición incompleta.' });
  const now = Math.floor(Date.now() / 1000), device = String(d.equipo || '').replace(/[\u0000-\u001f\u007f-\u009f]/g, '').slice(0, 40);
  // La condición va en la propia escritura: si dos equipos guardan a la vez, solo entra uno.
  const [w] = await env.DB.batch([
    env.DB.prepare('UPDATE account SET rev = rev + 1, saved = ?, device = ?, size = ? WHERE id = ? AND rev = ?').bind(now, device, d.datos.length, me.id, d.base),
    env.DB.prepare('INSERT INTO save (id, rev, data, sum) SELECT id, rev, ?, ? FROM account WHERE id = ? AND rev = ? AND changes() = 1 ON CONFLICT(id) DO UPDATE SET rev = excluded.rev, data = excluded.data, sum = excluded.sum').bind(d.datos, d.suma, me.id, d.base + 1),
  ]);
  if (w.meta.changes !== 1) {
    const r = await env.DB.prepare('SELECT rev, saved, device, size FROM account WHERE id = ?').bind(me.id).first();
    return r ? out(409, { error: 'Otro equipo ha guardado antes.', ...row(r) }) : out(401, { error: 'La cuenta ya no existe.' });
  }
  return out(200, { rev: d.base + 1, fecha: now, equipo: device, bytes: d.datos.length });
}

// --- Equipos de rally ------------------------------------------------------------------------------------------------------
//   GET  /equipo         → {equipo, semana}: el equipo de la cuenta (o null) y el rally de la semana con su clasificación
//   POST /equipo         ← {que, …}: fundar, entrar, salir, aportar, mejorar, editar, apodo, echar. Contesta lo mismo que GET
//   PUT  /equipo/tiempo  ← {semana, tramo, ms, p1, p2}
// El dinero de cada jugador vive en su partida; aquí solo está la caja del equipo. Las operaciones que han costado créditos llevan
// un número propio («op»): si se repiten porque se perdió la respuesta, no se cobran ni se apuntan dos veces.
const CREW = 4, START = 150000, BOX = 50_000_000, UP = [180000, 420000, 900000], CARS = ['norrland_rask', 'hoshiro_tenzan', 'moravik_130', 'tarvos_ghiro', 'solenne_midi', 'solenne_midi_turbo2'];
const RALLIES = [['cortijo', 'loma', 'rambla'], ['umbria', 'aserradero', 'saltos'], ['cala', 'faro', 'cornisa'], ['revueltas', 'collado', 'garganta'], ['lago', 'mudo', 'lobo']];
// Segundos que tardaría cada coche prestado apurándolo todo (tests/team_table.gd). Un tiempo que baje del 90 % no es de verdad.
const PAR = {
  cortijo: [137,142,137,145,149,139], cortijo_r: [135,139,134,142,145,137],
  loma: [187,192,186,196,203,189], loma_r: [185,190,183,193,199,187],
  rambla: [151,156,152,159,164,152], rambla_r: [152,157,153,161,166,153],
  umbria: [158,164,161,168,174,159], umbria_r: [157,163,159,167,172,159],
  aserradero: [170,174,167,177,182,171], aserradero_r: [169,174,168,177,183,171],
  saltos: [146,151,149,156,160,147], saltos_r: [147,152,150,157,162,148],
  cala: [154,159,155,163,166,155], cala_r: [155,160,156,164,167,155],
  faro: [169,175,172,181,184,169], faro_r: [170,176,174,182,185,169],
  cornisa: [162,167,163,171,175,163], cornisa_r: [162,166,162,171,174,162],
  revueltas: [244,252,247,260,268,244], revueltas_r: [242,248,243,255,261,241],
  collado: [148,153,151,158,161,148], collado_r: [149,155,153,161,164,149],
  garganta: [211,216,208,220,229,212], garganta_r: [210,214,205,217,224,211],
  lago: [153,158,155,162,168,154], lago_r: [151,156,152,160,166,153],
  mudo: [182,187,181,191,198,185], mudo_r: [181,186,179,189,196,183],
  lobo: [180,184,177,187,195,182], lobo_r: [179,182,176,185,192,181],
};
const WEEK = 604800, DAY0 = 345600;      // las semanas empiezan el lunes a las 0:00 UTC
export const weekOf = t => Math.floor((t - DAY0) / WEEK);

// El rally de una semana sale de su número: el mismo para todos, sin que nadie lo prepare
export function plan(n) {
  let a = (n * 2654435761) >>> 0;
  const r = k => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % k; };
  const left = RALLIES.map((_, i) => i), stages = [];
  while (stages.length < 3) { const q = RALLIES[left.splice(r(left.length), 1)[0]]; stages.push({ id: q[r(3)] + (r(2) ? '_r' : ''), clima: [0, 0, 1, 2, 3][r(5)], hora: 8 + r(12) }); }
  return { n, fin: (n + 1) * WEEK + DAY0, coche: CARS[n % CARS.length], tramos: stages };
}

const colour = v => Number.isInteger(v) && v >= 0 && v < 20 ? v : 0;

async function board(env, n) {
  const q = await env.DB.prepare('SELECT t.id, t.name, t.c1, t.c2, ' + denuncias.HIDDEN('t.id') + ', COUNT(*) AS k, SUM(b.ms) AS ms FROM (SELECT team_id, stage, MIN(ms) AS ms FROM team_time WHERE week = ? GROUP BY team_id, stage) b JOIN team t ON t.id = b.team_id GROUP BY t.id ORDER BY k DESC, ms').bind(n).all();
  return q.results;
}

// Las semanas acabadas se pagan a la caja la primera vez que alguien del equipo mira. «paid» impide cobrarlas dos veces.
async function settle(env, t, now) {
  const old = await env.DB.prepare('SELECT DISTINCT week FROM team_time WHERE team_id = ? AND week > ? AND week < ? ORDER BY week').bind(t.id, t.paid, now).all();
  for (const { week } of old.results) {
    const l = await board(env, week), full = l.filter(x => x.k === 3), pos = full.findIndex(x => x.id === t.id) + 1, mine = l.find(x => x.id === t.id);
    if (!mine) continue;
    const prize = pos ? 60000 + (full.length > 1 ? Math.round(Math.min(full.length - 1, 15) * 20000 * (full.length - pos) / (full.length - 1)) : 0) : mine.k * 10000;
    await env.DB.prepare('UPDATE team SET cash = MIN(cash + ?, ?), paid = ?, last = ? WHERE id = ? AND paid < ?').bind(prize, BOX, week, JSON.stringify({ n: week, puesto: pos, total: full.length, premio: prize }), t.id, week).run();
  }
  return old.results.length > 0;
}

const MINE = 'SELECT t.*, m.slot AS my FROM team_member m JOIN team t ON t.id = m.team_id WHERE m.id = ?';
async function view(env, me) {
  const now = Math.floor(Date.now() / 1000), w = weekOf(now), week = plan(w);
  let t = await env.DB.prepare(MINE).bind(me.id).first();
  if (t && await settle(env, t, w)) t = await env.DB.prepare(MINE).bind(me.id).first();
  const l = await board(env, w), at = t ? l.findIndex(x => x.id === t.id) : -1;
  const line = (x, i) => ({ puesto: i + 1, ref: x.id, nombre: x.hid && i !== at ? 'Equipo' : x.name, c1: x.c1, c2: x.c2, tramos: x.k, ms: x.ms, tuyo: i === at });
  week.tabla = l.slice(0, 10).map(line);
  if (at >= 10) week.tabla.push(line(l[at], at));
  week.total = l.length;
  if (!t) return { equipo: null, semana: week };
  const [men, times] = await env.DB.batch([
    env.DB.prepare('SELECT id, slot, alias, joined, gave FROM team_member WHERE team_id = ? ORDER BY slot').bind(t.id),
    env.DB.prepare('SELECT x.stage, x.ms, x.p1, x.p2, m.slot FROM team_time x JOIN team_member m ON m.id = x.id WHERE x.week = ? AND x.team_id = ? ORDER BY x.stage, x.ms').bind(w, t.id),
  ]);
  week.tiempos = times.results.map(x => ({ tramo: x.stage, hueco: x.slot, ms: x.ms, p1: x.p1, p2: x.p2 }));
  return {
    equipo: { codigo: t.code, nombre: t.name, oculto: await denuncias.hidden(env, t.id), c1: t.c1, c2: t.c2, caja: t.cash, mejoras: { service: t.service, entry: t.entry, parts: t.parts }, jefe: t.boss === me.id, yo: t.my, anterior: t.last ? JSON.parse(t.last) : null,
      pilotos: men.results.map(x => ({ hueco: x.slot, apodo: x.alias, desde: x.joined, aportado: x.gave, jefe: x.id === t.boss })) },
    semana: week,
  };
}

// Sentencias para sacar a alguien: se van sus tiempos de esta semana, el mando pasa al siguiente y, si no queda nadie, el equipo se borra
const quit = (env, id, tid) => [
  env.DB.prepare('DELETE FROM team_time WHERE id = ? AND week >= ?').bind(id, weekOf(Math.floor(Date.now() / 1000))),
  env.DB.prepare('DELETE FROM team_member WHERE id = ? AND team_id = ?').bind(id, tid),
  env.DB.prepare('UPDATE team SET boss = COALESCE((SELECT id FROM team_member WHERE team_id = ?1 ORDER BY slot LIMIT 1), boss) WHERE id = ?1 AND boss = ?2').bind(tid, id),
  env.DB.prepare('DELETE FROM team_time WHERE team_id = ?1 AND NOT EXISTS (SELECT 1 FROM team_member WHERE team_id = ?1)').bind(tid),
  env.DB.prepare('DELETE FROM team WHERE id = ?1 AND NOT EXISTS (SELECT 1 FROM team_member WHERE team_id = ?1)').bind(tid),
];

async function act(env, me, d) {
  const now = Math.floor(Date.now() / 1000), op = String(d.op || ''), alias = strip(d.apodo).slice(0, 14) || 'Piloto', name = strip(d.nombre).slice(0, 22);
  const paid = env.DB.prepare('INSERT INTO team_op (op, id, at) VALUES (?, ?, ?)').bind(op, me.id, now);
  if (['fundar', 'aportar'].includes(d.que)) {
    if (!/^[0-9a-f]{16}$/.test(op)) return no(400, 'Petición incompleta.');
    if (await env.DB.prepare('SELECT 1 AS n FROM team_op WHERE op = ? AND id = ?').bind(op, me.id).first()) return out(200, await view(env, me));
  }
  if ((d.que === 'fundar' || d.que === 'entrar' || d.que === 'apodo') && rude(alias)) return no(422, 'Ese nombre de piloto no se puede usar.');
  if (d.que === 'fundar' || (d.que === 'editar' && name)) {
    if (plain(name).length < 3) return no(422, 'El nombre del equipo necesita al menos tres letras.');
    if (rude(name)) return no(422, 'Ese nombre no se puede usar.');
  }
  const t = await env.DB.prepare(MINE).bind(me.id).first();
  if (d.que === 'fundar' || d.que === 'entrar') { if (t) return no(409, 'Ya estás en un equipo.'); }
  else if (!t) return no(409, 'Ya no estás en ese equipo.');
  try {
    switch (d.que) {
      case 'fundar': {
        const id = newKey();
        await env.DB.batch([paid,
          env.DB.prepare('INSERT INTO team (id, code, name, nkey, c1, c2, boss, made, cash, service, entry, parts, paid, last) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 0, 0, ?, \'\')').bind(id, newKey().slice(0, 8), name, plain(name), colour(d.c1), colour(d.c2), me.id, now, START, weekOf(now) - 1),
          env.DB.prepare('INSERT INTO team_member (id, team_id, slot, alias, joined, gave) VALUES (?, ?, 0, ?, ?, 0)').bind(me.id, id, alias, now)]);
        break;
      }
      case 'entrar': {
        const code = clean(d.codigo), x = await env.DB.prepare('SELECT id FROM team WHERE code = ?').bind(code).first();
        if (!x) return no(404, 'No hay ningún equipo con ese código.');
        const r = await env.DB.prepare('INSERT INTO team_member (id, team_id, slot, alias, joined, gave) SELECT ?1, ?2, (SELECT MIN(n) FROM (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) WHERE n NOT IN (SELECT slot FROM team_member WHERE team_id = ?2)), ?3, ?4, 0 WHERE (SELECT COUNT(*) FROM team_member WHERE team_id = ?2) < ?5').bind(me.id, x.id, alias, now, CREW).run();
        if (!r.meta.changes) return no(409, 'Ese equipo ya tiene cuatro pilotos.');
        break;
      }
      case 'salir': await env.DB.batch(quit(env, me.id, t.id)); break;
      case 'aportar': {
        const n = d.cantidad;
        if (!Number.isInteger(n) || n < 1000 || n > 5_000_000) return no(400, 'Se puede aportar entre 1.000 y 5.000.000 Cr.');
        if (t.cash + n > BOX) return no(409, 'La caja del equipo está llena.');
        await env.DB.batch([paid, env.DB.prepare('UPDATE team SET cash = cash + ? WHERE id = ?').bind(n, t.id), env.DB.prepare('UPDATE team_member SET gave = gave + ? WHERE id = ?').bind(n, me.id)]);
        break;
      }
      case 'mejorar': {
        const k = d.cual, n = d.nivel;
        if (!['service', 'entry', 'parts'].includes(k) || ![1, 2, 3].includes(n)) return no(400, 'Petición incompleta.');
        const r = await env.DB.prepare('UPDATE team SET ' + k + ' = ?1, cash = cash - ?2 WHERE id = ?3 AND ' + k + ' = ?1 - 1 AND cash >= ?2').bind(n, UP[n - 1], t.id).run();
        if (!r.meta.changes && t[k] < n) return no(409, 'No hay bastante en la caja del equipo.');
        break;
      }
      case 'editar':
        if (t.boss !== me.id) return no(403, 'Solo puede cambiarlo quien lleva el equipo.');
        await env.DB.prepare('UPDATE team SET name = ?, nkey = ?, c1 = ?, c2 = ? WHERE id = ?').bind(name || t.name, name ? plain(name) : t.nkey, colour(d.c1), colour(d.c2), t.id).run();
        if (name && name !== t.name) await env.DB.batch(denuncias.lift(env, t.id));
        break;
      case 'apodo': await env.DB.prepare('UPDATE team_member SET alias = ? WHERE id = ?').bind(alias, me.id).run(); break;
      case 'echar': {
        const x = await env.DB.prepare('SELECT id FROM team_member WHERE team_id = ? AND slot = ?').bind(t.id, d.hueco ?? -1).first();
        if (t.boss !== me.id || !x || x.id === me.id) return no(403, 'No puedes sacar a ese piloto.');
        await env.DB.batch([...quit(env, x.id, t.id), env.DB.prepare('UPDATE team SET code = ? WHERE id = ?').bind(newKey().slice(0, 8), t.id)]);      // el código viejo deja de valer
        break;
      }
      default: return no(400, 'Petición incompleta.');
    }
  } catch (e) {
    const w = String(e && e.message);
    if (w.includes('team.nkey')) return no(409, 'Ya hay un equipo con ese nombre.');
    if (w.includes('team_member.id')) return no(409, 'Ya estás en un equipo.');
    if (!w.includes('team_op.op')) throw e;      // la misma operación, dos veces a la vez: la primera ya la ha hecho
  }
  return out(200, await view(env, me));
}

async function time(env, me, d) {
  const now = Math.floor(Date.now() / 1000), n = weekOf(now), p = plan(n), s = p.tramos[d.tramo];
  if (d.semana !== n) return no(410, 'Ese rally ya ha terminado.');
  const ok = v => Number.isInteger(v) && v > 0;
  if (!s || !ok(d.ms) || !ok(d.p1) || !ok(d.p2) || d.p1 >= d.p2 || d.p2 >= d.ms || d.ms > 1_800_000) return no(400, 'Petición incompleta.');
  if (d.ms < PAR[s.id][CARS.indexOf(p.coche)] * 900) return no(422, 'Ese tiempo no es posible con este coche.');
  const t = await env.DB.prepare(MINE).bind(me.id).first();
  if (!t) return no(409, 'Ya no estás en ese equipo.');
  await env.DB.batch([
    env.DB.prepare('INSERT INTO team_time (week, id, stage, team_id, ms, p1, p2, at) VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(week, id, stage) DO UPDATE SET ms = excluded.ms, p1 = excluded.p1, p2 = excluded.p2, at = excluded.at, team_id = excluded.team_id WHERE excluded.ms < ms').bind(n, me.id, d.tramo, t.id, d.ms, d.p1, d.p2, now),
    env.DB.prepare('DELETE FROM team_time WHERE week < ?').bind(n - 8),
    env.DB.prepare('DELETE FROM team_op WHERE at < ?').bind(now - 90 * 86400),
  ]);
  return out(200, await view(env, me));
}

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: HEAD });
    const what = req.method + ' ' + new URL(req.url).pathname.replace(/\/+$/, '');
    try {
      if (what === 'GET ') return out(200, { servicio: 'VÉRTICE · guardado en la nube', version: 5, google: google.ready(env) ? env.GOOGLE : '' });
      if (what === 'POST /cuenta') return await create(req, env);
      if (!['GET /salas', 'POST /salas', 'DELETE /salas', 'GET /estado', 'GET /partida', 'PUT /partida', 'DELETE /cuenta', 'GET /equipo', 'POST /equipo', 'PUT /equipo/tiempo', 'POST /google/entrega', 'POST /google', 'DELETE /google', 'POST /denuncia', 'GET /tiempos', 'GET /tiempos/mios', 'GET /tiempos/fantasma', 'PUT /tiempos', 'PUT /tiempos/apodo', 'DELETE /tiempos', 'GET /mercado', 'GET /mercado/mio', 'POST /mercado'].includes(what)) return out(404, { error: 'No existe.' });
      if (await limited(req, env, 'USE')) return out(429, { error: 'Demasiadas peticiones seguidas. Espera un minuto.' });
      if (what.includes('/google') && !google.ready(env)) return no(503, 'Entrar con Google no está disponible ahora mismo.');
      if (what === 'POST /google/entrega') return await google.deliver(req, env);
      if (what === 'GET /salas') return await salas.list(new URL(req.url), env);
      if (what === 'POST /salas') return await salas.post(req, env);
      if (what === 'DELETE /salas') return await salas.drop(req, env);
      const me = await who(req, env);
      if (what === 'POST /denuncia') return await denuncias.send(req, env, me);
      if (what === 'POST /google' && (me || !req.headers.get('authorization'))) return await google.collect(req, env, me, () => full(env));
      if (what === 'GET /tiempos') return await tiempos.list(new URL(req.url), env, me);
      if (what === 'GET /tiempos/fantasma') return await tiempos.one(new URL(req.url), env);
      if (what === 'GET /mercado') return await mercado.list(new URL(req.url), env, me);
      if (!me) return out(401, { error: 'Esa clave no corresponde a ninguna cuenta.' });
      if (what === 'GET /estado') return out(200, { ...row(me), google: await google.linked(env, me.id) });
      if (what === 'DELETE /google') { await google.unlink(env, me.id).run(); return out(200, { separada: true }); }
      if (what === 'PUT /partida') return await save(req, env, me);
      if (what === 'GET /partida') {
        const s = await env.DB.prepare('SELECT a.rev, a.saved, a.device, a.size, s.data, s.sum FROM account a JOIN save s ON s.id = a.id AND s.rev = a.rev WHERE a.id = ?').bind(me.id).first();
        return s ? out(200, { ...row(s), datos: s.data, suma: s.sum }) : out(404, { error: 'La cuenta todavía no tiene ninguna partida.', rev: 0 });
      }
      if (what === 'GET /mercado/mio') return out(200, await mercado.mine(env, me));
      if (what === 'POST /mercado') return await mercado.act(req, env, me);
      if (what === 'GET /tiempos/mios') return await tiempos.mine(env, me);
      if (what === 'PUT /tiempos') return await tiempos.send(req, env, me);
      if (what === 'PUT /tiempos/apodo') return await tiempos.rename(req, env, me);
      if (what === 'DELETE /tiempos') { await tiempos.erase(env, me.id).run(); return out(200, { borrados: true }); }
      if (what === 'GET /equipo') return out(200, await view(env, me));
      if (what.endsWith('/equipo') || what.endsWith('/tiempo')) {
        const d = await body(req);
        return !d ? no(400, 'Petición ilegible.') : what === 'POST /equipo' ? await act(env, me, d) : await time(env, me, d);
      }
      const t = await env.DB.prepare('SELECT team_id FROM team_member WHERE id = ?').bind(me.id).first('team_id');
      await env.DB.batch([...(t ? quit(env, me.id, t) : []), env.DB.prepare('DELETE FROM team_time WHERE id = ?').bind(me.id), env.DB.prepare('DELETE FROM team_op WHERE id = ?').bind(me.id), google.unlink(env, me.id), tiempos.erase(env, me.id), ...denuncias.erase(env, me.id), ...mercado.erase(env, me.id), env.DB.prepare('DELETE FROM save WHERE id = ?').bind(me.id), env.DB.prepare('DELETE FROM account WHERE id = ?').bind(me.id)]);
      return out(200, { borrada: true });
    } catch (e) {
      console.error(what, e && e.message);
      return out(500, { error: 'El servicio ha fallado. Prueba más tarde.' });
    }
  },
};
