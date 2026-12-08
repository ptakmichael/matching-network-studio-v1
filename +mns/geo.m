function g = geo(ZL, Zs, QL, QC, nu, nt, ring, nmag, pad, target)
%GEO  Global optimum by Dijkstra on the exact loss metric (port of mn_geo).
%   Edges of each node are generated when the node is settled, which gives
%   the same graph as the full edge list with a fraction of the memory.
if nargin < 5 || isempty(nu), nu = 241; end
if nargin < 6 || isempty(nt), nt = 201; end
if nargin < 7 || isempty(ring), ring = 2; end
if nargin < 8 || isempty(nmag), nmag = 60; end
if nargin < 9 || isempty(pad), pad = 1.5; end
if nargin < 10 || isempty(target), target = [Zs(1), -Zs(2)]; end
tl = abs(atan(ZL(2)/ZL(1))); tg = abs(atan(target(2)/target(1)));
tmax = min(1.5620, max([1.5, tl, tg]) + 0.02);
uL = log(ZL(1)); tL = atan(ZL(2)/ZL(1));
uT = log(target(1)); uS = log(Zs(1));
ulo = min([uL, uT, uS]) - pad; uhi = max([uL, uT, uS]) + pad;
du = (uhi - ulo)/(nu - 1); dt = 2*tmax/(nt - 1);
u = ulo + du*(0:nu-1); th = -tmax + dt*(0:nt-1);
% shift both grids so the load lands on a node
iu = min(max(round((uL - u(1))/du), 0), nu - 1);
it = min(max(round((tL - th(1))/dt), 0), nt - 1);
u = u + (uL - u(iu+1)); th = th + (tL - th(it+1));

nn = nu*nt;                               % node = a + nu*b (0-based), a over u, b over theta
[A, B] = ndgrid(u, th);
Rn = exp(A(:)); tq = tan(B(:)); Xn = Rn.*tq;
dd = Rn.*Rn + Xn.*Xn; Gn = Rn./dd; Bn = -Xn./dd;

sten = zeros(0, 2);
for da = -ring:ring
    for db = -ring:ring
        if (da || db) && gcd(abs(da), abs(db)) == 1, sten(end+1, :) = [da, db]; end %#ok<AGROW>
    end
end
nst = size(sten, 1);
Rscale = exp(0.5*(ulo + uhi));
fam = [1 QL 1; 1 QC -1; 2 QC 1; 2 QL -1];
nmg = 4*nmag; mSer = false(1, nmg); mM = zeros(1, nmg); mQ = zeros(1, nmg); mS = zeros(1, nmg); q = 0;
for f = 1:4
    for m = 0:nmag-1
        q = q + 1; lg = 10^(-2 + 4*m/(nmag - 1));
        mSer(q) = fam(f, 1) == 1;
        if mSer(q), mM(q) = Rscale*lg; else, mM(q) = lg/Rscale; end
        mQ(q) = fam(f, 2); mS(q) = fam(f, 3);
    end
end
mMQ = mM./mQ; mSM = mS.*mM;

dist = inf(nn, 1); prev = zeros(nn, 1, 'int32') - 1; done = false(nn, 1);
iL = iu + nu*it;                          % 0-based
dist(iL+1) = 0;
% binary heap of (key, node)
cap = 2^18; HK = zeros(cap, 1); HV = zeros(cap, 1); hn = 0;
[HK, HV, hn, cap] = hpush(HK, HV, hn, cap, 0, iL);
edges = 0;
u0 = u(1); th0 = th(1);
while hn > 0
    [HK, HV, hn, i] = hpop(HK, HV, hn);
    if done(i+1), continue; end
    done(i+1) = true;
    di = dist(i+1); a = mod(i, nu); b = (i - a)/nu;
    zr = Rn(i+1); zi = Xn(i+1); yr = Gn(i+1); yi = Bn(i+1);
    for s = 1:nst
        a2 = a + sten(s, 1); b2 = b + sten(s, 2);
        if a2 < 0 || a2 >= nu || b2 < 0 || b2 >= nt, continue; end
        j = a2 + nu*b2;
        if done(j+1), continue; end
        dr = Rn(j+1) - zr; dx = Xn(j+1) - zi;
        c = 0.5*(localCost(zr, zi, dr, dx, QL, QC) + localCost(Rn(j+1), Xn(j+1), dr, dx, QL, QC));
        if isfinite(c) && c >= 0
            edges = edges + 1; v = di + c;
            if v < dist(j+1)
                dist(j+1) = v; prev(j+1) = i; [HK, HV, hn, cap] = hpush(HK, HV, hn, cap, v, j);
            end
        end
    end
    % element moves, all magnitudes at once
    tr = zr + mMQ; ti = zi + mSM;
    gr = yr + mMQ; gi = yi + mSM; gd = gr.*gr + gi.*gi;
    tr(~mSer) = gr(~mSer)./gd(~mSer); ti(~mSer) = -gi(~mSer)./gd(~mSer);
    ok = tr > 0;
    ja = round((log(tr) - u0)/du); jb = round((atan(ti./tr) - th0)/dt);
    ok = ok & ja >= 0 & ja < nu & jb >= 0 & jb < nt;
    for p = find(ok)
        j = ja(p) + nu*jb(p);
        if j == i || done(j+1), continue; end
        Rj = Rn(j+1); Xj = Xn(j+1);
        dR = Rj - zr; dX = Xj - zi;
        if dX > 0, Qs = QL; else, Qs = QC; end
        c = Inf;
        if dR > 0 && abs(dX) > 0 && abs(dX) <= Qs*dR, c = log(Rj/zr); end
        Gj = Gn(j+1); Bj = Bn(j+1); dG = Gj - yr; dB = Bj - yi;
        if dB > 0, Qp = QC; else, Qp = QL; end
        if dG > 0 && abs(dB) > 0 && abs(dB) <= Qp*dG, c = min(c, log(Gj/yr)); end
        if isfinite(c) && c > 0
            edges = edges + 1; v = di + c;
            if v < dist(j+1)
                dist(j+1) = v; prev(j+1) = i; [HK, HV, hn, cap] = hpush(HK, HV, hn, cap, v, j);
            end
        end
    end
end

el = exp(-dist); ar = Rn + Zs(1); ai = Xn + Zs(2);
em = 4*Rn*Zs(1)./(ar.*ar + ai.*ai);
et = el.*em; et(~isfinite(et)) = 0;
[tbest, ib] = max(et);                     % first maximum, as the scan in geo.js
if tbest <= -1, ib = iL + 1; end
g = struct('nu', nu, 'nt', nt, 'u', u, 'th', th, 'Rn', Rn, 'Xn', Xn, 'eta_loss', el, 'edges', edges, ...
    'nodes', nn, 'eta_tot_opt', tbest, 'Zin_opt', [Rn(ib), Xn(ib)], 'eta_loss_opt', el(ib), ...
    'X', [], 'kind', [], 'Rser', [], 'path', zeros(0, 2), 'eta_exact', NaN, 'Zin_exact', [NaN NaN]);
% rebuild the path to the best node
pth = ib - 1; guard = 0; okp = true;
while pth(1) ~= iL
    pv = prev(pth(1)+1);
    guard = guard + 1;
    if pv < 0 || guard > 5e5, okp = false; break; end
    pth = [double(pv), pth]; %#ok<AGROW>
end
if okp
    Zp = [Rn(pth+1), Xn(pth+1)];
    used = diff(dist(pth+1)).';
    [g.X, g.kind, g.Rser] = pathToChain(Zp, used, QL, QC);
    g.path = Zp;
    if ~isempty(g.X)
        r = mns.gain(g.X, g.kind, g.Rser, ZL, Zs);
        g.eta_exact = r.eta_tot; g.Zin_exact = r.Zin;
    end
end
dg = (Rn - target(1)).^2 + (Xn - target(2)).^2;
[~, itg] = min(dg);
g.eta_loss_target = el(itg); g.Z_target_node = [Rn(itg), Xn(itg)];
end

% ------------------------------------------------------------------ heap
function [K, V, n, cap] = hpush(K, V, n, cap, key, val)
if n == cap, K(2*cap) = 0; V(2*cap) = 0; cap = 2*cap; end
i = n; n = n + 1;
while i > 0
    p = floor((i - 1)/2);
    if K(p+1) <= key, break; end
    K(i+1) = K(p+1); V(i+1) = V(p+1); i = p;
end
K(i+1) = key; V(i+1) = val;
end
function [K, V, n, top] = hpop(K, V, n)
top = V(1);
n = n - 1; lk = K(n+1); lv = V(n+1);
i = 0;
while true
    c = 2*i + 1;
    if c >= n, break; end
    if c + 1 < n && K(c+2) < K(c+1), c = c + 1; end
    if K(c+1) >= lk, break; end
    K(i+1) = K(c+1); V(i+1) = V(c+1); i = c;
end
K(i+1) = lk; V(i+1) = lv;
end

function c = localCost(zr, zi, ar, bi, QL, QC)
% Four-move linear program at Z for the step dZ = a + jb.
R = zr; d = zr*zr + zi*zi; G = zr/d;
pp = zr*zr - zi*zi; qq = 2*zr*zi;
c = Inf;
for s1 = 0:1
    if s1, su = -1; Qx = QC; else, su = 1; Qx = QL; end
    for s2 = 0:1
        if s2, sw = -1; Qb = QL; else, sw = 1; Qb = QC; end
        al = su/Qx; be = qq - pp*(sw/Qb); de = -(pp + qq*(sw/Qb));
        dtm = al*de - be;
        if dtm == 0, continue; end
        uu = (ar*de - bi*be)/dtm; ww = (al*bi - ar)/dtm;
        cc = (su*uu)/(Qx*R) + (sw*ww)/(Qb*G);
        if su*uu >= -1e-15 && sw*ww >= -1e-15 && isfinite(cc) && cc >= 0 && cc < c, c = cc; end
    end
end
end

% --------------------------------------------- read the path as elements
function [X, kind, Rser] = pathToChain(Zp, used, QL, QC)
X = []; kind = []; Rser = [];
for i = 1:size(Zp, 1) - 1
    ar = Zp(i, 1); ai = Zp(i, 2); br = Zp(i+1, 1); bi = Zp(i+1, 2);
    a = br - ar; b = bi - ai; mr = 0.5*(ar + br); mi = 0.5*(ai + bi);
    R = mr; dm = mr*mr + mi*mi; G = mr/dm;
    pp = mr*mr - mi*mi; qq = 2*mr*mi;
    dR = br - ar; dX = bi - ai;
    da = ar*ar + ai*ai; db = br*br + bi*bi;
    Yar = ar/da; Yai = -ai/da; Ybr = br/db; Ybi = -bi/db;
    dG = Ybr - Yar; dB = Ybi - Yai;
    if dX > 0, Qs = QL; else, Qs = QC; end
    if dB > 0, Qp = QC; else, Qp = QL; end
    oc = []; ot = []; ov = {};
    if dR > 0 && abs(dX) > 0 && abs(dX) <= Qs*dR*(1 + 1e-9)
        oc(end+1) = log(br/ar); ot(end+1) = 1; ov{end+1} = [dR dX]; %#ok<AGROW>
    end
    if dG > 0 && abs(dB) > 0 && abs(dB) <= Qp*dG*(1 + 1e-9)
        oc(end+1) = log(Ybr/Yar); ot(end+1) = 2; ov{end+1} = [dG dB]; %#ok<AGROW>
    end
    bc = Inf; bv = [];
    for su = [1, -1]
        if su > 0, Qx = QL; else, Qx = QC; end
        for sw = [1, -1]
            if sw > 0, Qb = QC; else, Qb = QL; end
            al = su/Qx; be = qq - pp*(sw/Qb); de = -(pp + qq*(sw/Qb));
            dtm = al*de - be;
            if dtm == 0, continue; end
            uu = (a*de - b*be)/dtm; ww = (al*b - a)/dtm;
            if su*uu < -1e-15 || sw*ww < -1e-15, continue; end
            cv = (su*uu)/(Qx*R) + (sw*ww)/(Qb*G);
            if cv >= 0 && cv < bc, bc = cv; bv = [uu, ww, Qx, Qb]; end
        end
    end
    if isfinite(bc), oc(end+1) = bc; ot(end+1) = 3; ov{end+1} = bv; end %#ok<AGROW>
    if isempty(oc), continue; end
    p = 1;
    for o = 1:numel(oc)
        if abs(oc(o) - used(i)) < abs(oc(p) - used(i)), p = o; end
    end
    v = ov{p};
    if ot(p) == 1
        X(end+1) = v(2); kind(end+1) = 1; Rser(end+1) = v(1); %#ok<AGROW>
    elseif ot(p) == 2
        d = v(1)^2 + v(2)^2;
        X(end+1) = -v(2)/d; kind(end+1) = 2; Rser(end+1) = v(1)/d; %#ok<AGROW>
    else
        uu = v(1); ww = v(2); Qx = v(3); Qb = v(4);
        if abs(uu) > 0, X(end+1) = uu; kind(end+1) = 1; Rser(end+1) = abs(uu)/Qx; end %#ok<AGROW>
        if abs(ww) > 0
            gr = abs(ww)/Qb; d = gr*gr + ww*ww;
            X(end+1) = -ww/d; kind(end+1) = 2; Rser(end+1) = gr/d; %#ok<AGROW>
        end
    end
end
[X, kind, Rser] = mergeChain(X, kind, Rser);
end

function [oX, ok, oR] = mergeChain(X, kind, Rser)
oX = []; ok = []; oR = [];
if isempty(X), return; end
ck = kind(1);
if ck == 1, acc = [Rser(1), X(1)]; else, acc = inv2(Rser(1), X(1)); end
for k = 2:numel(X)
    if kind(k) == 1, e = [Rser(k), X(k)]; else, e = inv2(Rser(k), X(k)); end
    if kind(k) == ck
        acc = acc + e;
    else
        if ck == 1, Ze = acc; else, Ze = inv2(acc(1), acc(2)); end
        oX(end+1) = Ze(2); ok(end+1) = ck; oR(end+1) = Ze(1); %#ok<AGROW>
        ck = kind(k); acc = e;
    end
end
if ck == 1, Ze = acc; else, Ze = inv2(acc(1), acc(2)); end
oX(end+1) = Ze(2); ok(end+1) = ck; oR(end+1) = Ze(1);
end
function z = inv2(r, i)
d = r*r + i*i; z = [r/d, -i/d];
end
