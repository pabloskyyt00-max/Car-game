 import crypto from 'crypto';
let bad = 0; const ok = (c, t) => { if (!c) bad++; console.log(c ? 'bien' : 'MAL ', t); };
const url='https://vertice-nube.vertice-juego.workers.dev';
const call = async (m, p, k, b) => { const r = await fetch(url + p, { method: m, headers: k ? { authorization: 'Bearer ' + k } : {}, body: b === undefined ? undefined : typeof b === 'string' ? b : JSON.stringify(b) }); return [r.status, await r.json().catch(() => null), r.headers]; };
const part = n => { const d = crypto.randomBytes(n).toString('base64'); return { datos: d, suma: crypto.createHash('sha256').update(d).digest('hex') }; };
let [c, j, h] = await call('POST', '/cuenta'); ok(c === 201 && /^[2-9A-HJKMNP-TV-Z]{16}$/.test(j.clave), 'crea una cuenta con clave de 16 letras'); const k = j.clave;
ok(h.get('access-control-allow-origin') === '*' && h.get('cache-control') === 'no-store', 'cabeceras para el navegador');
[c, j] = await call('GET', '/estado', k); ok(c === 200 && j.rev === 0, 'cuenta vacía en la revisión 0');
[c] = await call('GET', '/partida', k); ok(c === 404, 'todavía sin partida');
const a = part(90000); [c, j] = await call('PUT', '/partida', k, { base: 0, equipo: 'PC\u0007', ...a }); ok(c === 200 && j.rev === 1 && j.equipo === 'PC', 'guarda la primera');
[c, j] = await call('GET', '/partida', k.toLowerCase().replace(/(.{4})/g, '$1-')); ok(c === 200 && j.datos === a.datos && j.suma === a.suma && j.rev === 1, 'se lee idéntica, con la clave en minúsculas y con guiones');
[c, j] = await call('PUT', '/partida', k, { base: 0, equipo: 'Móvil', ...part(100) }); ok(c === 409 && j.rev === 1 && j.equipo === 'PC', 'quien va atrasado no pisa: 409');
[c, j] = await call('GET', '/partida', k); ok(j.datos === a.datos, 'y la partida sigue intacta');
const race = await Promise.all([...Array(12)].map((_, i) => { const p = part(5000); return call('PUT', '/partida', k, { base: 1, equipo: 'E' + i, ...p }).then(r => [...r, p]); }));
const win = race.filter(r => r[0] === 200); ok(win.length === 1 && race.filter(r => r[0] === 409).length === 11, 'doce a la vez: entra uno y once reciben 409');
[c, j] = await call('GET', '/partida', k); ok(j.rev === 2 && j.datos === win[0][3].datos && j.equipo === win[0][1].equipo, 'los datos guardados son los de quien ganó');
[c, j] = await call('PUT', '/partida', k, { base: 2, equipo: 'x', ...part(1_000_000) }); ok(c === 200, 'cabe 1 MB'); 
[c] = await call('PUT', '/partida', k, { base: 3, equipo: 'x', ...part(1_100_000) }); ok(c === 413, 'más no: 413');
for (const [b, t] of [['{', 'JSON roto'], ['null', 'nulo'], [{}, 'vacío'], [{ base: -1, ...part(50) }, 'base negativa'], [{ base: 3, datos: 'hola que tal <script> amigos', suma: 'a'.repeat(64) }, 'datos que no son base64'], [{ base: 3, datos: part(50).datos, suma: 'zz' }, 'suma mala']]) { [c] = await call('PUT', '/partida', k, b); ok(c === 400, 'rechaza ' + t); }
[c, j] = await call('GET', '/estado', k); ok(j.rev === 3, 'nada de eso cambia la revisión');
for (const q of ['', 'AAAA', 'A'.repeat(16), "' OR 1=1 --       "]) { [c] = await call('GET', '/partida', q || undefined); ok(c === 401, 'clave «' + q + '»: 401'); }
const k2 = (await call('POST', '/cuenta'))[1].clave; await call('PUT', '/partida', k2, { base: 0, equipo: 'otra', ...part(300) });
[c] = await call('GET', '/loquesea', k); ok(c === 404, 'ruta que no existe');
[c] = await call('DELETE', '/cuenta', k); ok(c === 200, 'borra la cuenta'); [c] = await call('GET', '/estado', k); ok(c === 401, 'y deja de existir');
ok((await call('GET', '/partida', k2))[0] === 200, 'sin tocar la de otro');
const pre = await fetch(url + '/partida', { method: 'OPTIONS' }); ok(pre.status === 204 && pre.headers.get('access-control-allow-headers').includes('authorization'), 'permiso previo del navegador');
[c] = await call('DELETE', '/cuenta', k2); ok(c === 200, 'limpio la segunda cuenta de prueba');
const cs = []; const ks = []; for (let i = 0; i < 9; i++) { const r = await call('POST', '/cuenta'); cs.push(r[0]); if (r[0] === 201) ks.push(r[1].clave); } console.log('     altas seguidas', cs.join(' ')); ok(cs.includes(429), 'frena las altas en cadena'); for (const q of ks) await call('DELETE', '/cuenta', q);
console.log('fallos', bad); process.exit(bad ? 1 : 0);
