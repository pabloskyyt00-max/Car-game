// Mercado entre jugadores. El coche se guarda aquí mientras está a la venta: ya no está en ningún garaje.
//   GET  /mercado?clase=…&orden=nuevo|precio&desde=n  → {lista, total}: a la vista de cualquiera
//   GET  /mercado/mio                                 → mis anuncios: a la venta, caducados y vendidos sin cobrar
//   POST /mercado ← {que, op, …}
//     poner {coche, clase, precio, apodo}   precio {n, precio}   retirar {n}   comprar {n, precio}   cobrar {n}
// «op» es un número que elige el juego. Repetir la misma petición, si se perdió la respuesta, contesta lo mismo y no hace nada dos veces.
import { out, no, body, strip, rude } from './base.js';
import { PRICES } from './precios.js';
import { tag, hidden, HIDDEN } from './denuncias.js';
const MAX = 5, DAYS = 7, PAGE = 20, CLASSES = ['D', 'C', 'B', 'A', 'S', 'R'], SALE = 0, SOLD = 1, BACK = 2, PAID = 3;

export const top = id => PRICES[id] * 2 + 200000;
const priced = (id, n) => Number.isInteger(n) && n >= 500 && n <= top(id);

// De un coche solo se guardan números, sí o no y palabras cortas del propio juego
export function tidy(v, deep = 0) {
  if (v === null || typeof v === 'boolean' || (typeof v === 'number' && Number.isFinite(v))) return v;
  if (typeof v === 'string') return v.length <= 32 && /^[\p{L}\p{N}_ .·+-]*$/u.test(v) ? v : '';
  if (deep > 5 || typeof v !== 'object') return null;
  if (Array.isArray(v)) return v.slice(0, 40).map(x => tidy(x, deep + 1));
  return Object.fromEntries(Object.entries(v).slice(0, 60).filter(([k]) => /^[\p{L}\p{N}_ .-]{1,32}$/u.test(k) && !['plate', 'art', 'ads', 'uid', '__proto__'].includes(k)).map(([k, x]) => [k, tidy(x, deep + 1)]));
}

const line = async (r, me) => ({ n: r.n, quien: await tag(r.id), coche: JSON.parse(r.data), clase: r.cls, precio: r.price, apodo: r.hid && !(me && r.id === me.id) ? 'Piloto' : r.alias, desde: r.made, hasta: r.until, estado: r.state, tuyo: !!me && r.id === me.id });

export async function list(url, env, me) {
  const p = url.searchParams, k = p.get('clase') || '', from = Number(p.get('desde') || 0), now = Math.floor(Date.now() / 1000);
  if ((k && !CLASSES.includes(k)) || !Number.isInteger(from) || from < 0 || from > 10000) return no(400, 'Petición incompleta.');
  const where = ' FROM ad WHERE state = 0 AND until > ?' + (k ? ' AND cls = ?' : ''), args = k ? [now, k] : [now];
  const [l, c] = await env.DB.batch([
    env.DB.prepare('SELECT *, ' + HIDDEN('ad.id') + where + ' ORDER BY ' + (p.get('orden') === 'precio' ? 'price, n' : 'n DESC') + ' LIMIT ' + PAGE + ' OFFSET ' + from).bind(...args),
    env.DB.prepare('SELECT COUNT(*) AS n' + where).bind(...args),
  ]);
  return out(200, { lista: await Promise.all(l.results.map(r => line(r, me))), total: c.results[0].n });
}

export const mine = async (env, me) => ({ oculto: await hidden(env, me.id), mios: await Promise.all((await env.DB.prepare('SELECT * FROM ad WHERE id = ? AND state IN (0, 1) ORDER BY n DESC').bind(me.id).all()).results.map(r => line(r, me))) });

export async function act(req, env, me) {
  const d = await body(req, 20_000), now = Math.floor(Date.now() / 1000), DB = env.DB;
  if (!d || !/^[0-9a-f]{16}$/.test(d.op) || (d.que !== 'poner' && !Number.isInteger(d.n))) return no(400, 'Petición incompleta.');
  const get = (cond, ...a) => DB.prepare('SELECT * FROM ad WHERE ' + cond).bind(...a).first();
  const more = async x => out(200, { ...x, ...await mine(env, me) });
  switch (d.que) {
    case 'poner': {
      const old = await get('op = ?', d.op);
      if (old) return old.id === me.id ? await more({ n: old.n }) : no(409, 'Petición repetida.');
      const c = d.coche && typeof d.coche === 'object' && !Array.isArray(d.coche) ? tidy(d.coche) : null, alias = strip(d.apodo).slice(0, 14) || 'Piloto', data = JSON.stringify(c);
      if (!c || typeof c.id !== 'string' || !Object.hasOwn(PRICES, c.id) || data.length > 6000 || !CLASSES.includes(d.clase)) return no(400, 'Ese coche no se puede poner a la venta.');
      if (rude(alias)) return no(422, 'Ese nombre de piloto no se puede usar.');
      if (!priced(c.id, d.precio)) return no(422, 'Ese precio no vale para ese coche.');
      await DB.batch([
        DB.prepare('INSERT INTO ad (op, id, alias, car, cls, price, data, made, until, state, buyer, deal, at) SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, 0, \'\', \'\', ?8 WHERE (SELECT COUNT(*) FROM ad WHERE id = ?2 AND state IN (0, 1)) < ' + MAX + ' ON CONFLICT(op) DO NOTHING').bind(d.op, me.id, alias, c.id, d.clase, d.precio, data, now, now + DAYS * 86400),
        DB.prepare('DELETE FROM ad WHERE state IN (2, 3) AND at < ?').bind(now - 60 * 86400),
      ]);
      const r = await get('op = ? AND id = ?', d.op, me.id);
      return r ? await more({ n: r.n }) : no(409, 'Ya tienes ' + MAX + ' coches en el mercado.');
    }
    case 'precio': {      // cambiarlo renueva los siete días
      const r = await get('n = ? AND id = ?', d.n, me.id);
      if (!r) return no(404, 'Ese anuncio ya no existe.');
      if (!priced(r.car, d.precio)) return no(422, 'Ese precio no vale para ese coche.');
      const u = await DB.prepare('UPDATE ad SET price = ?, until = ?, at = ? WHERE n = ? AND state = 0').bind(d.precio, now + DAYS * 86400, now, d.n).run();
      return u.meta.changes ? await more({}) : no(409, 'Ese coche ya está vendido.');
    }
    case 'retirar': {
      await DB.prepare('UPDATE ad SET state = 2, deal = ?, at = ? WHERE n = ? AND id = ? AND state = 0').bind(d.op, now, d.n, me.id).run();
      const r = await get('n = ? AND id = ?', d.n, me.id);
      return !r ? no(404, 'Ese anuncio ya no existe.') : r.state === BACK && r.deal === d.op ? await more({ coche: JSON.parse(r.data) }) : no(409, r.state === BACK ? 'Ese coche ya lo habías recogido.' : 'Ese coche ya está vendido.');
    }
    case 'comprar': {
      const r = await get('n = ?', d.n);
      if (r && r.id === me.id) return no(409, 'Ese coche es tuyo.');
      await DB.prepare('UPDATE ad SET state = 1, buyer = ?, deal = ?, at = ? WHERE n = ? AND state = 0 AND until > ? AND price = ? AND id <> ?').bind(me.id, d.op, now, d.n, now, d.precio, me.id).run();
      const x = await get('n = ?', d.n);
      if (x && x.buyer === me.id && x.deal === d.op) return await more({ coche: JSON.parse(x.data) });
      return no(409, x && x.state === SALE && x.until > now ? 'Ha cambiado de precio: vuelve a mirarlo.' : 'Ese coche ya no está a la venta.');
    }
    case 'cobrar': {      // el número de la compra se queda: si quien compra perdió la respuesta, aún puede pedir su coche
      await DB.prepare('UPDATE ad SET state = 3, cash = ?, at = ? WHERE n = ? AND id = ? AND state = 1').bind(d.op, now, d.n, me.id).run();
      const r = await get('n = ? AND id = ?', d.n, me.id);
      return r && r.state === PAID && r.cash === d.op ? await more({ precio: r.price }) : no(409, 'Esa venta ya está cobrada.');
    }
  }
  return no(400, 'Petición incompleta.');
}

// Al borrar la cuenta se van sus anuncios, y su huella de lo que compró
export const erase = (env, id) => [env.DB.prepare('DELETE FROM ad WHERE id = ?').bind(id), env.DB.prepare('UPDATE ad SET buyer = \'\' WHERE buyer = ?').bind(id)];
