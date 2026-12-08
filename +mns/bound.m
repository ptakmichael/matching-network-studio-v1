function b = bound(QL, QC, ZL, Zr, Zi, npts)
%BOUND  Upper bound of eta_loss over terminations Zr + j Zi (port of mn_bound).
%   Returns b.eta_max (same shape as Zr), b.flag, b.kappa_min, b.valid.
if nargin < 6, npts = 4001; end
sz = size(Zr); Zr = Zr(:).'; Zi = Zi(:).';
km = (QC + QL)/sqrt((QC*QC + 1)*(QL*QL + 1));
t0 = atan(ZL(2)/ZL(1)); u0 = log(ZL(1));
t1 = atan(Zi./Zr);
m = max([abs(t0), abs(t1)]);
if m > 1.5705, tmax = min(pi/2 - 1e-12, m + 1e-9); else, tmax = min(1.5705, m + 0.02); end
tt = -tmax + 2*tmax*(0:npts-1)/(npts - 1);
P = cumtables(tt, QL, QC, km); M = cumtables(tt, QL, QC, -km);
n = numel(Zr); eta = zeros(1, n); flag = zeros(1, n);
up = Zr >= ZL(1); rise = t1 >= t0;
for i = 1:n
    if up(i), T = P; a = km; else, T = M; a = -km; end
    if rise(i), Tv = T.H; Tb = T.Hb; else, Tv = T.L; Tb = T.Lb; end
    ends = interp1u(tt, Tv, t1(i)) - interp1u(tt, Tv, t0);
    bad = interp1u(tt, Tb, t1(i)) - interp1u(tt, Tb, t0);
    f = 0;
    if bad > 1e-12, if rise(i), f = 1; else, f = -1; end, end
    flag(i) = f;
    cost = a*(log(Zr(i)) - u0) + ends;
    if f > 0, eta(i) = 0; elseif f < 0, eta(i) = 1; else, eta(i) = min(1, exp(-cost)); end
end
% The bound holds while the load's X/R is below the Q of the elements that
% cancel its reactance (Q_C for an inductive load, Q_L for a capacitive one).
tq = ZL(2)/ZL(1);
if tq >= 0, valid = tq < QC; else, valid = -tq < QL; end
if ~valid, eta(:) = NaN; end
b = struct('eta_max', reshape(eta, sz), 'flag', reshape(flag, sz), 'kappa_min', km, 'valid', valid);
end

function T = cumtables(tt, QL, QC, a)
q = tan(tt); z2r = 1 - q.*q; z2i = 2*q; d = 1 + q.*q;
o = ones(size(q));
ER = [o/QL; o/QC; -(z2r/QC - z2i); -(z2r/QL + z2i)];
EI = [o; -o; -(z2r + z2i/QC); -(z2i/QL - z2r)];
K = [o/QL; o/QC; d/QC; d/QL];
h = inf(size(q)); l = -inf(size(q));
for r = 1:4
    VU = ER(r, :)./K(r, :);
    VT = ((EI(r, :) - ER(r, :).*q)./d)./K(r, :);
    rr = (1 - a*VU)./VT;
    p = VT > 1e-14; h(p) = min(h(p), rr(p));
    m = VT < -1e-14; l(m) = max(l(m), rr(m));
end
hb = double(~isfinite(h)); lb = double(~isfinite(l));
hi = h; hi(hb == 1) = 0; lo = l; lo(lb == 1) = 0;
dt = 0.5*diff(tt);
T.H = [0, cumsum(dt.*(hi(2:end) + hi(1:end-1)))];
T.L = [0, cumsum(dt.*(lo(2:end) + lo(1:end-1)))];
T.Hb = [0, cumsum(dt.*(hb(2:end) + hb(1:end-1)))];
T.Lb = [0, cumsum(dt.*(lb(2:end) + lb(1:end-1)))];
end

function v = interp1u(tt, T, x)
n = numel(tt); t0 = tt(1); dt = (tt(n) - t0)/(n - 1);
s = (x - t0)/dt;
if s < -1e-9 || s > n - 1 + 1e-9, v = NaN; return; end
i = max(0, min(n - 2, floor(s))); f = s - i;
v = T(i+1) + f*(T(i+2) - T(i+1));
end
