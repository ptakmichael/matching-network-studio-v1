// Reference values from the web edition's JavaScript engine, for the MATLAB port's tests.
//
//   node tools/make_reference.mjs <path to web app/src> tests/ref/reference.json
//
// Every case is random but seeded, so the file is reproducible. The MATLAB tests
// (tests/EngineParityTest.m) read it and compare the port case by case.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const SRC = path.resolve(process.argv[2]);
const OUT = path.resolve(process.argv[3]);
const imp = p => import(pathToFileURL(path.join(SRC, p)).href);
const core = await imp('engine/core.js');
const ex = await imp('engine/exact.js');
const { zopt } = await imp('engine/zopt.js');
const lad = await imp('engine/ladder.js');
const { geo } = await imp('engine/geo.js');
const { fminsearch } = await imp('engine/nm.js');
const field = await imp('engine/field.js');
const lim = await imp('engine/limits.js');
const ls = await imp('engine/loadset.js');
const mc = await imp('engine/mc.js');
const net = await imp('engine/netlist.js');
const solve = await imp('engine/solve.js');
const { isolines } = await imp('ui/contour.js');
const { schematicSVG } = await imp('ui/schematic.js');

let seed = 20261207;
const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const lr = (a, b) => Math.exp(Math.log(a) + (Math.log(b) - Math.log(a)) * rnd());
const A = v => Array.from(v);
const R = {};

// ---------------------------------------------------------------- core
R.gain = [];
for (let i = 0; i < 300; i++) {
  const N = 1 + Math.floor(rnd() * 7);
  const X = Array.from({ length: N }, () => (rnd() < 0.5 ? -1 : 1) * lr(0.05, 500));
  const kind = Array.from({ length: N }, () => (rnd() < 0.5 ? 1 : 2));
  const QL = lr(2, 300), QC = lr(2, 3000);
  const ZL = [lr(0.05, 500), (rnd() - 0.5) * 400], Zs = [lr(1, 200), (rnd() - 0.5) * 100];
  const g = core.gainq(X, kind, ZL, Zs, QL, QC);
  const t = core.trace(X, kind, core.esr(X, QL, QC), ZL, 12);
  R.gain.push({ X, kind, QL, QC, ZL, Zs, eta_tot: g.eta_tot, eta_loss: g.eta_loss, eta_match: g.eta_match, Zin: g.Zin,
    etaq: core.etaq(X, kind, ZL[0], ZL[1], Zs[0], Zs[1], QL, QC), trace_re: t.re, trace_im: t.im, trace_nodes: t.nodes,
    metrics: core.metrics(QL, QC, ZL, Zs), desc: core.describe(X, kind), refdes: core.refdes(X, kind) });
}
R.eng = [];
for (const [v, u, s] of [[1.234e-9, 'H', 4], [4.7e-12, 'F', 4], [50, 'Ω', 4], [0.0123, 'Ω', 3], [1e-5, 'Ω', 3], [12345, 'Ω', 4], [999.96, 'Ω', 4],
  [2.2e-6, 'H', 3], [0, 'F', 4], [1e-20, 'F', 4], [3e14, 'Hz', 4], [-4.5e-3, '', 4], [433e6, 'Hz', 4], [0.1, 'H', 2], [1.5e-7, 'Ω', 4]]) R.eng.push({ v, u, s, out: core.eng(v, u, s) });
R.fmt = [];
for (const v of [433e6, 1.07e-2, 0.240441, 90.559741, 50, 1e-7, 123456789, -0.5, 1, 3.14159265358979, 1e21, 2.5e-5]) R.fmt.push({ v, E9: core.fmtE(v, 9), G6: core.fmtG(v), G4: core.fmtG(v, 4) });
R.nrange = ['6', '2-8', '2,4,6', '3-9:2', '2-4, 8', ' 5 ; 1 ', '9-3'].map(s => ({ s, out: core.nrange(s) }));
R.nrange_bad = ['', 'a', '0', '13', '1-9', '2-4:0'];
{
  const u = core.rng(12345), v = [];
  for (let i = 0; i < 50; i++) v.push(u());
  const w = core.rng(987654321), z = [];
  for (let i = 0; i < 20; i++) z.push(w.normal());
  R.rng = { u12345: v, n987654321: z };
}
{ // Nelder-Mead on Rosenbrock and a quadratic
  const ros = p => 100 * (p[1] - p[0] * p[0]) ** 2 + (1 - p[0]) ** 2;
  const r1 = fminsearch(ros, [-1.2, 1], {}), r2 = fminsearch(ros, [-1.2, 1], { tolX: 1e-10, tolF: 1e-13, maxEval: 6000, maxIter: 6000 });
  const q = p => (p[0] - 3) ** 2 + 2 * (p[1] + 1) ** 2 + (p[2] - 0.5) ** 2 + p[0] * p[2];
  const r3 = fminsearch(q, [0, 0, 0], { tolX: 1e-10, tolF: 1e-13, maxEval: 6000, maxIter: 6000 });
  R.nm = [{ x: r1.x, f: r1.f, evals: r1.evals }, { x: r2.x, f: r2.f, evals: r2.evals }, { x: r3.x, f: r3.f, evals: r3.evals }];
}

// --------------------------------------------------------- closed forms
R.exact = [];
for (let i = 0; i < 1500; i++) {
  const QL = lr(2, 300), QC = lr(2, 3000);
  const RL = lr(0.02, 1000), tL = rnd() < 0.2 ? 0 : (rnd() < 0.15 ? (rnd() < 0.5 ? 1 : -1) * lr(1, 5000) : Math.tan((rnd() - 0.5) * Math.PI * 0.98));
  const Rt = lr(0.02, 1000), tt = Math.tan((rnd() - 0.5) * Math.PI * 0.995);
  const info = {};
  const e = ex.exact(RL, RL * tL, Rt, Rt * tt, QL, QC, info);
  R.exact.push({ ZL: [RL, RL * tL], Zt: [Rt, Rt * tt], QL, QC, e, case: info.case });
}
R.bound = [];
for (let i = 0; i < 120; i++) {
  const QL = lr(2, 300), QC = lr(2, 3000), ZL = [lr(0.05, 500), (rnd() - 0.5) * 200];
  const Zr = Array.from({ length: 7 }, () => lr(0.05, 500)), Zi = Zr.map(r => r * Math.tan((rnd() - 0.5) * 3));
  const b = ex.bound(QL, QC, ZL, Float64Array.from(Zr), Float64Array.from(Zi));
  R.bound.push({ QL, QC, ZL, Zr, Zi, eta: A(b.eta_max).map(v => (Number.isNaN(v) ? null : v)), flag: A(b.flag), valid: b.valid });
}
R.ceil = [];
for (let i = 0; i < 25; i++) {
  const QL = lr(5, 200), QC = lr(5, 2000), ZL = [lr(0.1, 300), (rnd() - 0.5) * 100], Zs = [lr(5, 100), (rnd() - 0.5) * 40];
  const c = ex.ceilingScan(ZL, Zs, QL, QC);
  R.ceil.push({ QL, QC, ZL, Zs, eta: c.valid ? c.eta_tot : null, Zin: c.valid ? c.Zin : null, valid: c.valid });
}
R.zopt = [];
for (let i = 0; i < 600; i++) {
  const QL = lr(2, 200), QC = lr(2, 400), RL = lr(0.05, 500);
  const tL = rnd() < 0.25 ? 0 : (rnd() < 0.15 ? -lr(QC * 1.01, QC * 50) : Math.tan((rnd() - 0.5) * Math.PI * 0.98));
  const Rs = lr(1, 100), ts = rnd() < 0.3 ? 0 : Math.tan((rnd() - 0.5) * Math.PI * 0.9);
  const o = zopt([RL, RL * tL], [Rs, Rs * ts], QL, QC);
  R.zopt.push({ ZL: [RL, RL * tL], Zs: [Rs, Rs * ts], QL, QC, eta: o.eta_tot, Zin: o.Zin || null, eta_loss: o.eta_loss ?? null, eta_match: o.eta_match ?? null, case: o.case ?? '', family: o.family ?? '', kind: o.Zin ? lim.kindOf(o, [RL, RL * tL]) : -1 });
}
R.exactOpt = [];
for (let i = 0; i < 12; i++) {
  const c = R.zopt[i];
  const o = ex.exactOpt(c.ZL, c.Zs, c.QL, c.QC);
  R.exactOpt.push({ i, eta: o.eta_tot, Zin: o.Zin });
}

// --------------------------------------------------------------- ladders
R.ladder = [];
const topos = ['lowpass', 'highpass', 'free'];
for (let i = 0; i < 18; i++) {
  const QL = lr(10, 100), QC = lr(20, 1000), ZL = [lr(0.1, 300), (rnd() - 0.5) * 200], Zs = [lr(5, 100), (rnd() - 0.5) * 40];
  const N = 1 + (i % 4), topo = topos[i % 3], sd = 1000 + i;
  const s = lad.ladder(N, ZL, Zs, QL, QC, topo, { ntry: 10, rand: core.rng(sd) });
  R.ladder.push({ QL, QC, ZL, Zs, N, topo, seed: sd, ntry: 10, eta: s.eta_tot, X: s.X, kind: s.kind, order: s.order, desc: s.desc || '' });
}
R.lsection = [];
for (let i = 0; i < 60; i++) {
  const QL = lr(10, 200), QC = lr(20, 2000), Z0 = [lr(0.1, 300), (rnd() - 0.5) * 200], Z2 = [lr(5, 100), (rnd() - 0.5) * 40];
  const s = lad.lsection(Z0, Z2, QL, QC);
  R.lsection.push({ QL, QC, Z0, Z2, found: !!s, X: s ? s.X : [], kind: s ? s.kind : [], eta_loss: s ? s.eta_loss : null });
}

// ------------------------------------------------------------- Dijkstra
R.geo = [];
for (let i = 0; i < 4; i++) {
  const QL = lr(10, 100), QC = lr(20, 1000), ZL = [lr(0.2, 100), (rnd() - 0.5) * 100], Zs = [lr(10, 100), (rnd() - 0.5) * 20];
  const nu = [41, 61, 91, 41][i], nt = Math.max(11, Math.round(0.83 * nu));
  const g = geo(ZL, Zs, QL, QC, { nu, nt, ring: 2, nmag: 30 });
  R.geo.push({ QL, QC, ZL, Zs, nu, nt, nmag: 30, eta_loss: A(g.eta_loss).map(v => (Number.isFinite(v) ? v : -1)), opt: g.eta_tot_opt, Zin_opt: g.Zin_opt,
    edges: g.edges, X: g.X || [], kind: g.kind || [], eta_exact: g.eta_exact ?? null, target_loss: g.eta_loss_target });
}

// ------------------------------------------------------------ fields, limits
const nn = v => (Number.isFinite(v) ? v : null);
const AN = v => Array.from(v, nn);
R.field = [];
for (let i = 0; i < 4; i++) {
  const p = { ZL: [lr(0.1, 100), (rnd() - 0.5) * 200], Zs: [lr(5, 100), (rnd() - 0.5) * 30], QL: lr(10, 200), QC: lr(20, 2000), Z0: 50 };
  const w = i < 2 ? [-1, 1, -1, 1] : [-0.6 + 0.2 * rnd(), 0.3, -0.4, 0.5 * rnd()];
  const F = field.fieldGrid(p, w[0], w[1], w[2], w[3], 37);
  const pts = Array.from({ length: 12 }, () => { const r = Math.sqrt(rnd()) * 1.02, a = 2 * Math.PI * rnd(); return [r * Math.cos(a), r * Math.sin(a)]; });
  R.field.push({ p, w, n: 37, xs: A(F.xs), ys: A(F.ys), loss: AN(F.loss), match: AN(F.match), tot: AN(F.tot),
    at: pts.map(([x, y]) => { const f = field.fieldAt(p, x, y); return f ? { x, y, ok: true, z: f.z, el: nn(f.eta_loss), em: f.eta_match, et: nn(f.eta_tot) } : { x, y, ok: false }; }) });
}
R.limits = [];
for (let i = 0; i < 3; i++) {
  const p = { Zs: [lr(5, 100), (rnd() - 0.5) * 30], QL: lr(10, 200), QC: lr(20, 2000), Z0: 50 };
  const w = i < 2 ? [-1, 1, -1, 1] : [-0.9, -0.2, -0.3, 0.4];
  const n = 31, L = lim.limitsRows(p, w[0], w[1], w[2], w[3], n, 0, n);
  R.limits.push({ p, w, n, tot: AN(L.tot), loss: AN(L.loss), match: AN(L.match), kind: A(L.kind), zr: AN(L.zr), zi: AN(L.zi) });
}

// ----------------------------------------------------------------- load sets
const csv = (head, rows, sep = ',') => [head.join(sep), ...rows.map(r => r.join(sep))].join('\n');
const states = Array.from({ length: 30 }, (_, i) => [lr(0.3, 20), 40 + 60 * rnd(), 400 + i]);
const texts = [
  ['hfss.csv', csv(['"Freq [MHz]"', '"re(Z(1,1)) []"', '"im(Z(1,1)) []"', '"Lp [mm]"'], states.map(s => [433, s[0], s[1], s[2] / 100]))],
  ['rx.csv', csv(['R', 'X', 'temp'], states.slice(0, 12).map(s => [s[0].toFixed(5), s[1].toFixed(5), s[2]]))],
  ['plain.txt', states.slice(0, 8).map(s => `${s[0]}\t${s[1]}`).join('\n')],
  ['cplx.csv', csv(['id', 'Z'], states.slice(0, 9).map((s, i) => [i, `${s[0].toFixed(4)}${s[1] < 0 ? '-' : '+'}${Math.abs(s[1]).toFixed(4)}j`]))],
  ['ant.s1p', ['! test', '# MHz S RI R 50', ...states.slice(0, 6).map((s, i) => { const d = (s[0] + 50) ** 2 + s[1] ** 2; const a = ((s[0] - 50) * (s[0] + 50) + s[1] * s[1]) / d, b = (s[1] * (s[0] + 50) - (s[0] - 50) * s[1]) / d; return `${420 + i} ${a} ${b}`; })].join('\n')],
  ['ma.s1p', ['# GHz S MA R 50', '0.433 0.5 -30', '0.434 0.7 45.5'].join('\n')],
  ['Zre_traces.csv', csv(['Freq [MHz]', 're(Z(1,1)) [] - Lp=1mm', 're(Z(1,1)) [] - Lp=2mm', 're(Z(1,1)) [] - Lp=3mm'], [[430, 1, 2, 3], [433, 1.5, 2.5, 3.5], [436, 2, 3, 4]])],
  ['Zim_traces.csv', csv(['Freq [MHz]', 'im(Z(1,1)) [] - Lp=1mm', 'im(Z(1,1)) [] - Lp=2mm', 'im(Z(1,1)) [] - Lp=3mm'], [[430, 80, 81, 82], [433, 85, 86, 87], [436, 90, 91, 92]])],
];
const pack = q => (q.kind === 'wide' ? { kind: 'wide', isRe: q.isRe, labels: q.labels, values: q.values, freq: q.freq }
  : { kind: 'flat', R: q.R, X: q.X, format: q.format, params: Object.entries(q.params).map(([name, values]) => ({ name, values: values.map(nn) })) });
const parsed = texts.map(([name, text]) => ls.parseFile(text, name, 433));
R.parse = texts.map(([name, text], i) => ({ name, text, out: pack(parsed[i]) }));
R.parse_bad = [['empty.csv', ''], ['one.csv', 'R,X,A,B\nfoo,bar,baz,qux'], ['three.csv', '1 2 3\n4 5 6']].map(([name, text]) => {
  try { ls.parseFile(text, name, 433); return { name, text, err: '' }; } catch (e) { return { name, text, err: e.message }; } });
const packSet = S => ({ R: A(S.R), X: A(S.X), n: S.n, nominal: S.nominal, source: S.source, dropped: S.dropped,
  params: Object.entries(S.params).map(([name, values]) => ({ name, values: values.map(nn) })) });
R.sets = [[0], [1, 2], [6, 7], [0, 3, 4]].map(ix => ({ files: ix, set: packSet(ls.buildSet(ix.map(i => parsed[i]), ix.map(i => texts[i][0]))) }));
R.range = [[0.5, 4, 50, 90, 5, 4, null], [1, 1, -10, 10, 3, 6, [1, 0]], [2, 8, 30, 30, 4, 9, null]].map(a => ({ a, set: packSet(ls.rangeSet(...a.slice(0, 6), a[6] || undefined)) }));
R.design = [];
{
  const S = ls.buildSet([parsed[0]], ['hfss.csv']);
  const Zs = [50, 0], QL = 60, QC = 400;
  for (const [N, topo] of [[2, 'lowpass'], [3, 'highpass'], [3, 'free']]) for (const method of ['nominal', 'worst', 'pct', 'average', 'yield']) {
    if (topo === 'free' && method !== 'pct' && method !== 'worst') continue;
    const cfg = { N, topo, Zs, QL, QC, ntry: 8, pct: 10, target: 0.3, seed: 777 };
    const d = ls.designSet(S, cfg, method);
    const sc = d.score;
    R.design.push({ N, topo, method, cfg, X: d.X, kind: d.kind, desc: d.desc, order: d.order, method_name: d.method_name, eta_tot: d.eta_tot,
      score: { min: sc.min, pk: sc.pk, k: sc.k, mean: sc.mean, max: sc.max, median: sc.median, yield: sc.yield } });
  }
  R.setLimits = { Zs, QL, QC, v: A(ls.setLimits(S, Zs, QL, QC)) };
  R.required = [];
  for (const ref of [null, { X: [-30, 60], kind: [2, 1] }, { X: [30, -60], kind: [1, 2] }]) {
    const r = ls.requiredValues(S, [50, 5], QL, QC, 433e6, ref);
    R.required.push({ ref, out: r ? { a: AN(r.a), b: AN(r.b), nominal: r.nominal, labels: r.labels, units: r.units, skipped: r.skipped } : null });
  }
  R.scoreSet = [5, 50].map(pct => { const sc = ls.scoreSet([-40, 70, -25], [2, 1, 2], S, Zs, QL, QC, pct, pct === 5 ? 0.25 : undefined);
    return { pct, eta: A(sc.eta), min: sc.min, pk: sc.pk, k: sc.k, mean: sc.mean, max: sc.max, median: sc.median, yield: sc.yield ?? null }; });
  R.setForMC = packSet(S);
}

// -------------------------------------------------------------- Monte Carlo
const packStats = s => ({ n: s.n, mean: s.mean, sd: s.sd, min: s.min, max: s.max, p01: s.p01, p05: s.p05, p50: s.p50, p95: s.p95 });
R.mc = [];
for (let i = 0; i < 6; i++) {
  const N = 2 + (i % 3), X = Array.from({ length: N }, () => (rnd() < 0.5 ? -1 : 1) * lr(5, 300)), kind = Array.from({ length: N }, (_, k) => 1 + (k % 2));
  const QL = lr(20, 100), QC = lr(100, 1000), Rser = core.esr(X, QL, QC), net = { X, kind, Rser };
  const ZL = [lr(0.5, 50), (rnd() - 0.5) * 100], Zs = [50, 0];
  const o = { tol: i === 2 ? X.map((_, k) => 2 + 3 * k) : [1, 5, 10, 2, 5, 20][i], n: [500, 800, 1000, 333, 2000, 600][i], dist: i % 2 ? 'normal' : 'uniform', model: i === 3 ? 'esr' : 'Q', seed: 100 + i, target: i === 4 ? 0.3 : null };
  const r = mc.mcSingle(net, ZL, Zs, o);
  R.mc.push({ net, ZL, Zs, o, eta: A(r.eta), zr: A(r.zr), zi: A(r.zi), stats: packStats(r.stats), N: r.N, tol: A(r.tol),
    sens: r.sens.map(s => ({ name: s.name, r: s.r })), yield: r.yield ?? null, nominal: r.nominal.eta_tot });
}
R.mcSet = [];
{
  const S = R.setForMC, Zr = Float64Array.from(S.R), Zi = Float64Array.from(S.X);
  for (let i = 0; i < 3; i++) {
    const X = [[-40, 70, -25], [55, -30], [-40, 70, -25, 90]][i], kind = [[2, 1, 2], [1, 2], [2, 1, 2, 1]][i];
    const QL = 60, QC = 400, net = { X, kind, Rser: core.esr(X, QL, QC) };
    const o = { tol: [5, 2, 10][i], n: [300, 500, 150][i], dist: i === 1 ? 'normal' : 'uniform', seed: 9 + i, pct: [5, 10, 20][i] };
    const r = mc.mcSet(net, Zr, Zi, [50, 0], QL, QC, o);
    const t = mc.tolSweep(net, Zr, Zi, [50, 0], QL, QC, { pct: o.pct, tmax: [15, 30, 10][i], nt: [16, 31, 11][i] });
    R.mcSet.push({ net, QL, QC, o, mean: A(r.mean), pk: A(r.pk), min: A(r.min), stats: { mean: packStats(r.stats.mean), pk: packStats(r.stats.pk), min: packStats(r.stats.min) },
      sens: r.sens.map(s => ({ name: s.name, r: s.r })),
      sweep: { tmax: [15, 30, 10][i], nt: [16, 31, 11][i], tol: A(t.tol), mean: A(t.mean), pk: A(t.pk), half_mean: nn(t.half_mean), half_pk: nn(t.half_pk), combos: t.combos } });
  }
}

// The bill of materials, as exportAs in ui/tab_circuit.js writes it (that function
// is not exported, so its row expression is repeated here verbatim).
function bomText(n) {
  const rows = ['Position,Reference,Placement,Type,Value,Unit,Reactance (ohm),ESR (ohm),Q'];
  n.comps.slice().reverse().forEach((c, i) => rows.push([i + 1, c.ref, c.place, c.type, c.value.toExponential(6), c.unit, c.X.toFixed(5), c.Rser.toFixed(6), c.Q.toFixed(2)].join(',')));
  return rows.join('\n') + '\n';
}

// ----------------------------------------------------------------- netlists
R.netlist = [];
for (let i = 0; i < 8; i++) {
  const N = 1 + (i % 5), X = Array.from({ length: N }, () => (rnd() < 0.5 ? -1 : 1) * lr(0.5, 500)), kind = Array.from({ length: N }, () => (rnd() < 0.5 ? 1 : 2));
  const QL = lr(10, 100), QC = lr(50, 1000), Rser = core.esr(X, QL, QC);
  const ZL = [lr(0.2, 80), [0, 90.5, -33.3][i % 3]], Zs = [lr(10, 75), [0, -12, 7.5][(i + 1) % 3]], f0 = [433e6, 13.56e6, 2.45e9][i % 3];
  const note = i % 2 ? `test ${i}` : '';
  const t = net.netlistText(X, kind, Rser, ZL, Zs, f0, note);
  const sn = { X, kind, Rser, comps: core.comps(X, kind, Rser, f0) };
  R.netlist.push({ X, kind, Rser, ZL, Zs, f0, note, lines: t.lines, nodal: net.nodalCheck(t.lines, f0), eta: t.eta, asc: net.ascText(X, kind, Rser, ZL, Zs, f0),
    svg: schematicSVG(sn, { ZL, Zs, f0 }), svgScaled: schematicSVG(sn, { ZL, Zs, f0 }, { scale: 1.2 }), bom: bomText(sn) });
}

// --------------------------------------------------------------- one problem
R.solve = [];
for (let i = 0; i < 3; i++) {
  const p = { ZL: [lr(0.2, 50), (rnd() - 0.5) * 200], Zs: [lr(10, 75), (rnd() - 0.5) * 20], QL: lr(20, 150), QC: lr(100, 1500), f0: 433e6, N: ['2-3', '1,4', '2'][i], topo: ['all', 'lowpass', 'free'][i], ntry: 8, seed: 31 + i, geo_n: 61, geo_t: 51, nmag: 30 };
  const c = solve.closedForm(p);
  const ds = solve.designs(p);
  const g = solve.geodesic(p);
  R.solve.push({ p, closed: { opt: c.opt.eta_tot, optZin: c.opt.Zin || null, ceil: c.ceil.valid ? c.ceil.eta_tot : null, conj: c.conj, direct: c.direct, kappa: c.m.kappa_min },
    designs: ds.map(d => ({ key: d.key, desc: d.desc, eta_tot: d.eta_tot, closed_loss: d.closed_loss, bound_loss: nn(d.bound_loss), eta_loss: d.eta_loss, Zin: d.Zin, comps: d.comps })),
    geo: { rms: g.rms, worst: g.worst, over: g.over, median: g.median, samples: g.samples, nodesCompared: g.nodesCompared, stride: g.stride, ngrid: g.gridR.length, eta_tot_opt: g.eta_tot_opt, nparts: g.nparts, counts: g.counts, closed: g.closed.slice(0, 50), numeric: g.numeric.slice(0, 50) },
    level: solve.geoLevel(p, 41, 34) });
}

// ----------------------------------------------------------------- isolines
R.iso = [];
for (let i = 0; i < 4; i++) {
  const n = [25, 40, 61, 33][i], xs = Array.from({ length: n }, (_, k) => -1 + 2 * k / (n - 1)), ys = xs.map(v => 0.8 * v + 0.1);
  const z = new Float32Array(n * n);
  const c = [rnd(), rnd(), rnd(), rnd()];
  for (let j = 0; j < n; j++) for (let k = 0; k < n; k++) {
    const x = xs[k], y = ys[j];
    z[k + n * j] = Math.hypot(x, y) > 0.95 && i % 2 ? NaN : 0.5 + 0.4 * Math.sin(3 * x + 6 * c[0]) * Math.cos(2.5 * y + 6 * c[1]) + 0.1 * x * y * c[2];
  }
  if (i === 3) for (let q = 0; q < n * n; q++) z[q] = Math.round(z[q] * 10) / 10;   // values exactly on levels
  const levels = [0.2, 0.3, 0.5, 0.7, 0.8];
  const lines = isolines(z, xs, ys, levels);
  R.iso.push({ n, xs, ys, z: AN(z), levels, seg: lines.map(l => A(l.seg)) });
}

// ------------------------------------------------- number text, as the pages print it
R.jsfmt = [];
for (const v of [2.5, -2.5, 0.125, -0.125, 1.005, 12345.678, 1e-7, 0.000123456, 999.95, 1000, 50.5, -0, 0, 72.6449, 1.23456789e21,
  0.5, 1.5, 3.14159265, 46.0000001, 123456, 9.9999, 0.0000012345, -987.654321]) {
  R.jsfmt.push({ v, fixed: [0, 1, 2, 3, 4, 5].map(d => v.toFixed(d)), prec: [1, 2, 3, 4, 5, 6].map(p => v.toPrecision(p)) });
}

R.version = 'web edition engine, ' + new Date().toISOString().slice(0, 10);
fs.writeFileSync(OUT, JSON.stringify(R));
console.log('wrote', OUT, (fs.statSync(OUT).size / 1e6).toFixed(2), 'MB');
