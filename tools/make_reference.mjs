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

R.version = 'web edition engine, ' + new Date().toISOString().slice(0, 10);
fs.writeFileSync(OUT, JSON.stringify(R));
console.log('wrote', OUT, (fs.statSync(OUT).size / 1e6).toFixed(2), 'MB');
