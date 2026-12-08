function [e, cs] = exact(zlr, zli, zr, zi, a, c)
%EXACT  Supremum of eta_loss from load zl to termination z, any lossy L/C
%   ladder (port of mn_exact). a = Q_L, c = Q_C. cs names the structure of
%   the optimum: 'single type', 'pairs', 'extend up', 'extend up and ride',
%   'extend down', 'extend down and ride', or 'unreachable'.
tu = -1/a; td = 1/c;
d = (a - c)/(a*c + 1); s = sqrt(1 + d*d); qp = d + s; qm = d - s;
kmin = (a + c)/sqrt((a*a + 1)*(c*c + 1));
t0 = zli/zlr; t1 = zi/zr;
cs = 'unreachable';
inside = (-c < t1) && (t1 < a);
between = (t0 >= a && a <= t1 && t1 < t0) || (t0 <= -c && t0 < t1 && t1 <= -c);
if ~(inside || between) || zr <= 0, e = 0; return; end
U = log(zr/zlr);
lo = min(t0, t1); hi = max(t0, t1);
if t1 >= t0
    F0 = log((a - t0)/(a - t1)); Umax = up_max(a, tu, t0, t1); Umin = up_min(a, tu, t0, t1);
else
    F0 = log((c + t0)/(c + t1)); Umax = dn_max(c, td, t1, t0); Umin = dn_min(c, td, t1, t0);
end
if U >= Umin - 1e-15 && U <= Umax + 1e-15
    cs = 'single type'; e = exp(-F0); return;
end
if between, e = 0; return; end
if U > Umax, delta = U - Umax; else, delta = Umin - U; end
best = Inf; name = '';
% (i) pairs at the best level inside [lo, hi]
c1 = min(max(qp, lo), hi); c2 = min(max(qm, lo), hi);
r1 = rho(a, c, tu, td, c1); r2 = rho(a, c, tu, td, c2);
if isnan(r2) || r1 >= r2, rb = r1; else, rb = r2; end
v = delta/rb; if v < best, best = v; name = 'pairs'; end
% (ii) extend upward to the first peak above hi
if hi < a
    if qm > hi, T = qm; elseif qp > hi, T = qp; else, T = NaN; end
    if ~isnan(T)
        Gq = pair_gain(a, c, tu, td, hi, T);
        if Gq >= delta
            M = solve_closed(a, c, tu, td, hi, delta, true);
            v = pair_loss(a, c, hi, M); nm = 'extend up';
        else
            v = pair_loss(a, c, hi, T) + (delta - Gq)*kmin; nm = 'extend up and ride';
        end
        if v < best, best = v; name = nm; end
    end
end
% (iii) extend downward to the first peak below lo
if lo > -c
    if qp < lo, T = qp; elseif qm < lo, T = qm; else, T = NaN; end
    if ~isnan(T)
        Gq = pair_gain(a, c, tu, td, T, lo);
        if Gq >= delta
            m = solve_closed(a, c, tu, td, lo, delta, false);
            v = pair_loss(a, c, m, lo); nm = 'extend down';
        else
            v = pair_loss(a, c, T, lo) + (delta - Gq)*kmin; nm = 'extend down and ride';
        end
        if v < best, best = v; name = nm; end
    end
end
cs = name;
e = exp(-(F0 + best));
end

function v = pair_loss(a, c, x, y)
v = (-log(a - y) + log(a - x)) + (log(c + y) - log(c + x));
end

function r = rho(a, c, tu, td, t)
wu = 1/(a - t); wd = 1/(c + t); ph = 2*t/(1 + t*t);
if t >= tu, mu = wu; else, mu = -wu - ph; end
if t <= td, md = wd; else, md = -wd + ph; end
r = (mu + md)/(wu + wd);
end

function v = anti(a, c, k, t)
A = -log(a - t); B = log(c + t); F = log(1 + t*t);
if k == 0, v = -A - F + B; elseif k == 1, v = A + B; else, v = A - B + F; end
end

function M = solve_closed(a, c, tu, td, x, g, up)
edges = [-c, tu, td, a];
cur = x; acc = 0;
if up, k = (x >= tu) + (x >= td); else, k = (x > tu) + (x > td); end
while true
    if up, ie = k + 2; else, ie = k + 1; end      % edges[k+1] or edges[k], 0-based
    if ie >= 1 && ie <= 4, e = edges(ie); else, e = NaN; end
    if isnan(e), sg = NaN;
    elseif up, sg = pair_gain(a, c, tu, td, cur, e);
    else, sg = pair_gain(a, c, tu, td, e, cur); end
    if ~isfinite(sg) || acc + sg >= g
        need = g - acc;
        if up, K = anti(a, c, k, cur) + need; else, K = anti(a, c, k, cur) - need; end
        eK = exp(K);
        if k == 1, M = (a*eK - c)/(1 + eK); return; end
        if k == 2, A2 = 1 + eK; B2 = -eK*(a - c); C2 = 1 - eK*a*c;
        else, A2 = 1 + eK; B2 = -(a - c); C2 = eK - a*c; end
        dsc = sqrt(max(B2*B2 - 4*A2*C2, 0));
        rts = [(-B2 + dsc)/(2*A2), (-B2 - dsc)/(2*A2)];
        if isnan(e), okr = rts;
        else
            lo_ = min(cur, e); hi_ = max(cur, e);
            okr = rts(rts >= lo_ - 1e-9 & rts <= hi_ + 1e-9);
            if isempty(okr), okr = rts; end
        end
        M = okr(1);
        for r = okr
            if abs(r - cur) < abs(M - cur), M = r; end
        end
        return;
    end
    acc = acc + sg; cur = e;
    if up, k = k + 1; else, k = k - 1; end
end
end
