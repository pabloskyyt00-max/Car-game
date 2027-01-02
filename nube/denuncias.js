// Denuncias de lo que otros ven: un apodo de la tabla mundial o del mercado, el nombre de un equipo o alguien de una sala.
//   POST /denuncia ← {tipo: 'tiempo'|'anuncio'|'equipo'|'sala', n | ref, motivo, de, apodo?}  → {recibida, oculto}
// No hace falta cuenta. Cuando coinciden tres personas distintas, el nombre deja de verse y sale «Piloto» o «Equipo» hasta que su dueño lo cambie.
// A la tercera vez ya no vuelve aunque lo cambie. Las denuncias se guardan seis meses, para que quien lleva el juego pueda revisarlas.
import { out, no, body, strip, limited, sha } from './base.js';
const WHY = ['nombre', 'vinilo', 'trampas', 'acoso', 'otro'], NEED = 3, STRIKES = 3, KEEP = 180 * 86400;

// Señal pública de una cuenta: siempre la misma, y no sirve para llegar a la cuenta
export const tag = async id => (await sha('publico:' + id)).slice(0, 12);
export const HIDDEN = id => '(SELECT live FROM mute WHERE ref = ' + id + ') AS hid';

async function target(env, d) {
  const n = Number.isInteger(d.n) ? d.n : -1;
  if (d.tipo === 'tiempo') return env.DB.prepare('SELECT id AS ref, alias FROM lap WHERE n = ?').bind(n).first();
  if (d.tipo === 'anuncio') return env.DB.prepare('SELECT id AS ref, alias FROM ad WHERE n = ?').bind(n).first();
  if (d.tipo === 'sala') return /^[0-9a-f]{16}$/.test(d.ref) ? { ref: 'sala:' + d.ref, alias: strip(d.apodo).slice(0, 14) } : null;
  return d.tipo === 'equipo' && typeof d.ref === 'string' ? env.DB.prepare('SELECT id AS ref, name AS alias FROM team WHERE id = ?').bind(d.ref.slice(0, 40)).first() : null;
}

export async function send(req, env, me) {
  if (!me && await limited(req, env, 'NEW')) return no(429, 'Demasiadas denuncias seguidas. Espera un minuto.');
  const d = await body(req), now = Math.floor(Date.now() / 1000);
  if (!d || !WHY.includes(d.motivo) || !/^[0-9a-f]{16}$/.test(d.de)) return no(400, 'Petición incompleta.');
  const t = await target(env, d);
  if (!t) return no(404, 'Eso ya no está.');
  if (me && t.ref === me.id || t.ref === 'sala:' + (await sha('publico:' + d.de)).slice(0, 16)) return no(422, 'No puedes denunciarte.');
  await env.DB.batch([
    env.DB.prepare('INSERT INTO report (ref, who, why, alias, at) VALUES (?, ?, ?, ?, ?) ON CONFLICT(ref, who) DO UPDATE SET why = excluded.why, alias = excluded.alias, at = excluded.at').bind(t.ref, me ? me.id : 'sin:' + d.de, d.motivo, t.alias, now),
    env.DB.prepare('DELETE FROM report WHERE at < ?').bind(now - KEEP),
    env.DB.prepare('INSERT INTO mute (ref, n, live, at) SELECT ?1, 1, 1, ?2 WHERE (SELECT COUNT(*) FROM report WHERE ref = ?1) >= ' + NEED + ' ON CONFLICT(ref) DO UPDATE SET n = n + 1 - live, live = 1, at = excluded.at').bind(t.ref, now),
  ]);
  return out(200, { recibida: true, oculto: !!await env.DB.prepare('SELECT live FROM mute WHERE ref = ?').bind(t.ref).first('live') });
}

// Con otro nombre se empieza de cero, salvo quien ya ha agotado las veces
export const lift = (env, id) => [
  env.DB.prepare('DELETE FROM report WHERE ref = ?1 AND NOT EXISTS (SELECT 1 FROM mute WHERE ref = ?1 AND live = 1 AND n >= ' + STRIKES + ')').bind(id),
  env.DB.prepare('UPDATE mute SET live = 0 WHERE ref = ? AND n < ' + STRIKES).bind(id),
];
export const hidden = async (env, id) => !!await env.DB.prepare('SELECT live FROM mute WHERE ref = ?').bind(id).first('live');
export const erase = (env, id) => [env.DB.prepare('DELETE FROM report WHERE ref = ?1 OR who = ?1').bind(id), env.DB.prepare('DELETE FROM mute WHERE ref = ?').bind(id)];
