// Builds the game: concatenates the source files (order in src/manifest.json) into one page.
// All files share one scope, so a file may use names defined in files listed before it.
//   node scripts/build.mjs          -> dist/ (libraries from the CDN, ready to host)
//   node scripts/build.mjs --local  -> .dev/ (libraries from node_modules, for npm run dev and tests)
import { readFileSync, writeFileSync, mkdirSync, cpSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const local = process.argv.includes('--local');
const out = join(root, local ? '.dev' : 'dist');
const pkg = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'));
const v = (name) => pkg.dependencies[name].replace(/^[\^~]/, '');

const manifest = JSON.parse(readFileSync(join(root, 'src/manifest.json'), 'utf8'));
const code = manifest.map((f) => {
  let s = readFileSync(join(root, f), 'utf8');
  s = s.replace(/^if \(typeof module !== 'undefined'\) module\.exports.*$/m, '');
  return `// ---- ${f} ----\n${s}`;
}).join('\n');

const libs = local
  ? { three: './node_modules/three/build/three.module.js', addons: './node_modules/three/examples/jsm/', cannon: './node_modules/cannon-es/dist/cannon-es.js' }
  : { three: `https://cdn.jsdelivr.net/npm/three@${v('three')}/build/three.module.js`, addons: `https://cdn.jsdelivr.net/npm/three@${v('three')}/examples/jsm/`, cannon: `https://cdn.jsdelivr.net/npm/cannon-es@${v('cannon-es')}/dist/cannon-es.js` };

const html = readFileSync(join(root, 'src/index.html'), 'utf8')
  .replace('__THREE__', libs.three).replace('__ADDONS__', libs.addons).replace('__CANNON__', libs.cannon)
  .replace('__CODE__', () => code);
mkdirSync(out, { recursive: true });
writeFileSync(join(out, 'index.html'), html);
for (const f of readdirSync(join(root, 'public'))) cpSync(join(root, 'public', f), join(out, f));
if (local) cpSync(join(root, 'node_modules'), join(out, 'node_modules'), { recursive: true, filter: (p) => !p.includes('.cache') && (p.endsWith('node_modules') || /node_modules[\\/](three|cannon-es)([\\/]|$)/.test(p)) });
console.log(`built ${join(out, 'index.html')} (${(html.length / 1024).toFixed(0)} KB, ${manifest.length} source files)`);
