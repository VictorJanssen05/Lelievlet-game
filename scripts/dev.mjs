// npm run dev: builds to .dev/, serves it on http://localhost:5173 and rebuilds when a file in src/ changes.
import { createServer } from 'node:http';
import { readFileSync, existsSync, watch } from 'node:fs';
import { join, extname, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
const root = join(dirname(fileURLToPath(import.meta.url)), '..'), dir = join(root, '.dev');
const build = () => { try { execFileSync(process.execPath, [join(root, 'scripts/build.mjs'), '--local'], { stdio: 'inherit' }); } catch { console.error('build failed'); } };
build();
let t = null; watch(join(root, 'src'), { recursive: true }, () => { clearTimeout(t); t = setTimeout(build, 150); });
const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png' };
createServer((req, res) => {
  const p = join(dir, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
  if (!p.startsWith(dir) || !existsSync(p)) { res.writeHead(404); return res.end('not found'); }
  res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream' }); res.end(readFileSync(p));
}).listen(5173, () => console.log('game on http://localhost:5173  (also on your phone via your computer\'s IP, same wifi)'));
