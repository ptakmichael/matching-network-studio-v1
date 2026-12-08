function out = zoptMany(RL, XL, Zs, QL, QC, B)
%ZOPTMANY  mns.zopt for many loads at once.
%   out = mns.zoptMany(RL, XL, Zs, QL, QC) gives, for each load RL + j XL
%   (column vectors), the fields eta_tot, eta_loss, eta_match, zr, zi (Z_opt),
%   cs (case code, see CASES) and kind (as mns.kindOf), as column vectors.
%
%   The loads are processed in lockstep: loads whose angle t0 = XL/RL lies
%   between the same fixed breakpoints share one interval structure, so every
%   stage of mns.zopt (root brackets, Illinois iterations, golden sections,
%   scoring with mns.exact) runs as array operations over the group. The
%   candidates, their order and the arithmetic of each are those of mns.zopt;
%   a load whose t0 falls exactly on a breakpoint is solved by mns.zopt.
%
%   This is the Limits map's solver: mns.zopt costs about 1.4 ms a load in
%   MATLAB, almost all of it in the interpreter's handling of scalars.
RL = RL(:); XL = XL(:); N = numel(RL);
out = struct('eta_tot', nan(N, 1), 'eta_loss', nan(N, 1), 'eta_match', nan(N, 1), ...
    'zr', nan(N, 1), 'zi', nan(N, 1), 'cs', zeros(N, 1), 'kind', zeros(N, 1, 'uint8'));
if N == 0, return; end
P = params(Zs, QL, QC);
t0 = XL./RL;
fx = P.fixed;                                     % in-range fixed breakpoints, sorted
odd = ~(RL > 0) | ~isfinite(RL) | ~isfinite(XL) | any(t0 == [fx, -P.c, P.a], 2);
cls = zeros(N, 1);
mid = t0 > -P.c & t0 < P.a;
cls(mid) = sum(t0(mid) > fx, 2);
cls(t0 >= P.a) = 100; cls(t0 <= -P.c) = -100;
cls(odd) = NaN;
if nargin < 6, B = Inf; end              % at most B loads solved together
blocks = {};
for g = unique(cls(~isnan(cls)))'
    G = find(cls == g);
    for b0 = 1:min(B, numel(G)):numel(G), blocks{end+1} = G(b0:min(end, b0 + B - 1)); end %#ok<AGROW>
end
for bi = 1:numel(blocks)
    G = blocks{bi};
    try
        r = solveGroup(RL(G), XL(G), P);
    catch err
        % a group whose loads do not share one structure: solve them one by one
        if ~strcmp(err.identifier, 'mns:zoptMany'), rethrow(err); end
        odd(G) = true; continue;
    end
    for f = fieldnames(r)', out.(f{1})(G) = r.(f{1}); end
end
% the odd ones, one by one
for i = find(odd)'
    if ~(RL(i) > 0) || ~isfinite(RL(i)) || ~isfinite(XL(i)), continue; end
    o = mns.zopt([RL(i) XL(i)], Zs, QL, QC);
    out.eta_tot(i) = o.eta_tot; out.eta_loss(i) = o.eta_loss; out.eta_match(i) = o.eta_match;
    out.zr(i) = o.Zin(1); out.zi(i) = o.Zin(2); out.cs(i) = caseCode(o.case);
    out.kind(i) = mns.kindOf(o, [RL(i) XL(i)]);
end
end

% =================================================================== setup
function P = params(Zs, QL, QC)
a = QL; c = QC;
P.a = a; P.c = c; P.Rs = Zs(1); P.Xs = Zs(2);
P.tu = -1/a; P.td = 1/c;
d = (a - c)/(a*c + 1); s = sqrt(1 + d*d);
P.qm = min(d - s, d + s); P.qp = max(d - s, d + s);
P.k = (a + c)/sqrt((a*a + 1)*(c*c + 1));
% exact.m forms these the other way round (d + s, d - s); for d, s > 0 they agree
P.eqp = d + s; P.eqm = d - s;
f = [P.tu, P.td, P.qm, P.qp]; f = f(f > -c & f < a);
P.fixed = usort(f);
P.dth = 0.06; P.NM = 5; P.NG = 32; P.TIE = 1e-10; P.GR = 0.6180339887498949;
end

function c = caseCode(s)
c = find(strcmp(s, {'single type', 'pairs', 'extend up', 'extend up and ride', 'extend down', 'extend down and ride'}), 1);
if isempty(c), c = 0; end
end

% ============================================================ one group
function r = solveGroup(RL, XL, P)
a = P.a; c = P.c; tu = P.tu; td = P.td; qm = P.qm; qp = P.qp; k = P.k; Rs = P.Rs; Xs = P.Xs;
m = numel(RL); t0 = XL./RL;
blocks = {};                                      % candidates in emission order: {R, T, fam}
push(true(m, 1), RL, t0, 1);

% ---------------------------------------------------------- intervals
inR = t0 > -c & t0 < a;
brkF = [tu, td, qm, qp]; brkF = brkF(brkF > -c & brkF < a);   % fixed breakpoints, zopt order
if inR(1), nodes = sort([repmat([-c, brkF, a], m, 1), t0], 2); else, nodes = repmat([-c, brkF, a], m, 1); end
nodes = usortRows(nodes);
nI = size(nodes, 2) - 1;
ivA = nodes(:, 1:nI); ivB = nodes(:, 2:nI+1); ivI = true(1, nI);
if t0(1) >= a, ivA(:, end+1) = a; ivB(:, end+1) = t0; ivI(end+1) = false; end
if t0(1) <= -c, ivA(:, end+1) = t0; ivB(:, end+1) = -c; ivI(end+1) = false; end

for iv = 1:size(ivA, 2)
    A = ivA(:, iv); B = ivB(:, iv); ins = ivI(iv);
    tm = 0.5*(A + B); up = tm >= t0;
    al = c*ones(m, 1); al(up) = a; be = ones(m, 1); be(up) = -1;
    % bracketing grid of the interval, and every density on it
    q0 = atan(A); q1 = atan(B); n = max(2, ceil((q1 - q0)/P.dth));
    nmax = max(n); J = 0:nmax;
    tt = tan(q0 + (q1 - q0).*J./n);
    tt(J > n) = NaN;
    tt(:, 1) = A + 1e-13*(B - A).*(1 + abs(A));
    li = sub2ind(size(tt), (1:m)', n + 1);
    tt(li) = B - 1e-13*(B - A).*(1 + abs(B));
    ia = 1./(a - tt); ic = 1./(c + tt); ph = 2*tt./(1 + tt.*tt); w2 = 1 + tt.*tt;
    gu = tt >= tu; gdn = tt <= td; g0 = tt >= t0;
    muP = ia; muP(~gu) = -ia(~gu) - ph(~gu);
    muM = -ia - ph; muM(~gu) = ia(~gu);
    mdP = ic; mdP(~gdn) = -ic(~gdn) + ph(~gdn);
    mdM = -ic + ph; mdM(~gdn) = ic(~gdn);
    F0 = ia; F0(~g0) = -ic(~g0);
    ell = ia + ic; gdv = muP + mdP;
    dUp = muP; dUp(~g0) = -mdP(~g0);
    dUm = muM; dUm(~g0) = -mdM(~g0);

    root(0, F0, 0, 0, 2, true(m, 1));
    for sg = [1, -1]
        % band edge, single type
        dU = dUeds(tm, sg, a, c, tu, td, t0); ser = isSeries(dU, al, be, tm);
        Rm = RL.*exp(Ued(tm, sg, a, c, tu, td, t0));
        K = Rm.*(1 + tm.*tm)./(al + be.*tm); K(ser) = Rm(ser).*(al(ser) + be(ser).*tm(ser));
        ts = curve(ser, K, al, be, A, B, Rs, Xs);
        ok = ts == ts;
        push(ok, Rof(ser, K, al, be, ts), ts, 3);
        if ~ins, continue; end
        % ride at kappa_min
        lam = sg*k; lo = min(t0, tm); hi = max(t0, tm);
        if sg > 0, base = F0 - lam*dUp; else, base = F0 - lam*dUm; end
        root(lam, base, 1, sg, 4, (qm >= lo & qm <= hi) | (qp >= lo & qp <= hi));
        w = qp > hi;
        rootPair(lam, base - ell + k*gdv, 2, base, 1, sg, 5, w & up, w & ~up);
        w = qm < lo;
        rootPair(lam, base + ell - k*gdv, 3, base, 1, sg, 6, w & ~up, w & up);
    end
end

% ------------------------------------------------- fixed angle at breakpoints
brk = {};
if inR(1), brk{end+1} = t0; end
for f = brkF, brk{end+1} = f*ones(m, 1); end %#ok<AGROW>
for b = 1:numel(brk)
    t = brk{b};
    for lam = [0, k, -k]
        A2 = (1 + lam)*(1 + t.*t); B2 = 2*lam*(Rs + t*Xs); C2 = -(1 - lam)*(Rs*Rs + Xs*Xs);
        push(true(m, 1), (-B2 + sqrt(max(B2.*B2 - 4*A2.*C2, 0)))./(2*A2), t, 7);
    end
    for sg = [1, -1]
        push(true(m, 1), RL.*exp(Ued(t, sg, a, c, tu, td, t0)), t, 8);
    end
end

% ------------------------------------------------------ extend without ride
cv = [tu, td]; cvF = cv(cv > -c & cv < a);
if inR(1), cuts = sort([repmat([-c, cvF, a], m, 1), t0], 2); else, cuts = repmat([-c, cvF, a], m, 1); end
cuts = usortRows(cuts);
np = size(cuts, 2) - 1; pA = cuts(:, 1:np); pB = cuts(:, 2:np+1);
tc = min(max(t0, -c + 1e-9*(1 + c)), a - 1e-9*(1 + a));
for up = [true, false]
    if up, Mlo = tc; Mhi = min(qp, a)*ones(m, 1); else, Mlo = max(qm, -c)*ones(m, 1); Mhi = tc; end
    live = Mhi > Mlo;
    if ~any(live), continue; end
    if up, al = c; be = 1; else, al = a; be = -1; end
    % turning angles: NM a segment between the breakpoints inside (Mlo, Mhi)
    cv5 = [tu, td, qm, qp];
    inside = cv5(cv5 > Mlo(find(live, 1)) & cv5 < Mhi(find(live, 1)));
    mb = usortRows(sort([Mlo, repmat(inside, m, 1), Mhi], 2));
    Ms = zeros(m, 0);
    for j = 1:size(mb, 2) - 1
        q0 = atan(mb(:, j)); q1 = atan(mb(:, j+1));
        if j == 1, i0 = 1; else, i0 = 0; end
        Ms = [Ms, tan(q0 + (q1 - q0).*(i0:P.NM-1)/P.NM)]; %#ok<AGROW>
    end
    nM = size(Ms, 2);
    for sg = [1, -1]
        % pieces of t over the whole range, with Rbase in closed form on each
        pS = false(m, np); pK = zeros(m, np);
        for i = 1:np
            tm = 0.5*(pA(:, i) + pB(:, i));
            corr = zeros(m, 1); dcorr = zeros(m, 1);
            if up
                h = tm > t0; corr(h) = -sg*pgv(a, c, tu, td, tc(h), tm(h)); dcorr(h) = -sg*gds(tm(h), a, c, tu, td);
            else
                h = tm < t0; corr(h) = -sg*pgv(a, c, tu, td, tm(h), tc(h)); dcorr(h) = sg*gds(tm(h), a, c, tu, td);
            end
            dU = dUeds(tm, sg, a, c, tu, td, t0) + dcorr; pS(:, i) = isSeries(dU, al, be, tm);
            Rm = RL.*exp(Ued(tm, sg, a, c, tu, td, t0) + corr);
            Kc = Rm.*(1 + tm.*tm)./(al + be*tm); s = pS(:, i); Kc(s) = Rm(s).*(al + be*tm(s));
            pK(:, i) = Kc;
        end
        rowOf = repmat((1:m)', 1, nM);
        vs = reshape(evalMv(Ms(:), rowOf(:), up, sg, P, t0, tc, al, be, pA, pB, pS, pK), m, nM);
        vs(~live, :) = -1;
        l = [-ones(m, 1), vs(:, 1:end-1)]; rr = [vs(:, 2:end), -ones(m, 1)];
        pk = vs > 0 & vs >= l & vs >= rr;
        [pr, pc] = find(pk); pr = pr(:); pc = pc(:);
        if isempty(pr), continue; end
        x0 = zeros(numel(pr), 1); x3 = x0;
        for q = 1:numel(pr)
            if pc(q) > 1, x0(q) = Ms(pr(q), pc(q) - 1); else, x0(q) = Mlo(pr(q)); end
            if pc(q) < nM, x3(q) = Ms(pr(q), pc(q) + 1); else, x3(q) = Mhi(pr(q)); end
        end
        GR = P.GR;
        x1 = x3 - GR*(x3 - x0); x2 = x0 + GR*(x3 - x0);
        f1 = evalMv(x1, pr, up, sg, P, t0, tc, al, be, pA, pB, pS, pK);
        f2 = evalMv(x2, pr, up, sg, P, t0, tc, al, be, pA, pB, pS, pK);
        for it = 1:P.NG
            lft = f1 > f2;
            % f1 > f2: drop (x2, x3]; else drop [x0, x1)
            x3(lft) = x2(lft); x2(lft) = x1(lft); f2(lft) = f1(lft);
            x0(~lft) = x1(~lft); x1(~lft) = x2(~lft); f1(~lft) = f2(~lft);
            xn = x0 + GR*(x3 - x0); xn(lft) = x3(lft) - GR*(x3(lft) - x0(lft));
            fn = evalMv(xn, pr, up, sg, P, t0, tc, al, be, pA, pB, pS, pK);
            x1(lft) = xn(lft); f1(lft) = fn(lft);
            x2(~lft) = xn(~lft); f2(~lft) = fn(~lft);
        end
        [~, oR, oT] = evalMv(0.5*(x0 + x3), pr, up, sg, P, t0, tc, al, be, pA, pB, pS, pK);
        pushAt(pr, pc, oR, oT, 10 - up);
    end
end

% ------------------------------------------------------------------ score
CR = cell2mat(cellfun(@(b) b{1}, blocks, 'UniformOutput', false));
CT = cell2mat(cellfun(@(b) b{2}, blocks, 'UniformOutput', false));
r = score(CR, CT, RL, XL, P);

    % ---- one candidate per row where ok, as the next column
    function push(ok, R, T, fam)
        Rc = nan(m, 1); Tc = Rc;
        Rc(ok) = R(ok); Tc(ok) = T(ok);
        blocks{end+1} = {Rc, Tc, fam};
    end
    % ---- candidates at (row, order): per row in order, as the next columns
    function pushAt(rows, ord, R, T, fam)
        if isempty(rows), return; end
        [~, o] = sortrows([rows(:), ord(:)]);
        rows = rows(o); R = R(o); T = T(o);
        rk = ones(numel(rows), 1);
        for q = 2:numel(rows), if rows(q) == rows(q-1), rk(q) = rk(q-1) + 1; end, end
        w = max(rk); Rb = nan(m, w); Tb = Rb;
        li = sub2ind([m w], rows(:), rk);
        Rb(li) = R; Tb(li) = T;
        blocks{end+1} = {Rb, Tb, fam};
    end
    % ---- free ln R: roots of h(t) on the grid of the interval, for the rows in use
    function [rows, ord, Rr, Tr] = roots_(lam, dCv, mode, sg, use)
        x = -lam; omx = 1 - x*x;
        yy = (1 - lam)*tt + w2.*dCv;
        rq = omx - yy.*yy;
        H = (Xs*rq + 2*yy*Rs - tt.*(Rs*rq - 2*yy*Xs)).*(a - tt).*(c + tt);
        Hp = H(:, 1:nmax); Hn = H(:, 2:nmax+1);
        cols = 1:nmax; valid = cols <= n & use;
        z = valid & Hp == 0;
        b = valid & ~z & Hp.*Hn < 0;
        [zr, zc] = find(z); [br, bc] = find(b);
        zr = zr(:); zc = zc(:); br = br(:); bc = bc(:);    % columns, also for one load
        % Illinois on every bracket at once
        xa = col(tt(sub2ind(size(tt), br, bc))); xb = col(tt(sub2ind(size(tt), br, bc + 1)));
        fa = col(Hp(sub2ind(size(Hp), br, bc))); fb = col(Hn(sub2ind(size(Hn), br, bc)));
        side = zeros(numel(br), 1); act = true(numel(br), 1); t0b = t0(br);
        for itr = 1:60
            if ~any(act), break; end
            q = find(act);
            xm = (xa(q).*fb(q) - xb(q).*fa(q))./(fb(q) - fa(q));
            fm = hsv(xm, lam, mode, sg, a, c, tu, td, t0b(q), k, Rs, Xs);
            cnd = fm.*fb(q) < 0;
            % sign change: the old xb is the new xa
            qa = q(cnd); xa(qa) = xb(qa); fa(qa) = fb(qa);
            h = qa(side(qa) == -1); fa(h) = fa(h)*0.5; side(qa) = -1;
            qn = q(~cnd); h = qn(side(qn) == 1); fa(h) = fa(h)*0.5; side(qn) = 1;
            xb(q) = xm; fb(q) = fm;
            done = fm == 0 | abs(xb(q) - xa(q)) < 1e-14*(1 + abs(xb(q)));
            act(q(done)) = false;
        end
        rows = [zr; br]; ord = [zc; bc];
        tr = [col(tt(sub2ind(size(tt), zr, zc))); xb];
        y1 = (1 - lam)*tr + (1 + tr.*tr).*dCsv(tr, lam, mode, sg, a, c, tu, td, t0(rows), k);
        den = (1 - x)^2 + y1.*y1; gr = (1 - x*x - y1.*y1)./den; gi = 2*y1./den;
        Rr = Rs*gr - Xs*gi; Tr = tr;
    end
    function root(lam, dCv, mode, sg, fam, use)
        if ~any(use), pushAt([], [], [], [], fam); return; end
        [rows, ord, Rr, Tr] = roots_(lam, dCv, mode, sg, use);
        pushAt(rows, ord, Rr, Tr, fam);
    end
    function rootPair(lam, dC1, mode1, dC2, mode2, sg, fam, use1, use2)
        % one emission point of zopt: rows in use1 search with mode1, rows in use2 with mode2
        rows = []; ord = []; Rr = []; Tr = [];
        if any(use1), [rows, ord, Rr, Tr] = roots_(lam, dC1, mode1, sg, use1); end
        if any(use2)
            [r2, o2, R2, T2] = roots_(lam, dC2, mode2, sg, use2);
            rows = [rows; r2]; ord = [ord; o2]; Rr = [Rr; R2]; Tr = [Tr; T2];
        end
        pushAt(rows, ord, Rr, Tr, fam);
    end
end

% ================================================================== scoring
function r = score(CR, CT, RL, XL, P)
[m, K] = size(CR);
Rs = P.Rs; Xs = P.Xs; TIE = P.TIE;
ok = CR > 0 & isfinite(CR) & isfinite(CT);
[ri, ci] = find(ok); ri = ri(:); ci = ci(:);
li = sub2ind([m K], ri, ci);
R = col(CR(li)); x = R.*col(CT(li));
[el, cs] = exactMany(col(RL(ri)), col(XL(ri)), R, x, P);
ar = R + Rs; ai = x + Xs; em = 4*R*Rs./(ar.*ar + ai.*ai); e = el.*em;
rk = 3*ones(numel(li), 1);
rk(cs == 2 | cs == 4 | cs == 6) = 2;
rk(cs == 1) = 1;
RLr = col(RL(ri)); XLr = col(XL(ri));
rk(abs(R - RLr) <= 1e-12*RLr & abs(x - XLr) <= 1e-12*(RLr + abs(XLr))) = 0;
good = el > 0;
E = nan(m, K); E(li(good)) = e(good);
RK = zeros(m, K); RK(li) = rk;
XX = nan(m, K); XX(li) = x; EL = nan(m, K); EL(li) = el; EM = EL; EM(li) = em; CS = zeros(m, K); CS(li) = cs;
be = -ones(m, 1); brk = 9*ones(m, 1); bR = nan(m, 1); bX = bR; bel = bR; bem = bR; bcs = zeros(m, 1);
for j = 1:K
    ej = E(:, j); rj = RK(:, j);
    u = ~isnan(ej) & (ej > be + TIE | (ej > be - TIE & rj < brk) | (abs(ej - be) <= TIE & rj == brk & ej > be));
    if ~any(u), continue; end
    be(u) = ej(u); brk(u) = rj(u); bR(u) = CR(u, j); bX(u) = XX(u, j); bel(u) = EL(u, j); bem(u) = EM(u, j); bcs(u) = CS(u, j);
end
r = struct('eta_tot', be, 'eta_loss', bel, 'eta_match', bem, 'zr', bR, 'zi', bX, 'cs', bcs);
% structure, as mns.kindOf
t0 = XL./RL; t1 = bX./bR;
kd = 4*ones(m, 1);
kd(bcs == 2 | bcs == 4 | bcs == 6) = 3;
s = bcs == 1; kd(s & t1 > t0) = 1; kd(s & ~(t1 > t0)) = 2;
kd(abs(bR - RL) <= 1e-9*RL & abs(t1 - t0) <= 1e-9*(1 + abs(t0))) = 0;
r.kind = uint8(kd);
end

function [e, cs] = exactMany(zlr, zli, zr, zi, P)
% mns.exact on columns; cs: 0 unreachable, 1 single type, 2 pairs, 3 extend up,
% 4 extend up and ride, 5 extend down, 6 extend down and ride
a = P.a; c = P.c; tu = P.tu; td = P.td; qp = P.eqp; qm = P.eqm; kmin = P.k;
n = numel(zlr); e = zeros(n, 1); cs = zeros(n, 1);
t0 = zli./zlr; t1 = zi./zr;
inside = (-c < t1) & (t1 < a);
between = (t0 >= a & a <= t1 & t1 < t0) | (t0 <= -c & t0 < t1 & t1 <= -c);
go = (inside | between) & ~(zr <= 0);
if ~all(go)
    % only the reachable ones: the logarithms of the others would be complex
    g = find(go);
    if ~isempty(g), [e(g), cs(g)] = exactMany(zlr(g), zli(g), zr(g), zi(g), P); end
    return;
end
U = log(zr./zlr);
lo = min(t0, t1); hi = max(t0, t1);
upw = t1 >= t0;
F0 = log((c + t0)./(c + t1)); F0(upw) = log((a - t0(upw))./(a - t1(upw)));
Umax = zeros(n, 1); Umin = Umax;
Umax(upw) = upMax(a, tu, t0(upw), t1(upw)); Umin(upw) = upMin(a, tu, t0(upw), t1(upw));
Umax(~upw) = dnMax(c, td, t1(~upw), t0(~upw)); Umin(~upw) = dnMin(c, td, t1(~upw), t0(~upw));
single = go & U >= Umin - 1e-15 & U <= Umax + 1e-15;
cs(single) = 1; e(single) = exp(-F0(single));
rest = go & ~single & ~between;
if ~any(rest), return; end
q = find(rest);
U = U(q); Umax = Umax(q); Umin = Umin(q); lo = lo(q); hi = hi(q); F0q = F0(q);
delta = Umin - U; h = U > Umax; delta(h) = U(h) - Umax(h);
best = inf(numel(q), 1); name = zeros(numel(q), 1);
% (i) pairs
c1 = min(max(qp, lo), hi); c2 = min(max(qm, lo), hi);
r1 = rho(a, c, tu, td, c1); r2 = rho(a, c, tu, td, c2);
rb = r2; h = isnan(r2) | r1 >= r2; rb(h) = r1(h);
v = delta./rb; h = v < best; best(h) = v(h); name(h) = 2;
% (ii) extend upward to the first peak above hi
T = nan(numel(q), 1); T(qp > hi) = qp; T(qm > hi) = qm;
w = find(hi < a & ~isnan(T));
if ~isempty(w)
    Gq = pairGain(a, c, tu, td, hi(w), T(w));
    v = zeros(numel(w), 1); nm = zeros(numel(w), 1);
    f = Gq >= delta(w);
    if any(f)
        M = solveClosed(a, c, tu, td, hi(w(f)), delta(w(f)), true);
        v(f) = pairLoss(a, c, hi(w(f)), M); nm(f) = 3;
    end
    g = ~f;
    v(g) = pairLoss(a, c, hi(w(g)), T(w(g))) + (delta(w(g)) - Gq(g))*kmin; nm(g) = 4;
    h = v < best(w); best(w(h)) = v(h); name(w(h)) = nm(h);
end
% (iii) extend downward to the first peak below lo
T = nan(numel(q), 1); T(qm < lo) = qm; T(qp < lo) = qp;
w = find(lo > -c & ~isnan(T));
if ~isempty(w)
    Gq = pairGain(a, c, tu, td, T(w), lo(w));
    v = zeros(numel(w), 1); nm = zeros(numel(w), 1);
    f = Gq >= delta(w);
    if any(f)
        M = solveClosed(a, c, tu, td, lo(w(f)), delta(w(f)), false);
        v(f) = pairLoss(a, c, M, lo(w(f))); nm(f) = 5;
    end
    g = ~f;
    v(g) = pairLoss(a, c, T(w(g)), lo(w(g))) + (delta(w(g)) - Gq(g))*kmin; nm(g) = 6;
    h = v < best(w); best(w(h)) = v(h); name(w(h)) = nm(h);
end
cs(q) = name; e(q) = exp(-(F0q + best));
end

function v = pairLoss(a, c, x, y)
v = (-log(a - y) + log(a - x)) + (log(c + y) - log(c + x));
end
function r = rho(a, c, tu, td, t)
wu = 1./(a - t); wd = 1./(c + t); ph = 2*t./(1 + t.*t);
mu = -wu - ph; h = t >= tu; mu(h) = wu(h);
md = -wd + ph; h = t <= td; md(h) = wd(h);
r = (mu + md)./(wu + wd);
end
function v = anti(a, c, k, t)
A = -log(a - t); B = log(c + t); F = log(1 + t.*t);
v = A - B + F;
h = k == 0; v(h) = -A(h) - F(h) + B(h);
h = k == 1; v(h) = A(h) + B(h);
end
function M = solveClosed(a, c, tu, td, x, g, up)
edges = [-c, tu, td, a];
n = numel(x); cur = x; acc = zeros(n, 1); M = nan(n, 1);
if up, k = (x >= tu) + (x >= td); else, k = (x > tu) + (x > td); end
act = true(n, 1);
for guard = 1:8
    q = find(act);
    if isempty(q), break; end
    if up, ie = k(q) + 2; else, ie = k(q) + 1; end
    e = nan(numel(q), 1); h = ie >= 1 & ie <= 4; e(h) = edges(ie(h));
    sg = nan(numel(q), 1); h = ~isnan(e);
    if up, sg(h) = pairGain(a, c, tu, td, cur(q(h)), e(h)); else, sg(h) = pairGain(a, c, tu, td, e(h), cur(q(h))); end
    fin = ~isfinite(sg) | acc(q) + sg >= g(q);
    if any(fin)
        f = q(fin); ef = e(fin); kf = k(f); cf = cur(f);
        need = g(f) - acc(f);
        if up, K = anti(a, c, kf, cf) + need; else, K = anti(a, c, kf, cf) - need; end
        eK = exp(K);
        A2 = 1 + eK; B2 = -(a - c)*ones(numel(f), 1); C2 = eK - a*c;
        h = kf == 2; B2(h) = -eK(h)*(a - c); C2(h) = 1 - eK(h)*a*c;
        dsc = sqrt(max(B2.*B2 - 4*A2.*C2, 0));
        ra = (-B2 + dsc)./(2*A2); rb = (-B2 - dsc)./(2*A2);
        lo_ = min(cf, ef); hi_ = max(cf, ef);
        ina = ra >= lo_ - 1e-9 & ra <= hi_ + 1e-9; inb = rb >= lo_ - 1e-9 & rb <= hi_ + 1e-9;
        nan_e = isnan(ef);
        ina(nan_e) = true; inb(nan_e) = true;
        none = ~ina & ~inb; ina(none) = true; inb(none) = true;
        Mf = ra; Mf(~ina) = rb(~ina);
        both = ina & inb; h = both & abs(rb - cf) < abs(ra - cf); Mf(h) = rb(h);
        h = kf == 1; Mf(h) = (a*eK(h) - c)./(1 + eK(h));
        M(f) = Mf; act(f) = false;
    end
    nf = q(~fin);
    acc(nf) = acc(nf) + sg(~fin); cur(nf) = e(~fin);
    if up, k(nf) = k(nf) + 1; else, k(nf) = k(nf) - 1; end
end
end

% ============================================== vectorized inner functions
function v = col(v), v = v(:); end
function v = usort(v)
v = sort(v); v = v([true, diff(v) ~= 0]);
end
function M = usortRows(M)
% rows already sorted; drop the columns that repeat in every row
d = [true(size(M, 1), 1), diff(M, 1, 2) ~= 0];
keep = all(d, 1);
if ~all(any(d, 1) == keep), error('mns:zoptMany', 'Rows of one group differ in structure.'); end
M = M(:, keep);
end

function v = dCsv(t, lam, mode, sg, a, c, tu, td, t0, k)
ia = 1./(a - t); ic = 1./(c + t);
up = t >= t0;
v = -ic; v(up) = ia(up);
if mode == 0, return; end
ph = 2*t./(1 + t.*t);
gu = t >= tu; gd = t <= td;
mP = -ia - ph; mP(gu) = ia(gu); mM = ia; mM(gu) = -ia(gu) - ph(gu);
dP = -ic + ph; dP(gd) = ic(gd); dM = ic; dM(gd) = -ic(gd) + ph(gd);
if sg > 0, du = -dP; du(up) = mP(up); else, du = -dM; du(up) = mM(up); end
v = v - lam*du;
if mode == 2, v = v - (ia + ic) + k*(mP + dP);
elseif mode == 3, v = v + (ia + ic) - k*(mP + dP); end
end
function h = hsv(t, lam, mode, sg, a, c, tu, td, t0, k, Rs, Xs)
x = -lam;
yy = (1 - lam)*t + (1 + t.*t).*dCsv(t, lam, mode, sg, a, c, tu, td, t0, k);
r = 1 - x*x - yy.*yy;
h = (Xs*r + 2*yy*Rs - t.*(Rs*r - 2*yy*Xs)).*(a - t).*(c + t);
end
function v = dUeds(t, sg, a, c, tu, td, t0)
ia = 1./(a - t); ic = 1./(c + t); ph = 2*t./(1 + t.*t);
up = t >= t0;
v = zeros(size(t));
s = up & ((t >= tu) == (sg > 0)); v(s) = ia(s);
s = up & ~((t >= tu) == (sg > 0)); v(s) = -ia(s) - ph(s);
s = ~up & ((t <= td) == (sg > 0)); v(s) = -ic(s);
s = ~up & ~((t <= td) == (sg > 0)); v(s) = ic(s) - ph(s);
end
function v = gds(t, a, c, tu, td)
ia = 1./(a - t); ic = 1./(c + t); ph = 2*t./(1 + t.*t);
v = -ia - ph; h = t >= tu; v(h) = ia(h);
w = v - ic + ph; h = t <= td; w(h) = v(h) + ic(h);    % zopt's order of the sums
v = w;
end
function v = Ued(t, sg, a, c, tu, td, t0)
up = t >= t0; v = zeros(size(t));
if sg > 0
    v(up) = upMax(a, tu, t0(up), t(up)); v(~up) = dnMax(c, td, t(~up), t0(~up));
else
    v(up) = upMin(a, tu, t0(up), t(up)); v(~up) = dnMin(c, td, t(~up), t0(~up));
end
end
function v = upMax(a, tu, x, y)
s = tu > x & tu < y;
v = useg(a, tu, x, y, false);
if any(s), v(s) = useg(a, tu, x(s), tu*ones(nnz(s), 1), false) + useg(a, tu, tu*ones(nnz(s), 1), y(s), false); end
end
function v = upMin(a, tu, x, y)
s = tu > x & tu < y;
v = useg(a, tu, x, y, true);
if any(s), v(s) = useg(a, tu, x(s), tu*ones(nnz(s), 1), true) + useg(a, tu, tu*ones(nnz(s), 1), y(s), true); end
end
function v = useg(a, tu, p, q, isMin)
lw = -log(a - q) + log(a - p);
alt = -lw - (log(1 + q.*q) - log(1 + p.*p));
h = 0.5*(p + q) >= tu;
if isMin, v = lw; v(h) = alt(h); else, v = alt; v(h) = lw(h); end
end
function v = dnMax(c, td, x, y)
s = td > x & td < y;
v = dseg(c, td, x, y, false);
if any(s), v(s) = dseg(c, td, x(s), td*ones(nnz(s), 1), false) + dseg(c, td, td*ones(nnz(s), 1), y(s), false); end
end
function v = dnMin(c, td, x, y)
s = td > x & td < y;
v = dseg(c, td, x, y, true);
if any(s), v(s) = dseg(c, td, x(s), td*ones(nnz(s), 1), true) + dseg(c, td, td*ones(nnz(s), 1), y(s), true); end
end
function v = dseg(c, td, p, q, isMin)
lw = log(c + q) - log(c + p);
alt = -lw + (log(1 + q.*q) - log(1 + p.*p));
h = 0.5*(p + q) <= td;
if isMin, v = lw; v(h) = alt(h); else, v = alt; v(h) = lw(h); end
end
function v = pairGain(a, c, tu, td, x, y)
v = upMax(a, tu, x, y) + dnMax(c, td, x, y);
end
function v = pgv(a, c, tu, td, x, y)
% zopt's pg (pair_gain): the sums of upMax + dnMax, each logarithm taken once
LAx = log(a - x); LAy = log(a - y); LCx = log(c + x); LCy = log(c + y);
Fx = log(1 + x.*x); Fy = log(1 + y.*y);
u = sgU(-LAy + LAx, Fy - Fx, 0.5*(x + y) >= tu);
s = tu > x & tu < y;
if any(s)
    LAt = log(a - tu); Ft = log(1 + tu*tu);
    u(s) = sgU(-LAt + LAx(s), Ft - Fx(s), 0.5*(x(s) + tu) >= tu) + sgU(-LAy(s) + LAt, Fy(s) - Ft, 0.5*(tu + y(s)) >= tu);
end
d = sgD(LCy - LCx, Fy - Fx, 0.5*(x + y) <= td);
s = td > x & td < y;
if any(s)
    LCt = log(c + td); Ft = log(1 + td*td);
    d(s) = sgD(LCt - LCx(s), Ft - Fx(s), 0.5*(x(s) + td) <= td) + sgD(LCy(s) - LCt, Fy(s) - Ft, 0.5*(td + y(s)) <= td);
end
v = u + d;
end
function v = sgU(lw, dF, h)
% upper-leg segment of up_max: lw where the middle is at or above tu
v = -lw - dF; v(h) = lw(h);
end
function v = sgD(lw, dF, h)
% lower-leg segment of dn_max: lw where the middle is at or below td
v = -lw + dF; v(h) = lw(h);
end

function [bv, oR, oT] = evalMv(M, row, up, sg, P, t0, tc, al, be, pA, pB, pS, pK)
% zopt's evalM at turning angles M, each for the load in row
a = P.a; c = P.c; tu = P.tu; td = P.td; qm = P.qm; qp = P.qp; Rs = P.Rs; Xs = P.Xs;
M = M(:); row = row(:); n = numel(M);
t0r = t0(row); tcr = tc(row);
if up
    E = exp(sg*pgv(a, c, tu, td, tcr, M)); Lf = (a - M)./((a - t0r).*(c + M));
    Av = -c*ones(n, 1); Bv = M;
    pb = -inf(n, 1); pb(qm < M) = qm; pb(qp < M) = qp;
    h = t0r < pb; Av(h) = max(Av(h), pb(h));
else
    E = exp(sg*pgv(a, c, tu, td, M, tcr)); Lf = (c + M)./((c + t0r).*(a - M));
    Av = M; Bv = a*ones(n, 1);
    pa = inf(n, 1); pa(qp > M) = qp; pa(qm > M) = qm;
    h = t0r > pa; Bv(h) = min(Bv(h), pa(h));
end
bv = -ones(n, 1); oR = nan(n, 1); oT = nan(n, 1);
for ip = 1:size(pA, 2)
    A2 = max(Av, pA(row, ip)); B2 = min(Bv, pB(row, ip));
    ok = B2 > A2;
    if ~any(ok), continue; end
    % only the points whose leg meets this piece
    w = find(ok); A2 = A2(w); B2 = B2(w); rw = row(w); Lw = Lf(w); nw = numel(w);
    K = pK(rw, ip).*E(w); ee = 1e-12*(B2 - A2); ser = pS(rw, ip);
    p0 = K*al + Rs; p1 = K*be + Xs; q0 = Xs*ones(nw, 1); q1 = -Rs*ones(nw, 1);
    p0(ser) = K(ser) + Rs*al; p1(ser) = Rs*be; q0(ser) = Xs*al; q1(ser) = K(ser) + Xs*be;
    d2 = p1.*p1 + q1.*q1; d1 = 2*(p0.*p1 + q0.*q1); d0 = p0.*p0 + q0.*q0;
    den = be*d1 - 2*al*d2;
    t1 = (al*d1 - 2*be*d0)./den; t1(den == 0) = NaN;
    t1(~(t1 > A2 & t1 < B2)) = NaN;
    for j = 1:3
        if j == 1, t = t1; elseif j == 2, t = A2 + ee; else, t = B2 - ee; end
        L = al + be*t;
        R = K.*L./(1 + t.*t); R(ser) = K(ser)./L(ser);
        ar = R + Rs; ai = R.*t + Xs;
        v = Lw.*L.*(4*R*Rs./(ar.*ar + ai.*ai));
        u = t == t & v > bv(w);
        wu = w(u); bv(wu) = v(u); oR(wu) = R(u); oT(wu) = t(u);
    end
end
end

% ---------------------------------------------------- band-edge closed forms
function t = curve(ser, K, al, be, A, B, Rs, Xs)
p0 = K.*al + Rs; p1 = K.*be + Xs; q0 = Xs*ones(size(K)); q1 = -Rs*ones(size(K));
p0(ser) = K(ser) + Rs*al(ser); p1(ser) = Rs*be(ser); q0(ser) = Xs*al(ser); q1(ser) = K(ser) + Xs*be(ser);
d2 = p1.*p1 + q1.*q1; d1 = 2*(p0.*p1 + q0.*q1); d0 = p0.*p0 + q0.*q0;
den = be.*d1 - 2*al.*d2;
t = (al.*d1 - 2*be.*d0)./den; t(den == 0) = NaN;
t(~(t > A & t < B)) = NaN;
end
function R = Rof(ser, K, al, be, t)
R = K.*(al + be.*t)./(1 + t.*t);
R(ser) = K(ser)./(al(ser) + be(ser).*t(ser));
end
function s = isSeries(dU, al, be, t)
s = abs(dU + be./(al + be.*t)) < abs(dU - be./(al + be.*t) + 2*t./(1 + t.*t));
end
