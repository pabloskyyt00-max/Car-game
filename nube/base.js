// Lo que comparten todas las partes del servidor: respuestas, claves, límites y filtro de nombres
export const ABC = '23456789ABCDEFGHJKMNPQRSTVWXYZ', LEN = 16;      // sin 0/O, 1/I/L ni U; 30^16 > 2^78
export const HEAD = {
  'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,PUT,POST,DELETE,OPTIONS',
  'access-control-allow-headers': 'authorization,content-type', 'access-control-max-age': '86400',
  'cache-control': 'no-store', 'content-type': 'application/json; charset=utf-8', 'x-content-type-options': 'nosniff',
};
export const out = (code, body) => new Response(JSON.stringify(body), { status: code, headers: HEAD });
export const hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
export const sha = async t => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t)));

export function newKey() {
  let s = '';
  while (s.length < LEN) for (const x of crypto.getRandomValues(new Uint8Array(32))) if (x < 240 && s.length < LEN) s += ABC[x % 30];      // 240 = 8·30: sin sesgo
  return s;
}
export const clean = t => String(t || '').toUpperCase().replace(/[^0-9A-Z]/g, '');

export async function who(req, env) {
  const k = clean((req.headers.get('authorization') || '').replace(/^Bearer\s+/i, ''));
  if (k.length !== LEN) return null;
  return env.DB.prepare('SELECT id, rev, saved, device, size FROM account WHERE id = ?').bind(await sha('vertice:' + k)).first();
}

export async function limited(req, env, what) {
  const l = env[what];
  if (!l) return false;
  return !(await l.limit({ key: req.headers.get('cf-connecting-ip') || 'x' })).success;
}

export const no = (code, error) => out(code, { error });

export async function body(req, max = 2000) {
  if (Number(req.headers.get('content-length') || 0) > max * 2) return null;
  const t = await req.text();
  try { const d = t.length <= max ? JSON.parse(t) : null; return d && typeof d === 'object' && !Array.isArray(d) ? d : null; } catch { return null; }
}

// --- Nombres que ven otros ------------------------------------------------------------------------------------------------
const BAD = ['puta', 'puto', 'putas', 'polla', 'coño', 'cono', 'zorra', 'verga', 'nazi', 'kkk', 'shit', 'cunt', 'rape', 'dick', 'cock', 'pene', 'sexo', 'fuck', 'whore', 'bitch', 'pussy'];      // palabras enteras
const BAD_IN = ['mierda', 'follar', 'follad', 'maricon', 'subnormal', 'retrasad', 'gilipoll', 'cabron', 'pendej', 'chinga', 'culiao', 'hitler', 'nigg', 'negrata', 'fagg', 'violad', 'fuck', 'bitch', 'porn', 'pedof', 'vagina', 'suicid'];      // también dentro de otra
export const strip = t => String(t || '').normalize('NFKC').replace(/[^\p{L}\p{M}\p{N} .'\-]/gu, '').replace(/\s+/g, ' ').trim();
export const plain = t => t.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]/g, '');
// Lo mismo para alfabetos sin equivalente latino: el nombre tal cual, en minúsculas y sin separadores. Con dos signos ya es un nombre
export const nkey = t => plain(t).length > 2 ? plain(t) : 'u:' + t.toLowerCase().replace(/[ .'\-]/g, '');
export const short = t => plain(t).length < 3 && (t.match(/[\p{L}\p{N}]/gu) || []).filter(x => x > '\u024f').length < 2;
const unleet = t => plain(t).replace(/[013457]/g, x => ({ 0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't' })[x]);
export const rude = t => {
  const words = t.split(/[ .'\-]+/).map(unleet), loose = words.map(w => w.length < 3 ? w : ' ').join('').split(' ');      // y las letras sueltas, juntas
  return [...words, ...loose].some(w => BAD.includes(w) || BAD.includes(w.replace(/s$/, '')) || BAD_IN.some(b => w.includes(b)));
};
