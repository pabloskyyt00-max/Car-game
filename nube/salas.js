// Salas públicas: un tablón con las salas que quieren que entre cualquiera. Aquí no se juega ni pasa nada de la partida:
// quien entra se conecta directamente con el anfitrión, igual que con un código.
//   GET    /salas?version=  → {salas: [{codigo, nombre, quien, modo, trazado, vueltas, clima, hora, coche, n, jugando}]}
//   POST   /salas           ← {codigo, de, nombre, version, modo, trazado, vueltas, clima, hora, coche, n, jugando}  → {dura}
//   DELETE /salas           ← {de}
// No hace falta cuenta. El anfitrión avisa cada 30 segundos; si deja de hacerlo, su sala desaparece sola. «de» es el número secreto de su
// instalación: aquí solo se guarda la señal pública que sale de él, así que nadie más puede cambiar ni quitar su anuncio.
import { out, no, body, strip, rude, sha } from './base.js';
export const LIVE = 75, FULL = 8, SHOWN = 60, BAN = 30 * 86400;
const int = (v, a, b) => Number.isInteger(v) && v >= a && v <= b;
const word = (v, empty = false) => typeof v === 'string' && (empty && v === '' || /^[a-z0-9_]{1,40}$/.test(v));
const ver = v => typeof v === 'string' && /^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(v);
const pid = de => sha('publico:' + de).then(x => x.slice(0, 16));

export async function list(url, env) {
  const v = url.searchParams.get('version');
  if (!ver(v)) return no(400, 'Petición incompleta.');
  const now = Math.floor(Date.now() / 1000);
  const q = await env.DB.prepare('SELECT code AS codigo, alias AS nombre, pid AS quien, mode AS modo, track AS trazado, laps AS vueltas, sky AS clima, hour AS hora, car AS coche, n, busy AS jugando FROM room WHERE ver = ? AND at > ? AND n < ? ORDER BY busy, n DESC, at DESC LIMIT ?').bind(v, now - LIVE, FULL, SHOWN).all();
  return out(200, { salas: q.results.map(r => ({ ...r, jugando: !!r.jugando })) });
}

export async function post(req, env) {
  const d = await body(req), now = Math.floor(Date.now() / 1000);
  if (!d || !/^[A-HJKMNP-Z2-9]{5}$/.test(d.codigo) || !/^[0-9a-f]{16}$/.test(d.de) || !ver(d.version) || !int(d.modo, 0, 9) || !word(d.trazado) || !int(d.vueltas, 1, 50)
    || !int(d.clima, 0, 20) || !int(d.hora, 0, 24) || !word(d.coche, true) || !int(d.n, 1, FULL) || typeof d.jugando !== 'boolean') return no(400, 'Petición incompleta.');
  const me = await pid(d.de);
  if (await env.DB.prepare('SELECT 1 AS x FROM mute WHERE ref = ? AND live = 1 AND at > ?').bind('sala:' + me, now - BAN).first('x')) return no(403, 'Varias personas te han denunciado: durante un mes no puedes abrir salas públicas. Con código, sí.');
  const a = strip(d.nombre).slice(0, 14).trim(), alias = a && !rude(a) ? a : 'Piloto';
  const r = await env.DB.batch([
    env.DB.prepare('DELETE FROM room WHERE at <= ? OR (code = ? AND at <= ?)').bind(now - 3600, d.codigo, now - LIVE),
    env.DB.prepare('INSERT INTO room (pid, code, alias, ver, mode, track, laps, sky, hour, car, n, busy, at) SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13 WHERE NOT EXISTS (SELECT 1 FROM room WHERE code = ?2 AND pid <> ?1) '
      + 'ON CONFLICT(pid) DO UPDATE SET code = excluded.code, alias = excluded.alias, ver = excluded.ver, mode = excluded.mode, track = excluded.track, laps = excluded.laps, sky = excluded.sky, hour = excluded.hour, car = excluded.car, n = excluded.n, busy = excluded.busy, at = excluded.at')
      .bind(me, d.codigo, alias, d.version, d.modo, d.trazado, d.vueltas, d.clima, d.hora, d.coche, d.n, d.jugando ? 1 : 0, now),
  ]);
  return r[1].meta.changes ? out(200, { dura: LIVE }) : no(409, 'Ya hay otra sala con ese código.');
}

export async function drop(req, env) {
  const d = await body(req);
  if (!d || !/^[0-9a-f]{16}$/.test(d.de)) return no(400, 'Petición incompleta.');
  await env.DB.prepare('DELETE FROM room WHERE pid = ?').bind(await pid(d.de)).run();
  return out(200, { quitada: true });
}
