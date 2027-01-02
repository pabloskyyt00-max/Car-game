// Tabla mundial de tiempos con fantasmas. Solo están quienes se apuntan, con el apodo que eligen; se puede borrar todo cuando se quiera.
//   GET    /tiempos?pista=…&agua=0|1&clase=…  → {lista, total, yo}; sin «clase», la mejor vuelta de cada cual con cualquier coche
//   GET    /tiempos/mios                      → mis puestos en todas las tablas
//   GET    /tiempos/fantasma?n=…              → la grabación de una vuelta
//   PUT    /tiempos  ← {pista, agua, clase, ms, coche, apodo, aspecto, fantasma}
//   PUT    /tiempos/apodo ← {apodo}
//   DELETE /tiempos                           → borra los míos
// No hay un árbitro que repita la vuelta, pero lo que llega tiene que cuadrar: el fantasma ha de recorrer el trazado entero, sin saltos,
// durar lo que dice el tiempo, y el tiempo ha de estar al alcance de un coche de esa clase.
import { out, no, body, strip, rude } from './base.js';
import { TRACKS } from './trazados.js';
import { tag, hidden, lift, HIDDEN } from './denuncias.js';
const KEEP = 10, SHOW = 25;      // fantasmas que se guardan por tabla y filas que se enseñan
const ID = /^[a-z0-9_]{2,40}$/;

export const board = (q, all) => {
  const t = Object.hasOwn(TRACKS, q.pista) ? TRACKS[q.pista] : null;
  if (!t || ![0, 1].includes(q.agua) || !(Object.hasOwn(t.low, q.clase) || (all && !q.clase))) return null;
  return t;
};

// Fantasma: 12 letras de base64 de cabecera (posición inicial en cm) y 12 bytes por décima de segundo: avance en cm y giro
export function ghost(text, ms, t) {
  if (typeof text !== 'string' || text.length > 90_000 || !/^[A-Za-z0-9+/]+={0,2}$/.test(text)) return 'El fantasma no se puede leer.';
  let b;
  try { b = Uint8Array.from(atob(text), c => c.charCodeAt(0)); } catch { return 'El fantasma no se puede leer.'; }
  const n = (b.length - 12) / 12, v = new DataView(b.buffer);
  if (!Number.isInteger(n) || n < 50) return 'El fantasma no se puede leer.';
  if (Math.abs(n * 100 - ms) > 450) return 'El fantasma no dura lo mismo que la vuelta.';
  let x = v.getInt32(0, true) / 100, z = v.getInt32(8, true) / 100, way = 0, top = 0;
  const x0 = x, z0 = z;
  for (let i = 0; i < n; i++) {
    const at = 12 + i * 12, dx = v.getInt16(at, true) / 100, dy = v.getInt16(at + 2, true) / 100, dz = v.getInt16(at + 4, true) / 100, d = Math.hypot(dx, dy, dz);
    x += dx; z += dz; way += d; top = Math.max(top, d);
  }
  if (top > 15) return 'El fantasma va a saltos.';      // 540 km/h
  if (way < t.len * 0.92 || way > t.len * 1.2) return 'El fantasma no recorre el trazado.';
  if (Math.hypot(x0 - t.x, z0 - t.z) > 45 || (t.loop && Math.hypot(x - t.x, z - t.z) > 45)) return 'El fantasma no pasa por la salida.';
  return '';
}

const line = async (r, i, me) => ({ puesto: i, n: r.n, quien: await tag(r.id), apodo: r.hid && !(me && r.id === me.id) ? 'Piloto' : r.alias, coche: r.car, clase: r.cls, ms: r.ms, fecha: r.at, fantasma: !!r.g, tuyo: !!me && r.id === me.id });
const COLS = 'n, id, alias, car, cls, at, ghost <> \'\' AS g, ' + HIDDEN('lap.id');

export async function list(url, env, me) {
  const p = url.searchParams, q = { pista: p.get('pista') || '', agua: Number(p.get('agua') || 0), clase: p.get('clase') || '' };
  if (!board(q, true)) return no(400, 'Esa tabla no existe.');
  const from = q.clase ? ['SELECT ' + COLS + ', ms FROM lap WHERE track = ? AND wet = ? AND cls = ?', [q.pista, q.agua, q.clase]] : ['SELECT ' + COLS + ', MIN(ms) AS ms FROM lap WHERE track = ? AND wet = ? GROUP BY id', [q.pista, q.agua]];
  const rows = (await env.DB.prepare(from[0] + ' ORDER BY ms, at LIMIT ' + SHOW).bind(...from[1]).all()).results;
  const total = await env.DB.prepare('SELECT COUNT(DISTINCT id) AS n FROM lap WHERE track = ? AND wet = ?' + (q.clase ? ' AND cls = ?' : '')).bind(...from[1]).first('n');
  let yo = null;
  const at = me ? rows.findIndex(r => r.id === me.id) : -1;
  if (at >= 0) yo = await line(rows[at], at + 1, me);
  else if (me && total > SHOW) {
    const mine = await env.DB.prepare(q.clase ? from[0] + ' AND id = ?' : from[0].replace('GROUP BY', 'AND id = ? GROUP BY')).bind(...from[1], me.id).first();
    if (mine) yo = await line(mine, 1 + await env.DB.prepare('SELECT COUNT(DISTINCT id) AS n FROM lap WHERE track = ? AND wet = ?' + (q.clase ? ' AND cls = ?' : '') + ' AND ms < ?').bind(...from[1], mine.ms).first('n'), me);
  }
  return out(200, { lista: await Promise.all(rows.map((r, i) => line(r, i + 1, me))), total, yo });
}

export async function mine(env, me) {
  const r = await env.DB.prepare('SELECT track, wet, cls, car, ms, at, alias, (SELECT COUNT(*) + 1 FROM lap b WHERE b.track = a.track AND b.wet = a.wet AND b.cls = a.cls AND b.ms < a.ms) AS pos, (SELECT COUNT(*) FROM lap b WHERE b.track = a.track AND b.wet = a.wet AND b.cls = a.cls) AS n FROM lap a WHERE id = ? ORDER BY pos, n DESC LIMIT 400').bind(me.id).all();
  return out(200, { apodo: r.results[0]?.alias || '', oculto: await hidden(env, me.id), lista: r.results.map(x => ({ pista: x.track, agua: x.wet, clase: x.cls, coche: x.car, ms: x.ms, fecha: x.at, puesto: x.pos, total: x.n })) });
}

export async function one(url, env) {
  const n = Number(url.searchParams.get('n'));
  const r = Number.isInteger(n) ? await env.DB.prepare('SELECT track, wet, cls, alias, car, look, ms, ghost, ' + HIDDEN('lap.id') + ' FROM lap WHERE n = ?').bind(n).first() : null;
  if (!r || !r.ghost) return no(404, 'Ese fantasma ya no está: alguien lo ha superado o se ha borrado.');
  return out(200, { pista: r.track, agua: r.wet, clase: r.cls, apodo: r.hid ? 'Piloto' : r.alias, coche: r.car, aspecto: r.look, ms: r.ms, fantasma: r.ghost });
}

export async function send(req, env, me) {
  const d = await body(req, 100_000), now = Math.floor(Date.now() / 1000);
  if (!d || !Number.isInteger(d.ms) || d.ms < 1000 || d.ms > 3_600_000 || !ID.test(d.coche)) return no(400, 'Petición incompleta.');
  const t = board(d), alias = strip(d.apodo).slice(0, 14) || 'Piloto', look = typeof d.aspecto === 'string' && d.aspecto.length <= 700 && /^[\x20-\x7e]*$/.test(d.aspecto) ? d.aspecto : '';
  if (!t) return no(400, 'Esa tabla no existe.');
  if (rude(alias)) return no(422, 'Ese nombre de piloto no se puede usar.');
  if (d.ms < t.low[d.clase] * 1000) return no(422, 'Ese tiempo no está al alcance de un coche de esa clase.');
  const bad = ghost(d.fantasma, d.ms, t);
  if (bad) return no(422, bad);
  const key = [d.pista, d.agua, d.clase];
  const old = await env.DB.prepare('SELECT ms FROM lap WHERE track = ? AND wet = ? AND cls = ? AND id = ?').bind(...key, me.id).first('ms');
  await env.DB.batch([
    env.DB.prepare('INSERT INTO lap (track, wet, cls, id, alias, car, look, ms, at, ghost) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(track, wet, cls, id) DO UPDATE SET alias = excluded.alias, car = excluded.car, look = excluded.look, ms = excluded.ms, at = excluded.at, ghost = excluded.ghost, n = (SELECT MAX(n) + 1 FROM lap) WHERE excluded.ms < ms').bind(...key, me.id, alias, d.coche, look, d.ms, now, d.fantasma),
    env.DB.prepare('UPDATE lap SET ghost = \'\' WHERE track = ?1 AND wet = ?2 AND cls = ?3 AND ghost <> \'\' AND n NOT IN (SELECT n FROM lap WHERE track = ?1 AND wet = ?2 AND cls = ?3 ORDER BY ms, at LIMIT ' + KEEP + ')').bind(...key),
  ]);
  const r = await env.DB.prepare('SELECT ms, (SELECT COUNT(*) + 1 FROM lap b WHERE b.track = a.track AND b.wet = a.wet AND b.cls = a.cls AND b.ms < a.ms) AS pos, (SELECT COUNT(*) FROM lap b WHERE b.track = a.track AND b.wet = a.wet AND b.cls = a.cls) AS n FROM lap a WHERE track = ? AND wet = ? AND cls = ? AND id = ?').bind(...key, me.id).first();
  return out(200, { ms: r.ms, puesto: r.pos, total: r.n, mejora: !old || d.ms < old });
}

export async function rename(req, env, me) {
  const d = await body(req), alias = strip(d && d.apodo).slice(0, 14);
  if (!alias) return no(400, 'Escribe un nombre.');
  if (rude(alias)) return no(422, 'Ese nombre de piloto no se puede usar.');
  const old = await env.DB.prepare('SELECT alias FROM lap WHERE id = ? LIMIT 1').bind(me.id).first('alias');
  await env.DB.batch([env.DB.prepare('UPDATE lap SET alias = ? WHERE id = ?').bind(alias, me.id), env.DB.prepare('UPDATE ad SET alias = ? WHERE id = ? AND state = 0').bind(alias, me.id), ...(old && old !== alias ? lift(env, me.id) : [])]);
  return out(200, { apodo: alias });
}

export const erase = (env, id) => env.DB.prepare('DELETE FROM lap WHERE id = ?').bind(id);
