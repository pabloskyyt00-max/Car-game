// Entrar con Google. El juego no recibe nunca nada de Google: la página enseña el botón oficial, entrega aquí el justificante firmado
// y el juego recoge la clave de su cuenta de siempre. De Google no se guarda ni el nombre ni el correo, solo una huella de su número de usuario.
//   POST   /google/entrega ← {token, vale}       la página, después de entrar. «vale» es la huella de un secreto que solo tiene el juego
//   POST   /google         ← {secreto, entrar?}  el juego pregunta hasta que esté. Con «Authorization» une la cuenta en la que ya está
//   DELETE /google         → separa la cuenta de Google; la clave sigue valiendo
// Variables del Worker: GOOGLE (identificador de cliente, público; vacío: no existe) y PIMIENTA (secreto; sin él las huellas no dicen nada).
import { out, no, sha, hex, clean, newKey, body, LEN } from './base.js';
const CERTS = 'https://www.googleapis.com/oauth2/v3/certs', WAIT = 600, enc = new TextEncoder();
const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))), un64 = t => Uint8Array.from(atob(t.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0));

export const ready = env => /^[0-9a-z-]+\.apps\.googleusercontent\.com$/.test(env.GOOGLE || '') && !!env.PIMIENTA;

let certs = { at: 0, keys: [] };
async function cert(kid, env) {
  const now = Date.now(), find = () => certs.keys.find(k => k.kid === kid && k.kty === 'RSA');
  if (now - certs.at > 3600e3 || (!find() && now - certs.at > 60e3)) {      // Google cambia sus llaves cada pocos días
    const r = await fetch(env.GOOGLE_CERTS || CERTS);
    if (!r.ok) throw new Error('certs ' + r.status);
    certs = { at: now, keys: (await r.json()).keys || [] };
  }
  return find();
}

// Comprueba la firma, para quién es, que no haya caducado y que sea la respuesta a este vale. Devuelve el número de usuario o null.
export async function verify(token, vale, env) {
  const p = String(token).split('.');
  if (p.length !== 3 || !p.every(x => /^[\w-]+$/.test(x))) return null;
  let h, d;
  try { [h, d] = p.slice(0, 2).map(x => JSON.parse(new TextDecoder().decode(un64(x)))); } catch { return null; }
  if (!h || !d || h.alg !== 'RS256') return null;
  const k = await cert(h.kid, env), now = Date.now() / 1000;
  if (!k) return null;
  const key = await crypto.subtle.importKey('jwk', { kty: 'RSA', n: k.n, e: k.e }, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  if (!await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, un64(p[2]), enc.encode(p[0] + '.' + p[1]))) return null;
  if (!['accounts.google.com', 'https://accounts.google.com'].includes(d.iss) || d.aud !== env.GOOGLE || d.nonce !== vale) return null;
  if (!(d.exp > now - 30) || !(d.iat < now + 300) || !/^\d{5,40}$/.test(d.sub)) return null;
  return d.sub;
}

async function mac(env, t) {
  const k = await crypto.subtle.importKey('raw', enc.encode(env.PIMIENTA), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return crypto.subtle.sign('HMAC', k, enc.encode(t));
}
const lock = async (env, t) => crypto.subtle.importKey('raw', await mac(env, t), 'AES-GCM', false, ['encrypt', 'decrypt']);
async function seal(env, what, text) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  return b64(iv) + '.' + b64(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await lock(env, what), enc.encode(text)));
}
async function open(env, what, box) {
  const [iv, d] = box.split('.');
  return new TextDecoder().decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: un64(iv) }, await lock(env, what), un64(d)));
}

export async function deliver(req, env) {
  const d = await body(req, 6000), now = Math.floor(Date.now() / 1000);
  if (!d || typeof d.token !== 'string' || !/^[0-9a-f]{64}$/.test(d.vale)) return no(400, 'Petición incompleta.');
  const sub = await verify(d.token, d.vale, env);
  if (!sub) return no(403, 'Google no ha confirmado esta entrada. Vuelve a intentarlo.');
  await env.DB.batch([
    env.DB.prepare('DELETE FROM google_wait WHERE until < ?').bind(now),
    env.DB.prepare('INSERT INTO google_wait (id, box, until) VALUES (?, ?, ?) ON CONFLICT(id) DO UPDATE SET box = excluded.box, until = excluded.until').bind(d.vale, await seal(env, 'espera', sub), now + WAIT),
  ]);
  return out(200, { hecho: true });
}

// La clave de la cuenta se guarda cifrada con una llave que sale del número de usuario de Google y de la pimienta, y ninguno de los dos está en la base.
export async function collect(req, env, me, full) {
  const d = await body(req), now = Math.floor(Date.now() / 1000);
  if (!d || !/^[0-9a-f]{64}$/.test(d.secreto)) return no(400, 'Petición incompleta.');
  const vale = await sha(d.secreto), w = await env.DB.prepare('SELECT box FROM google_wait WHERE id = ? AND until >= ?').bind(vale, now).first();
  if (!w) return out(202, { espera: true });
  const sub = await open(env, 'espera', w.box), g = hex(await mac(env, 'quien:' + sub)), what = 'llave:' + sub;
  const used = env.DB.prepare('UPDATE google_wait SET until = MIN(until, ?) WHERE id = ?').bind(now + 90, vale);      // vale un minuto más: si la respuesta se pierde, el juego vuelve a preguntar
  const has = async () => env.DB.prepare('SELECT account, box FROM google WHERE id = ?').bind(g).first();
  let l = await has();
  if (l && me && l.account !== me.id && !d.entrar) return out(409, { error: 'Esa cuenta de Google ya guarda otra partida.', otra: true });      // decide quien juega; el vale sigue valiendo
  if (!l && me) {
    const k = clean((req.headers.get('authorization') || '').replace(/^Bearer\s+/i, ''));
    try {
      await env.DB.batch([used, env.DB.prepare('INSERT INTO google (id, account, box, made) VALUES (?, ?, ?, ?)').bind(g, me.id, await seal(env, what, k), now)]);
      return out(200, { unida: true });
    } catch (e) {
      if (String(e && e.message).includes('google.account')) { await used.run(); return no(409, 'Esta partida ya está unida a otra cuenta de Google. Sepárala antes de unir una nueva.'); }
      l = await has();      // a la vez desde otro dispositivo
      if (!l || l.account !== me.id) throw e;
    }
  }
  if (!l) {
    if (await full()) return no(503, 'Hoy no se pueden crear más cuentas. Prueba mañana.');
    const k = newKey(), id = await sha('vertice:' + k);
    try {
      await env.DB.batch([used, env.DB.prepare('INSERT INTO account (id, made, rev, saved, device, size) VALUES (?, ?, 0, 0, \'\', 0)').bind(id, now), env.DB.prepare('INSERT INTO google (id, account, box, made) VALUES (?, ?, ?, ?)').bind(g, id, await seal(env, what, k), now)]);
      return out(201, { clave: k, nueva: true });
    } catch (e) { l = await has(); if (!l) throw e; }
  }
  await used.run();
  if (me && l.account === me.id) return out(200, { unida: true });
  const k = await open(env, what, l.box);
  return k.length === LEN ? out(200, { clave: k }) : no(500, 'No se ha podido abrir la cuenta.');
}

export const linked = async (env, id) => !!await env.DB.prepare('SELECT 1 AS n FROM google WHERE account = ?').bind(id).first();
export const unlink = (env, id) => env.DB.prepare('DELETE FROM google WHERE account = ?').bind(id);
