// node local.mjs [puerto] [sinlimite]: el mismo Worker con su D1, en esta máquina
import { Miniflare } from 'miniflare'; import fs from 'fs';
const N = '/home/user/vertice/nube/';
export async function up(port = 0, lim = true) {
  const mf = new Miniflare({ modules: true, script: fs.readFileSync(N + 'src.js', 'utf8'), compatibilityDate: '2026-08-01', d1Databases: { DB: 'vertice-nube' }, port, host: '127.0.0.1',
    ...(lim ? { ratelimits: { NEW: { namespace_id: '7001', simple: { limit: 5, period: 60 } }, USE: { namespace_id: '7002', simple: { limit: 60, period: 60 } } } } : {}) });
  const db = await mf.getD1Database('DB'); for (const q of fs.readFileSync(N + 'tablas.sql', 'utf8').split(';')) if (q.trim()) await db.prepare(q).run();
  return { mf, db, url: String(await mf.ready).replace(/\/$/, '') };
}
if (process.argv[1].endsWith('local.mjs')) { const r = await up(Number(process.argv[2] || 8788), process.argv[3] !== 'sinlimite'); console.log('escuchando', r.url); }
