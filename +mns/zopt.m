function best = zopt(ZL, Zs, QL, QC, dth, NM, NG, TIE)
%ZOPT  Closed-form optimal termination Z_opt for any lossy L/C ladder.
%   best = mns.zopt(ZL, Zs, QL, QC) returns eta_tot, Zin ([R X]), eta_loss,
%   eta_match, case, family and rank. Port of zopt.js; see ZOPT_CLOSED_FORM.md.
%
%   eta_tot(Z) = exp(-C(Z_L -> Z)) * eta_match(Z), C from mn_exact. With
%   Gamma' = (Z - Zs)/(Z + Zs):
%     d/d(ln R): Re Gamma' = -lambda   (lambda = dC/d ln R: 0, +-kappa_min, 1/rho(M))
%     d/dt     : Im Gamma' = (1 - lambda) t + (1 + t^2) dC/dt
%   so on every smooth piece of C the optimum is Z = Zs (1 + Gamma')/(1 - Gamma')
%   with t a root of an explicit rational equation, or, on a band edge, a
%   linear formula. Every candidate is scored with the exact eta_loss, and the
%   best is returned. Candidates within TIE of the best are equal; among them
%   the simplest structure is reported.
%
%   Written for speed in MATLAB: the derivative densities of an interval are
%   evaluated once on its bracketing grid and shared by every root search on
%   it, and the inner functions are flat. The candidates, their order and the
%   arithmetic are those of zopt.js.
if nargin < 5 || isempty(dth), dth = 0.06; end
if nargin < 6 || isempty(NM), NM = 5; end
if nargin < 7 || isempty(NG), NG = 32; end
if nargin < 8 || isempty(TIE), TIE = 1e-10; end
GR = 0.6180339887498949;
a = QL; c = QC;
tu = -1/a; td = 1/c;
d = (a - c)/(a*c + 1); s = sqrt(1 + d*d);
qm = min(d - s, d + s); qp = max(d - s, d + s);
k = (a + c)/sqrt((a*a + 1)*(c*c + 1));
RL = ZL(1); XL = ZL(2); t0 = XL/RL; Rs = Zs(1); Xs = Zs(2);

% candidates, scored in order at the end
CR = zeros(1, 400); CT = CR; CF = CR; nc = 1;
CR(1) = RL; CT(1) = t0; CF(1) = 1;
% families: 1 no network, 2 single type, 3 band edge, 4 pairs, 5 extend up and ride,
% 6 extend down and ride, 7 breakpoint, 8 breakpoint edge, 9 extend up, 10 extend down

brk = [t0, tu, td, qm, qp]; brk = brk(brk > -c & brk < a);
nodes = usort([-c, brk, a]);
nI = numel(nodes) - 1;
ivA = nodes(1:nI); ivB = nodes(2:nI+1); ivI = true(1, nI);
if t0 >= a, ivA(end+1) = a; ivB(end+1) = t0; ivI(end+1) = false; end
if t0 <= -c, ivA(end+1) = t0; ivB(end+1) = -c; ivI(end+1) = false; end

for iv = 1:numel(ivA)
    A = ivA(iv); B = ivB(iv); ins = ivI(iv);
    tm = 0.5*(A + B); up = tm >= t0;
    if up, al = a; be = -1; else, al = c; be = 1; end
    % bracketing grid of the interval, and every density on it
    q0 = atan(A); q1 = atan(B); n = max(2, ceil((q1 - q0)/dth));
    tt = tan(q0 + (q1 - q0)*(0:n)/n);
    tt(1) = A + 1e-13*(B - A)*(1 + abs(A));
    tt(n+1) = B - 1e-13*(B - A)*(1 + abs(B));
    ia = 1./(a - tt); ic = 1./(c + tt); ph = 2*tt./(1 + tt.*tt); w2 = 1 + tt.*tt;
    gu = tt >= tu; gdn = tt <= td; g0 = tt >= t0;
    muP = ia; muP(~gu) = -ia(~gu) - ph(~gu);
    muM = -ia - ph; muM(~gu) = ia(~gu);
    mdP = ic; mdP(~gdn) = -ic(~gdn) + ph(~gdn);
    mdM = -ic + ph; mdM(~gdn) = ic(~gdn);
    F0 = ia; F0(~g0) = -ic(~g0);
    ell = ia + ic; gdv = muP + mdP;
    dUp = muP; dUp(~g0) = -mdP(~g0);       % dUed(t, +1)
    dUm = muM; dUm(~g0) = -mdM(~g0);       % dUed(t, -1)

    root(0, F0, 0, 0, 2);
    for sg = [1, -1]
        % band edge, single type
        dU = dUeds(tm, sg, a, c, tu, td, t0); ser = isSeries(dU, al, be, tm);
        Rm = RL*exp(Ued(tm, sg, a, c, tu, td, t0));
        if ser, K = Rm*(al + be*tm); else, K = Rm*(1 + tm*tm)/(al + be*tm); end
        ts = curve(ser, K, al, be, A, B, Rs, Xs);
        if ts == ts
            nc = nc + 1; CR(nc) = Rof(ser, K, al, be, ts); CT(nc) = ts; CF(nc) = 3;
        end
        if ~ins, continue; end
        % ride at kappa_min: pairs at a peak inside [lo, hi], or an extension to a peak
        lam = sg*k; lo = min(t0, tm); hi = max(t0, tm);
        if sg > 0, base = F0 - lam*dUp; else, base = F0 - lam*dUm; end
        if (qm >= lo && qm <= hi) || (qp >= lo && qp <= hi), root(lam, base, 1, sg, 4); end
        if qp > hi
            if up, root(lam, base - ell + k*gdv, 2, sg, 5); else, root(lam, base, 1, sg, 5); end
        end
        if qm < lo
            if ~up, root(lam, base + ell - k*gdv, 3, sg, 6); else, root(lam, base, 1, sg, 6); end
        end
    end
end
% fixed angle at each breakpoint: best R for lambda in {0, +-kappa}, and the band edges
for t = brk
    for lam = [0, k, -k]
        A2 = (1 + lam)*(1 + t*t); B2 = 2*lam*(Rs + t*Xs); C2 = -(1 - lam)*(Rs*Rs + Xs*Xs);
        nc = nc + 1; CR(nc) = (-B2 + sqrt(max(B2*B2 - 4*A2*C2, 0)))/(2*A2); CT(nc) = t; CF(nc) = 7;
    end
    for sg = [1, -1]
        nc = nc + 1; CR(nc) = RL*exp(Ued(t, sg, a, c, tu, td, t0)); CT(nc) = t; CF(nc) = 8;
    end
end

% extend without ride: t0 -> M -> t, on the band edge of the two legs. R = Rbase(t) E(M).
cv = [t0, tu, td]; cuts = usort([-c, cv(cv > -c & cv < a), a]);
np = numel(cuts) - 1; pA = cuts(1:np); pB = cuts(2:np+1);
for up = [true, false]
    tc = min(max(t0, -c + 1e-9*(1 + c)), a - 1e-9*(1 + a));   % reference angle inside (-c, a)
    if up, Mlo = tc; Mhi = min(qp, a); else, Mlo = max(qm, -c); Mhi = tc; end
    if ~(Mhi > Mlo), continue; end
    if up, al = c; be = 1; else, al = a; be = -1; end   % final leg: L(t) = al + be t
    cv = [t0, tu, td, qm, qp];
    mb = usort([Mlo, cv(cv > Mlo & cv < Mhi), Mhi]);
    Ms = zeros(1, 0);
    for j = 1:numel(mb) - 1
        q0 = atan(mb(j)); q1 = atan(mb(j+1));
        if j == 1, i0 = 1; else, i0 = 0; end
        Ms = [Ms, tan(q0 + (q1 - q0)*(i0:NM-1)/NM)]; %#ok<AGROW>
    end
    nM = numel(Ms);
    for sg = [1, -1]
        % pieces of t over the whole range, with Rbase in closed form on each
        pS = false(1, np); pK = zeros(1, np);
        for i = 1:np
            tm = 0.5*(pA(i) + pB(i));
            if up
                if tm > t0, corr = -sg*pg(a, c, tu, td, tc, tm); dcorr = -sg*gds(tm, a, c, tu, td); else, corr = 0; dcorr = 0; end
            else
                if tm < t0, corr = -sg*pg(a, c, tu, td, tm, tc); dcorr = sg*gds(tm, a, c, tu, td); else, corr = 0; dcorr = 0; end
            end
            dU = dUeds(tm, sg, a, c, tu, td, t0) + dcorr; pS(i) = isSeries(dU, al, be, tm);
            Rm = RL*exp(Ued(tm, sg, a, c, tu, td, t0) + corr);
            if pS(i), pK(i) = Rm*(al + be*tm); else, pK(i) = Rm*(1 + tm*tm)/(al + be*tm); end
        end
        vs = zeros(1, nM);
        for i = 1:nM, vs(i) = evalM(Ms(i), up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs); end
        for i = 1:nM
            if i > 1, l = vs(i-1); else, l = -1; end
            if i < nM, r = vs(i+1); else, r = -1; end
            if ~(vs(i) > 0 && vs(i) >= l && vs(i) >= r), continue; end
            if i > 1, x0 = Ms(i-1); else, x0 = Mlo; end
            if i < nM, x3 = Ms(i+1); else, x3 = Mhi; end
            x1 = x3 - GR*(x3 - x0); x2 = x0 + GR*(x3 - x0);
            f1 = evalM(x1, up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs);
            f2 = evalM(x2, up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs);
            for it = 1:NG
                if f1 > f2
                    x3 = x2; x2 = x1; f2 = f1; x1 = x3 - GR*(x3 - x0);
                    f1 = evalM(x1, up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs);
                else
                    x0 = x1; x1 = x2; f1 = f2; x2 = x0 + GR*(x3 - x0);
                    f2 = evalM(x2, up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs);
                end
            end
            [~, oR, oT] = evalM(0.5*(x0 + x3), up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs);
            nc = nc + 1; CR(nc) = oR; CT(nc) = oT; CF(nc) = 10 - up;
        end
    end
end

best = score(CR(1:nc), CT(1:nc), CF(1:nc), RL, XL, Rs, Xs, a, c, TIE);

    % ---- free ln R: roots of h(t) = Im Z - t Re Z for Gamma' = -lam + j y(t)
    function root(lam, dCv, mode, sg, fam)
        x = -lam; omx = 1 - x*x;
        yy = (1 - lam)*tt + w2.*dCv;
        r = omx - yy.*yy;
        H = (Xs*r + 2*yy*Rs - tt.*(Rs*r - 2*yy*Xs)).*(a - tt).*(c + tt);
        for ii = 1:n
            hp = H(ii); hn = H(ii+1);
            if hp == 0
                emit(tt(ii));
            elseif hp*hn < 0                      % Illinois
                xa = tt(ii); xb = tt(ii+1); fa = hp; fb = hn; side = 0;
                for itr = 1:60
                    xm = (xa*fb - xb*fa)/(fb - fa);
                    fm = hs(xm, lam, mode, sg, a, c, tu, td, t0, k, Rs, Xs);
                    if fm*fb < 0
                        xa = xb; fa = fb; if side == -1, fa = fa*0.5; end, side = -1;
                    else
                        if side == 1, fa = fa*0.5; end, side = 1;
                    end
                    xb = xm; fb = fm;
                    if fm == 0 || abs(xb - xa) < 1e-14*(1 + abs(xb)), break; end
                end
                emit(xb);
            end
        end
        function emit(t)
            y1 = (1 - lam)*t + (1 + t*t)*dCs(t, lam, mode, sg, a, c, tu, td, t0, k);
            den = (1 - x)^2 + y1*y1; gr = (1 - x*x - y1*y1)/den; gi = 2*y1/den;
            nc = nc + 1; CR(nc) = Rs*gr - Xs*gi; CT(nc) = t; CF(nc) = fam;
        end
    end
end

% ------------------------------------------------------------------ scoring
function best = score(CR, CT, CF, RL, XL, Rs, Xs, a, c, TIE)
FAM = {'no network', 'single type', 'band edge', 'pairs', 'extend up and ride', ...
    'extend down and ride', 'breakpoint', 'breakpoint edge', 'extend up', 'extend down'};
be = -1; brk = 9; bR = NaN; bX = NaN; bel = NaN; bem = NaN; bcs = ''; bf = 0;
for i = 1:numel(CR)
    R = CR(i); t = CT(i);
    if ~(R > 0) || ~isfinite(R) || ~isfinite(t), continue; end
    x = R*t;
    [el, cs] = mns.exact(RL, XL, R, x, a, c);
    if ~(el > 0), continue; end
    ar = R + Rs; ai = x + Xs; em = 4*R*Rs/(ar*ar + ai*ai); e = el*em;
    if abs(R - RL) <= 1e-12*RL && abs(x - XL) <= 1e-12*(RL + abs(XL)), rk = 0;
    elseif strcmp(cs, 'single type'), rk = 1;
    elseif strcmp(cs, 'pairs') || strcmp(cs, 'extend up and ride') || strcmp(cs, 'extend down and ride'), rk = 2;
    else, rk = 3; end
    if e > be + TIE || (e > be - TIE && rk < brk) || (abs(e - be) <= TIE && rk == brk && e > be)
        be = e; brk = rk; bR = R; bX = x; bel = el; bem = em; bcs = cs; bf = CF(i);
    end
end
if bf > 0, fam = FAM{bf}; else, fam = ''; end
best = struct('eta_tot', be, 'Zin', [bR bX], 'eta_loss', bel, 'eta_match', bem, ...
    'case', bcs, 'family', fam, 'rank', brk);
end

% --------------------------------------------------- scalar inner functions
function v = usort(v)
% sorted, without repeats (unique() costs far more on a handful of values)
v = sort(v); v = v([true, diff(v) ~= 0]);
end

function v = dCs(t, lam, mode, sg, a, c, tu, td, t0, k)
% dC/dt at one angle. 0: F0d  1: F0d - lam dUed  2: 1 - ell + k gd  3: 1 + ell - k gd
ia = 1/(a - t); ic = 1/(c + t);
if t >= t0, v = ia; else, v = -ic; end
if mode == 0, return; end
ph = 2*t/(1 + t*t);
if t >= tu, mP = ia; mM = -ia - ph; else, mP = -ia - ph; mM = ia; end
if t <= td, dP = ic; dM = -ic + ph; else, dP = -ic + ph; dM = ic; end
if t >= t0
    if sg > 0, du = mP; else, du = mM; end
elseif sg > 0, du = -dP;
else, du = -dM;
end
v = v - lam*du;
if mode == 2, v = v - (ia + ic) + k*(mP + dP);
elseif mode == 3, v = v + (ia + ic) - k*(mP + dP); end
end

function h = hs(t, lam, mode, sg, a, c, tu, td, t0, k, Rs, Xs)
x = -lam;
yy = (1 - lam)*t + (1 + t*t)*dCs(t, lam, mode, sg, a, c, tu, td, t0, k);
r = 1 - x*x - yy*yy;
h = (Xs*r + 2*yy*Rs - t*(Rs*r - 2*yy*Xs))*(a - t)*(c + t);
end

function v = dUeds(t, sg, a, c, tu, td, t0)
ia = 1/(a - t); ic = 1/(c + t); ph = 2*t/(1 + t*t);
if t >= t0
    if (t >= tu) == (sg > 0), v = ia; else, v = -ia - ph; end
else
    if (t <= td) == (sg > 0), v = -ic; else, v = ic - ph; end
end
end

function v = gds(t, a, c, tu, td)
ia = 1/(a - t); ic = 1/(c + t); ph = 2*t/(1 + t*t);
if t >= tu, v = ia; else, v = -ia - ph; end
if t <= td, v = v + ic; else, v = v - ic + ph; end
end

function v = Ued(t, sg, a, c, tu, td, t0)
if t >= t0
    if sg > 0, v = up_max(a, tu, t0, t); else, v = up_min(a, tu, t0, t); end
else
    if sg > 0, v = dn_max(c, td, t, t0); else, v = dn_min(c, td, t, t0); end
end
end

function v = pg(a, c, tu, td, x, y)
% pair_gain = up_max + dn_max, written out
if tu > x && tu < y
    v = upseg(a, tu, x, tu) + upseg(a, tu, tu, y);
else
    v = upseg(a, tu, x, y);
end
if td > x && td < y
    v = v + (dnseg(c, td, x, td) + dnseg(c, td, td, y));
else
    v = v + dnseg(c, td, x, y);
end
end
function v = upseg(a, tu, p, q)
lw = -log(a - q) + log(a - p);
if 0.5*(p + q) >= tu, v = lw; else, v = -lw - (log(1 + q*q) - log(1 + p*p)); end
end
function v = dnseg(c, td, p, q)
lw = log(c + q) - log(c + p);
if 0.5*(p + q) <= td, v = lw; else, v = -lw + (log(1 + q*q) - log(1 + p*p)); end
end

function [bv, oR, oT] = evalM(M, up, sg, a, c, tu, td, t0, qm, qp, tc, al, be, pA, pB, pS, pK, Rs, Xs)
% best point on the final leg for one turning angle M
if up
    E = exp(sg*pg(a, c, tu, td, tc, M)); Lf = (a - M)/((a - t0)*(c + M));
    Av = -c; Bv = M;
    if qp < M, pb = qp; elseif qm < M, pb = qm; else, pb = -Inf; end
    if t0 < pb, Av = max(Av, pb); end
else
    E = exp(sg*pg(a, c, tu, td, M, tc)); Lf = (c + M)/((c + t0)*(a - M));
    Av = M; Bv = a;
    if qm > M, pa = qm; elseif qp > M, pa = qp; else, pa = Inf; end
    if t0 > pa, Bv = min(Bv, pa); end
end
bv = -1; oR = NaN; oT = NaN;
for ip = 1:numel(pA)
    A2 = max(Av, pA(ip)); B2 = min(Bv, pB(ip));
    if ~(B2 > A2), continue; end
    K = pK(ip)*E; ee = 1e-12*(B2 - A2); ser = pS(ip);
    % the stationary point of L(t)^2/D(t), then the two ends of the piece
    if ser, p0 = K + Rs*al; p1 = Rs*be; q0 = Xs*al; q1 = K + Xs*be;
    else, p0 = K*al + Rs; p1 = K*be + Xs; q0 = Xs; q1 = -Rs; end
    d2 = p1*p1 + q1*q1; d1 = 2*(p0*p1 + q0*q1); d0 = p0*p0 + q0*q0;
    den = be*d1 - 2*al*d2;
    if den ~= 0, t1 = (al*d1 - 2*be*d0)/den; else, t1 = NaN; end
    if ~(t1 > A2 && t1 < B2), t1 = NaN; end
    for j = 1:3
        if j == 1, t = t1; elseif j == 2, t = A2 + ee; else, t = B2 - ee; end
        if t ~= t, continue; end
        L = al + be*t;
        if ser, R = K/L; else, R = K*L/(1 + t*t); end
        ar = R + Rs; ai = R*t + Xs;
        v = Lf*L*(4*R*Rs/(ar*ar + ai*ai));
        if v > bv, bv = v; oR = R; oT = t; end
    end
end
end

% ---------------------------------------------------- band-edge closed forms
function t = curve(series, K, al, be, A, B, Rs, Xs)
% maximum of eta = L(t)^2 / D(t) along R = K/L (series) or K L/(1+t^2) (shunt)
if series, p0 = K + Rs*al; p1 = Rs*be; q0 = Xs*al; q1 = K + Xs*be;
else, p0 = K*al + Rs; p1 = K*be + Xs; q0 = Xs; q1 = -Rs; end
d2 = p1*p1 + q1*q1; d1 = 2*(p0*p1 + q0*q1); d0 = p0*p0 + q0*q0;
den = be*d1 - 2*al*d2;
if den ~= 0, t = (al*d1 - 2*be*d0)/den; else, t = NaN; end
if ~(t > A && t < B), t = NaN; end
end
function R = Rof(series, K, al, be, t)
if series, R = K/(al + be*t); else, R = K*(al + be*t)/(1 + t*t); end
end
function s = isSeries(dU, al, be, t)
% form of R(t) on a piece, from d ln R/dt: series gives -be/L
s = abs(dU + be/(al + be*t)) < abs(dU - be/(al + be*t) + 2*t/(1 + t*t));
end
