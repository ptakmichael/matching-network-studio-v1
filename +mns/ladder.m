function [s, st] = ladder(N, ZL, Zs, QL, QC, topo, ntry, st)
%LADDER  Best N-element ladder of a fixed topology (port of mn_ladder).
%   topo is 'lowpass', 'highpass' or 'free'. st is the mns.rng_new state; the
%   advanced state is returned so a run of calls draws the same starts as the
%   web edition.
if nargin < 7 || isempty(ntry), ntry = 30; end
if nargin < 8 || isempty(st), st = mns.rng_new(12345); end
lp = lpCode(topo);
s = struct('eta_tot', 0, 'X', zeros(1, 0), 'kind', zeros(1, 0), 'topo', topo, 'order', '', 'desc', '', 'N', N);
absZ = [abs(ZL(1)), abs(Zs(1)), abs(ZL(2)), abs(Zs(2)), sqrt(ZL(1)*Zs(1))];
scale = absZ(absZ > 1e-9);
Xlo = min(scale)/30; Xhi = max(scale)*30;
Xc = max(abs(ZL(2)), Xlo); Xg = max(sqrt(ZL(1)*Zs(1)), Xlo);
lmin = log(Xlo); lrange = log(Xhi) - log(Xlo);
sr = Zs(1); si = Zs(2); zr = ZL(1); zi = ZL(2);

% constrained answers seed the free search; computed once for both orders
seedsC = {};
if lp < 0
    for tp = {'lowpass', 'highpass'}
        [seedsC{end+1}, st] = mns.ladder(N, ZL, Zs, QL, QC, tp{1}, max(4, round(ntry/6)), st); %#ok<AGROW>
    end
end
for first = [1, 2]
    kind = kindOf(N, first);
    if lp >= 0
        sg = 2*(kind == 1) - 1; if lp == 0, sg = -sg; end
    else
        sg = [];
    end
    starts = {};
    if lp < 0
        for b = [Xc, Xg, sqrt(Xc*Xg)], starts{end+1} = repmat(asinh(b/Xlo), N, 1); end %#ok<AGROW>
        a = min(scale); c = max(scale);
        if N > 1, lin = a + (c - a)*(0:N-1)'/(N - 1); else, lin = c; end
        starts{end+1} = asinh(lin/Xlo);
        for q = 1:numel(seedsC)
            sc = seedsC{q};
            if numel(sc.X) == N && isequal(sc.kind(:)', kind), starts{end+1} = asinh(sc.X(:)/Xlo); end %#ok<AGROW>
        end
        [u, st] = mns.rng_u(st, 2*N*ntry);
        u = reshape(u, 2, N, ntry);
        for t = 1:ntry
            m = lmin + lrange*squeeze(u(1, :, t))';
            g = 1 - 2*(squeeze(u(2, :, t))' < 0.5);    % rand() < 0.5 ? -1 : 1
            starts{end+1} = asinh(g.*exp(m)/Xlo); %#ok<AGROW>
        end
    else
        for b = [Xc, Xg, sqrt(Xc*Xg)], starts{end+1} = repmat(log(b), N, 1); end %#ok<AGROW>
        a = log(max(min(scale), Xlo)); c = log(max(scale));
        if N > 1, lin = a + (c - a)*(0:N-1)'/(N - 1); else, lin = c; end
        starts{end+1} = lin;
        [u, st] = mns.rng_u(st, N*ntry);
        u = reshape(u, N, ntry);
        for t = 1:ntry, starts{end+1} = lmin + lrange*u(:, t); end %#ok<AGROW>
    end
    if lp < 0
        obj = @(t) objFree(t, Xlo, kind, zr, zi, sr, si, QL, QC);
    else
        obj = @(t) objSign(t, sg(:), kind, zr, zi, sr, si, QL, QC);
    end
    for q = 1:numel(starts)
        x = mns.nm(obj, starts{q}, 1e-10, 1e-13, 6000, 6000);
        if lp < 0, Xr = (Xlo*sinh(x))'; else, Xr = (sg(:).*exp(x))'; end
        e = mns.etaq(Xr, kind, zr, zi, sr, si, QL, QC);
        if isfinite(e) && e > s.eta_tot
            s.eta_tot = e; s.X = Xr; s.kind = kind;
            if first == 1, s.order = 'series-first'; else, s.order = 'shunt-first'; end
        end
    end
end
if s.eta_tot > 0, s = prune(s, ZL, Zs, QL, QC); end
end

function f = objFree(t, Xlo, kind, zr, zi, sr, si, QL, QC)
if ~all(isfinite(t)), f = 0; return; end
X = Xlo*sinh(t);
if any(abs(X) < 1e-12), f = 0; return; end
f = -mns.etaq(X, kind, zr, zi, sr, si, QL, QC);
end
function f = objSign(t, sg, kind, zr, zi, sr, si, QL, QC)
if ~all(isfinite(t)), f = 0; return; end
X = sg.*exp(t);
if any(abs(X) < 1e-12), f = 0; return; end
f = -mns.etaq(X, kind, zr, zi, sr, si, QL, QC);
end

function k = kindOf(N, first)
k = repmat(3 - first, 1, N); k(1:2:end) = first;
end
function c = lpCode(topo)
switch topo
    case 'lowpass', c = 1;
    case 'highpass', c = 0;
    otherwise, c = -1;
end
end

function s = prune(s, ZL, Zs, QL, QC)
% Remove elements that do nothing, then merge neighbours of the same kind.
tol = 1e-7; changed = true;
while changed && numel(s.X) > 1
    changed = false;
    for k = 1:numel(s.X)
        keep = true(1, numel(s.X)); keep(k) = false;
        Xk = s.X(keep); kk = s.kind(keep);
        g = mns.gainq(Xk, kk, ZL, Zs, QL, QC);
        if abs(g.eta_tot - s.eta_tot) < tol
            s.X = Xk; s.kind = kk; changed = true; break;
        end
    end
end
[s.X, s.kind] = mns.mergeSame(s.X, s.kind, QL, QC);
g = mns.gainq(s.X, s.kind, ZL, Zs, QL, QC);
s.eta_tot = g.eta_tot; s.eta_loss = g.eta_loss; s.eta_match = g.eta_match; s.Zin = g.Zin;
s.desc = mns.describe(s.X, s.kind); s.Rser = mns.esr(s.X, QL, QC);
end
