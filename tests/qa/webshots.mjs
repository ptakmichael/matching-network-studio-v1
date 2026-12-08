// Reference screenshots of the web edition, for side-by-side review of the port.
//
//   node tests/qa/webshots.mjs <MN_Studio.html> <out dir> [shots.json]
//
// Paths are WSL paths. For each shot a copy of the page is written with two
// scripts added: a shim that runs the compute worker on the main thread (so
// headless Edge's virtual time waits for it), and a driver that clicks through
// the steps of the shot, waiting for the application to go idle after each.
// Edge's --screenshot then captures the final state. Messages are cloned both
// ways, as a real worker's are: the page must never share objects with the engine.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const EDGE = '/mnt/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
const [HTML, OUT, SHOTS] = process.argv.slice(2).map(p => p && path.resolve(p));
const win = p => execFileSync('wslpath', ['-w', p]).toString().trim();
const shim = `<script>(() => {
  const srcs = new Map(); let n = 0; const RB = window.Blob;
  window.Blob = function (parts, opt) { const b = new RB(parts, opt); try { b.__src = parts.join(''); } catch (e) {} return b; };
  window.Blob.prototype = RB.prototype;
  const cou = URL.createObjectURL.bind(URL);
  URL.createObjectURL = b => { if (b && b.__src && /onmessage/.test(b.__src)) { const k = 'shim:' + (++n); srcs.set(k, b.__src); return k; } return cou(b); };
  window.Worker = class {
    constructor(url) {
      const me = this, s = { postMessage: d => { if (!me.dead) setTimeout(() => me.onmessage && me.onmessage({ data: structuredClone(d) }), 0); } };
      s.self = s; this.s = s; new Function('self', srcs.get(url))(s);
    }
    postMessage(d) { setTimeout(() => { if (!this.dead) this.s.onmessage({ data: structuredClone(d) }); }, 0); }
    terminate() { this.dead = true; }
  };
})();</script>`;
const driver = steps => `<script>window.addEventListener('load', () => {
  try { localStorage.clear(); } catch (e) {}
  const steps = ${JSON.stringify(steps)};
  const busy = () => { const b = document.getElementById('barw'); return b && b.style.display !== 'none'; };
  const q = s => document.querySelector(s);
  let i = 0;
  const next = () => {
    if (i >= steps.length) return;
    const [op, a, b] = steps[i++];
    if (op === 'wait') { const w = () => (busy() ? setTimeout(w, 200) : setTimeout(next, 400)); return setTimeout(w, 300); }
    if (op === 'sleep') return setTimeout(next, a);
    if (op === 'click') { const e = q(a); if (e) e.click(); else console.error('missing', a); }
    if (op === 'set') { const e = q(a); e.value = b; e.dispatchEvent(new Event('input', { bubbles: true })); e.dispatchEvent(new Event('change', { bubbles: true })); }
    if (op === 'js') { (0, eval)(a); }
    setTimeout(next, 100);
  };
  setTimeout(next, 200);
});</script>`;
const page = fs.readFileSync(HTML, 'utf8');
const shots = SHOTS ? JSON.parse(fs.readFileSync(SHOTS, 'utf8')) : JSON.parse(fs.readFileSync(path.join(path.dirname(new URL(import.meta.url).pathname), 'webshots.json'), 'utf8'));
fs.mkdirSync(OUT, { recursive: true });
const tmp = fs.mkdtempSync(path.join(OUT, '.tmp-'));
for (const [name, steps] of Object.entries(shots)) {
  const f = path.join(tmp, `${name}.html`);
  fs.writeFileSync(f, page.replace('<head>', '<head>' + shim).replace('</body>', driver(steps) + '</body>'));
  const png = path.join(OUT, `${name}.png`);
  const t0 = Date.now();
  try {
    execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--window-size=1600,1000', '--virtual-time-budget=900000',
      `--user-data-dir=${win(tmp)}\\profile`, `--screenshot=${win(png)}`, 'file:///' + win(f).replace(/\\/g, '/')], { stdio: 'ignore', timeout: 600000 });
  } catch (e) { console.log(name, 'edge exited', e.status); }
  console.log(name, fs.existsSync(png) ? 'ok' : 'MISSING', ((Date.now() - t0) / 1000).toFixed(1) + ' s');
}
fs.rmSync(tmp, { recursive: true, force: true });
